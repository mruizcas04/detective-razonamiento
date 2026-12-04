# Traductor: lenguaje natural → especificación (con un LLM)

Ficheros:
- `generator/llm.py`: cliente para cualquier API compatible con OpenAI
- `generator/traductor.py`: prompt y bucle de corrección
- `generator/evaluar_traduccion.py` y `generator/pruebas_traduccion.json`: medida de precisión

Uso:

```bash
python -m generator.traductor "Hazme un caso dificil con 5 sospechosos"   # solo traduce
python -m generator --texto "Hazme un caso dificil con 5 sospechosos"      # traduce y genera
python -m generator.evaluar_traduccion [--modelo openai/gpt-oss-20b]      # precisión
```

## Idea: el LLM solo traduce

El LLM es la única pieza del sistema que no es fiable: puede equivocarse o inventar. Por eso
**no decide nada del caso**. Solo convierte la petición en la especificación JSON
(`docs/especificacion_caso.md`). Todo lo demás lo deciden componentes deterministas:
- si la especificación es válida, el validador (`especificacion.completar`);
- la historia y los testimonios, el generador;
- si el culpable es único, el resolutor.

```
petición ──► LLM ──► {"especificacion": {...}, "avisos": [...]}
                ▲              │
                │              ▼
                │         validador ── válida ──► generador
                │              │
                └── errores ◄──┘  (como mucho 3 intentos)
```

- **Bucle de corrección:** si el validador encuentra errores, se le devuelven al LLM *con el
  mismo texto que vería una persona* (por ejemplo, "la sala 'atico' no existe; las salas son:
  ..."), y el LLM corrige. El validador hace a la vez de comprobador y de "profesor" del LLM.
- **Avisos:** lo que la petición pide pero la especificación no puede representar (otro
  escenario, 8 sospechosos, una hora fuera de la noche) no se ignora en silencio. El LLM lo
  explica en `avisos` y se muestra al usuario.
- **Solo los campos pedidos:** el prompt insiste en que el LLM no rellene lo que el usuario no
  ha dicho. Eso lo elige el generador, que sí sabe hacerlo bien según la dificultad.

## El prompt

`PROMPT_SISTEMA` en `traductor.py`. Contiene:
1. el formato de la respuesta (`especificacion` + `avisos`);
2. cada campo con sus valores permitidos;
3. el vocabulario del escenario: las salas, que se leen del escenario de Prolog, más
   sinónimos ("recibidor" → `vestibulo`);
4. las convenciones de hora. Las horas dichas sin más son de la noche: sin esta regla el modelo
   leía "las nueve" como las 09:00 y la descartaba;
5. tres ejemplos completos, uno de ellos con avisos.

Se pide salida JSON (`response_format: json_object`), que admiten todos los proveedores. Con
temperatura 0.

## Cambiar de modelo o de proveedor

Groq, Gemini, Ollama y OpenRouter aceptan la misma API (`/chat/completions`), así que cambiar es
configuración:
- `.env`: `LLM_PROVEEDOR=...` y `LLM_MODELO=...`;
- o en la línea de comandos: `--proveedor ...` y `--modelo ...`.

La clave se lee de `.env` (ver `.env.ejemplo`) y nunca se imprime. El cliente reintenta
automáticamente si se supera el límite de peticiones (HTTP 429).

## Cambio en la especificación

Se ha añadido el campo `culpable` (nivel 2, como `arma_crimen`). Pedir "que el culpable sea X"
es muy natural y antes solo se podía expresar con `no_culpable` de todos los demás.

## Evaluación

`pruebas_traduccion.json` tiene 15 frases con la especificación esperada:
- campos simples;
- sinónimos de salas;
- horas en palabras;
- intervalos;
- hechos fijos de los cuatro tipos;
- peticiones imposibles, que tienen que dar avisos.

La comparación es **por efecto**: nombres normalizados, sin orden en las listas, sin los valores
por defecto (poner `"escenario": "mansion"` o no ponerlo da el mismo caso) y horas como instantes.

Resultados (Groq, 15 frases):

| Modelo | Frases exactas | Campos correctos | Intentos medios | Tokens | Tiempo |
|---|---|---|---|---|---|
| `openai/gpt-oss-120b` (1ª ejecución) | 14/15 | 25/26 | 1,07 | 26.781 | 132 s |
| `openai/gpt-oss-120b` (2ª ejecución) | 15/15 | 26/26 | 1,00 | 24.576 | 60 s |
| `openai/gpt-oss-20b` | 15/15 | 26/26 | 1,07 | 28.158 | 116 s |
| `qwen/qwen3.8-27b` | 14/15 | 26/27 | 1,00 | 21.972 | 67 s |

Fallos:
- **gpt-oss-120b, 1ª ejecución:** "Un caso fácil, por favor" → `{}`, se olvidó de la dificultad.
  En la 2ª ejecución acertó.
- **qwen3.8-27b:** "un submarino con 10 sospechosos" → puso `num_sospechosos: 6`, el máximo, con
  un aviso, en vez de no fijarlo. Es una interpretación discutible, pero el aviso lo deja claro.

Antes de añadir al prompt la regla "las horas son de la noche", gpt-oss-120b fallaba 2 de 15
frases ("a las once menos cuarto" y "de nueve a diez"): las leía como horas de la mañana y las
descartaba con un aviso. Los ejemplos del prompt son a propósito distintos de las frases de
evaluación, para no hacer trampa.

Los modelos de lenguaje no son del todo deterministas aunque la temperatura sea 0, así que la
misma frase puede salir bien en una ejecución y mal en otra. Para el punto 5 conviene repetir
cada evaluación varias veces y ampliar el conjunto de frases.
