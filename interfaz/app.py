"""Interfaz web del detective.

Arranque (desde la carpeta del proyecto, con el venv activado):
    streamlit run interfaz/app.py

La interfaz no razona: pide todo a Prolog (kb/interfaz.pl, a través de
generator/prolog.py) y al generador, y lo dibuja. Pestañas:
  - El caso:          lo que ve el detective (y, escondida, la solución)
  - Resolver:         veredicto, motivos de descarte y reconstrucción de la noche
  - Crear un caso:    con texto libre (lo traduce el LLM) o con un formulario
"""

import json
import random
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
if str(RAIZ) not in sys.path:
    sys.path.insert(0, str(RAIZ))

import streamlit as st  # noqa: E402

from generator import prolog  # noqa: E402
from generator.especificacion import (DIFICULTADES, EspecificacionInvalida,  # noqa: E402
                                      completar)
from interfaz import dibujos as dib  # noqa: E402
from interfaz import textos as tx  # noqa: E402

TITULO = "¿Quién fue?"
PESTANAS = ["El caso", "Resolver", "Crear un caso"]
# En la lista salen los casos de ejemplo (los de cases/, que son también los de
# las pruebas) y los creados desde la interfaz. Los de generados/ (línea de
# órdenes, evaluación) no salen.
CARPETA_EJEMPLOS = RAIZ / "cases"
CARPETA_USUARIO = RAIZ / "mis_casos"
QUE_SE_PUEDE_PEDIR = """
- el **mapa**: la mansión, el tren o la universidad
- la **dificultad**: fácil, media o difícil
- cuántos **sospechosos** (de 3 a 6) y cuántas **armas** (de 2 a 5), o sus nombres
- quién es la **víctima**
- quién tiene que ser el **culpable**, o quién no puede serlo
- quién tiene que **mentir**
- el **arma**, la **sala** y la **hora** del crimen: una hora exacta o un intervalo,
  entre las 21:15 y las 22:45
- **dónde estaba alguien** a una hora o entre dos horas
- **dónde estaba un arma** al empezar la noche
"""
st.set_page_config(page_title=TITULO, layout="wide",
                   initial_sidebar_state="collapsed")


# ---------------------------------------------------------------------
#  Datos (todo pasa por Prolog; se guarda en caché por fichero y fecha)
# ---------------------------------------------------------------------
@st.cache_resource(show_spinner="Cargando la base de conocimiento...")
def catalogo():
    return prolog.catalogo()


@st.cache_data(show_spinner=False, max_entries=500)
def _consulta(ruta, fecha, que, datos_json):
    # `fecha` solo está para la caché: si el fichero cambia, se recalcula
    return prolog.consulta(ruta, que, **json.loads(datos_json))


def consulta(ruta, que, **datos):
    fecha = Path(ruta).stat().st_mtime
    return _consulta(str(ruta), fecha, que, json.dumps(datos, sort_keys=True))


@st.cache_data(show_spinner=False)
def _info_fichero(ruta, fecha):
    """Título, mapa y dificultad leídos del fichero del caso (sin Prolog)."""
    texto = Path(ruta).read_text(encoding="utf-8")
    esc = re.search(r"^escenario\(\s*(\w+)", texto, re.MULTILINE)
    mapa = tx.mayus(tx.mapa(esc.group(1) if esc else "mansion", articulo=False))
    m = re.search(r'CASO (\d+): "(.+?)"(?: \(nivel (\w+))?', texto)
    if m:
        return {"titulo": f"Caso {int(m.group(1))}: {m.group(2)}", "mapa": mapa,
                "dificultad": tx.DIFICULTAD.get(m.group(3) or "", None)}
    arma = re.search(r"pista\(\s*arma_homicida\(\s*(\w+)", texto)
    sala = re.search(r"pista\(\s*cuerpo\(\s*\w+\s*,\s*(\w+)", texto)
    dif = re.search(r"dificultad: (\w+)", texto)
    titulo = (tx.titulo_generado(arma and arma.group(1), sala.group(1)) if sala
              else Path(ruta).stem.removeprefix("caso_"))
    return {"titulo": titulo, "mapa": mapa,
            "dificultad": tx.DIFICULTAD.get(dif.group(1)) if dif else None}


