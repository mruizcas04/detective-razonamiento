"""Frases en español para la interfaz.

Prolog devuelve términos estructurados (átomos sin tildes: 'salon',
'llave_inglesa'); aquí se convierten en texto para personas, con tildes y
artículos ("el salón", "la llave inglesa"). La interfaz web sí muestra
tildes: la regla de escribir sin tildes es solo para la consola.

Nada de esto razona: si cambia una frase, no cambia ningún resultado.
"""

from generator.especificacion import normalizar

# ---------------------------------------------------------------------
#  Nombres
# ---------------------------------------------------------------------
MAPAS = {"mansion": ("la", "mansión"), "tren": ("el", "tren"),
         "universidad": ("la", "universidad")}

SALAS = {
    # la mansión
    "vestibulo": ("el", "vestíbulo"),
    "salon": ("el", "salón"),
    "comedor": ("el", "comedor"),
    "cocina": ("la", "cocina"),
    "biblioteca": ("la", "biblioteca"),
    "invernadero": ("el", "invernadero"),
    # el tren
    "locomotora": ("la", "locomotora"),
    "primera_clase": ("la", "primera clase"),
    "restaurante": ("el", "restaurante"),
    "coche_cama": ("el", "coche cama"),
    "segunda_clase": ("la", "segunda clase"),
    "furgon": ("el", "furgón"),
    # la universidad
    "pasillo": ("el", "pasillo"),
    "aula_magna": ("el", "aula magna"),
    "despacho": ("el", "despacho"),
    "laboratorio": ("el", "laboratorio"),
    "cafeteria": ("la", "cafetería"),
}

ARMAS = {
    "cuchillo": ("el", "cuchillo", "🔪"),
    "candelabro": ("el", "candelabro", "🕯️"),
    "abrecartas": ("el", "abrecartas", "✉️"),
    "veneno": ("el", "veneno", "🧪"),
    "cuerda": ("la", "cuerda", "🪢"),
    "revolver": ("el", "revólver", "🔫"),
    "llave_inglesa": ("la", "llave inglesa", "🔧"),
}

# Nombres del catálogo que llevan tilde
PERSONAS = {"sofia": "Sofía", "ines": "Inés", "ramon": "Ramón", "lucia": "Lucía",
            "victor": "Víctor", "tomas": "Tomás"}

# Víctimas que son un título: van con artículo ("el conde")
TITULOS = {"conde": "conde", "marques": "marqués", "coronel": "coronel",
           "condesa": "condesa", "marquesa": "marquesa", "duque": "duque",
           "duquesa": "duquesa", "baron": "barón", "baronesa": "baronesa"}

# Colores para distinguir a las personas en el mapa y en el tablero
COLORES = ["#E07A5F", "#81B29A", "#F2CC8F", "#7FA7D9", "#C08BD8", "#E8A0BF",
           "#9AD1D4", "#D4A373"]


def _limpio(atomo):
    return str(atomo).replace("_", " ")


# Femeninos que empiezan por a tónica: llevan "el" ("el hacha", "el arma")
A_TONICA = {"hacha", "arma", "ancla", "asa", "alma"}


def _articulo_por_terminacion(nombre):
    """Para nombres libres: 'la pistola', 'el hacha', 'el bate'... (aproximado)."""
    if nombre.split()[0] in A_TONICA:
        return "el"
    return "la" if nombre.endswith(("a", "as", "ión")) else "el"


def mapa(m, articulo=True):
    """'tren' -> 'el tren'."""
    art, nombre = MAPAS.get(m, ("el", _limpio(m)))
    return f"{art} {nombre}" if articulo else nombre


def sala(s, articulo=True):
    """'salon' -> 'el salón'."""
    art, nombre = SALAS.get(s, (_articulo_por_terminacion(_limpio(s)), _limpio(s)))
    return f"{art} {nombre}" if articulo else nombre


