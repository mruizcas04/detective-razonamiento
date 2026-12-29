"""Resolutor frente a LLMs: los mismos casos, resueltos por el resolutor y por LLMs.

Cada LLM recibe el caso en texto (las reglas del juego, el mapa, el estado a
las 21:00, las pistas y los testimonios, con las mismas frases que la
interfaz) y responde en JSON el culpable, el arma y los mentirosos. Se
compara con el resolutor (que coincide con la solucion real en todos los
casos: lo comprueban las pruebas obligatorias).

Pasos (con el venv activado, desde la carpeta del proyecto):
    python -m evaluacion.llm_vs_resolutor preparar            # casos + respuesta del resolutor
    python -m evaluacion.llm_vs_resolutor ejecutar --modelo openai/gpt-oss-120b
    python -m evaluacion.llm_vs_resolutor resumen

`ejecutar` guarda cada respuesta en evaluacion/resultados/llm_<modelo>.jsonl
en cuanto llega: si se corta (por ejemplo, por el limite diario de
peticiones de Groq), se vuelve a lanzar y sigue por donde iba.

Casos: los 9 de ejemplo (cases/) y 4 generados por cada mapa y dificultad
(semillas 1001-1004), 45 en total.
"""

import argparse
import json
import re
import sys
import time
from pathlib import Path

from generator import prolog
from generator.especificacion import completar, normalizar
from generator.llm import ClienteLLM, ErrorLLM
from interfaz import textos as tx

RAIZ = Path(__file__).resolve().parent.parent
RESULTADOS = RAIZ / "evaluacion" / "resultados"
CASOS_LLM = RAIZ / "evaluacion" / "casos" / "llm"
FICHERO_CASOS = RESULTADOS / "llm_casos.json"
SEMILLAS = range(1001, 1005)

REGLAS = """Eres un detective. Tienes que resolver un misterio tipo Cluedo razonando con cuidado.

REGLAS DEL JUEGO
- La noche va de las 21:00 a las 23:00. Se sabe dónde está cada persona en cada cuarto de hora
  (21:00, 21:15, ..., 23:00).
- De un cuarto de hora al siguiente, cada persona puede hacer como mucho una acción: quedarse
  donde está, pasar a una sala que tenga puerta con la suya, coger un arma o matar.
- El culpable coge el arma del crimen en la sala donde está el arma (esa es su acción: a esa
  hora y en el cuarto de hora siguiente sigue en esa sala), se la queda y mata con ella. No
  toca ninguna otra arma.
- Un inocente puede mover como mucho UN arma: la coge en la sala donde estaba el arma al
  empezar la noche (a esa hora y en el cuarto de hora siguiente sigue allí), la lleva consigo y
  la deja más tarde en otra sala (dejarla también es su acción: a esa hora y en el cuarto de
  hora siguiente sigue allí). Cada arma la mueve como mucho un inocente. Un inocente también
  puede mover el arma del crimen, siempre antes de que la coja el culpable, que entonces la
  coge donde la dejó. La víctima no toca ningún arma. Mientras alguien lleva un arma, no está
  en el suelo de ninguna sala.
- Matar también es la acción de un cuarto de hora: a la hora del crimen el culpable y la
  víctima están en la sala del crimen, y en el cuarto de hora siguiente el culpable sigue allí.
  Para matar tiene que llevar ya el arma. La víctima no se mueve después de morir.
- Las pistas de la policía son ciertas.
- Los testigos pueden mentir. Cuando un testigo habla de otra persona o de un arma, también
  afirma que él mismo estaba en esa sala. "No había nadie más" quiere decir que no había ninguna
  otra persona, viva o muerta. "El arma estaba allí" quiere decir que estaba en el suelo de esa
  sala.
- De un mentiroso no se puede creer nada de lo que dice. Como mucho mienten 2 personas, y el
  culpable también puede mentir. La explicación correcta es la que necesita MENOS mentirosos;
  si hay varias con el mismo número, cualquiera de ellas vale.

Responde SOLO con un objeto JSON, usando los nombres tal como aparecen en el caso:
{"culpable": "<nombre>", "arma": "<arma>", "mentirosos": ["<nombre>", ...]}
("mentirosos" es una lista vacía si nadie miente)."""