def listar_casos():
    """{ruta: info}. Primero los de ejemplo, después los creados (el último, el primero)."""
    casos = {}
    for f in sorted(CARPETA_EJEMPLOS.glob("caso_*.pl")):
        casos[str(f)] = _info_fichero(str(f), f.stat().st_mtime)
    generados = sorted(CARPETA_USUARIO.glob("caso_*.pl"), key=lambda f: f.stat().st_mtime)
    vistos = {}
    nuevos = []
    for f in generados:
        info = dict(_info_fichero(str(f), f.stat().st_mtime))
        n = vistos[info["titulo"]] = vistos.get(info["titulo"], 0) + 1
        if n > 1:                                   # mismo arma y sala que otro
            info["titulo"] += f" ({n})"
        nuevos.append((str(f), info))
    for ruta, info in reversed(nuevos):
        casos[ruta] = info
    return casos


def ruta_solucion(ruta):
    r = Path(ruta)
    sol = r.with_name("solucion_" + r.name.removeprefix("caso_"))
    return sol if sol.exists() else None


def llm_disponible():
    """Solo mira la configuración (.env): no llama al LLM."""
    from generator.llm import ClienteLLM, ErrorLLM
    try:
        ClienteLLM()
    except ErrorLLM:
        return False
    return True


# ---------------------------------------------------------------------
#  Piezas de presentación
# ---------------------------------------------------------------------
st.html("""<style>
.ficha { background:#1A1F27; border:1px solid #2C333E; border-left:5px solid #E0525C;
         border-radius:10px; padding:16px 20px; margin:6px 0 14px 0; font-size:1.05rem;
         line-height:1.6; }
.ficha b { color:#FFFFFF; }
.veredicto { background:#1A1F27; border:1px solid #E0525C; border-radius:12px;
             padding:16px 24px; margin:6px 0 16px 0; line-height:1.4; }
.veredicto .etiqueta { font-size:.85rem; text-transform:uppercase; letter-spacing:.08em;
                       color:#AEB5C0; }
.veredicto .grande { font-size:2.2rem; font-weight:700; color:#FFFFFF; margin:4px 0 8px 0; }
.testimonio { border-left:3px solid #2C333E; padding:3px 0 3px 12px; margin:7px 0; }
.testimonio .quien { font-weight:700; color:#FFFFFF; }
.mentira { border-left-color:#E0525C; background:#E0525C1A; }
.mentira .marca { color:#F07A82; font-weight:700; margin-left:6px; }
</style>""")


def ficha(html):
    st.html(f'<div class="ficha">{html}</div>')


def nombre(p):
    return tx.mayus(tx.persona(p))


def texto_crimen(caso):
    p = caso["pistas"]
    if p["arma"]:
        icono = tx.icono_arma(p["arma"])
        arma = (f"El arma del crimen es <b>{tx.arma(p['arma'])}</b>"
                f"{' ' + icono if icono else ''}.")
    else:
        arma = "No se sabe con qué arma."
    return tx.contraer(
        f"A las <b>{p['hora_cuerpo']}</b> aparece el cuerpo de <b>{tx.persona(p['victima'])}</b> "
        f"en <b>{tx.sala(p['sala'])}</b>. El forense sitúa la muerte "
        f"<b>{tx.horas_crimen(p)}</b>. {arma}")


def con_arma(culpable, arma):
    """'Pablo, con el candelabro'."""
    return tx.contraer(f"{nombre(culpable)}, con {tx.arma(arma)}")


def lista_testimonios(testimonios, mentiras=()):
    """Testimonios en orden de hora. Las mentiras (de la solución) se marcan."""
    def clave(t):
        return (t["testigo"], t["instante"], json.dumps(t["afirmacion"], sort_keys=True))
    falsas = {clave(m) for m in mentiras}
    filas = []
    for t in sorted(testimonios, key=lambda t: (t["instante"], t["testigo"])):
        miente = clave(t) in falsas
        filas.append(f'<div class="testimonio{" mentira" if miente else ""}">'
                     f'<span class="quien">{nombre(t["testigo"])}:</span> {tx.testimonio(t)}'
                     f'{"<span class=marca>miente</span>" if miente else ""}</div>')
    st.html("".join(filas))


