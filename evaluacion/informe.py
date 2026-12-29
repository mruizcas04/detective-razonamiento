"""Tablas de la evaluacion para la memoria, a partir de los CSV y JSONL de resultados.

Uso: python -m evaluacion.informe     (escribe evaluacion/resultados/resumen.md)
"""

import csv
import json
import re
import statistics as st
import sys
from pathlib import Path

RES = Path(__file__).resolve().parent / "resultados"
MAPAS = ["mansion", "tren", "universidad"]
DIFS = ["facil", "media", "dificil"]
NOMBRE = {"mansion": "Mansión", "tren": "Tren", "universidad": "Universidad",
          "facil": "Fácil", "media": "Media", "dificil": "Difícil"}


def leer(nombre):
    ruta = RES / nombre
    return list(csv.DictReader(ruta.open(encoding="utf-8"))) if ruta.exists() else []


def num(f, k):
    return float(f[k]) if f.get(k) not in (None, "") else 0.0


def media(xs):
    return st.mean(xs) if xs else 0.0


def tabla(cabecera, filas):
    out = ["| " + " | ".join(cabecera) + " |", "|" + "---|" * len(cabecera)]
    out += ["| " + " | ".join(str(c) for c in f) + " |" for f in filas]
    return out


def seccion_generacion(out):
    g = leer("generacion.csv")
    if not g:
        return
    validos = [f for f in g if f["valido"] == "True"]
    out += ["## 1. Generador a escala", "",
            f"{len(g)} casos pedidos (50 semillas por mapa y dificultad). Válidos: {len(validos)}. "
            f"El resolutor acierta culpable y arma en {sum(f['acierto_resolutor'] == 'True' for f in g)}, "
            f"y el número mínimo de mentirosos que deduce coincide con el real en "
            f"{sum(f['mentirosos_min'] == f['num_mentirosos'] for f in g)}.", ""]
    pr = (RES / "pruebas_generacion.txt")
    if pr.exists():
        out += ["Pruebas obligatorias sobre todos los casos generados: "
                + pr.read_text(encoding="utf-8").strip().splitlines()[-1].strip("= "), ""]
    filas = []
    for m in MAPAS:
        for d in DIFS:
            fs = [f for f in validos if f["escenario"] == m and f["dificultad"] == d]
            todos = [f for f in g if f.get("escenario") == m and f.get("dificultad") == d]
            seg = [num(f, "seg_generar") for f in fs]
            tes = [int(num(f, "num_testimonios")) for f in fs]
            filas.append([NOMBRE[m], NOMBRE[d], f"{len(fs)}/{len(todos)}",
                          f"{media([num(f, 'intentos') for f in fs]):.2f}",
                          f"{media(seg):.2f} / {max(seg):.2f}",
                          f"{media(tes):.1f} ({min(tes)}–{max(tes)})",
                          f"{media([num(f, 'num_sospechosos') for f in fs]):.1f}"])
    out += tabla(["Mapa", "Dificultad", "Válidos", "Intentos", "Generar: media / máx (s)",
                  "Testimonios: media (rango)", "Sospechosos"], filas) + [""]


def seccion_dificultad(out):
    g = [f for f in leer("generacion.csv") if f["valido"] == "True"]
    if not g:
        return
    out += ["## 2. Dificultad medida a posteriori", "",
            "Para cada caso, con la explicación más sencilla: tamaño del núcleo de descarte (cuántos "
            "hechos hacen falta, juntos, para descartar a un sospechoso o un arma), número de "
            "explicaciones mínimas y tiempo de *Resolver* completo (veredicto, motivos y tablero).", ""]
    filas = []
    for d in DIFS:
        for m in MAPAS + [None]:
            fs = [f for f in g if f["dificultad"] == d and (m is None or f["escenario"] == m)]
            res = [num(f, "seg_resolver") for f in fs]
            filas.append([NOMBRE[d], NOMBRE[m] if m else "**todos**",
                          f"{media([num(f, 'mentirosos_min') for f in fs]):.2f}",
                          f"{media([num(f, 'nucleo_sosp_medio') for f in fs]):.2f}",
                          f"{media([num(f, 'nucleo_sosp_max') for f in fs]):.2f}",
                          f"{media([num(f, 'nucleo_armas_medio') for f in fs]):.2f}",
                          f"{100 * sum(num(f, 'num_explicaciones') > 1 for f in fs) / len(fs):.0f} %",
                          f"{media(res):.3f} / {max(res):.3f}"])
    out += tabla(["Dificultad", "Mapa", "Mentirosos", "Núcleo sospechoso (medio)",
                  "Núcleo sospechoso (máx.)", "Núcleo arma (medio)", "Varias explicaciones",
                  "Resolver: media / máx (s)"], filas) + [""]


