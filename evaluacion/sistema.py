"""Evaluacion del generador y del resolutor (sin LLM).

Dos experimentos:

  generacion  Genera N casos por cada mapa y dificultad, mide el generador
              (casos validos, intentos, tiempo, testimonios) y, en cada caso,
              el resolutor: tiempo, explicaciones y tamano de los motivos de
              descarte (la dificultad medida a posteriori). Despues pasa las 3
              pruebas obligatorias (pruebas.pl) a todos los casos generados.
  escala      Tiempo del generador y del resolutor segun el numero de
              sospechosos y de armas (escalabilidad).

Uso (con el venv activado, desde la carpeta del proyecto):
    python -m evaluacion.sistema generacion --semillas 50
    python -m evaluacion.sistema escala --semillas 10

Los casos se escriben en evaluacion/casos/<experimento>/ (no se suben a git:
se pueden volver a generar con las mismas semillas) y los resultados en
evaluacion/resultados/*.csv.
"""

import argparse
import csv
import re
import statistics
import subprocess
import sys
import time
from pathlib import Path

from generator import prolog
from generator.especificacion import EspecificacionInvalida, completar

RAIZ = Path(__file__).resolve().parent.parent
CASOS = RAIZ / "evaluacion" / "casos"
RESULTADOS = RAIZ / "evaluacion" / "resultados"
DIFICULTADES = ["facil", "media", "dificil"]


def medir_resolutor(fichero):
    """Lo que hace la interfaz al pulsar Resolver: veredicto, motivos y tablero.

    Devuelve los tiempos y las medidas de dificultad del caso.
    """
    t0 = time.perf_counter()
    v = prolog.consulta(fichero, "veredicto")
    t1 = time.perf_counter()
    if "error" in v or not v["explicaciones"]:
        return {"resuelto": False}
    ms = v["explicaciones"][0]["mentirosos"]
    m = prolog.consulta(fichero, "motivos", mentirosos=ms)
    t2 = time.perf_counter()
    tab = prolog.consulta(fichero, "tablero", mentirosos=ms,
                          culpable=v["culpable"], arma=v["arma"])
    t3 = time.perf_counter()
    nuc_s = [len(f["nucleo"]) for f in m["sospechosos"] if not f["pudo"]]
    nuc_a = [len(f["nucleo"]) for f in m["armas"] if not f["pudo"]]
    return {
        "resuelto": v["culpable"] is not None,
        "culpable_resolutor": v["culpable"], "arma_resolutor": v["arma"],
        "mentirosos_min": v["mentirosos_minimos"],
        "num_explicaciones": len(v["explicaciones"]),
        "seg_veredicto": round(t1 - t0, 4), "seg_motivos": round(t2 - t1, 4),
        "seg_tablero": round(t3 - t2, 4), "seg_resolver": round(t3 - t0, 4),
        "nucleo_sosp_medio": round(statistics.mean(nuc_s), 3) if nuc_s else 0,
        "nucleo_sosp_max": max(nuc_s, default=0),
        "nucleo_armas_medio": round(statistics.mean(nuc_a), 3) if nuc_a else 0,
        "nucleo_armas_max": max(nuc_a, default=0),
        "tablero_ok": "error" not in tab,
    }


def generar_uno(espec, semilla, carpeta, ident, cat):
    """Genera un caso, lo guarda y lo mide. Devuelve una fila del CSV."""
    fila = {"semilla": semilla, **{k: v for k, v in espec.items()}}
    try:
        plan = completar(espec, cat, semilla)
    except EspecificacionInvalida as e:
        return {**fila, "valido": False, "error": "; ".join(e.errores)}
    t0 = time.perf_counter()
    res = prolog.generar(plan)
    seg = time.perf_counter() - t0
    if "error" in res:
        return {**fila, "valido": False, "error": res["error"], "seg_generar": round(seg, 3)}
    caso = carpeta / f"caso_{ident}.pl"
    caso.write_text(res["caso"], encoding="utf-8")
    (carpeta / f"solucion_{ident}.pl").write_text(res["solucion"], encoding="utf-8")
    fila.update({
        "valido": res["errores_comprobar"] == 0, "error": "",
        "escenario": plan["escenario"], "dificultad": plan["dificultad"],
        "num_sospechosos": len(plan["sospechosos"]), "num_armas": len(plan["armas"]),
        "intentos": res["intentos"], "seg_generar": round(seg, 3),
        "num_testimonios": res["num_testimonios"], "tipos": "+".join(res["tipos"]),
        "num_mentirosos": len(res["mentirosos"]), "errores_comprobar": res["errores_comprobar"],
        "culpable": res["culpable"], "arma": res["arma_crimen"],
    })
    r = medir_resolutor(caso)
    fila.update(r)
    fila["acierto_resolutor"] = (r.get("culpable_resolutor") == res["culpable"]
                                 and r.get("arma_resolutor") == res["arma_crimen"])
    return fila


