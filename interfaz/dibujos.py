"""Dibujo de la interfaz: el plano animado de cada mapa.

Solo dibuja lo que le llega de Prolog; no deduce nada.

El plano es un componente HTML con SVG y un poco de JavaScript (se muestra
con st.iframe, porque st.html quita los <svg>). Recibe
una lista de "fotogramas", uno por instante, y un deslizador elige cuál se
ve. Cada persona y cada arma es una ficha; al cambiar de instante las fichas
se desplazan de sala en sala (transición de CSS).

Un fotograma dice, para cada persona, las salas en las que PUEDE estar:
  - una sola sala: la ficha se dibuja normal (se sabe seguro);
  - 2 o 3 salas: una ficha translúcida con «?» en cada una (no se sabe cuál);
  - más: la ficha va a la franja «paradero incierto», debajo del plano.
Igual para las armas (en el suelo de una sala o en manos de alguien).
"""

import json
from collections import defaultdict
from html import escape

from . import textos as tx

# ---------------------------------------------------------------------
#  Los planos
# ---------------------------------------------------------------------
# Cada sala es un rectángulo en una rejilla: (columna, fila, ancho, alto),
# en celdas (se admiten fracciones como 0.75). Las salas con puerta
# comparten pared, y la puerta se dibuja como un hueco en esa pared. Las
# puertas salen de kb/escenarios.pl; esto es solo dónde se dibuja cada sala.
PLANOS = {
    #   ┌────────────┬────────┬───────────┬────────────┐
    #   │ invernadero│ salón  │ vestíbulo │ biblioteca │
    #   ├──  ────────┴────────┼────  ─────┴────────────┘
    #   │      cocina              comedor │
    #   └─────────────────────┴───────────┘
    "mansion": {
        "invernadero": (0, 0, 1, 1), "salon": (1, 0, 1, 1),
        "vestibulo": (2, 0, 1, 1), "biblioteca": (3, 0, 1, 1),
        "cocina": (0, 1, 2, 1), "comedor": (2, 1, 1, 1),
    },
    # Seis vagones en fila
    "tren": {
        "locomotora": (0, 0, 1, 1), "primera_clase": (1, 0, 1, 1),
        "restaurante": (2, 0, 1, 1), "coche_cama": (3, 0, 1, 1),
        "segunda_clase": (4, 0, 1, 1), "furgon": (5, 0, 1, 1),
    },
    #   ┌───────────┬────────────┬───────────┐
    #   │ aula magna│ biblioteca │ despacho  │
    #   ├──  ───────┴────  ──────┴────  ─────┤
    #   │               pasillo              │
    #   ├────────  ────────┬────────  ───────┤
    #   │   laboratorio    │    cafetería    │
    #   └──────────────────┴─────────────────┘
    "universidad": {
        "aula_magna": (0, 0, 1, 1), "biblioteca": (1, 0, 1, 1), "despacho": (2, 0, 1, 1),
        "pasillo": (0, 1, 3, 0.75),
        "laboratorio": (0, 1.75, 1.5, 1), "cafeteria": (1.5, 1.75, 1.5, 1),
    },
}

COLOR_SALA = {
    "vestibulo": "#6C7BB8", "salon": "#3E9C94", "comedor": "#B8874A",
    "cocina": "#B85C5C", "biblioteca": "#4F7FB8", "invernadero": "#6A9E4F",
    "locomotora": "#B85C5C", "primera_clase": "#B8874A", "restaurante": "#3E9C94",
    "coche_cama": "#6C7BB8", "segunda_clase": "#6A9E4F", "furgon": "#8A7A5A",
    "pasillo": "#7A8090", "aula_magna": "#B8874A", "despacho": "#B85C5C",
    "laboratorio": "#3E9C94", "cafeteria": "#6A9E4F",
}
OTROS_COLORES = ["#8A7A5A", "#5A8AA0", "#9A6A8A", "#7A9A6A"]

CELDA_X, CELDA_Y = 232, 205     # tamaño de una celda de la rejilla
MARGEN = 12
FRANJA = 78                     # alto de la franja de «paradero incierto»
ACENTO = "#E0525C"
FONDO = "#0F1217"
TEXTO = "#E5E7EB"


