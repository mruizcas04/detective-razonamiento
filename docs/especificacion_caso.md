# Especificación de caso (borrador v0)

Formato intermedio que recibe el **generador**. Todos los campos son opcionales:
lo que se rellena se respeta y lo que falta lo inventa el generador.

Se puede rellenar de tres formas, que producen el mismo JSON:
- la interfaz gráfica (selectores y formularios);
- texto libre traducido por un LLM;
- a mano.

## Campos

| Campo | Tipo | Valores / por defecto | Nivel |
|---|---|---|---|
| `escenario` | texto | `"mansion"` (más adelante: `"tren"`, `"hotel"`) | 1 |
| `num_sospechosos` | entero | 3–6, por defecto 4 | 1 |
| `num_armas` | entero | 2–5, por defecto 3 | 1 |
| `num_testimonios` | entero | por defecto lo decide el generador | 1 |
| `dificultad` | texto | `"facil"`, `"media"`, `"dificil"` | 1 |
| `sospechosos` | lista de nombres | si se da, fija `num_sospechosos` | 2 |
| `victima` | nombre | por defecto inventado | 2 |
| `armas` | lista | si se da, fija `num_armas` | 2 |
| `arma_crimen` | nombre | debe estar en `armas` | 2 |
| `sala_crimen` | sala | debe existir en el escenario | 2 |
| `hora_crimen` | `"HH:MM"` | múltiplo de 15 min entre 21:00 y 23:00 | 2 |
| `hechos_fijos` | lista de hechos | ver abajo | 3 |
| `movimientos` | lista completa | ver abajo; si se da, nivel 4 | 4 |

Qué significa cada dificultad (a afinar con la evaluación):

| | Fácil | Media | Difícil |
|---|---|---|---|
| Mentirosos | 0 | 1 (el culpable) | 2 (culpable + un inocente) |
| Sospechosos | 3–4 | 4–5 | 5–6 |
| Testimonios | muchos | justos | justos |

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

## Errores que debe detectar el validador

- Campos o valores desconocidos (salas, personas o armas que no existen).
- Contradicciones internas (`arma_crimen` fuera de `armas`, más sospechosos que el máximo).
- Hechos fijos imposibles según el mapa (estar en dos salas lejanas en instantes seguidos).
- Hechos que impiden un culpable único (lo detecta el resolutor al validar el caso).

## Decisiones pendientes

- [x] Lista cerrada de tipos de testimonio: `at`, `no(at)`, `solo`, `arma_en`, `no(arma_en)`,
  `has` (ver Convenciones en `CLAUDE.md`). Sonidos descartados (habría que modelar cómo se
  oyen a través del mapa). La hora del crimen puede ser un intervalo:
  `pista(hora_crimen(T1, T2))`. Queda por decidir cómo se pide en la especificación
  (por ejemplo, un campo `margen_hora_crimen`) y cómo influye en la dificultad.
- [ ] ¿Se permite cambiar el intervalo horario (21:00–23:00)?
- [ ] ¿Nombres de personajes inventados por el generador o elegidos de un catálogo?