def describir_caso(c, cat):
    """El caso en texto, con las frases de la interfaz."""
    mapa = cat["escenarios"][c["escenario"]]
    pistas = c["pistas"]
    lineas = [f"MAPA: {tx.mapa(c['escenario'])}.",
              "Salas: " + tx.lista([tx.sala(s, articulo=False) for s in mapa["salas"]]) + ".",
              "Puertas (de una sala se puede pasar a otra con puerta en un cuarto de hora): "
              + "; ".join(f"{tx.sala(a, articulo=False)} - {tx.sala(b, articulo=False)}"
                          for a, b in mapa["conexiones"]) + ".",
              "",
              f"VÍCTIMA: {tx.persona(c['victima'])}.",
              "SOSPECHOSOS: " + tx.lista([tx.persona(p) for p in c["sospechosos"]]) + ".",
              "ARMAS: " + tx.lista([tx.arma(a, articulo=False) for a in c["armas"]]) + ".",
              "",
              "A LAS 21:00:"]
    lineas += [tx.contraer(f"- {tx.mayus(tx.persona(p['persona']))} está en {tx.sala(p['sala'])}.")
               for p in c["personas_inicio"]]
    lineas += [tx.contraer(f"- {tx.mayus(tx.arma(a['arma']))} está en {tx.sala(a['sala'])}.")
               for a in c["armas_inicio"]]
    lineas += ["", "PISTAS DE LA POLICÍA (son ciertas):",
               tx.contraer(f"- A las {pistas['hora_cuerpo']} aparece el cuerpo de "
                           f"{tx.persona(pistas['victima'])} en {tx.sala(pistas['sala'])}."),
               f"- El forense sitúa la muerte {tx.horas_crimen(pistas)}.",
               (f"- El arma homicida es {tx.arma(pistas['arma'])}." if pistas["arma"]
                else "- No se sabe con qué arma."),
               "", "TESTIMONIOS (en orden de hora):"]
    lineas += [f"- {tx.testimonio_indirecto(t)}."
               for t in sorted(c["testimonios"], key=lambda t: (t["instante"], t["testigo"]))]
    return "\n".join(lineas)


def preparar(args):
    cat = prolog.catalogo()
    CASOS_LLM.mkdir(parents=True, exist_ok=True)
    ficheros = sorted((RAIZ / "cases").glob("caso_*.pl"))
    for mapa in cat["escenarios"]:
        for dif in ("facil", "media", "dificil"):
            for s in SEMILLAS:
                res = prolog.generar(completar({"escenario": mapa, "dificultad": dif}, cat, s))
                ident = f"{mapa}_{dif}_s{s}"
                (CASOS_LLM / f"caso_{ident}.pl").write_text(res["caso"], encoding="utf-8")
                (CASOS_LLM / f"solucion_{ident}.pl").write_text(res["solucion"], encoding="utf-8")
                ficheros.append(CASOS_LLM / f"caso_{ident}.pl")
    casos = []
    for f in ficheros:
        c = prolog.consulta(f, "caso")
        t0 = time.perf_counter()
        v = prolog.consulta(f, "veredicto")
        seg = time.perf_counter() - t0
        sol = prolog.consulta(f, "solucion", fichero=f.with_name(f.name.replace("caso_", "solucion_", 1)))
        cab = f.read_text(encoding="utf-8")
        m = re.search(r"nivel (f.cil|medio|media|dif.cil)", cab)
        nivel = {"fácil": "facil", "medio": "media", "media": "media", "difícil": "dificil"}.get(
            m.group(1) if m else "", "")
        if f.parent != RAIZ / "cases":              # generado: la dificultad va en el nombre
            nivel = f.stem.split("_")[2]
        arma_real = next(e["evento"]["arma"] for e in sol["eventos"] if e["evento"]["tipo"] == "kill")
        casos.append({
            "id": f.stem.replace("caso_", ""), "fichero": f.relative_to(RAIZ).as_posix(),
            "origen": "ejemplo" if f.parent.name == "cases" else "generado",
            "escenario": c["escenario"], "dificultad": nivel,
            "num_sospechosos": len(c["sospechosos"]), "num_testimonios": len(c["testimonios"]),
            "arma_dada": c["pistas"]["arma"] is not None,
            "texto": describir_caso(c, cat),
            "real": {"culpable": sol["culpable"], "arma": arma_real,
                     "mentirosos": sorted(sol["mentirosos"])},
            "resolutor": {"culpable": v["culpable"], "arma": v["arma"],
                          "explicaciones": [sorted(e["mentirosos"]) for e in v["explicaciones"]],
                          "segundos": round(seg, 4)},
        })
    RESULTADOS.mkdir(parents=True, exist_ok=True)
    FICHERO_CASOS.write_text(json.dumps(casos, ensure_ascii=False, indent=1), encoding="utf-8")
    bien = sum(c["resolutor"]["culpable"] == c["real"]["culpable"] for c in casos)
    print(f"{len(casos)} casos en {FICHERO_CASOS} (resolutor acierta el culpable en {bien})")
    print("Ejemplo de texto:\n" + casos[2]["texto"])