def seccion_escala(out):
    e = leer("escala.csv")
    if not e:
        return
    out += ["## 3. Escalabilidad (mansión, 10 semillas por celda)", ""]
    for d in ("media", "dificil"):
        out += [f"**{NOMBRE[d]}**: válidos · tiempo medio de generar · tiempo medio de resolver", ""]
        filas = []
        for ns in range(3, 7):
            celdas = [f"{ns}"]
            for na in range(2, 6):
                fs = [f for f in e if f["dificultad"] == d and f["num_sospechosos"] == str(ns)
                      and f["num_armas"] == str(na)]
                ok = [f for f in fs if f["valido"] == "True"]
                todos = [f for f in e if f.get("semilla") and f.get("dificultad") == d
                         and f.get("num_sospechosos") == str(ns) and f.get("num_armas") == str(na)]
                celdas.append(f"{len(ok)}/{len(todos)} · {media([num(f, 'seg_generar') for f in ok]):.2f} s · "
                              f"{media([num(f, 'seg_resolver') for f in ok]):.3f} s")
            filas.append(celdas)
        out += tabla(["Sospechosos", "2 armas", "3 armas", "4 armas", "5 armas"], filas) + [""]


# Casos de la comparacion principal: los 9 de ejemplo y las 3 primeras semillas
# de los generados (4 por mapa y dificultad). Gemini no tiene los 45 por su cuota.
SEMILLAS_LLM = 3


def en_comparacion(ident):
    m = re.search(r"_s(\d+)$", ident)
    return m is None or int(m.group(1)) <= 1000 + SEMILLAS_LLM


def seccion_llm(out):
    ruta = RES / "llm_casos.json"
    if not ruta.exists():
        return
    todos = {c["id"]: c for c in json.loads(ruta.read_text(encoding="utf-8"))}
    casos = {i: c for i, c in todos.items() if en_comparacion(i)}
    filas, completos = [], {}
    for f in sorted(RES.glob("llm_*.jsonl")):
        for linea in f.read_text(encoding="utf-8").splitlines():
            r = json.loads(linea)
            if r.get("error") is None:
                completos.setdefault(r["modelo"], []).append(r)
                if r["id"] in casos:
                    filas.append({**r, **{k: casos[r["id"]][k] for k in ("escenario", "dificultad")}})
    if not filas:
        return
    modelos = sorted({r["modelo"] for r in filas})
    n = len(casos)
    pct = lambda xs, k: f"{100 * sum(bool(x[k]) for x in xs) / len(xs):.0f} %" if xs else "–"
    out += ["## 4. Resolutor frente a LLMs", "",
            f"{n} casos: los 9 de ejemplo y {n - 9} generados (semillas 1001 a {1000 + SEMILLAS_LLM}; "
            "4 casos por mapa y dificultad). Cada LLM recibe "
            "las reglas y el caso en texto y responde culpable, arma y mentirosos. «Mentirosos» es "
            "correcto si coincide con alguna de las explicaciones mínimas del resolutor.", ""]
    seg_res = media([c["resolutor"]["segundos"] for c in casos.values()])
    tf = [["Resolutor", n, "100 %", "100 %", "100 %", "100 %", "100 %", "0", f"{seg_res:.3f} s", "–"]]
    for m in modelos:
        rs = [r for r in filas if r["modelo"] == m]
        tf.append([m, len(rs), pct(rs, "culpable_ok"), pct(rs, "arma_ok"), pct(rs, "par_ok"),
                   pct(rs, "mentirosos_ok"), pct(rs, "todo_ok"),
                   sum(bool(r.get("agotado")) or not r["valida"] for r in rs),
                   f"{st.median([r['segundos'] for r in rs]):.1f} s",
                   f"{media([r['tokens'] for r in rs if r['valida']]):.0f}"])
    out += tabla(["Quién resuelve", "Casos", "Culpable", "Arma", "Culpable y arma", "Mentirosos",
                  "Todo", "Sin respuesta", "Tiempo (mediana)", "Tokens (con respuesta)"], tf) + [""]
    t = []
    for m in modelos:
        rs = [r for r in filas if r["modelo"] == m and r["valida"]]
        t.append([m, len(rs), pct(rs, "culpable_ok"), pct(rs, "arma_ok"), pct(rs, "par_ok"),
                  pct(rs, "mentirosos_ok"), pct(rs, "todo_ok")])
    out += ["Solo entre los casos en los que el modelo respondió:", ""]
    out += tabla(["Modelo", "Con respuesta", "Culpable", "Arma", "Culpable y arma", "Mentirosos",
                  "Todo"], t) + [""]
    out += ["«Sin respuesta»: el modelo agota los tokens de salida razonando o devuelve un JSON "
            "no válido; cuenta como fallo. El tiempo es la mediana porque alguna petición incluye "
            "la espera al límite de peticiones de Groq.", ""]
    for titulo, clave, valores in (("dificultad", "dificultad", DIFS), ("mapa", "escenario", MAPAS)):
        out += [f"Acierto de **culpable y arma** por {titulo} (entre paréntesis, nº de casos):", ""]
        t = []
        for m in modelos:
            t.append([m] + [f"{pct([r for r in filas if r['modelo'] == m and r[clave] == v], 'par_ok')} "
                            f"({sum(1 for r in filas if r['modelo'] == m and r[clave] == v)})" for v in valores])
        out += tabla(["Modelo"] + [NOMBRE[v] for v in valores], t) + [""]
    t = [[m, len(rs), pct(rs, "par_ok"), pct(rs, "mentirosos_ok")]
         for m, rs in sorted(completos.items()) if len(rs) > len([r for r in rs if r["id"] in casos])]
    if t:
        out += [f"Con todos los casos que tiene cada modelo (de {len(todos)}):", ""]
        out += tabla(["Modelo", "Casos", "Culpable y arma", "Mentirosos"], t) + [""]