def sala_titulo(s):
    """'salon' -> 'Salón' (para el mapa y las tablas)."""
    return sala(s, articulo=False).capitalize()


def arma(a, articulo=True):
    """'llave_inglesa' -> 'la llave inglesa'."""
    if a in ARMAS:
        art, nombre, _ = ARMAS[a]
    else:
        nombre = _limpio(a)
        art = _articulo_por_terminacion(nombre)
    return f"{art} {nombre}" if articulo else nombre


def icono_arma(a):
    """Emoji del arma, o "" si no tiene (un arma inventada se ve solo con su nombre)."""
    return ARMAS.get(a, (None, None, ""))[2]


def persona(p):
    """'conde' -> 'el conde'; 'sofia' -> 'Sofía'; 'ana' -> 'Ana'."""
    if p in TITULOS:
        return f"el {TITULOS[p]}" if not TITULOS[p].endswith("a") else f"la {TITULOS[p]}"
    return PERSONAS.get(p, _limpio(p).title())


def persona_corta(p):
    """Sin artículo, para etiquetas: 'Conde', 'Sofía'."""
    if p in TITULOS:
        return TITULOS[p].capitalize()
    return persona(p)


def mayus(texto):
    return texto[:1].upper() + texto[1:]


def contraer(texto):
    """'de el' -> 'del', 'a el' -> 'al'."""
    return texto.replace(" de el ", " del ").replace(" a el ", " al ")


def lista(cosas, y="y"):
    cosas = list(cosas)
    if not cosas:
        return ""
    if len(cosas) == 1:
        return cosas[0]
    return ", ".join(cosas[:-1]) + f" {y} " + cosas[-1]


def horas_crimen(pistas):
    """'a las 22:30' o 'entre las 22:00 y las 22:30'."""
    t = pistas["texto_horas"]
    return f"a las {t[0]}" if len(t) == 1 else f"entre las {t[0]} y las {t[1]}"


# ---------------------------------------------------------------------
#  Testimonios, hechos y eventos
# ---------------------------------------------------------------------
def afirmacion(af, testigo):
    """Lo que dice el testigo, sin la hora: 'estaba en el salón con Ana'."""
    tipo = af["tipo"]
    p = af.get("persona")
    s = sala(af["sala"]) if "sala" in af else None
    if tipo == "at":
        return f"estaba en {s}" if p == testigo else f"estaba en {s} con {persona(p)}"
    if tipo == "no_at":
        return (f"no estaba en {s}" if p == testigo
                else f"estaba en {s} y {persona(p)} no estaba allí")
    if tipo == "solo":
        return f"estaba en {s} y no había nadie más"
    if tipo == "arma_en":
        return f"estaba en {s} y {arma(af['arma'])} estaba allí"
    return str(af)


def testimonio(t):
    """Frase entre comillas, en primera persona: «A las 22:00 estaba...»."""
    return contraer(f"«A las {t['hora']} {afirmacion(t['afirmacion'], t['testigo'])}.»")


def testimonio_indirecto(t):
    """'Ana dice que a las 22:00 estaba en el salón...'."""
    return contraer(f"{mayus(persona(t['testigo']))} dice que a las {t['hora']} "
                    f"{afirmacion(t['afirmacion'], t['testigo'])}")


def hecho(h):
    """Un hecho del caso (de un motivo de descarte o una contradicción)."""
    if h["tipo"] == "ini_pos":
        return f"A las 21:00 {persona(h['persona'])} estaba en {sala(h['sala'])}"
    return testimonio_indirecto(h)


def evento(e):
    """Un evento de una noche: 'Pablo va del vestíbulo al comedor'."""
    ev = e["evento"]
    p = mayus(persona(ev["persona"]))
    if ev["tipo"] == "move":
        txt = f"{p} va de {sala(ev['de'])} a {sala(ev['a'])}"
    elif ev["tipo"] == "take":
        txt = f"{p} coge {arma(ev['arma'])} en {sala(ev['sala'])}"
    elif ev["tipo"] == "drop":
        txt = f"{p} deja {arma(ev['arma'])} en {sala(ev['sala'])}"
    elif ev["tipo"] == "kill":
        txt = (f"{p} mata a {persona(ev['victima'])} con {arma(ev['arma'])} "
               f"en {sala(ev['sala'])}")
    else:
        txt = str(ev)
    return contraer(f" {txt} ").strip()



