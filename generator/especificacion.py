"""Especificacion de caso -> plan concreto para el generador de Prolog.

La especificacion (docs/especificacion_caso.md) es parcial: todo es
opcional. Este modulo:

1. la valida (campos, valores, contradicciones, hechos imposibles segun
   el mapa), y
2. la completa: elige lo que falta (reparto, numero de mentirosos, tipos
   de testimonio, anchura del intervalo de la hora...) segun la
   dificultad.

El resultado es un "plan" (un dict) que ya no tiene nada opcional salvo
lo que el generador de Prolog elige al azar dentro de la historia
(culpable, sala, arma y hora del crimen si no se fijan).

Los mensajes de error van sin tildes (la consola de Windows las muestra mal).
"""

import random
import re
import unicodedata
from collections import deque

# Que significa cada dificultad. Es la tabla de docs/especificacion_caso.md:
# si se cambia aqui, hay que cambiarla alli.
DIFICULTADES = {
    "facil": {
        "mentirosos": 0,
        "sospechosos": (3, 4),
        "anchura": 1,                      # hora del crimen exacta
        "pista_arma": True,                # el forense dice el arma
        "tipos": ["at"],
        "extra": 3,                        # testimonios redundantes que se anaden
        "movimientos": 0,                  # armas que mueven los inocentes
    },
    "media": {
        "mentirosos": 1,
        "sospechosos": (4, 5),
        "anchura": 2,                      # intervalo de 30 min
        "pista_arma": False,               # el arma hay que descubrirla
        "tipos": ["at", "no_at", "solo", "arma_en"],
        "extra": 0,
        "movimientos": 1,
    },
    "dificil": {
        "mentirosos": 2,
        "sospechosos": (5, 6),
        "anchura": 3,                      # intervalo de 45 min
        "pista_arma": False,
        "tipos": ["at", "no_at", "solo", "arma_en"],
        "extra": 0,
        "movimientos": 2,
    },
}

CAMPOS = {
    "escenario", "num_sospechosos", "num_armas", "num_testimonios", "dificultad",
    "sospechosos", "victima", "culpable", "armas", "arma_crimen", "sala_crimen", "hora_crimen",
    "hechos_fijos",
}
MIN_SOSPECHOSOS, MAX_SOSPECHOSOS = 3, 6
MIN_ARMAS, MAX_ARMAS = 2, 5
ARMAS_POR_DEFECTO = 3
MAX_MENTIROSOS = 2          # como max_mentiras/1 en los resolutores
MAX_INTENTOS = 30


class EspecificacionInvalida(Exception):
    """La especificacion tiene errores. `errores` es la lista de mensajes."""

    def __init__(self, errores):
        self.errores = list(errores)
        super().__init__("\n".join(self.errores))


# ---------------------------------------------------------------------
#  Utilidades
# ---------------------------------------------------------------------
def normalizar(nombre):
    """Nombre libre -> atomo de Prolog: minusculas, sin tildes, '_' por espacios.

    >>> normalizar("Llave inglesa")
    'llave_inglesa'
    >>> normalizar("Sofía")
    'sofia'
    """
    if not isinstance(nombre, str):
        raise ValueError(f"{nombre!r} no es un texto")
    sin_tildes = unicodedata.normalize("NFKD", nombre).encode("ascii", "ignore").decode()
    atomo = re.sub(r"[^a-z0-9]+", "_", sin_tildes.lower()).strip("_")
    if not atomo or not atomo[0].isalpha():
        raise ValueError(f"el nombre {nombre!r} no es valido")
    return atomo


def hora_a_instante(texto, ultimo):
    """'22:30' -> 6. Los instantes van cada 15 min desde las 21:00."""
    m = re.fullmatch(r"(\d{1,2}):(\d{2})", str(texto).strip())
    if not m:
        raise ValueError(f"hora {texto!r}: el formato es HH:MM")
    minutos = int(m.group(1)) * 60 + int(m.group(2)) - 21 * 60
    if minutos % 15 != 0:
        raise ValueError(f"hora {texto!r}: tiene que ser multiplo de 15 minutos")
    t = minutos // 15
    if not 0 <= t <= ultimo:
        raise ValueError(f"hora {texto!r}: fuera de la noche (21:00-23:00)")
    return t


def distancias(salas, conexiones):
    """Distancia (numero de movimientos) entre cada par de salas, por anchura."""
    vecinos = {s: set() for s in salas}
    for a, b in conexiones:
        vecinos[a].add(b)
        vecinos[b].add(a)
    dist = {}
    for origen in salas:
        dist[origen] = {origen: 0}
        cola = deque([origen])
        while cola:
            s = cola.popleft()
            for v in vecinos[s]:
                if v not in dist[origen]:
                    dist[origen][v] = dist[origen][s] + 1
                    cola.append(v)
    return dist