def color_sala(s, salas=()):
    if s in COLOR_SALA:
        return COLOR_SALA[s]
    otras = [x for x in salas if x not in COLOR_SALA]
    i = otras.index(s) if s in otras else 0
    return OTROS_COLORES[i % len(OTROS_COLORES)]


def colores_personas(personas):
    return {p: tx.COLORES[i % len(tx.COLORES)] for i, p in enumerate(personas)}


def _rectangulos(salas, escenario):
    """Rectángulo en píxeles de cada sala: (x, y, ancho, alto)."""
    plano = PLANOS.get(escenario, {})
    if all(s in plano for s in salas):
        celdas = {s: plano[s] for s in salas}
    else:                                   # mapa sin plano: rejilla simple
        celdas = {s: (i % 4, i // 4, 1, 1) for i, s in enumerate(salas)}

    def px(v, celda):                       # bordes enteros: dos salas vecinas
        return MARGEN + round(v * celda)    # comparten exactamente la pared
    rects = {}
    for s, (c, f, an, al) in celdas.items():
        x0, y0 = px(c, CELDA_X), px(f, CELDA_Y)
        rects[s] = (x0, y0, px(c + an, CELDA_X) - x0, px(f + al, CELDA_Y) - y0)
    return rects


def _pared_comun(a, b):
    """Puerta entre dos rectángulos que se tocan: (x, y, vertical) o None."""
    ax, ay, aw, ah = a
    bx, by, bw, bh = b
    for x in (ax + aw, ax):                         # pared vertical
        if x in (bx, bx + bw):
            y0, y1 = max(ay, by), min(ay + ah, by + bh)
            if y1 - y0 > 40:
                return x, (y0 + y1) / 2, True
    for y in (ay + ah, ay):                         # pared horizontal
        if y in (by, by + bh):
            x0, x1 = max(ax, bx), min(ax + aw, bx + bw)
            if x1 - x0 > 40:
                return (x0 + x1) / 2, y, False
    return None


def _dibujo_salas(salas, puertas, sala_crimen, escenario):
    rects = _rectangulos(salas, escenario)
    partes = []
    for s in salas:
        x, y, w, h = rects[s]
        c = color_sala(s, salas)
        partes.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}" '
                      f'fill-opacity="0.16" stroke="#C9CED6" stroke-width="5"/>')
        partes.append(f'<text x="{x + 12}" y="{y + 24}" class="sala" fill="{c}">'
                      f'{escape(tx.sala_titulo(s))}</text>')
        if s == sala_crimen:
            partes.append(f'<rect x="{x + 7}" y="{y + 7}" width="{w - 14}" height="{h - 14}" '
                          f'fill="none" stroke="{ACENTO}" stroke-width="2" '
                          f'stroke-dasharray="8 5"/>')
            partes.append(f'<text x="{x + w - 12}" y="{y + 24}" text-anchor="end" '
                          f'class="crimen">escena del crimen</text>')
    for a, b in puertas:
        hueco = _pared_comun(rects[a], rects[b])
        if hueco is None:       # no comparten pared: una línea entre los centros
            (xa, ya, wa, ha), (xb, yb, wb, hb) = rects[a], rects[b]
            partes.append(f'<line x1="{xa + wa / 2}" y1="{ya + ha / 2}" x2="{xb + wb / 2}" '
                          f'y2="{yb + hb / 2}" stroke="#C9CED6" stroke-dasharray="6 6"/>')
            continue
        x, y, vertical = hueco
        if vertical:
            partes.append(f'<rect x="{x - 4}" y="{y - 22}" width="8" height="44" fill="{FONDO}"/>'
                          f'<line x1="{x - 8}" y1="{y - 22}" x2="{x + 8}" y2="{y - 22}" class="jamba"/>'
                          f'<line x1="{x - 8}" y1="{y + 22}" x2="{x + 8}" y2="{y + 22}" class="jamba"/>')
        else:
            partes.append(f'<rect x="{x - 22}" y="{y - 4}" width="44" height="8" fill="{FONDO}"/>'
                          f'<line x1="{x - 22}" y1="{y - 8}" x2="{x - 22}" y2="{y + 8}" class="jamba"/>'
                          f'<line x1="{x + 22}" y1="{y - 8}" x2="{x + 22}" y2="{y + 8}" class="jamba"/>')
    return "".join(partes), rects