def plano(caso, fotos, pies=None, horas_crimen=None):
    # st.iframe y no st.html, que quitaría el SVG y el JavaScript
    st.iframe(dib.plano_html(caso, fotos, pies, horas_crimen=horas_crimen))


def pies_noche(caso, noche):
    """Lo que acaba de pasar al llegar a cada instante (eventos del intervalo anterior)."""
    horas = caso["horas"]
    pies = ["<b>21:00</b> · Empieza la noche."]
    for t in range(1, len(horas)):
        evs = [tx.evento(e) for e in noche["eventos"] if e["instante"] == t - 1]
        texto = "; ".join(evs) + "." if evs else "Nadie hace nada."
        pies.append(f"<b>{horas[t - 1]} → {horas[t]}</b> · {texto}")
    return pies


def pies_reconstruccion(caso, horas_crimen):
    return [f"<b>{h}</b>" + (' · <span style="color:#F07A82">hora posible del crimen</span>'
                             if t in horas_crimen else "")
            for t, h in enumerate(caso["horas"])]


# ---------------------------------------------------------------------
#  Pestaña: el caso
# ---------------------------------------------------------------------
def pagina_caso(ruta, info):
    caso = consulta(ruta, "caso")
    if "error" in caso:
        st.error(f"No se ha podido leer el caso: {caso['error']}")
        return
    st.header(info["titulo"], anchor=False)
    st.caption(f"{info['mapa']}" + (f" · dificultad {info['dificultad']}" if info["dificultad"] else ""))
    ficha(texto_crimen(caso))

    st.subheader(f"{tx.mayus(tx.mapa(caso['escenario']))} a las 21:00", anchor=False)
    st.caption("Las puertas son los huecos de las paredes. En cada cuarto de hora, cada persona "
               "solo puede pasar a una sala vecina.")
    plano(caso, [dib.fotograma_inicial(caso)])

    col_izq, col_der = st.columns([2, 3], gap="large")
    with col_izq:
        st.subheader("Sospechosos", anchor=False)
        st.markdown(tx.lista([f"**{nombre(p)}**" for p in caso["sospechosos"]]))
        armas = [(tx.icono_arma(a) + " " if tx.icono_arma(a) else "") + tx.arma(a, articulo=False)
                 for a in caso["armas"]]
        st.markdown("**Armas de la casa:** " + tx.lista(armas))
        with st.expander("Reglas de la noche"):
            st.markdown(
                "- La noche va de las 21:00 a las 23:00, en pasos de 15 minutos.\n"
                "- En cada paso, cada persona hace como mucho **una** cosa: pasar a una "
                "sala **vecina**, coger un arma, dejarla o matar.\n"
                "- El culpable coge el arma del crimen en la sala donde está, se la "
                "lleva y mata con ella en la sala de la víctima.\n"
                "- Un inocente puede llevarse **un** arma de su sala y dejarla en otra "
                "(también el arma del crimen, antes de que la coja el culpable). Cada "
                "arma la mueve como mucho un inocente; la víctima no toca ninguna.\n"
                "- Quien dice «estaba con X» o «no había nadie más» afirma también "
                "que él estaba allí.\n"
                "- Se busca la explicación con **menos mentirosos** (como mucho 2).")
    with col_der:
        st.subheader("Testimonios", anchor=False)
        st.caption("Algunos testigos pueden mentir. Las pistas de la policía "
                   "(el cuerpo, la hora y, si se sabe, el arma) son fiables.")
        lista_testimonios(caso["testimonios"])

    sol = ruta_solucion(ruta)
    if sol:
        st.divider()
        with st.expander("Ver la solución (lo que pasó de verdad)", icon=":material/lock:"):
            if st.toggle("Mostrar la solución", key=f"ver_sol_{ruta}"):
                solucion(ruta, sol, caso)