# ---------------------------------------------------------------------
#  Dificultad, títulos y especificación
# ---------------------------------------------------------------------
DIFICULTAD = {"facil": "fácil", "fácil": "fácil", "media": "media", "medio": "media",
              "dificil": "difícil", "difícil": "difícil"}


def titulo_generado(arma_crimen, sala_crimen):
    """'La cuerda en la biblioteca' (como en el Cluedo) o, si el arma no se
    conoce, 'Crimen en la biblioteca'."""
    if arma_crimen:
        return mayus(f"{arma(arma_crimen)} en {sala(sala_crimen)}")
    return contraer(f"Crimen en {sala(sala_crimen)}")


def _hora(h):
    return f"a las {h[0]}" if isinstance(h, list) and len(h) == 1 else (
        f"entre las {h[0]} y las {h[1]}" if isinstance(h, list) else f"a las {h}")


def describir_especificacion(espec):
    """La especificación como lista de frases (para enseñar lo que ha entendido el LLM)."""
    quien = lambda n: mayus(persona(normalizar(n)))            # noqa: E731
    frases = []
    if "escenario" in espec:
        frases.append(f"En **{mapa(normalizar(espec['escenario']))}**")
    if "dificultad" in espec:
        frases.append(f"Dificultad **{DIFICULTAD.get(espec['dificultad'], espec['dificultad'])}**")
    if "victima" in espec:
        frases.append(f"La víctima es **{persona(normalizar(espec['victima']))}**")
    if "sospechosos" in espec:
        frases.append("Sospechosos: **" + lista([quien(n) for n in espec["sospechosos"]]) + "**")
    elif "num_sospechosos" in espec:
        frases.append(f"**{espec['num_sospechosos']}** sospechosos")
    if "armas" in espec:
        frases.append("Armas: **" + lista([arma(normalizar(a)) for a in espec["armas"]]) + "**")
    elif "num_armas" in espec:
        frases.append(f"**{espec['num_armas']}** armas")
    if "culpable" in espec:
        frases.append(f"El culpable tiene que ser **{quien(espec['culpable'])}**")
    if "arma_crimen" in espec:
        frases.append(f"El arma del crimen es **{arma(normalizar(espec['arma_crimen']))}**")
    if "sala_crimen" in espec:
        frases.append(f"El crimen es en **{sala(normalizar(espec['sala_crimen']))}**")
    if "hora_crimen" in espec:
        frases.append(f"El crimen es **{_hora(espec['hora_crimen'])}**")
    if "num_testimonios" in espec:
        frases.append(f"**{espec['num_testimonios']}** testimonios")
    for h in espec.get("hechos_fijos", []):
        tipo = h.get("tipo")
        if tipo == "posicion":
            cuando = (f"a las {h['desde']}" if h.get("desde") == h.get("hasta")
                      else f"de {h.get('desde', '21:00')} a {h.get('hasta', '23:00')}")
            frases.append(f"{quien(h['persona'])} estaba en {sala(normalizar(h['sala']))} {cuando}")
        elif tipo == "arma_inicial":
            frases.append(f"Al empezar la noche, {arma(normalizar(h['arma']))} estaba en "
                          f"{sala(normalizar(h['sala']))}")
        elif tipo == "no_culpable":
            frases.append(f"{quien(h['persona'])} no puede ser el culpable")
        elif tipo == "mentiroso":
            frases.append(f"{quien(h['persona'])} tiene que mentir")
    return [contraer(f" {f} ").strip() for f in frases]