def mapas_posibles(salas, catalogo):
    """Mapas que tienen todas las salas dadas, en orden alfabetico."""
    return sorted(m for m, d in catalogo["escenarios"].items() if set(salas) <= set(d["salas"]))


# ---------------------------------------------------------------------
#  Validar y completar
# ---------------------------------------------------------------------
def completar(espec, catalogo, semilla, max_intentos=MAX_INTENTOS):
    """Valida la especificacion y devuelve el plan para el generador.

    `catalogo` es el que devuelve prolog.catalogo(): los mapas (salas y
    conexiones), los catalogos de nombres y el ultimo instante. Lanza
    EspecificacionInvalida con todos los errores encontrados.
    """
    errores = []
    rng = random.Random(semilla)
    ultimo = catalogo["ultimo_instante"]
    mapas = catalogo["escenarios"]
    salas_citadas = []          # (donde, sala): se comprueban cuando se sabe el mapa

    if not isinstance(espec, dict):
        raise EspecificacionInvalida(["la especificacion tiene que ser un objeto JSON"])
    for campo in espec:
        if campo not in CAMPOS:
            errores.append(f"campo desconocido: {campo!r}")

    def nombre(valor, que):
        try:
            return normalizar(valor)
        except ValueError as e:
            errores.append(f"{que}: {e}")
            return None

    def entero(campo, minimo, maximo):
        v = espec.get(campo)
        if v is None:
            return None
        if not isinstance(v, int) or isinstance(v, bool) or not minimo <= v <= maximo:
            errores.append(f"{campo}: tiene que ser un entero entre {minimo} y {maximo}")
            return None
        return v

    def sala(valor, que):
        s = nombre(valor, que)
        if s is not None:
            salas_citadas.append((que, s))
        return s

    def instante(valor, que):
        try:
            return hora_a_instante(valor, ultimo)
        except ValueError as e:
            errores.append(f"{que}: {e}")
            return None

    # --- Escenario (se comprueba con las salas, mas abajo) y dificultad
    escenario = nombre(espec["escenario"], "escenario") if "escenario" in espec else None
    dificultad = espec.get("dificultad", "media")
    if dificultad not in DIFICULTADES:
        errores.append(f"dificultad {dificultad!r} desconocida; hay: {', '.join(DIFICULTADES)}")
        dificultad = "media"
    dif = DIFICULTADES[dificultad]

    num_sosp = entero("num_sospechosos", MIN_SOSPECHOSOS, MAX_SOSPECHOSOS)
    num_armas = entero("num_armas", MIN_ARMAS, MAX_ARMAS)
    num_test = entero("num_testimonios", 1, 100)

    # --- Reparto dado
    sospechosos = None
    if "sospechosos" in espec:
        lista = espec["sospechosos"]
        if not isinstance(lista, list):
            errores.append("sospechosos: tiene que ser una lista de nombres")
        else:
            sospechosos = [n for n in (nombre(x, "sospechosos") for x in lista) if n]
            if len(set(sospechosos)) != len(sospechosos):
                errores.append("sospechosos: hay nombres repetidos")
            if not MIN_SOSPECHOSOS <= len(sospechosos) <= MAX_SOSPECHOSOS:
                errores.append(f"sospechosos: tiene que haber entre {MIN_SOSPECHOSOS} y {MAX_SOSPECHOSOS}")
            if num_sosp is not None and num_sosp != len(sospechosos):
                errores.append("num_sospechosos no coincide con la lista de sospechosos")
    victima = nombre(espec["victima"], "victima") if "victima" in espec else None
    culpable = nombre(espec["culpable"], "culpable") if "culpable" in espec else None
    armas = None
    if "armas" in espec:
        lista = espec["armas"]
        if not isinstance(lista, list):
            errores.append("armas: tiene que ser una lista de nombres")
        else:
            armas = [n for n in (nombre(x, "armas") for x in lista) if n]
            if len(set(armas)) != len(armas):
                errores.append("armas: hay nombres repetidos")
            if not MIN_ARMAS <= len(armas) <= MAX_ARMAS:
                errores.append(f"armas: tiene que haber entre {MIN_ARMAS} y {MAX_ARMAS}")
            if num_armas is not None and num_armas != len(armas):
                errores.append("num_armas no coincide con la lista de armas")
    arma_crimen = nombre(espec["arma_crimen"], "arma_crimen") if "arma_crimen" in espec else None
    if arma_crimen and armas is not None and arma_crimen not in armas:
        errores.append(f"arma_crimen: {arma_crimen!r} no esta en la lista de armas")
    sala_crimen = sala(espec["sala_crimen"], "sala_crimen") if "sala_crimen" in espec else None

    # --- Hora del crimen: exacta o intervalo del forense
    hora_crimen = intervalo = None
    if "hora_crimen" in espec:
        h = espec["hora_crimen"]
        if isinstance(h, list):
            if len(h) != 2:
                errores.append("hora_crimen: el intervalo tiene que ser [inicio, fin]")
            else:
                t1, t2 = instante(h[0], "hora_crimen"), instante(h[1], "hora_crimen")
                if t1 is not None and t2 is not None:
                    if t1 > t2:
                        errores.append("hora_crimen: el final del intervalo es anterior al principio")
                    elif t1 < 1 or t2 >= ultimo:
                        errores.append("hora_crimen: tiene que estar entre las 21:15 y las 22:45")
                    else:
                        intervalo = [t1, t2]
        else:
            t = instante(h, "hora_crimen")
            if t is not None:
                if not 1 <= t < ultimo:
                    errores.append("hora_crimen: tiene que estar entre las 21:15 y las 22:45")
                else:
                    hora_crimen = t

    # --- Hechos fijos
    posiciones = []            # [persona, sala, instante]
    armas_iniciales = []       # [arma, sala]
    no_culpables, mentirosos_fijos = [], []
    personas_citadas = set()   # personas que nombran los hechos
    armas_citadas = set()
    hechos = espec.get("hechos_fijos", [])
    if not isinstance(hechos, list):
        errores.append("hechos_fijos: tiene que ser una lista")
        hechos = []
    for i, h in enumerate(hechos, 1):
        que = f"hecho fijo {i}"
        if not isinstance(h, dict) or "tipo" not in h:
            errores.append(f"{que}: tiene que ser un objeto con 'tipo'")
            continue
        tipo = h["tipo"]
        try:
            if tipo == "posicion":
                p, s = nombre(h["persona"], que), sala(h["sala"], que)
                t1 = instante(h.get("desde", "21:00"), que)
                t2 = instante(h.get("hasta", h.get("desde", "21:00")), que)
                if None not in (p, s, t1, t2):
                    if t1 > t2:
                        errores.append(f"{que}: 'hasta' es anterior a 'desde'")
                    posiciones += [[p, s, t] for t in range(t1, t2 + 1)]
                    personas_citadas.add(p)
            elif tipo == "arma_inicial":
                a, s = nombre(h["arma"], que), sala(h["sala"], que)
                if a and s:
                    armas_iniciales.append([a, s])
                    armas_citadas.add(a)
            elif tipo == "no_culpable":
                p = nombre(h["persona"], que)
                if p:
                    no_culpables.append(p)
                    personas_citadas.add(p)
            elif tipo == "mentiroso":
                p = nombre(h["persona"], que)
                if p:
                    mentirosos_fijos.append(p)
                    personas_citadas.add(p)
            else:
                errores.append(f"{que}: tipo {tipo!r} desconocido "
                               "(posicion, arma_inicial, no_culpable, mentiroso)")
        except KeyError as e:
            errores.append(f"{que}: falta el campo {e.args[0]!r}")

    # --- El mapa: el pedido o, si no se pide, uno al azar entre los que
    # tienen todas las salas que se nombran
    if escenario is not None and escenario not in mapas:
        errores.append(f"escenario {escenario!r} desconocido; hay: {', '.join(mapas)}")
    elif escenario is not None:
        for que, s in salas_citadas:
            if s not in mapas[escenario]["salas"]:
                errores.append(f"{que}: la sala {s!r} no existe en el escenario {escenario}; "
                               f"las salas son: {', '.join(mapas[escenario]['salas'])}")
    elif not errores:
        posibles = mapas_posibles({s for _, s in salas_citadas}, catalogo)
        if posibles:
            escenario = rng.choice(posibles)
        else:
            errores.append("ningun escenario tiene todas estas salas: " +
                           ", ".join(sorted({s for _, s in salas_citadas})) + ". Las salas son: " +
                           "; ".join(f"{m}: {', '.join(d['salas'])}" for m, d in mapas.items()))
    if errores:
        raise EspecificacionInvalida(errores)
    salas = mapas[escenario]["salas"]

    # Una persona no puede estar en dos salas a la vez...
    donde = {}
    for p, s, t in posiciones:
        if donde.setdefault((p, t), s) != s:
            errores.append(f"{p} no puede estar en {donde[(p, t)]} y en {s} a la vez (instante {t})")
    # ...ni ir a una sala mas lejos de lo que le da tiempo (un movimiento por intervalo)
    dist = distancias(salas, mapas[escenario]["conexiones"])
    por_persona = {}
    for (p, t), s in donde.items():
        por_persona.setdefault(p, []).append((t, s))
    for p, puntos in por_persona.items():
        puntos.sort()
        for (t1, s1), (t2, s2) in zip(puntos, puntos[1:]):
            if dist[s1].get(s2, 99) > t2 - t1:
                errores.append(f"{p} no puede ir de {s1} a {s2} en {t2 - t1} intervalo(s) segun el mapa")

    if culpable:
        personas_citadas.add(culpable)
        if culpable in no_culpables:
            errores.append(f"culpable: {culpable} tambien aparece como no_culpable")
    if len(set(mentirosos_fijos)) > MAX_MENTIROSOS:
        errores.append(f"como mucho puede haber {MAX_MENTIROSOS} mentirosos")

    if errores:
        raise EspecificacionInvalida(errores)

    # -----------------------------------------------------------------
    #  Completar lo que falta
    # -----------------------------------------------------------------
    # Victima: si no se da, del catalogo (sin chocar con los sospechosos)
    if victima is None:
        ocupados = set(sospechosos or []) | personas_citadas
        libres = [v for v in catalogo["personas"] if v not in ocupados]
        victima = rng.choice(libres)

    # Sospechosos: los citados en los hechos (salvo la victima) + catalogo
    citados = sorted(personas_citadas - {victima})
    if sospechosos is None:
        if num_sosp is None:
            num_sosp = rng.randint(*dif["sospechosos"])
        num_sosp = max(num_sosp, len(citados))
        libres = [s for s in catalogo["personas"] if s not in citados and s != victima]
        if len(citados) + len(libres) < num_sosp:
            errores.append("no hay suficientes nombres en el catalogo de sospechosos")
        else:
            sospechosos = citados + rng.sample(libres, num_sosp - len(citados))
    else:
        for p in citados:
            if p not in sospechosos:
                errores.append(f"{p} aparece en la especificacion (culpable o hechos fijos) "
                               "pero no esta en la lista de sospechosos")
    if victima in (sospechosos or []):
        errores.append(f"{victima} no puede ser a la vez victima y sospechoso")
    for p in no_culpables + mentirosos_fijos + ([culpable] if culpable else []):
        if p == victima:
            errores.append(f"{p} es la victima: no puede ser culpable, no_culpable ni mentiroso")
    if sospechosos and not set(sospechosos) - set(no_culpables):
        errores.append("todos los sospechosos son no_culpable: nadie puede ser el culpable")

    # Armas: las citadas (arma del crimen y armas iniciales) + catalogo
    citadas = sorted(armas_citadas | ({arma_crimen} if arma_crimen else set()))
    if armas is None:
        n = num_armas or ARMAS_POR_DEFECTO
        n = max(n, len(citadas))
        if n > MAX_ARMAS:
            errores.append(f"como mucho puede haber {MAX_ARMAS} armas")
        libres = [a for a in catalogo["armas"] if a not in citadas]
        armas = citadas + rng.sample(libres, max(0, n - len(citadas)))
    else:
        for a in citadas:
            if a not in armas:
                errores.append(f"el arma {a!r} aparece en un hecho fijo pero no esta en la lista de armas")

    if errores:
        raise EspecificacionInvalida(errores)

    num_mentirosos = max(dif["mentirosos"], len(set(mentirosos_fijos)))
    return {
        "escenario": escenario,
        "dificultad": dificultad,
        "semilla": semilla,
        "max_intentos": max_intentos,
        "victima": victima,
        "sospechosos": sospechosos,
        "armas": armas,
        "culpable": culpable,
        "arma_crimen": arma_crimen,
        "sala_crimen": sala_crimen,
        "hora_crimen": hora_crimen,
        "intervalo": intervalo,
        "anchura": dif["anchura"],
        "pista_arma": dif["pista_arma"],
        "num_mentirosos": num_mentirosos,
        "mentirosos_fijos": sorted(set(mentirosos_fijos)),
        "no_culpables": sorted(set(no_culpables)),
        "posiciones": posiciones,
        "armas_iniciales": armas_iniciales,
        "tipos": dif["tipos"],
        "extra": dif["extra"],
        "movimientos": dif["movimientos"],
        "num_testimonios": num_test,
    }