def solucion(ruta, sol, caso):
    s = consulta(ruta, "solucion", fichero=str(sol))
    if "error" in s:
        st.error(s["error"])
        return
    ms = s["mentirosos"]
    mienten = (f"Mienten <b>{tx.lista([nombre(m) for m in ms])}</b>." if len(ms) > 1 else
               f"Miente <b>{nombre(ms[0])}</b>." if ms else "Nadie miente.")
    arma = next(e["evento"]["arma"] for e in s["eventos"] if e["evento"]["tipo"] == "kill")
    st.html(f'<div class="veredicto"><div class="etiqueta">Culpable</div>'
            f'<div class="grande">{con_arma(s["culpable"], arma)}</div>{mienten}</div>')
    if s["mentiras"]:
        st.markdown("**Las mentiras**")
        lista_testimonios(s["mentiras"], s["mentiras"])
    st.markdown("**La noche real**")
    plano(caso, dib.fotogramas_noche(s), pies_noche(caso, s))


# ---------------------------------------------------------------------
#  Pestaña: resolver
# ---------------------------------------------------------------------
def pagina_resolver(ruta, info):
    caso = consulta(ruta, "caso")
    if "error" in caso:
        st.error(caso["error"])
        return
    st.header(info["titulo"], anchor=False)
    ficha(texto_crimen(caso))

    resueltos = st.session_state.setdefault("resueltos", set())
    if ruta not in resueltos:
        st.markdown("El sistema solo ve lo mismo que el detective: las pistas y los "
                    "testimonios. Busca la explicación con **menos mentirosos** en la que algún "
                    "sospechoso pudo cometer el crimen con alguna de las armas sin romper "
                    "ninguna regla de la noche.")
        st.button("Resolver el caso", type="primary", icon=":material/search:",
                  on_click=resueltos.add, args=(ruta,))
        return

    with st.spinner("Buscando la explicación más sencilla..."):
        v = consulta(ruta, "veredicto")
    if "error" in v:
        st.error(v["error"])
        return

    # --- Veredicto
    hipotesis = []                              # listas de mentirosos, sin repetir
    for e in v["explicaciones"]:
        if e["mentirosos"] not in hipotesis:
            hipotesis.append(e["mentirosos"])
    if not v["explicaciones"]:
        st.error(f"No hay ninguna explicación con {v['max_mentiras']} mentirosos o menos.")
    elif v["culpable"]:
        k = v["mentirosos_minimos"]
        frase_k = ("nadie miente" if k == 0 else
                   f"miente{'n' if k > 1 else ''} {k} persona{'s' if k > 1 else ''}")
        st.html(f'<div class="veredicto"><div class="etiqueta">Culpable</div>'
                f'<div class="grande">{con_arma(v["culpable"], v["arma"])}</div>'
                f'En la explicación más sencilla {frase_k}.</div>')
    else:
        st.warning("El caso **no tiene solución única**. Pudieron ser: " +
                   tx.lista([con_arma(x["culpable"], x["arma"]) for x in v["pares"]], "o"))

    if len(hipotesis) > 1 or (hipotesis and hipotesis[0]):
        st.markdown("**Explicaciones con el menor número de mentirosos:**")
        for ms in hipotesis:
            cs = [con_arma(e["culpable"], e["arma"])
                  for e in v["explicaciones"] if e["mentirosos"] == ms]
            st.markdown(f"- Si miente **{tx.lista([nombre(m) for m in ms])}**, "
                        f"solo pudo ser {tx.lista(cs, 'o')}.")

    # --- Por qué alguien miente
    if not v["explicaciones"] or v["mentirosos_minimos"] > 0:
        with st.spinner("Buscando la contradicción..."):
            c = consulta(ruta, "contradiccion")
        if not c.get("hay_noche", True):
            st.subheader("¿Por qué alguien miente?", anchor=False)
            st.markdown("Si todos dijeran la verdad, estos hechos tendrían que ser ciertos a "
                        "la vez, y **no hay ninguna noche posible** que los cumpla:")
            st.markdown("\n".join(f"- {tx.hecho(h)}." for h in c["nucleo"]))
    if not hipotesis:
        return

    # --- Sospechosos, en la hipótesis elegida
    if len(hipotesis) > 1:
        etiquetas = {json.dumps(ms): ("Miente " if len(ms) == 1 else "Mienten ") +
                     tx.lista([nombre(m) for m in ms]) for ms in hipotesis}
        elegida = st.segmented_control("Hipótesis", list(etiquetas), default=list(etiquetas)[0],
                                       format_func=etiquetas.get, key=f"hip_{ruta}",
                                       required=True)
        ms = json.loads(elegida)
    else:
        ms = hipotesis[0]
    with st.spinner("Buscando por qué se descarta cada sospechoso y cada arma..."):
        motivos = consulta(ruta, "motivos", mentirosos=ms)
    if "error" in motivos:
        st.error(motivos["error"])
        return
    st.subheader("Los sospechosos", anchor=False)
    tarjetas(motivos["sospechosos"], nombre, ms)
    if not caso["pistas"]["arma"]:
        st.subheader("Las armas", anchor=False)
        tarjetas(motivos["armas"], lambda a: tx.mayus(tx.arma(a, articulo=False)), [])

    # --- Reconstrucción de la noche
    culpable = v["culpable"]
    if not culpable:
        return
    st.subheader("Reconstrucción de la noche", anchor=False)
    st.caption("Dónde pudo estar cada persona y cada arma en cada momento, según lo que se "
               "sabe. Una ficha normal es segura; las fichas translúcidas con **?** son las "
               "salas posibles cuando no se puede saber cuál fue; si hay demasiadas opciones, "
               "la ficha pasa a «paradero incierto».")
    with st.spinner("Reconstruyendo la noche (puede tardar unos segundos)..."):
        tablero = consulta(ruta, "tablero", mentirosos=ms, culpable=culpable, arma=v["arma"])
    if "error" in tablero:
        st.error(tablero["error"])
        return
    plano(caso, dib.fotogramas_tablero(tablero, caso),
          pies_reconstruccion(caso, set(tablero["horas_crimen"])), tablero["horas_crimen"])


