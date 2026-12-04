# Especificación de caso (borrador v1)

Formato intermedio que recibe el **generador**. Todos los campos son opcionales:
lo que se rellena se respeta y lo que falta lo inventa el generador.

Se puede rellenar de tres formas, que producen el mismo JSON:
- la interfaz gráfica (selectores y formularios);
- texto libre traducido por un LLM;
- a mano.

## Qué es cerrado y qué es libre

| | Cerrado o libre | Por qué |
|---|---|---|
| Escenario y salas | **cerrado** (las del escenario) | el mapa (qué salas están conectadas) es conocimiento que usa el razonamiento: una sala desconocida no se puede razonar |
| Horario | **fijo**, 21:00–23:00 cada 15 min | la dificultad sale de los testimonios, no de la duración; una noche más larga solo hace la búsqueda más lenta |
| Nombres de personas | **libres**, con catálogo por defecto | en Prolog un nombre es solo un átomo; no cambia el razonamiento |
| Armas | **libres**, con catálogo por defecto | todas siguen las mismas reglas (coger, llevar, dejar, matar); para el razonamiento solo son nombres |

El LLM **traduce** a lo que existe ("el jardín de invierno" → `invernadero`). Si piden una sala
que no existe, el validador lo rechaza y dice cuáles hay. Los nombres libres se normalizan a
átomos de Prolog: minúsculas, sin tildes, espacios a `_` (`"Llave inglesa"` → `llave_inglesa`).

Catálogo de la mansión (`kb/escenario_mansion.pl`): víctimas `conde`, `marques`, `coronel`;
sospechosos `ana`, `luis`, `marta`, `pablo`, `elena`, `jorge`, `sofia`, `diego`; armas
`cuchillo`, `candelabro`, `abrecartas`, `veneno`, `cuerda`, `revolver`, `llave_inglesa`.

## Campos

| Campo | Tipo | Valores / por defecto | Nivel |
|---|---|---|---|
| `escenario` | texto | `"mansion"` (más adelante: `"tren"`, `"hotel"`) | 1 |
| `num_sospechosos` | entero | 3–6; por defecto, según la dificultad | 1 |
| `num_armas` | entero | 2–5, por defecto 3 | 1 |
| `num_testimonios` | entero | por defecto lo decide el generador | 1 |
| `dificultad` | texto | `"facil"`, `"media"`, `"dificil"`; por defecto `"media"` | 1 |
| `sospechosos` | lista de nombres | si se da, fija `num_sospechosos` | 2 |
| `victima` | nombre | por defecto, del catálogo | 2 |
| `culpable` | nombre | si se da, tiene que ser uno de los sospechosos; por defecto, al azar | 2 |
| `armas` | lista de nombres | si se da, fija `num_armas` | 2 |
| `arma_crimen` | nombre | debe estar en `armas` (si se da `armas`) | 2 |
| `sala_crimen` | sala | debe existir en el escenario | 2 |
| `hora_crimen` | `"HH:MM"` o `["HH:MM", "HH:MM"]` | hora real del crimen, o intervalo que da el forense (ver abajo) | 2 |
| `hechos_fijos` | lista de hechos | ver abajo | 3 |
| `movimientos` | lista completa | ver abajo; si se da, nivel 4 | 4 |

### Hora del crimen

- `"22:30"`: el crimen es a las 22:30 y el forense lo dice exacto.
- `["22:15", "22:45"]`: el forense da ese intervalo; el generador elige dentro la hora real.
- Si no se da: el generador elige la hora real y la anchura del intervalo depende de la
  dificultad (tabla de abajo). La hora real cae en una posición aleatoria del intervalo, para
  que no sea siempre el centro.

Las horas del crimen son múltiplos de 15 min entre 21:15 y 22:45: a las 21:00 nadie lleva
todavía un arma, y a las 23:00 el crimen ya no tendría efecto.

## Dificultad

La dificultad no es solo lo que se pide: son **propiedades que el resolutor puede medir** en el
caso generado. Así, en la evaluación, se puede comprobar que un caso "difícil" lo es.