def extraer_json(texto):
    """El objeto JSON de la respuesta (aunque venga con texto alrededor)."""
    try:
        return json.loads(texto)
    except (json.JSONDecodeError, TypeError):
        m = re.findall(r"\{[^{}]*\}", texto or "", re.S)
        for trozo in reversed(m):
            try:
                return json.loads(trozo)
            except json.JSONDecodeError:
                continue
    return None


def puntuar(caso, resp):
    """Compara la respuesta del LLM con la solucion (y las explicaciones mínimas)."""
    if not isinstance(resp, dict):
        return {"valida": False, "culpable_ok": False, "arma_ok": False, "par_ok": False,
                "mentirosos_ok": False, "todo_ok": False}
    c = normalizar(str(resp.get("culpable", "")))
    a = normalizar(str(resp.get("arma", "")))
    ms = resp.get("mentirosos") or []
    ms = sorted(normalizar(str(x)) for x in (ms if isinstance(ms, list) else [ms]))
    culpable_ok = c == caso["real"]["culpable"]
    arma_ok = a == caso["real"]["arma"]
    mentirosos_ok = ms in caso["resolutor"]["explicaciones"]
    return {"valida": True, "culpable_ok": culpable_ok, "arma_ok": arma_ok,
            "par_ok": culpable_ok and arma_ok, "mentirosos_ok": mentirosos_ok,
            "todo_ok": culpable_ok and arma_ok and mentirosos_ok}


def etiqueta(args):
    """Nombre de la configuracion: el modelo y, si se fija, el esfuerzo de razonamiento."""
    return args.modelo + (f" ({args.esfuerzo})" if args.esfuerzo else "")


def fichero_respuestas(args):
    nombre = args.modelo.replace("/", "_") + (f"_{args.esfuerzo}" if args.esfuerzo else "")
    return RESULTADOS / f"llm_{nombre}.jsonl"


def intercalar(casos):
    """Reparte los casos por dificultad y mapa (primero los dificiles), para que
    una ejecucion cortada por la cuota quede equilibrada."""
    orden = {"dificil": 0, "media": 1, "facil": 2}
    grupos = {}
    for c in casos:
        grupos.setdefault((orden.get(c.get("dificultad"), 3), c.get("escenario")), []).append(c)
    claves = sorted(grupos, key=lambda k: (k[0], str(k[1])))
    res = []
    while any(grupos[k] for k in claves):
        for k in claves:
            if grupos[k]:
                res.append(grupos[k].pop(0))
    return res


