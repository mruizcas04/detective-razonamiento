"""Linea de comandos del generador.

Uso (desde la carpeta del proyecto, con el venv activado):

    python -m generator generator/ejemplos/media.json
    python -m generator generator/ejemplos/dificil.json --semilla 7 --cantidad 3
    python -m generator - --semilla 1          # especificacion vacia: todo por defecto

Escribe cada caso en <salida>/caso_<id>.pl y su solucion en
<salida>/solucion_<id>.pl. Despues se pueden probar con:

    swipl -g "pruebas('generados')" -t halt pruebas.pl
"""

import argparse
import json
import sys
from pathlib import Path

from . import prolog
from .especificacion import EspecificacionInvalida, completar


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m generator",
                                 description="Genera casos tipo Cluedo con un unico culpable.")
    ap.add_argument("especificacion", help="fichero JSON con la especificacion ('-' = vacia)")
    ap.add_argument("--semilla", type=int, default=1, help="semilla del primer caso (por defecto 1)")
    ap.add_argument("--cantidad", type=int, default=1, help="cuantos casos generar (semillas seguidas)")
    ap.add_argument("--salida", default="generados", help="carpeta de salida (por defecto generados/)")
    ap.add_argument("--nombre", help="id del caso (por defecto <dificultad>_s<semilla>)")
    args = ap.parse_args(argv)

    if args.especificacion == "-":
        espec = {}
    else:
        with open(args.especificacion, encoding="utf-8") as f:
            espec = json.load(f)

    salida = Path(args.salida)
    salida.mkdir(parents=True, exist_ok=True)
    cat = prolog.catalogo()
    fallos = 0

    for k in range(args.cantidad):
        semilla = args.semilla + k
        try:
            plan = completar(espec, cat, semilla)
        except EspecificacionInvalida as e:
            print("La especificacion no es valida:")
            for err in e.errores:
                print(f"  - {err}")
            return 2

        res = prolog.generar(plan)
        if "error" in res:
            print(f"[semilla {semilla}] ERROR: {res['error']}")
            fallos += 1
            continue

        ident = args.nombre if args.nombre and args.cantidad == 1 else f"{plan['dificultad']}_s{semilla}"
        (salida / f"caso_{ident}.pl").write_text(res["caso"], encoding="utf-8")
        (salida / f"solucion_{ident}.pl").write_text(res["solucion"], encoding="utf-8")
        mienten = ", ".join(res["mentirosos"]) or "nadie"
        print(f"[semilla {semilla}] {salida}/caso_{ident}.pl  "
              f"({res['intentos']} intento(s), {res['segundos']} s)")
        print(f"  culpable: {res['culpable']} | mienten: {mienten} | "
              f"{res['num_testimonios']} testimonios ({', '.join(res['tipos'])}) | "
              f"hora: {res['hora_crimen']} (pista: {res['pista_hora']})")
        print(f"  v1: {res['v1']} | errores de comprobar: {res['errores_comprobar']}")
        for linea in res["enunciado"].splitlines():
            print(f"    {linea}")

    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
