"""Mide la precision de la traduccion lenguaje natural -> especificacion.

Para cada frase de pruebas_traduccion.json compara la especificacion del
LLM con la esperada. La comparacion es por EFECTO (forma canonica):
  - nombres normalizados (como hace el validador);
  - el orden de las listas no importa;
  - se quitan los valores por defecto (dificultad media, 3 armas), que
    dan el mismo caso esten o no, y el escenario si es el unico que tiene
    las salas nombradas (el validador elegiria ese mismo);
  - num_sospechosos / num_armas sobran si ya hay lista con esa longitud;
  - horas como instantes; en "posicion", desde 21:00 y hasta = desde por
    defecto.
Si la frase tiene "avisos": true, el LLM tiene que dar al menos un aviso.

Uso:
    python -m generator.evaluar_traduccion
    python -m generator.evaluar_traduccion --modelo openai/gpt-oss-20b
"""

import argparse
import json
import sys
import time
from pathlib import Path

from . import prolog
from .especificacion import hora_a_instante, mapas_posibles, normalizar
from .llm import ClienteLLM, ErrorLLM
from .traductor import TraduccionFallida, sin_tildes, traducir

FICHERO = Path(__file__).with_name("pruebas_traduccion.json")
POR_DEFECTO = {"dificultad": "media", "num_armas": 3}


def canonica(espec, catalogo, ultimo=8):
    """Forma canonica de una especificacion para compararla."""
    c = {}
    for k, v in espec.items():
        if v is None or POR_DEFECTO.get(k) == v:
            continue
        if k in ("sospechosos", "armas"):
            v = sorted(normalizar(x) for x in v)
        elif k in ("escenario", "victima", "culpable", "arma_crimen", "sala_crimen"):
            v = normalizar(v)
        elif k == "hora_crimen":
            v = (tuple(hora_a_instante(h, ultimo) for h in v) if isinstance(v, list)
                 else hora_a_instante(v, ultimo))
        elif k == "hechos_fijos":
            v = sorted(hecho_canonico(h, ultimo) for h in v)
        c[k] = v
    for lista, num in (("sospechosos", "num_sospechosos"), ("armas", "num_armas")):
        if lista in c and c.get(num) == len(c[lista]):
            del c[num]
    if "escenario" in c:
        salas = [c["sala_crimen"]] if "sala_crimen" in c else []
        salas += [h[2] for h in c.get("hechos_fijos", []) if h[0] in ("posicion", "arma_inicial")]
        if mapas_posibles(salas, catalogo) == [c["escenario"]]:
            del c["escenario"]
    return c


def hecho_canonico(h, ultimo):
    tipo = h.get("tipo")
    if tipo == "posicion":
        desde = h.get("desde", "21:00")
        return (tipo, normalizar(h["persona"]), normalizar(h["sala"]),
                hora_a_instante(desde, ultimo), hora_a_instante(h.get("hasta", desde), ultimo))
    if tipo == "arma_inicial":
        return (tipo, normalizar(h["arma"]), normalizar(h["sala"]))
    return (tipo, normalizar(h["persona"]))


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m generator.evaluar_traduccion")
    ap.add_argument("--proveedor")
    ap.add_argument("--modelo")
    args = ap.parse_args(argv)

    pruebas = json.loads(FICHERO.read_text(encoding="utf-8"))
    cat = prolog.catalogo()
    try:
        cliente = ClienteLLM(args.proveedor, args.modelo)
    except ErrorLLM as e:
        print(f"Error del LLM: {e}")
        return 2

    aciertos, campos_bien, campos_total, intentos_total, fallidas = 0, 0, 0, 0, 0
    t0 = time.time()
    for i, p in enumerate(pruebas, 1):
        esperado = canonica(p["esperado"], cat)
        try:
            t = traducir(p["texto"], cat, cliente)
            obtenido, avisos, intentos = canonica(t.especificacion, cat), t.avisos, t.intentos
        except TraduccionFallida:
            obtenido, avisos, intentos = None, [], 3
            fallidas += 1
        except ErrorLLM as e:
            print(f"Error del LLM: {e}")
            return 2
        intentos_total += intentos
        claves = set(esperado) | set(obtenido or {})
        bien = {k for k in claves if obtenido is not None and esperado.get(k) == obtenido.get(k)}
        campos_bien += len(bien)
        campos_total += len(claves)
        ok = obtenido == esperado and (not p.get("avisos") or bool(avisos))
        aciertos += ok
        print(f"{'ok   ' if ok else 'FALLO'} {i:2}. {sin_tildes(p['texto'])}  ({intentos} intento(s))")
        if not ok:
            print(f"        esperado: {esperado}")
            print(f"        obtenido: {obtenido}" + ("" if not p.get("avisos") or avisos else "  (sin avisos)"))
            for a in avisos:
                print(f"        aviso: {sin_tildes(a)}")

    n = len(pruebas)
    print(f"\nModelo: {cliente}")
    print(f"Frases traducidas exactamente: {aciertos}/{n} ({100 * aciertos / n:.0f} %)")
    if campos_total:
        print(f"Campos correctos: {campos_bien}/{campos_total} ({100 * campos_bien / campos_total:.0f} %)")
    print(f"Intentos medios: {intentos_total / n:.2f} | sin especificacion valida: {fallidas}")
    print(f"Tokens: {cliente.tokens} | tiempo: {time.time() - t0:.0f} s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