# ---------------------------------------------------------------------
#  Fotogramas: qué puede haber en cada sala en cada instante
# ---------------------------------------------------------------------
# Un fotograma: {"personas": [(p, [salas], vida)], "armas": [(a, [estado])]}
# con vida en vivo / muerto / quiza_muerto y estado ("sala", S) o ("lleva", P).

def fotograma_inicial(caso):
    donde = {x["persona"]: x["sala"] for x in caso["personas_inicio"]}
    personas = [(p, [donde[p]], "vivo") for p in [caso["victima"]] + caso["sospechosos"]]
    armas = [(a["arma"], [("sala", a["sala"])]) for a in caso["armas_inicio"]]
    return {"personas": personas, "armas": armas}


def fotogramas_noche(noche):
    """Una noche concreta (la solución): todo es seguro."""
    fotos = []
    for e in noche["estados"]:
        personas = [(x["persona"], [x["sala"]], "vivo" if x["vivo"] else "muerto")
                    for x in e["personas"]]
        armas = [(x["arma"], [("lleva", x["lleva"]) if x["lleva"] else ("sala", x["sala"])])
                 for x in e["armas"]]
        fotos.append({"personas": personas, "armas": armas})
    return fotos


def fotogramas_tablero(tablero, caso):
    """La reconstrucción del resolutor: lo que es posible en cada instante."""
    fotos = []
    for t in range(len(caso["horas"])):
        personas = [(f["persona"], f["celdas"][t]["salas"], f["celdas"][t]["vida"])
                    for f in tablero["personas"]]
        armas = [(f["arma"], [("lleva", e["lleva"]) if "lleva" in e else ("sala", e["sala"])
                              for e in f["celdas"][t]["estados"]])
                 for f in tablero["armas"]]
        fotos.append({"personas": personas, "armas": armas})
    return fotos


# ---------------------------------------------------------------------
#  Colocar las fichas
# ---------------------------------------------------------------------
MAX_OPCIONES = 3        # con más salas posibles, la ficha va a «paradero incierto»