def escribir_csv(filas, nombre):
    RESULTADOS.mkdir(parents=True, exist_ok=True)
    claves = []
    for f in filas:
        claves += [k for k in f if k not in claves]
    ruta = RESULTADOS / nombre
    with ruta.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=claves)
        w.writeheader()
        w.writerows(filas)
    return ruta


def pruebas_obligatorias(carpeta):
    """Ejecuta pruebas.pl sobre la carpeta y devuelve (pruebas, fallos)."""
    dir_rel = carpeta.relative_to(RAIZ).as_posix()
    r = subprocess.run(["swipl", "-g", f"pruebas('{dir_rel}')", "-t", "halt", "pruebas.pl"],
                       cwd=RAIZ, capture_output=True, text=True, encoding="utf-8", errors="replace")
    (RESULTADOS / f"pruebas_{carpeta.name}.txt").write_text(r.stdout, encoding="utf-8")
    m = re.search(r"Resumen: (\d+) pruebas, (\d+) fallos", r.stdout)
    return (int(m.group(1)), int(m.group(2))) if m else (None, None)


def experimento_generacion(semillas):
    cat = prolog.catalogo()
    carpeta = CASOS / "generacion"
    carpeta.mkdir(parents=True, exist_ok=True)
    filas = []
    for mapa in cat["escenarios"]:
        for dif in DIFICULTADES:
            for s in range(1, semillas + 1):
                f = generar_uno({"escenario": mapa, "dificultad": dif}, s, carpeta,
                                f"{mapa}_{dif}_s{s}", cat)
                filas.append(f)
            ok = [f for f in filas if f.get("escenario") == mapa and f.get("dificultad") == dif]
            print(f"{mapa:12} {dif:8} validos {sum(bool(f.get('valido')) for f in ok)}/{semillas}"
                  f"  generar {statistics.mean(f['seg_generar'] for f in ok):.2f} s"
                  f"  resolver {statistics.mean(f.get('seg_resolver', 0) for f in ok):.2f} s",
                  flush=True)
    ruta = escribir_csv(filas, "generacion.csv")
    n, nf = pruebas_obligatorias(carpeta)
    print(f"CSV: {ruta}\nPruebas obligatorias: {n} pruebas, {nf} fallos")


def experimento_escala(semillas):
    cat = prolog.catalogo()
    carpeta = CASOS / "escala"
    carpeta.mkdir(parents=True, exist_ok=True)
    filas = []
    for dif in ("media", "dificil"):
        for ns in range(3, 7):
            for na in range(2, 6):
                for s in range(1, semillas + 1):
                    espec = {"escenario": "mansion", "dificultad": dif,
                             "num_sospechosos": ns, "num_armas": na}
                    filas.append(generar_uno(espec, s, carpeta, f"{dif}_{ns}s_{na}a_s{s}", cat))
                ok = filas[-semillas:]
                print(f"{dif:8} {ns} sosp {na} armas: validos {sum(bool(f.get('valido')) for f in ok)}"
                      f"/{semillas}  generar {statistics.mean(f['seg_generar'] for f in ok):.2f} s"
                      f"  resolver {statistics.mean(f.get('seg_resolver', 0) for f in ok):.3f} s",
                      flush=True)
    ruta = escribir_csv(filas, "escala.csv")
    n, nf = pruebas_obligatorias(carpeta)
    print(f"CSV: {ruta}\nPruebas obligatorias: {n} pruebas, {nf} fallos")


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m evaluacion.sistema")
    ap.add_argument("experimento", choices=["generacion", "escala"])
    ap.add_argument("--semillas", type=int, default=50)
    a = ap.parse_args(argv)
    t0 = time.time()
    {"generacion": experimento_generacion, "escala": experimento_escala}[a.experimento](a.semillas)
    print(f"Tiempo total: {time.time() - t0:.0f} s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
