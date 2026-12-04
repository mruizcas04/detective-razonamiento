"""Puente con Prolog (janus_swi).

Carga generar.pl (escenario, reglas, verificacion, resolutores y
generador) una sola vez y ofrece dos funciones:

- catalogo(): salas, conexiones y catalogos de nombres del escenario.
- generar(plan): llama a generador:generar_json/2 y devuelve el resultado.

El intercambio con el generador es en JSON (texto), asi Prolog no
depende de como janus convierte los tipos de Python.
"""

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
_janus = None


def _prolog():
    """Importa janus y carga la base de conocimiento la primera vez."""
    global _janus
    if _janus is None:
        import janus_swi as janus
        janus.consult(str(RAIZ / "generar.pl"))
        _janus = janus
    return _janus


# janus devuelve todas las variables de la consulta que empiezan por
# mayuscula; las auxiliares empiezan por _ para que no las devuelva.
def _lista(objetivo):
    return _prolog().query_once(f"findall(_X, {objetivo}, L)")["L"]


def catalogo():
    """Lo que el validador necesita saber del escenario."""
    j = _prolog()
    return {
        "salas": _lista("sala(_X)"),
        "conexiones": _lista("(puerta(_A, _B), _X = [_A, _B])"),
        "victimas": _lista("catalogo_victima(_X)"),
        "sospechosos": _lista("catalogo_sospechoso(_X)"),
        "armas": _lista("catalogo_arma(_X)"),
        "ultimo_instante": j.query_once("aggregate_all(max(_T), instante(_T), M)")["M"],
    }


def generar(plan):
    """Genera un caso a partir de un plan (ver especificacion.completar).

    Devuelve un dict con los textos de los ficheros ('caso', 'solucion'),
    el 'enunciado' y un resumen, o con 'error' si no se encontro ningun
    caso valido.
    """
    salida = _prolog().query_once("generador:generar_json(E, S)",
                                  {"E": json.dumps(plan)})["S"]
    return json.loads(salida)