def tarjetas(filas, titulo, mentirosos):
    """Una tarjeta por sospechoso o arma: si pudo ser y, si no, por qué."""
    columnas = st.columns(3)
    for i, m in enumerate(filas):
        with columnas[i % 3].container(border=True):
            st.markdown(f"**{titulo(m['nombre'])}**")
            if m["pudo"]:
                st.badge("Pudo ser", color="red")
            else:
                st.badge("Descartado", color="green")
            if m["nombre"] in mentirosos:
                st.badge("Miente en esta explicación: sus testimonios no se usan", color="orange")
            if not m["pudo"]:
                if m["nucleo"]:
                    st.markdown("No pudo ser si a la vez:\n" +
                                "\n".join(f"- {tx.hecho(h)}." for h in m["nucleo"]))
                else:
                    st.markdown("Bastan las pistas de la policía y el mapa.")


# ---------------------------------------------------------------------
#  Pestaña: crear un caso
# ---------------------------------------------------------------------
def pagina_crear():
    cat = catalogo()
    st.header("Crear un caso", anchor=False)
    llm_ok = llm_disponible()
    modos = ["Con tus palabras", "Con un formulario"]
    modo = st.segmented_control("¿Cómo quieres pedirlo?", modos, required=True,
                                default=modos[0] if llm_ok else modos[1], key="modo")
    espec = paso_texto(cat, llm_ok) if modo == modos[0] else paso_formulario(cat)
    if espec is None:
        return

    st.caption("Lo que no pidas lo elige el generador según la dificultad. Antes de darte el "
               "caso, comprueba que tiene un único culpable.")
    if st.button("Generar el caso", type="primary"):
        generar(espec, cat)

    ultimo = st.session_state.get("ultimo_generado")
    if ultimo:
        st.success(f"Caso generado en {ultimo['segundos']} s.")
        st.button("Abrir el caso", on_click=abrir_caso, args=(ultimo["ruta"],))


