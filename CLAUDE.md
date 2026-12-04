# Detective: generación y resolución de misterios tipo Cluedo

Proyecto en pareja de la asignatura **Modelos de Razonamiento** (Máster en IA, UPM).
Tipo 2.3: aplicación en forma de sistema inteligente.

Título: *Sistema inteligente para la generación y resolución de misterios tipo Cluedo mediante Event Calculus*.

## Qué hace el sistema

Un único sistema inteligente con dos tareas sobre la misma base de conocimiento:

- **Resolutor (análisis):** recibe un caso (estado inicial, testimonios, pistas) y deduce
  quién miente y quién es el culpable, explicando por qué descarta a cada sospechoso.
  Razonamiento temporal y abductivo con Event Calculus.
- **Generador (síntesis):** recibe una especificación de caso (ver `docs/especificacion_caso.md`),
  inventa una historia real, genera testimonios (con mentiras) y usa el resolutor para
  comprobar que el caso tiene un único culpable.

## Estructura

```
kb/escenario_mansion.pl   Escenario: salas, mapa, tiempo y catálogo de reparto para el generador
kb/reglas.pl              Reglas generales del mundo (Event Calculus): efectos y precondiciones
kb/resolutor.pl           Resolutor v1 (distancias entre pares de observaciones + abducción de mentirosos)
kb/resolutor_v2.pl        Resolutor v2 (CLP(FD)): reconstruye la noche completa (ver docs/resolutor_v2.md)
kb/verificacion.pl        Comprueba que una solución respeta las reglas y cuadra con su caso
kb/generador.pl           Generador: inventa historia, mentiras y testimonios (ver docs/generador.md)
generator/                Generador en Python: valida/completa la especificación y llama a Prolog;
                          traductor de lenguaje natural con un LLM (llm.py, traductor.py)
.env                      Clave del LLM (NO se sube a git; plantilla en .env.ejemplo)
generar.pl                Carga todo lo que usa el generador (lo consulta Python con janus)
generados/                Casos generados (python -m generator ...)
cases/caso_XX.pl          Lo que ve el resolutor: reparto, initially/1, testimonio/3, pista/1
cases/solucion_XX.pl      La verdad: happens/2, culpable/1, mentiroso/1
comprobar.pl              Carga escenario + reglas + verificación + caso + solución
resolver.pl               Carga escenario + reglas + resolutor + caso (sin solución)
resolver_v2.pl            Igual, con el resolutor v2
pruebas.pl                Pruebas obligatorias de todos los casos
docs/                     Especificación y documentación del diseño
```

## Convenciones (no romperlas sin hablarlo)

- **Reparto por caso:** cada caso declara `victima/1` (exactamente una), `sospechoso/1` y
  `arma/1`; cada persona empieza en una sala (`initially(at(P, S))`) y cada arma en una sala o
  en manos de alguien. Las **salas** son del escenario (lista cerrada: el mapa es conocimiento
  que usa el razonamiento). Los **nombres** de personas y armas son libres (átomos en minúscula
  sin tildes); el escenario tiene un catálogo (`catalogo_victima/1`, `catalogo_sospechoso/1`,
  `catalogo_arma/1`) del que elige el generador. Todas las armas siguen las mismas reglas.
  `comprobar` revisa el reparto (sección 0).
- **Tiempo discreto:** instantes enteros de 0 (21:00) a 8 (23:00), cada uno 15 minutos.
  `hora(T, H)` convierte a texto. El horario es fijo (no se pide en la especificación).
- **Un evento en el instante T tiene efecto a partir de T+1.**
- **Como mucho una acción por persona y por intervalo;** moverse solo a salas conectadas.
- **Eventos:** `move(P, De, A)`, `take(P, Arma, Sala)`, `drop(P, Arma, Sala)`, `kill(P, V, Arma, Sala)`.
- **Fluentes:** `at(P, Sala)`, `has(P, Arma)`, `arma_en(Arma, Sala)`, `alive(P)`.
- **Testimonios:** `testimonio(Testigo, Afirmacion, T)`. Lista cerrada de afirmaciones:

  | Afirmación | Significa | El testigo afirma también |
  |---|---|---|
  | `at(P, S)` | P estaba en S | que él estaba en S |
  | `no(at(P, S))` | P no estaba en S | que él estaba en S |
  | `solo(S)` | no había nadie más en S (ni un cuerpo) | que él estaba en S |
  | `arma_en(A, S)` | el arma A estaba en el suelo de S | que él estaba en S |
  | `no(arma_en(A, S))` | el arma A no estaba en el suelo de S | que él estaba en S |
  | `has(P, A)` | P llevaba el arma A | que estaba con P |

  Si el testigo habla de sí mismo (P = Testigo), no afirma nada más.
  El resolutor v1 solo entiende `at/2`.
- **Pistas fiables:** `pista(cuerpo(V, Sala, T))`, `pista(arma_homicida(A))` y la hora del crimen,
  exacta `pista(hora_crimen(T))` o como intervalo `pista(hora_crimen(T1, T2))` (el v1 solo entiende la exacta).
