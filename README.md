# ¿Quién fue? Misterios tipo Cluedo con Event Calculus

Sistema inteligente que **resuelve** y **genera** misterios de asesinato del estilo del Cluedo. Lo
hemos desarrollado María Ruiz Castro y Alba Pintado Macarro para la asignatura *Modelos de
Razonamiento* del Máster Universitario en Inteligencia Artificial (Universidad Politécnica de
Madrid).

Un caso describe dónde estaba cada persona a las 21:00, dónde estaban las armas, unas pistas
fiables de la policía y una serie de testimonios, algunos falsos. A partir de ahí el sistema:

- **Resuelve el caso:** deduce el culpable, el arma y quién miente. Además explica por qué descarta
  a cada sospechoso y a cada arma, y reconstruye dónde pudo estar cada uno durante la noche.
- **Genera casos nuevos:** a partir de una especificación (mapa, dificultad, número de sospechosos,
  víctima…) inventa una noche, elige mentiras y testimonios, y comprueba con el resolutor que el
  culpable y el arma son únicos.
- **Entiende peticiones en lenguaje natural:** un modelo de lenguaje traduce frases como *"un caso
  difícil en el tren con cinco sospechosos"* a una especificación. El LLM solo traduce; todo el
  razonamiento lo hace Prolog.
- **Lo enseña todo en una interfaz web:** muestra el caso, el veredicto, los motivos de cada descarte
  y un plano animado con la noche.

Todo el razonamiento está en SWI-Prolog, sobre un modelo del mundo en Event Calculus. Python se
encarga de la interfaz (Streamlit), de validar las especificaciones y de llamar al LLM.

<p align="center">
  <img src="img/caso.png" width="49%" alt="Pestaña El caso: el crimen y el plano de la mansión a las 21:00">
  <img src="img/resolver.png" width="49%" alt="Pestaña Resolver: veredicto, explicaciones y por qué alguien miente">
</p>
<p align="center"><em>El caso 3 en la interfaz: el plano a las 21:00 y el veredicto del resolutor.</em></p>

## Requisitos