| | Fácil | Media | Difícil |
|---|---|---|---|
| Mentirosos | 0 | 1 (el culpable) | 2 (culpable + un inocente) |
| Sospechosos (por defecto) | 3–4 | 4–5 | 5–6 |
| Hora del crimen | exacta | intervalo de 2 instantes (30 min) | intervalo de 3 instantes (45 min) |
| Tipos de testimonio | `at` | + `no(at)`, `solo` | todos, también de armas (`arma_en`, `no(arma_en)`, `has`) |
| Testimonios | sobran (hay redundancia) | mínimos | mínimos |
| ¿Lo resuelve el v1? | sí | da igual | no (hace falta el v2) |

- **Testimonios mínimos:** el generador produce muchos testimonios verdaderos y luego quita, uno
  a uno, los que no hacen falta para que el culpable siga siendo único (la misma técnica de
  eliminación que `motivo_v2`).
- **Medida de dificultad:** el tamaño de los motivos de descarte (`motivo_v2/3`). Si a cada
  sospechoso lo descarta un solo hecho, el caso es fácil; si hacen falta 3 o más combinados,
  difícil. Se usará en la evaluación (punto 5) para comparar con lo que les cuesta a los LLMs.

## Hechos fijos (nivel 3)

Estructurados, nunca texto libre, para que el generador los pueda convertir en restricciones:

```json
{"tipo": "posicion", "persona": "ana", "sala": "cocina", "desde": "21:00", "hasta": "22:00"}
{"tipo": "arma_inicial", "arma": "cuchillo", "sala": "cocina"}
{"tipo": "no_culpable", "persona": "luis"}
{"tipo": "mentiroso", "persona": "marta"}
```

## Movimientos (nivel 4)

La historia real completa de todos los personajes, **sin el crimen**: el generador elige
el culpable entre quienes tuvieron oportunidad y añade los eventos `take` y `kill`.

```json
{"persona": "ana", "posiciones": {"21:00": "salon", "21:45": "vestibulo", "22:00": "biblioteca"}}
```

Entre dos horas indicadas, la persona se queda donde estaba.

## Ejemplo completo

Petición en lenguaje natural:
> "Hazme un caso difícil en la mansión con 5 sospechosos. El arma es el veneno y Luis no
> puede ser el culpable."

JSON resultante:
```json
{
  "escenario": "mansion",
  "dificultad": "dificil",
  "num_sospechosos": 5,
  "arma_crimen": "veneno",
  "hechos_fijos": [{"tipo": "no_culpable", "persona": "luis"}]
}
```

Como no se da `sospechosos`, el generador elige 5 del catálogo e incluye a `luis`, porque un hecho
fijo lo nombra.

## Errores que debe detectar el validador

- Campos o valores desconocidos: escenario o salas que no existen, dificultad no válida.
- Nombres que no se pueden normalizar (vacíos) o repetidos después de normalizar.
- Contradicciones internas (`arma_crimen` fuera de `armas`, más sospechosos que el máximo,
  `num_sospechosos` distinto de la longitud de `sospechosos`, la víctima entre los sospechosos,
  un hecho fijo sobre una persona que no está en el reparto).
- Horas que no son múltiplo de 15 min, o una hora del crimen fuera de 21:15–22:45; intervalo con el
  final antes del principio.
- Hechos fijos imposibles según el mapa (estar en dos salas lejanas en instantes seguidos).
- Hechos que impiden un culpable único (lo detecta el resolutor al validar el caso).

Una vez generado, el caso se comprueba con `verificacion.pl` (la sección 0 revisa el reparto)
y con el resolutor.

## Decisiones

- [x] Lista cerrada de tipos de testimonio: `at`, `no(at)`, `solo`, `arma_en`, `no(arma_en)`,
  `has` (ver Convenciones en `CLAUDE.md`). Sonidos descartados (habría que modelar cómo se
  oyen a través del mapa).
- [x] La hora del crimen puede ser un intervalo (`pista(hora_crimen(T1, T2))`). Se pide con
  `hora_crimen` como lista de dos horas; si no se pide, la anchura depende de la dificultad.
- [x] Reparto por caso: el caso declara `victima/1`, `sospechoso/1` y `arma/1`. Salas
  cerradas; nombres y armas libres con catálogo por defecto.
- [x] El horario 21:00–23:00 es fijo. Está en un solo sitio del escenario (`instante/1` y
  `hora/2`), por si un escenario nuevo necesitara otro.
- [x] Nombres: del catálogo por defecto; libres (normalizados) si los da el usuario.
- [x] Dificultad: tabla de arriba, medible con el resolutor. A afinar con la evaluación.
