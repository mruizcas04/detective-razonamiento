"""Puente con Prolog (janus_swi).

Carga cargar.pl (escenario, reglas, verificacion, resolutor, generador
y puente con la interfaz) una sola vez y ofrece:

- catalogo(): los mapas (salas y conexiones de cada uno) y los catalogos de nombres.
- generar(plan): llama a generador:generar_json/2 y devuelve el resultado.
- consulta(caso, que, **datos): pregunta sobre un caso guardado
  (interfaz:consulta_json/3, ver kb/interfaz.pl).

El intercambio es en JSON (texto), asi Prolog no depende de como janus
convierte los tipos de Python.

Prolog tiene UN solo caso cargado a la vez (en el modulo user). La
interfaz atiende cada peticion en un hilo, asi que todas las llamadas
pasan por un cerrojo: si no, dos peticiones podrian mezclar sus casos.
"""

import json
import threading
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
_janus = None
_cerrojo = threading.RLock()


def _prolog():
    """Importa janus y carga la base de conocimiento la primera vez."""
    global _janus
    with _cerrojo:
        if _janus is None:
            import janus_swi as janus
            janus.consult(str(RAIZ / "cargar.pl"))
            _janus = janus
    return _janus


# janus devuelve todas las variables de la consulta que empiezan por
# mayuscula; las auxiliares empiezan por _ para que no las devuelva.
def _lista(objetivo):
    with _cerrojo:
        return _prolog().query_once(f"findall(_X, {objetivo}, L)")["L"]


def catalogo():
    """Lo que el validador necesita saber de los escenarios.

    {"escenarios": {mapa: {"salas": [...], "conexiones": [[a, b], ...]}},
     "personas": [...], "armas": [...], "ultimo_instante": 8}
    """
    j = _prolog()
    with _cerrojo:
        ultimo = j.query_once("aggregate_all(max(_T), instante(_T), M)")["M"]
    escenarios = {
        m: {"salas": _lista(f"sala_de({m}, _X)"),
            "conexiones": _lista(f"(puerta_de({m}, _A, _B), _X = [_A, _B])")}
        for m in _lista("mapa(_X)")
    }
    return {
        "escenarios": escenarios,
        "personas": _lista("catalogo_persona(_X)"),
        "armas": _lista("catalogo_arma(_X)"),
        "ultimo_instante": ultimo,
    }


def generar(plan):
    """Genera un caso a partir de un plan (ver especificacion.completar).

    Devuelve un dict con los textos de los ficheros ('caso', 'solucion'),
    y un resumen, o con 'error' si no se encontro ningun
    caso valido.
    """
    j = _prolog()
    with _cerrojo:
        salida = j.query_once("generador:generar_json(E, S)",
                              {"E": json.dumps(plan)})["S"]
    return json.loads(salida)


def consulta(caso, que, **datos):
    """Pregunta a Prolog sobre el caso guardado en el fichero `caso`.

    `que` es una de: caso, veredicto, motivos (mentirosos), contradiccion,
    tablero (mentirosos, culpable), solucion (fichero de la solucion).
    Devuelve lo que responde
    interfaz:consulta_json/3 como objetos de Python; si algo falla en
    Prolog, un dict con 'error'.
    """
    peticion = {"que": que, **{k: str(v) if isinstance(v, Path) else v
                                for k, v in datos.items()}}
    j = _prolog()
    with _cerrojo:
        salida = j.query_once("interfaz:consulta_json(F, P, S)",
                              {"F": Path(caso).as_posix(),
                               "P": json.dumps(peticion)})["S"]
    return json.loads(salida)