def semilla_valida(ident, n):
    """Los casos de ejemplo siempre; los generados, solo las n primeras semillas."""
    m = re.search(r"_s(\d+)$", ident)
    return m is None or int(m.group(1)) < SEMILLAS[0] + n


def ejecutar(args):
    casos = json.loads(FICHERO_CASOS.read_text(encoding="utf-8"))
    salida = fichero_respuestas(args)
    hechos = set()
    if salida.exists():
        for linea in salida.read_text(encoding="utf-8").splitlines():
            r = json.loads(linea)
            if r.get("error") is None:
                hechos.add(r["id"])
    cliente = ClienteLLM(args.proveedor, args.modelo, reintentos=8, espera=args.espera)
    pendientes = [c for c in casos if c["id"] not in hechos]
    if args.semillas:
        pendientes = [c for c in pendientes if semilla_valida(c["id"], args.semillas)]
    if args.intercalar:
        pendientes = intercalar(pendientes)
    if args.limite:
        pendientes = pendientes[:args.limite]
    print(f"{etiqueta(args)}: {len(pendientes)} casos pendientes de {len(casos)}", flush=True)
    seguidos = 0
    for c in pendientes:
        mensajes = [{"role": "system", "content": REGLAS}, {"role": "user", "content": c["texto"]}]
        t0 = time.time()
        tokens0 = cliente.tokens
        error, texto, agotado = None, None, False
        # Groq usa max_completion_tokens; la API compatible de Gemini, max_tokens
        clave_max = "max_completion_tokens" if args.proveedor == "groq" else "max_tokens"
        extra = {clave_max: args.max_tokens}
        if args.esfuerzo:
            extra["reasoning_effort"] = args.esfuerzo
        try:
            texto = cliente.chat(mensajes, json_salida=True, **extra)
        except ErrorLLM as e:
            error = str(e)
            # Se ha quedado sin tokens razonando antes de responder: cuenta como fallo
            # (o tarda mas de --espera segundos: tambien cuenta como sin respuesta)
            if ("max completion tokens reached" in error or "json_validate_failed" in error
                    or "(timeout)" in error):
                error, agotado = None, True
        if cliente.fin == "length" and not error:
            agotado = True
        resp = extraer_json(texto) if texto else None
        fila = {"id": c["id"], "modelo": etiqueta(args), "error": error, "respuesta": resp,
                "agotado": agotado,
                "texto": None if resp else (texto or "")[:500],
                "segundos": round(time.time() - t0, 1), "tokens": cliente.tokens - tokens0,
                **puntuar(c, resp)}
        if error:
            seguidos += 1
            print(f"  {c['id']}: ERROR {error[:150]}", flush=True)
            bajo = error.lower()
            if ("limit" in bajo and ("day" in bajo or "rpd" in bajo)) or "exceeded your current quota" in bajo:
                print("  limite diario alcanzado: se para (volver a lanzar mas tarde)")
                break
            if seguidos >= 5:
                print("  5 errores seguidos: se para")
                break
            time.sleep(30)
            continue
        seguidos = 0
        with salida.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(fila, ensure_ascii=False) + "\n")
        print(f"  {c['id']:28} {'OK ' if fila['todo_ok'] else '-- '} "
              f"culpable {'si' if fila['culpable_ok'] else 'no'}, arma {'si' if fila['arma_ok'] else 'no'}, "
              f"mentirosos {'si' if fila['mentirosos_ok'] else 'no'}  ({fila['segundos']} s, {fila['tokens']} tok)",
              flush=True)
        time.sleep(args.pausa)