def paso_texto(cat, llm_ok):
    if not llm_ok:
        st.warning("No hay LLM configurado (falta la clave en `.env`). Usa el formulario.")
        return None
    col_texto, col_ayuda = st.columns([3, 2], gap="large")
    with col_ayuda:
        st.markdown("**Puedes pedir:**")
        st.markdown(QUE_SE_PUEDE_PEDIR)
        st.markdown("**Salas de cada mapa:**")
        st.markdown("\n".join(
            f"- **{tx.mayus(tx.mapa(m, articulo=False))}:** "
            f"{tx.lista([tx.sala(s, articulo=False) for s in d['salas']])}"
            for m, d in cat["escenarios"].items()))
    with col_texto:
        texto = st.text_area("Petición", key="peticion", height=150,
                             placeholder="Por ejemplo: un caso difícil con cinco sospechosos "
                                         "en el que el arma sea el veneno...")
        if st.button("Traducir", disabled=not texto.strip()):
            traducir(texto, cat)

        t = st.session_state.get("traduccion")
        if not t or t["texto"] != texto:
            return None
        st.markdown("**Lo que ha entendido el sistema:**")
        frases = tx.describir_especificacion(t["especificacion"])
        if frases:
            st.markdown("\n".join(f"- {f}" for f in frases))
        else:
            st.markdown("No pides nada concreto: el generador lo elige todo.")
        for a in t["avisos"]:
            st.warning(a)
    return t["especificacion"]


def traducir(texto, cat):
    from generator.llm import ClienteLLM, ErrorLLM
    from generator.traductor import TraduccionFallida, traducir as traducir_llm
    try:
        with st.spinner("Traduciendo la petición..."):
            t = traducir_llm(texto, cat, ClienteLLM())
    except ErrorLLM as e:
        st.error(f"Error del LLM: {e}")
        return
    except TraduccionFallida as e:
        st.error("No se ha conseguido una especificación válida. Últimos errores:\n" +
                 "\n".join(f"- {x}" for x in e.errores))
        return
    st.session_state.traduccion = {"texto": texto, "especificacion": t.especificacion,
                                   "avisos": t.avisos}


def elegir_mapa(cat):
    """Los tres planos en fila, cada uno con su botón. Devuelve el elegido (o None)."""
    st.markdown("**Elige el mapa**")
    mapas = cat["escenarios"]
    # Columnas proporcionales al ancho de cada plano y cada plano a todo el ancho
    # de su columna: así los tres se ven a la misma escala. Los planos van en una
    # fila (centrados en vertical) y los botones en otra, para que queden alineados.
    anchos = [max(c + an for c, f, an, al in dib.PLANOS[m].values()) * dib.CELDA_X
              + 2 * dib.MARGEN for m in mapas]
    for col, (m, d) in zip(st.columns(anchos, gap="medium", vertical_alignment="center"),
                           mapas.items()):
        with col:
            st.iframe(dib.mapa_html(m, d["salas"], d["conexiones"]))
    for col, m in zip(st.columns(anchos, gap="medium"), mapas):
        with col:
            elegido = st.session_state.get("mapa_form") == m
            st.button(tx.mayus(tx.mapa(m, articulo=False)), key=f"mapa_{m}", width="stretch",
                      type="primary" if elegido else "secondary",
                      icon=":material/check:" if elegido else None,
                      on_click=st.session_state.__setitem__, args=("mapa_form", m))
    return st.session_state.get("mapa_form")


def paso_formulario(cat):
    mapa = elegir_mapa(cat)
    if mapa is None:
        st.info("Elige un mapa para seguir.")
        return None
    azar = "Al azar"

    def fmt(f):
        return lambda x: x if x == azar else f(x)
    c1, c2, c3 = st.columns(3)
    dificultad = c1.selectbox("Dificultad", list(DIFICULTADES), index=1,
                              format_func=tx.DIFICULTAD.get)
    num = c2.selectbox("Sospechosos", [azar, 3, 4, 5, 6])
    victima = c3.text_input("Víctima", placeholder="Al azar",
                            help="Escribe cualquier nombre o déjalo vacío.").strip()
    c4, c5, c6 = st.columns(3)
    sala = c4.selectbox("Sala del crimen", [azar] + cat["escenarios"][mapa]["salas"],
                        format_func=fmt(tx.sala_titulo), key=f"sala_{mapa}")
    arma = c5.selectbox("Arma del crimen", [azar] + cat["armas"], accept_new_options=True,
                        format_func=fmt(lambda a: tx.mayus(tx.arma(a, False))),
                        help="Elige una o escribe cualquier arma.")
    horas = [f"{21 + m // 60}:{m % 60:02d}" for m in range(15, 120, 15)]
    hora = c6.selectbox("Hora del crimen", [azar] + horas)
    espec = {"escenario": mapa, "dificultad": dificultad}
    for campo, valor in [("num_sospechosos", num), ("victima", victima), ("sala_crimen", sala),
                         ("arma_crimen", arma), ("hora_crimen", hora)]:
        if valor not in (azar, None, ""):
            espec[campo] = valor
    return espec