- [SWI-Prolog](https://www.swi-prolog.org/download/stable) 9 o posterior, con `swipl` en el PATH
  (lo hemos probado con la 11.1).
- Python 3.14.
- Opcional, para el lenguaje natural: una clave gratuita de [Groq](https://console.groq.com/keys)
  (también sirven Gemini, OpenRouter u Ollama).

## Instalación

Instalad SWI-Prolog antes que las dependencias de Python: `janus-swi` lo necesita para
instalarse.

```bash
git clone https://github.com/mruizcas04/detective-razonamiento.git
cd detective-razonamiento

python -m venv venv
venv\Scripts\activate          # Windows
# source venv/bin/activate     # Linux / macOS

pip install -r requirements.txt
```

Para usar el lenguaje natural, copiad `.env.ejemplo` como `.env` y poned vuestra clave en
`GROQ_API_KEY`. El fichero `.env` está en el `.gitignore` y nunca se sube al repositorio.

## Uso

### Interfaz web

```bash
streamlit run interfaz/app.py
```

Se abre en el navegador, en `http://localhost:8501`. Tiene tres pestañas:

- **El caso:** el crimen, el plano a las 21:00, los sospechosos, las armas y los testimonios. La
  solución está escondida.
- **Resolver:** el veredicto, quién miente, los motivos de cada descarte y la reconstrucción de la
  noche sobre el plano.
- **Crear un caso:** se puede crear con un formulario o escribiendo la petición en lenguaje
  natural.

### Desde la consola de Prolog

```bash
swipl cargar.pl
```
```prolog
?- resolver('cases/caso_03.pl').    % resuelve el caso (sin ver la solución)
?- comprobar('cases/caso_03.pl').   % comprueba el caso junto con su solución
```

### Generar casos

```bash
python -m generator generator/ejemplos/media.json --semilla 1 --cantidad 3
python -m generator --texto "Hazme un caso difícil en la universidad con 5 sospechosos"
```

Los casos se guardan en `generados/`. Cada caso son dos ficheros: `caso_XX.pl` (lo que ve el
detective) y `solucion_XX.pl` (lo que pasó de verdad). La misma semilla da siempre el mismo caso.
En `generator/ejemplos/` hay especificaciones de ejemplo. Todos sus campos son opcionales: lo que no
se pide se elige al azar.

### Pruebas

```bash
swipl -g pruebas -t halt pruebas.pl                    # los 9 casos de cases/
swipl -g "pruebas('generados')" -t halt pruebas.pl     # los casos generados
```

Para cada caso se comprueban tres cosas:

1. La solución cumple las reglas del mundo y cuadra con el caso.
2. El resolutor, sin ver la solución, llega al mismo culpable y la misma arma.
3. La noche que reconstruye el resolutor también cumple las reglas.

## Cómo es un caso

Hay tres mapas: **mansión**, **tren** y **universidad**, cada uno con seis salas. El tiempo va de
las 21:00 a las 23:00 en cuartos de hora: los instantes del 0 al 8. En cada cuarto de hora, cada
persona hace como mucho una cosa: quedarse, pasar a una sala vecina, coger un arma, dejarla o matar.

Esto es un fragmento de `cases/caso_01.pl`:

```prolog
escenario(mansion).
victima(victor).
sospechoso(ana).  sospechoso(luis).  sospechoso(marta).  sospechoso(pablo).
arma(cuchillo).   arma(candelabro).  arma(abrecartas).

initially(at(ana, salon)).                 % dónde está cada uno a las 21:00
initially(arma_en(abrecartas, biblioteca)).

testimonio(pablo, at(ana, salon), 2).      % "a las 21:30 Ana estaba conmigo en el salón"

pista(cuerpo(victor, biblioteca, 8)).      % pistas fiables: el cuerpo, la hora del crimen...
pista(hora_crimen(6)).
```

Los testimonios pueden ser de cuatro tipos:

| Afirmación | Significa (y el testigo estaba en S) |
|---|---|
| `at(P, S)` | P estaba en S |
| `no(at(P, S))` | P no estaba en S |
| `solo(S)` | no había nadie más en S |
| `arma_en(A, S)` | el arma A estaba en el suelo de S |

Las reglas de las armas son las siguientes:

- El culpable coge el arma del crimen, se la queda y mata con ella.
- Cada inocente puede mover como mucho un arma: la coge en la sala donde está y la deja en otra.
  Cada arma la mueve como mucho un inocente.
- La víctima no toca ninguna arma.

## Cómo funciona por dentro

- **Event Calculus** (`kb/reglas.pl`): los efectos y las precondiciones de cada evento
  (`move`, `take`, `drop`, `kill`) sobre los fluentes (`at`, `has`, `arma_en`, `alive`).
- **Resolutor** (`kb/resolutor.pl`):
  - **Hechos por persona:** cada hecho del caso se traduce en condiciones sobre una sola persona,
    así que cada persona se razona por separado. Basta una pasada hacia delante por el mapa
    (alcanzabilidad), sin búsqueda.
  - **Abducción:** prueba hipótesis de 0, 1 y 2 mentirosos y se queda con las explicaciones que
    suponen menos mentirosos.
  - **Motivos:** cada descarte se justifica con un conjunto mínimo de hechos que lo hacen imposible.
- **Generador** (`kb/generador.pl` y `generator/`):
  - **Historia:** inventa la noche con las mismas piezas del resolutor.
  - **Juez:** usa el propio resolutor para comprobar que el caso tiene un único culpable y una única
    arma.
  - **Testimonios mínimos:** quita testimonios mientras el caso siga teniendo solución única.
- **Verificación** (`kb/verificacion.pl`): comprueba una noche completa con los axiomas del Event
  Calculus.

Resolver cualquier caso, incluidos los motivos y la reconstrucción, lleva menos de medio segundo.
Generar un caso difícil lleva, de media, menos de un segundo.

## Evaluación

La evaluación está en [`evaluacion/`](evaluacion/), con los scripts, los datos y un
[resumen de resultados](evaluacion/resultados/resumen.md). Los resultados se pueden repetir así:

```bash
python -m evaluacion.sistema generacion --semillas 50            # generador y dificultad
python -m evaluacion.sistema escala --semillas 10                # escalabilidad
python -m evaluacion.llm_vs_resolutor preparar                   # resolutor frente a LLMs
python -m evaluacion.llm_vs_resolutor ejecutar --modelo openai/gpt-oss-20b --semillas 3
python -m generator.evaluar_traduccion                           # precisión de la traducción
python -m evaluacion.informe                                     # escribe resultados/resumen.md
```

En resumen:

- **Generador:** 450 casos generados (50 por mapa y dificultad). Todos tienen culpable y arma únicos
  y pasan las 3 pruebas (1350 pruebas, 0 fallos).
- **Resolutor frente a LLMs**, en 36 casos (4 por mapa y dificultad). Porcentaje de casos
  acertados (los gpt-oss, con esfuerzo de razonamiento bajo):

  | Quién resuelve | Culpable y arma | Mentirosos | Tiempo (mediana) |
  |---|---|---|---|
  | Resolutor | 100 % | 100 % | 0,006 s |
  | Gemini 3.8 Flash | 89 % | 86 % | 140 s |
  | gpt-oss-20b | 25 % | 25 % | 1,8 s |
  | gpt-oss-120b | 11 % | 8 % | 7,0 s |

- **Traducción de lenguaje natural:** con gpt-oss-120b, entre el 94 % y el 100 % de las frases de
  prueba se traducen exactamente a la especificación esperada.

## Estructura

```
cargar.pl               Carga todo el sistema (resolver/1, comprobar/1)
pruebas.pl              Pruebas de todos los casos de una carpeta
kb/
  escenarios.pl         Los tres mapas (salas y puertas), horario y catálogo de nombres
  reglas.pl             Reglas del mundo en Event Calculus
  resolutor.pl          Resolutor
  verificacion.pl       Comprueba una noche completa frente a las reglas y el caso
  generador.pl          Generador de casos
  interfaz.pl           Puente con la interfaz (consultas en JSON)
generator/              Validación de la especificación, línea de órdenes y traductor con LLM
  ejemplos/             Especificaciones de ejemplo
interfaz/               Interfaz web en Streamlit (app, frases y plano animado)
cases/                  9 casos de ejemplo, uno por mapa y dificultad, con sus soluciones
evaluacion/             Scripts y resultados de la evaluación
img/                    Capturas de la interfaz para este README
.env.ejemplo            Plantilla para la clave del LLM
```