def resumen(args):
    casos = {c["id"]: c for c in json.loads(FICHERO_CASOS.read_text(encoding="utf-8"))}
    filas = []
    for f in sorted(RESULTADOS.glob("llm_*.jsonl")):
        for linea in f.read_text(encoding="utf-8").splitlines():
            r = json.loads(linea)
            if r.get("error") is None:
                filas.append({**r, **{k: casos[r["id"]][k] for k in ("escenario", "dificultad", "origen")}})
    modelos = sorted({r["modelo"] for r in filas})
    out = ["| Modelo | Casos | Culpable | Arma | Culpable y arma | Mentirosos | Todo | Tiempo medio | Tokens medios |",
           "|---|---|---|---|---|---|---|---|---|"]
    n = len(casos)
    seg_res = sum(c["resolutor"]["segundos"] for c in casos.values()) / n
    out.append(f"| Resolutor | {n} | 100 % | 100 % | 100 % | 100 % | 100 % | {seg_res:.3f} s | - |")
    pct = lambda xs, k: f"{100 * sum(x[k] for x in xs) / len(xs):.0f} %" if xs else "-"
    for m in modelos:
        rs = [r for r in filas if r["modelo"] == m]
        out.append(f"| {m} | {len(rs)} | {pct(rs, 'culpable_ok')} | {pct(rs, 'arma_ok')} | "
                   f"{pct(rs, 'par_ok')} | {pct(rs, 'mentirosos_ok')} | {pct(rs, 'todo_ok')} | "
                   f"{sum(r['segundos'] for r in rs) / len(rs):.1f} s | "
                   f"{sum(r['tokens'] for r in rs) / len(rs):.0f} |")
    out += ["", "Acierto de culpable y arma por dificultad:", "",
            "| Modelo | Fácil | Media | Difícil |", "|---|---|---|---|"]
    for m in modelos:
        celdas = []
        for d in ("facil", "media", "dificil"):
            rs = [r for r in filas if r["modelo"] == m and r["dificultad"] == d]
            celdas.append(f"{pct(rs, 'par_ok')} ({len(rs)})")
        out.append(f"| {m} | " + " | ".join(celdas) + " |")
    out += ["", "Acierto de culpable y arma por mapa:", "",
            "| Modelo | Mansión | Tren | Universidad |", "|---|---|---|---|"]
    for m in modelos:
        celdas = []
        for e in ("mansion", "tren", "universidad"):
            rs = [r for r in filas if r["modelo"] == m and r["escenario"] == e]
            celdas.append(f"{pct(rs, 'par_ok')} ({len(rs)})")
        out.append(f"| {m} | " + " | ".join(celdas) + " |")
    texto = "\n".join(out)
    (RESULTADOS / "llm_resumen.md").write_text(texto + "\n", encoding="utf-8")
    print(tx_sin_tildes(texto))


def tx_sin_tildes(s):
    import unicodedata
    return "".join(ch for ch in unicodedata.normalize("NFD", s) if unicodedata.category(ch) != "Mn")


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m evaluacion.llm_vs_resolutor")
    ap.add_argument("paso", choices=["preparar", "ejecutar", "resumen"])
    ap.add_argument("--proveedor", default="groq", help="groq, gemini, openrouter u ollama")
    ap.add_argument("--modelo", default="openai/gpt-oss-120b")
    ap.add_argument("--max-tokens", type=int, default=32000,
                    help="tokens de salida (razonamiento incluido); el plan gratis de Groq solo admite ~6000")
    ap.add_argument("--espera", type=float, default=600, help="segundos maximos por peticion")
    ap.add_argument("--pausa", type=float, default=5, help="segundos entre peticiones")
    ap.add_argument("--limite", type=int, help="como mucho tantos casos (para probar)")
    ap.add_argument("--semillas", type=int,
                    help="solo las N primeras semillas de los casos generados (y los de ejemplo)")
    ap.add_argument("--intercalar", action="store_true",
                    help="ordena los pendientes por dificultad y mapa, intercalados")
    ap.add_argument("--esfuerzo", choices=["low", "medium", "high"],
                    help="reasoning_effort de los modelos gpt-oss (por defecto, el del proveedor)")
    a = ap.parse_args(argv)
    {"preparar": preparar, "ejecutar": ejecutar, "resumen": resumen}[a.paso](a)
    return 0


if __name__ == "__main__":
    sys.exit(main())