def generar(espec, cat):
    semilla = random.randint(1, 999_999)    # se guarda en la cabecera del caso
    try:
        plan = completar(espec, cat, semilla)
    except EspecificacionInvalida as e:
        st.error("La petición no es válida:\n" + "\n".join(f"- {x}" for x in e.errores))
        return
    with st.status("Generando el caso...", expanded=True) as estado:
        st.write("Inventando la historia, las mentiras y los testimonios, y comprobando "
                 "que el culpable es único...")
        res = prolog.generar(plan)
        if "error" in res:
            estado.update(label="No se ha podido generar", state="error")
            st.error("No se ha encontrado ningún caso que cumpla todo lo pedido con un único "
                     "culpable. Puede que lo pedido sea imposible según el mapa y el horario "
                     f"(o que haga falta otro intento).\n\nDetalle: {res['error']}")
            return
        estado.update(label="Caso generado", state="complete", expanded=False)
    ruta = guardar(res)
    st.session_state.ultimo_generado = {"ruta": str(ruta), "segundos": res["segundos"]}


def guardar(res):
    """Escribe mis_casos/caso_<sala>.pl y su solución sin pisar otro caso.

    El nombre no lleva el arma: en los casos medios y difíciles hay que descubrirla.
    """
    carpeta = CARPETA_USUARIO
    carpeta.mkdir(exist_ok=True)
    base = res["sala_crimen"]
    ident, n = base, 1
    while (carpeta / f"caso_{ident}.pl").exists():
        if (carpeta / f"caso_{ident}.pl").read_text(encoding="utf-8") == res["caso"]:
            break                       # el mismo caso: se reutiliza
        n += 1
        ident = f"{base}_{n}"
    (carpeta / f"caso_{ident}.pl").write_text(res["caso"], encoding="utf-8")
    (carpeta / f"solucion_{ident}.pl").write_text(res["solucion"], encoding="utf-8")
    return carpeta / f"caso_{ident}.pl"


def abrir_caso(ruta):
    st.session_state.caso = ruta
    st.session_state.pestana = PESTANAS[0]


# ---------------------------------------------------------------------
#  Página
# ---------------------------------------------------------------------
def main():
    casos = listar_casos()
    if not casos:
        st.error("No hay casos en cases/ ni en mis_casos/.")
        return
    col_titulo, col_caso = st.columns([3, 2], vertical_alignment="bottom")
    with col_titulo:
        st.title(TITULO, anchor=False)
    with col_caso:
        if st.session_state.get("caso") not in casos:
            st.session_state.caso = next(iter(casos))
        st.selectbox("Caso", list(casos), key="caso", format_func=lambda r: (
            f"{casos[r]['titulo']} · {casos[r]['mapa']}" +
            (f" · {casos[r]['dificultad']}" if casos[r]["dificultad"] else "")))
    ruta = st.session_state.caso

    caso_tab, resolver_tab, crear_tab = st.tabs(PESTANAS, key="pestana", on_change="rerun")
    # Solo se calcula la pestaña abierta (la reconstrucción puede tardar)
    if caso_tab.open:
        with caso_tab:
            pagina_caso(ruta, casos[ruta])
    if resolver_tab.open:
        with resolver_tab:
            pagina_resolver(ruta, casos[ruta])
    if crear_tab.open:
        with crear_tab:
            pagina_crear()


main()
