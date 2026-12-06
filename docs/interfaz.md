# Interfaz (Streamlit)

```bash
streamlit run interfaz/app.py          # con el venv activado, desde la carpeta del proyecto
```

Se abre en el navegador (http://localhost:8501). Solo escucha en este ordenador
(`.streamlit/config.toml`), porque la pestaña de crear casos gasta la clave del LLM.

## Idea: la interfaz no razona

Todo lo que se ve sale de Prolog o del generador; la interfaz solo lo dibuja. Hay tres capas:

```
interfaz/app.py        pestañas, botones, caché          (Python, Streamlit)
interfaz/textos.py     términos -> frases en español     ("salon" -> "el salón")
interfaz/dibujos.py    plano animado de la mansión
        │
generator/prolog.py    consulta(caso, que, ...)  con un cerrojo
        │
kb/interfaz.pl         interfaz:consulta_json(Fichero, Peticion, Salida)
        │
resolutor_v2, reglas, verificacion  (los mismos predicados que en consola)
```

- **Prolog devuelve términos, no frases.** `kb/interfaz.pl` convierte lo que dan los
  predicados del v2 (`explicaciones_v2/1`, `motivo_v2/3`, `tablero_v2/3`, `noche_v2/3`) a JSON
  estructurado (`{"tipo": "solo", "sala": "salon"}`), y Python escribe la frase. Así las frases
  pueden llevar tildes y artículos sin tocar la base de conocimiento.
- **Un caso cada vez.** Prolog guarda el caso en el módulo `user`. Cada petición borra el caso
  anterior (también la solución), carga el fichero, responde y vuelve a borrar. Por eso el
  resolutor nunca ve una solución, aunque antes se haya pedido la solución de ese caso.
- **Cerrojo.** Streamlit atiende cada interacción en un hilo. Como solo hay un caso cargado,
  todas las llamadas a Prolog pasan por un `threading.RLock` (`generator/prolog.py`).
- **Caché.** Cada respuesta se guarda por (fichero, fecha de modificación, petición): pedir
  otra vez la reconstrucción del mismo caso es instantáneo, y si el fichero cambia se recalcula.
- **Solo se calcula la pestaña abierta** (`st.tabs(..., on_change="rerun")` y `.open`).

## Peticiones de `kb/interfaz.pl`

| `que` | Datos | Devuelve | Usa |
|---|---|---|---|
| `caso` | | reparto, mapa, estado inicial, testimonios, pistas | hechos del caso |
| `veredicto` | | explicaciones más sencillas, culpable único (o `null`) | `explicaciones_v2/1` |
| `contradiccion` | | si nadie mintiera, hechos que no pueden ser ciertos a la vez | `nucleo/3` |
| `motivos` | `mentirosos` | para cada sospechoso: pudo, o el núcleo que lo descarta | `culpables_posibles/3`, `motivo_v2/3` |
| `tablero` | `mentirosos`, `culpable` | salas posibles de cada persona y arma en cada instante | `tablero_v2/3` |
| `solucion` | `fichero` | la noche real, el culpable, los mentirosos y sus mentiras | `happens/2` + `holdsAt/2` + `testimonio_cierto/3` |

El estado de cada instante de una noche concreta (quién está en cada sala, dónde está cada
arma, si la víctima vive) no lo calcula Python: se añaden un momento los eventos a `happens/2`
y se pregunta a las reglas del Event Calculus con `holdsAt/2`. Las mentiras de la solución se
marcan con `testimonio_cierto/3` de `verificacion.pl`.
## El plano de la mansión

El mapa es conocimiento del escenario (qué salas tienen puerta), así que el plano lo hace
visible: **las salas con puerta comparten pared y la puerta es un hueco en esa pared**. Así se
ve de un vistazo si alguien pudo ir de una sala a otra en el tiempo que dice. Las posiciones de
las salas en la rejilla están en `dibujos.PLANO` (es solo dibujo: el razonamiento usa
`puerta/2` del escenario). Las puertas se calculan a partir de `puerta/2`: si dos salas
conectadas no comparten pared en el plano, se dibujan unidas por una línea discontinua.

El plano es un componente HTML con SVG y un poco de JavaScript (`st.iframe`): `st.html` quita
los `<svg>` por seguridad, y por eso en la primera versión no se veía. Cada persona es una
ficha redonda de su color y cada arma una etiqueta. Recibe un **fotograma por instante** y un
deslizador (o el botón *Reproducir*) elige cuál se ve; al cambiar de instante las fichas se
desplazan de sala en sala.

**Cómo se representa lo que no se sabe** (en la reconstrucción del resolutor):

| Lo que dice `tablero_v2/3` para una persona en un instante | Cómo se dibuja |
|---|---|
| una sola sala posible | ficha normal en esa sala (es seguro) |
| 2 o 3 salas posibles | una ficha translúcida con «?» en cada una |
| más salas | la ficha va a la franja «paradero incierto», debajo del plano |
| la víctima ya está muerta / puede estarlo | ficha gris con ✝ / borde discontinuo |

Igual con las armas: en el suelo de una sala, en manos de alguien (pegada a su ficha) o
«paradero incierto». Las armas de las que ningún hecho dice nada después de las 21:00 solo
aparecen en su sala inicial a las 21:00.

Se usa el mismo plano en tres sitios:
- **El caso:** el estado inicial (un solo fotograma, sin deslizador).
- **Resolver:** la reconstrucción (lo que es posible en cualquier noche compatible).
- **Solución:** la noche real, con lo que acaba de pasar en cada cuarto de hora.

## Pestañas

Arriba: el título y el selector de caso. Salen los 5 casos de ejemplo de `cases/` y los
creados desde la interfaz, que se guardan en `mis_casos/` (no se sube a git), el último
primero. Los de `generados/` (línea de órdenes y evaluación) no salen, para que la lista no
crezca con cada prueba. Los casos creados se llaman por el arma y la sala, como en el Cluedo
(«La cuerda en el comedor»), y se guardan como `mis_casos/caso_<arma>_<sala>.pl` sin pisar
otro caso.

1. **El caso.** El crimen (pistas fiables), el plano a las 21:00, los sospechosos y las armas,
   y los testimonios en orden de hora. Abajo, escondida, la solución (si existe
   `solucion_XX.pl`): culpable, mentiras marcadas y la noche real en el plano.
2. **Resolver.** Al pulsar *Resolver el caso*:
   - veredicto y explicaciones con el menor número de mentirosos;
   - si alguien miente, *por qué*: el núcleo de hechos contradictorios si todos dijeran la
     verdad;
   - una tarjeta por sospechoso: *pudo hacerlo*, o *descartado* con el conjunto mínimo de
     hechos que lo descarta. Si hay varias hipótesis de mentirosos, se elige cuál ver;
   - la **reconstrucción de la noche** en el plano.
3. **Crear un caso.** Con tus palabras (el LLM traduce; se enseña lo que ha entendido como una
   lista de frases y los avisos de lo que no se puede representar) o con un formulario (sin
   LLM: sirve si no hay conexión o se acaba el límite). En el formulario, la víctima y el arma
   se pueden elegir del catálogo o escribir. La semilla se elige al azar y queda en la cabecera
   del caso. El modelo del LLM es el del `.env` (por defecto `openai/gpt-oss-120b`).

## Pruebas

- **Sin navegador**, con `streamlit.testing.v1.AppTest`: todos los casos de `cases/` y de
  `generados/` por *El caso* (con la solución) y *Resolver*; ninguna excepción y el culpable
  de cada caso es el de su solución. Tiempo de *Resolver* completo: de 0,5 s (fáciles) a 6 s.
- **Con navegador** (capturas con Playwright y Edge): el plano se ve, el deslizador mueve las
  fichas, la solución, la traducción, y generar y abrir un caso con el formulario (también con
  una víctima y un arma escritas a mano).