def seccion_traduccion(out):
    logs = sorted(RES.glob("traduccion_*.txt"))
    if not logs:
        return
    out += ["## 5. Traducción repetida", ""]
    t = []
    for f in logs:
        lineas = f.read_text(encoding="utf-8", errors="replace").splitlines()
        get = lambda p: next((l.split(":", 1)[1].strip() for l in lineas if l.startswith(p)), "–")
        tokens = get("Tokens").split("|")
        t.append([f.stem.replace("traduccion_", ""), get("Frases traducidas"), get("Campos correctos"),
                  get("Intentos medios").split("|")[0].strip(), tokens[0].strip(),
                  tokens[-1].replace("tiempo:", "").strip()])
    out += tabla(["Ejecución", "Frases exactas", "Campos correctos", "Intentos medios", "Tokens",
                  "Tiempo"], t) + [""]


def seccion_nivel2(out):
    """Comparacion con la version anterior (v3: solo el culpable toca armas), mismas semillas."""
    ruta = RES / "v3" / "generacion.csv"
    v4 = leer("generacion.csv")
    if not ruta.exists() or not v4:
        return
    v3 = list(csv.DictReader(ruta.open(encoding="utf-8")))
    out += ["## 6. Comparación con la versión anterior (v3: solo el culpable toca armas)", "",
            "Mismas semillas y especificaciones; v3 en `resultados/v3/`.", ""]
    t = []
    for d in DIFS:
        for nombre, fs in (("v3", v3), ("nivel 2", v4)):
            x = [f for f in fs if f["dificultad"] == d]
            ok = [f for f in x if f["valido"] == "True"]
            g = [num(f, "seg_generar") for f in ok]
            r = [num(f, "seg_resolver") for f in ok]
            t.append([NOMBRE[d], nombre, f"{len(ok)}/{len(x)}", f"{media(g):.2f} / {max(g):.2f}",
                      f"{media(r):.3f} / {max(r):.3f}",
                      f"{media([num(f, 'num_testimonios') for f in ok]):.1f}",
                      f"{media([num(f, 'nucleo_sosp_medio') for f in ok]):.2f}"])
    out += tabla(["Dificultad", "Versión", "Válidos", "Generar: media / máx (s)",
                  "Resolver: media / máx (s)", "Testimonios", "Núcleo sospechoso"], t) + [""]
    seccion_movimientos(out)


def seccion_movimientos(out):
    """Cuántas armas mueven los inocentes en los casos generados y si se ve en los testimonios."""
    carpeta = RES.parent / "casos" / "generacion"
    if not carpeta.exists():
        return
    t = []
    for d in DIFS:
        n = movs = crimen = vistos = 0
        for sol in sorted(carpeta.glob(f"solucion_*_{d}_s*.pl")):
            txt = sol.read_text(encoding="utf-8")
            caso = (carpeta / sol.name.replace("solucion_", "caso_")).read_text(encoding="utf-8")
            drops = re.findall(r"happens\(drop\((\w+),(\w+),(\w+)\)", txt)
            arma = re.search(r"happens\(kill\(\w+,\w+,(\w+),", txt).group(1)
            inicio = dict(re.findall(r"initially\(arma_en\((\w+),(\w+)\)\)", caso))
            vistas = re.findall(r"testimonio\(\w+,arma_en\((\w+),(\w+)\),\d+\)", caso)
            n += 1
            movs += len(drops)
            crimen += any(a == arma for _, a, _ in drops)
            vistos += any(inicio.get(a) != s for a, s in vistas)
        t.append([NOMBRE[d], n, movs, crimen, vistos])
    out += ["Armas que mueven los inocentes en los casos generados:", ""]
    out += tabla(["Dificultad", "Casos", "Movimientos", "Casos con el arma del crimen movida",
                  "Casos con un arma vista fuera de su sala"], t) + [""]


def main():
    out = ["# Resultados de la evaluación", "",
           "Generado con `python -m evaluacion.informe` a partir de `evaluacion/resultados/`.", ""]
    for s in (seccion_generacion, seccion_dificultad, seccion_escala, seccion_llm, seccion_traduccion, seccion_nivel2):
        s(out)
    (RES / "resumen.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"Escrito {RES / 'resumen.md'} ({len(out)} lineas)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