- **El resolutor nunca carga `solucion_XX.pl`.**
- Ficheros Prolog con `:- encoding(utf8).`; nombres de predicados y comentarios en español.
- Los mensajes que se imprimen van **sin tildes** (la consola de Windows las muestra mal).

## Cómo ejecutar

```bash
swipl comprobar.pl      # luego: ?- comprobar.
swipl resolver.pl       # luego: ?- resolver.
swipl resolver_v2.pl    # luego: ?- resolver_v2.
swipl -g pruebas -t halt pruebas.pl   # todas las pruebas de todos los casos de cases/

# Generador (con el venv activado: venv\Scripts\activate)
python -m generator generator/ejemplos/media.json --semilla 1 --cantidad 3
swipl -g "pruebas('generados')" -t halt pruebas.pl   # pruebas de los casos generados

# Lenguaje natural (necesita GROQ_API_KEY en .env)
python -m generator.traductor "Hazme un caso dificil con 5 sospechosos"   # solo traduce
python -m generator --texto "Hazme un caso dificil con 5 sospechosos"      # traduce y genera
python -m generator.evaluar_traduccion --modelo openai/gpt-oss-20b        # precision
```

LLM: Groq por defecto (`openai/gpt-oss-120b`). Proveedor y modelo se cambian con `LLM_PROVEEDOR` /
`LLM_MODELO` en `.env` o con `--proveedor` / `--modelo`. El LLM solo traduce: el validador, el
generador y el resolutor deciden todo lo demás (ver `docs/traductor.md`).

API del v2 (para Python y el generador): `solucion_unica_v2(C, Ms)` (mismo contrato que el v1),
`explicaciones_v2(Expls)`, `motivo_v2(Ms, P, Hechos)`,
`tablero_v2(Ms, C, tablero(FilasPersonas, FilasArmas, HorasCrimen))`, `noche_v2(Ms, C, Eventos)`.
Devuelven términos; el texto solo lo genera `resolver_v2/0`.

Desde Python: `janus_swi` (`janus.consult(...)`, `janus.query_once(...)`). En las consultas,
las variables auxiliares empiezan por `_` (janus devuelve todas las demás y falla si quedan libres).
El generador se comunica con Prolog en JSON: `generador:generar_json(Entrada, Salida)`.

## Pruebas obligatorias

Para cada caso `XX`:
1. `comprobar` no da ningún `ERROR` con `caso_XX` + `solucion_XX`.
2. Los resolutores v1 y v2, cargando solo `caso_XX`, llegan al mismo culpable que `solucion_XX`
   (`solucion_unica(C, Ms)` y `solucion_unica_v2(C, Ms)` con `C` = `culpable/1`). El v1 solo
   cuenta en los casos que entiende (testimonios `at/2` y hora exacta); en el resto su
   respuesta se muestra como información para la comparación.
3. La noche que reconstruye el v2 (`noche_v2/3`) pasa `comprobar` sin ningún `ERROR`.

Todo esto lo hace `pruebas.pl`. Cualquier cambio en `kb/` debe mantener todos los casos en verde.

## Hoja de ruta

1. ~~**Resolutor v2 con CLP(FD)**~~ (hecho, `kb/resolutor_v2.pl`, diseño en `docs/resolutor_v2.md`):
   reconstruye la noche completa (sala de cada persona y posición de cada arma en cada instante)
   con restricciones. Se mantiene el v1 para compararlos en el informe.
2. ~~**Testimonios más variados**~~ (hecho): lista cerrada en Convenciones, hora del crimen
   como intervalo; casos 3 y 4 de prueba.
3. ~~**Generador**~~ (hecho, `generator/` + `kb/generador.pl`, diseño en `docs/generador.md`):
   valida y completa la especificación (Python), inventa la historia con el modelo CLP(FD) en
   orden aleatorio, elige mentiras y testimonios mínimos y comprueba con el resolutor v2 que el
   culpable es único (Prolog). Reparto por caso (caso 5 con 6 sospechosos y 5 armas).
4. ~~**Traducción de lenguaje natural a especificación**~~ (hecho, `generator/traductor.py`, diseño en
   `docs/traductor.md`): LLM de Groq con bucle de corrección guiado por el validador y avisos
   de lo que no se puede representar. Campo nuevo `culpable` en la especificación.
5. **Evaluación:** casos generados por dificultad; resolutor frente a LLMs; precisión de la traducción.
6. **Interfaz** en Streamlit.

## Cómo trabajar con nosotras

- Somos estudiantes y tenemos que **entender y defender todo el código** en la presentación:
  explica los cambios importantes de razonamiento, no solo los hagas.
- Cambios pequeños y probados; ejecuta las pruebas después de cada cambio en `kb/`.
- Si un cambio afecta a las convenciones de arriba, avisa antes de hacerlo.