def _huecos_personas(rect, n):
    x, y, w, h = rect
    por_fila = max(1, int((w - 16) // 54))
    return [(x + 36 + (i % por_fila) * 54, y + 62 + (i // por_fila) * 54) for i in range(n)]


def _huecos_armas(rect, n):
    x, y, w, h = rect
    por_fila = max(1, int((w - 12) // 108))
    return [(x + 10 + (i % por_fila) * 108, y + h - 30 - (i // por_fila) * 26) for i in range(n)]


def _colocar(foto, orden_personas, orden_armas, rects, todas_salas, y_franja):
    """{id de ficha: [x, y, clases]} para un fotograma."""
    fichas = {}
    en_sala = defaultdict(list)
    armas_en_sala = defaultdict(list)
    inciertas = []
    for p, salas, vida in foto["personas"]:
        i = orden_personas.index(p)
        extra = {"muerto": " muerto", "quiza_muerto": " quiza"}.get(vida, "")
        if len(salas) == 1:
            en_sala[salas[0]].append((f"p{i}_0", "persona cierto" + extra))
        elif 1 < len(salas) <= MAX_OPCIONES and len(salas) < len(todas_salas):
            for k, s in enumerate(salas):
                en_sala[s].append((f"p{i}_{k}", "persona posible" + extra))
        else:
            inciertas.append((f"p{i}_0", "persona incierto" + extra))
    for s, lista in en_sala.items():
        for (ident, clases), (x, y) in zip(lista, _huecos_personas(rects[s], len(lista))):
            fichas[ident] = [x, y, clases]
    x = 150
    for ident, clases in inciertas:
        fichas[ident] = [x, y_franja + 30, clases]
        x += 56

    llevadas = []
    for a, estados in foto["armas"]:
        j = orden_armas.index(a)
        if 1 <= len(estados) <= MAX_OPCIONES:
            duda = " posible" if len(estados) > 1 else " cierto"
            for k, (tipo, valor) in enumerate(estados):
                if tipo == "sala":
                    armas_en_sala[valor].append((f"a{j}_{k}", "arma" + duda))
                else:
                    llevadas.append((f"a{j}_{k}", "arma llevada" + duda, valor, k))
        else:
            fichas[f"a{j}_0"] = [x - 16, y_franja + 50, "arma incierto"]
            x += 112
    for s, lista in armas_en_sala.items():
        for (ident, clases), (ax, ay) in zip(lista, _huecos_armas(rects[s], len(lista))):
            fichas[ident] = [ax, ay, clases]
    for ident, clases, quien, k in llevadas:
        i = orden_personas.index(quien)
        portador = fichas.get(f"p{i}_0")
        if portador:
            fichas[ident] = [portador[0] + 24, portador[1] - 8 + 16 * k, clases]
    return fichas


# ---------------------------------------------------------------------
#  El componente
# ---------------------------------------------------------------------
_CSS = """
html, body { overflow:hidden; }   /* el alto ya se ajusta al contenido (_JS_ALTO) */
body { margin:0; background:transparent; color:%(texto)s;
       font-family:"Source Sans 3","Source Sans Pro",system-ui,sans-serif; }
svg { width:100%%; max-width:%(ancho)spx; display:block; }
.sala { font-size:15px; font-weight:700; letter-spacing:.02em; }
.crimen { font-size:11px; fill:%(acento)s; font-weight:600; }
.jamba { stroke:#C9CED6; stroke-width:3; }
.franja { font-size:12px; fill:#8B93A1; }
g.tok { transition: transform .7s ease, opacity .5s ease; }
g.tok.oculto { opacity:0; pointer-events:none; }
g.persona .nombre { font-size:10.5px; fill:%(texto)s; }
g.persona .ini { font-size:13px; font-weight:700; fill:#0F1217; }
g.persona .cruz, .duda { display:none; }
g.persona.muerto circle { fill:#6B7280 !important; }
g.persona.muerto .ini { display:none; }
g.persona.muerto .cruz { display:inline; font-size:16px; font-weight:700; fill:#0F1217; }
g.persona.quiza circle { stroke:#E5E7EB; stroke-dasharray:4 3; stroke-width:2.5; }
g.posible, g.incierto { opacity:.5; }
g.posible .duda, g.incierto .duda { display:inline; }
g.persona.posible circle, g.persona.incierto circle { stroke:#E5E7EB; stroke-dasharray:3 3; stroke-width:2; }
.duda { font-size:13px; font-weight:800; fill:#FFFFFF; }
g.arma .pastilla rect { fill:#1A1F27; stroke:#596273; }
g.arma .pastilla text { font-size:11.5px; fill:%(texto)s; }
g.arma .mini { display:none; }
g.arma.llevada .pastilla { display:none; }
g.arma.llevada .mini { display:inline; }
g.arma .mini rect { fill:#E5E7EB; }
g.arma .mini text { font-size:11px; font-weight:700; fill:#0F1217; }
.controles { display:flex; align-items:center; gap:10px; margin:10px 0 2px 0;
             max-width:%(ancho)spx; }
.controles button { background:#1A1F27; color:%(texto)s; border:1px solid #2C333E;
                    border-radius:6px; padding:5px 12px; font-size:14px; cursor:pointer; }
.controles button:hover { border-color:%(acento)s; }
.controles input { flex:1; accent-color:%(acento)s; }
.marcas { display:flex; justify-content:space-between; max-width:%(ancho)spx;
          font-size:12px; color:#8B93A1; padding:0 4px; box-sizing:border-box; }
.marcas .crimen-hora { color:%(acento)s; font-weight:700; }
.marcas .actual { color:%(texto)s; font-weight:700; }
.pie { max-width:%(ancho)spx; margin-top:10px; font-size:14px; line-height:1.5; min-height:44px; }
.leyenda { max-width:%(ancho)spx; margin-top:8px; font-size:12.5px; color:#AEB5C0; }
.leyenda span.ficha { display:inline-block; width:12px; height:12px; border-radius:50%%;
                      margin:0 4px 0 12px; vertical-align:-1px; }
"""

_JS = """
const F = %(fotos)s, PIES = %(pies)s, HORAS = %(horas)s;
const ids = Array.from(document.querySelectorAll('g.tok')).map(g => g.id);
const rango = document.getElementById('t'), marcas = document.querySelectorAll('.marcas span');
let actual = 0, reloj = null;
function mostrar(t, animar) {
  actual = t;
  for (const id of ids) {
    const g = document.getElementById(id), d = F[t][id];
    if (!d) { g.classList.add('oculto'); continue; }
    const tr = 'translate(' + d[0] + 'px,' + d[1] + 'px)';
    if (!animar || g.classList.contains('oculto')) {
      g.style.transition = 'none'; g.style.transform = tr; g.getBoundingClientRect();
      g.style.transition = '';
    } else { g.style.transform = tr; }
    g.setAttribute('class', 'tok ' + d[2]);
  }
  if (rango) rango.value = t;
  marcas.forEach((m, i) => m.classList.toggle('actual', i === t));
  document.getElementById('pie').innerHTML = PIES[t] || '';
}
function ir(t) { mostrar(Math.max(0, Math.min(F.length - 1, t)), true); }
function reproducir(b) {
  if (reloj) { clearInterval(reloj); reloj = null; b.textContent = 'Reproducir'; return; }
  if (actual >= F.length - 1) mostrar(0, false);
  b.textContent = 'Pausa';
  reloj = setInterval(() => {
    if (actual >= F.length - 1) { clearInterval(reloj); reloj = null; b.textContent = 'Reproducir'; return; }
    ir(actual + 1);
  }, 1300);
}
if (rango) rango.addEventListener('input', e => ir(parseInt(e.target.value)));
mostrar(actual, false);
"""

# Streamlit ajusta el alto del iframe a su contenido, pero nunca lo encoge: entre
# lo que mide está documentElement.scrollHeight, que no baja del alto del propio
# iframe. Si antes se vio un plano más alto (la mansión y luego el tren), quedaba
# un hueco debajo. El iframe se pone él mismo el alto de su contenido; Streamlit
# lo vuelve a medir y lo deja así.
_JS_ALTO = """
function ajustarAlto() {
  const f = window.frameElement;
  if (f) f.style.height = Math.ceil(document.body.getBoundingClientRect().height) + 'px';
}
new ResizeObserver(ajustarAlto).observe(document.body);
"""


def _ficha_persona(ident, p, color):
    nombre = escape(tx.persona_corta(p))
    return (f'<g id="{ident}" class="tok persona oculto">'
            f'<title>{escape(tx.mayus(tx.persona(p)))}</title>'
            f'<circle r="17" fill="{color}" stroke="{FONDO}" stroke-width="2"/>'
            f'<text class="ini" text-anchor="middle" y="5">{escape(nombre[:2])}</text>'
            f'<text class="cruz" text-anchor="middle" y="6">✝</text>'
            f'<text class="duda" x="13" y="-11">?</text>'
            f'<text class="nombre" text-anchor="middle" y="31">{nombre}</text></g>')


def _ficha_arma(ident, a):
    icono = tx.icono_arma(a)
    nombre = tx.arma(a, articulo=False)
    etiqueta = escape(f"{icono} {nombre}" if icono else nombre)[:40]
    mini = escape(icono) if icono else escape(nombre[:2].upper())
    return (f'<g id="{ident}" class="tok arma oculto"><title>{escape(tx.mayus(tx.arma(a)))}</title>'
            f'<g class="pastilla"><rect x="0" y="-10" width="100" height="21" rx="10"/>'
            f'<text x="9" y="5">{etiqueta}</text>'
            f'<text class="duda" x="88" y="5">?</text></g>'
            f'<g class="mini">'
            + ('' if icono else '<rect x="-11" y="-9" width="22" height="16" rx="4"/>')
            + f'<text text-anchor="middle" y="{5 if icono else 3}" '
              f'style="font-size:{15 if icono else 10}px">{mini}</text>'
              f'<text class="duda" x="9" y="-6">?</text></g></g>')


def plano_html(caso, fotos, pies=None, horas_crimen=None):
    """HTML del componente: plano + deslizador de horas.

    horas_crimen: instantes que se marcan en rojo en el deslizador (por
    defecto, los que permite el forense)."""
    salas, puertas = caso["salas"], caso["puertas"]
    personas = [caso["victima"]] + caso["sospechosos"]
    armas = list(caso["armas"])
    colores = colores_personas(personas)
    dibujo, rects = _dibujo_salas(salas, puertas, caso["pistas"]["sala"], caso["escenario"])
    ancho = max(x + w for x, y, w, h in rects.values()) + MARGEN
    y_franja = max(y + h for x, y, w, h in rects.values()) + 8

    colocadas = [_colocar(f, personas, armas, rects, salas, y_franja) for f in fotos]
    hay_franja = any("incierto" in d[2] for c in colocadas for d in c.values())
    alto_svg = y_franja + (FRANJA if hay_franja else 0)
    ids = sorted({i for c in colocadas for i in c})
    fichas = []
    for ident in ids:
        tipo, resto = ident[0], ident[1:]
        n = int(resto.split("_")[0])
        if tipo == "p":
            fichas.append(_ficha_persona(ident, personas[n], colores[personas[n]]))
        else:
            fichas.append(_ficha_arma(ident, armas[n]))

    franja = "" if not hay_franja else (f'<line x1="{MARGEN}" y1="{y_franja}" x2="{ancho - MARGEN}" y2="{y_franja}" '
              f'stroke="#2C333E"/>'
              f'<text x="{MARGEN}" y="{y_franja + 34}" class="franja">Paradero incierto</text>'
              f'<text x="{MARGEN}" y="{y_franja + 50}" class="franja">(varias salas posibles)</text>')
    svg = (f'<svg viewBox="0 0 {ancho} {alto_svg}" xmlns="http://www.w3.org/2000/svg">'
           f'{dibujo}{franja}{"".join(fichas)}</svg>')

    horas = caso["horas"]
    crimen = set(caso["pistas"]["horas_crimen"] if horas_crimen is None else horas_crimen)
    if len(fotos) > 1:
        marcas = "".join(f'<span class="{"crimen-hora" if t in crimen else ""}">{h}</span>'
                         for t, h in enumerate(horas))
        controles = (f'<div class="controles">'
                     f'<button onclick="ir(actual-1)">&#8249;</button>'
                     f'<input id="t" type="range" min="0" max="{len(fotos) - 1}" value="0">'
                     f'<button onclick="ir(actual+1)">&#8250;</button>'
                     f'<button onclick="reproducir(this)">Reproducir</button></div>'
                     f'<div class="marcas">{marcas}</div>')
    else:
        controles = ""
    pie = '<div class="pie" id="pie"></div>' if pies else '<div id="pie"></div>'
    fichas_ley = "".join(f'<span class="ficha" style="background:{colores[p]}"></span>'
                         f'{escape(tx.mayus(tx.persona(p)))}'
                         + (" (víctima)" if p == caso["victima"] else "")
                         for p in personas)
    ley = f'<div class="leyenda">{fichas_ley}</div>'

    css = _CSS % {"texto": TEXTO, "acento": ACENTO, "ancho": ancho}
    js = _JS % {"fotos": json.dumps(colocadas), "pies": json.dumps(pies or []),
                "horas": json.dumps(horas)}
    html = (f'<html><head><meta charset="utf-8"><style>{css}</style></head><body>'
            f'{svg}{controles}{pie}{ley}<script>{js}{_JS_ALTO}</script></body></html>')
    return html


def mapa_html(escenario, salas, puertas):
    """Solo el plano, sin fichas ni deslizador (para elegir el mapa).

    Ocupa todo el ancho de su columna (la interfaz hace las columnas
    proporcionales al ancho de cada plano, así todos salen a la misma escala).
    El nombre de las salas va más grande porque el dibujo se ve en pequeño."""
    dibujo, rects = _dibujo_salas(salas, puertas, None, escenario)
    ancho = max(x + w for x, y, w, h in rects.values()) + MARGEN
    alto = max(y + h for x, y, w, h in rects.values()) + MARGEN
    css = (_CSS % {"texto": TEXTO, "acento": ACENTO, "ancho": ancho} +
           "svg { max-width:none; } "
           ".sala { font-size:27px; transform:translate(0, 14px); }")
    return (f'<html><head><meta charset="utf-8"><style>{css}</style></head><body>'
            f'<svg viewBox="0 0 {ancho} {alto}" xmlns="http://www.w3.org/2000/svg">{dibujo}</svg>'
            f'<script>{_JS_ALTO}</script></body></html>')
