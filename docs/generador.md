# Generador de casos

Ficheros:
- `generator/` (Python): `especificacion.py`, `prolog.py`, `__main__.py`
- `kb/generador.pl` (Prolog)
- `generar.pl`: cargador para Python

Uso:

```bash
python -m generator generator/ejemplos/media.json --semilla 1 --cantidad 3
swipl -g "pruebas('generados')" -t halt pruebas.pl     # probar lo generado
```

## Idea

Generar un caso es el problema **inverso** de resolverlo. El resolutor recibe testimonios y
deduce el culpable. El generador elige un culpable y tiene que encontrar testimonios con los que
**solo** ese culpable sea posible.

Tres ideas sostienen el diseño:

1. **La historia real se inventa con el mismo modelo CLP(FD) del resolutor v2**, asignando las
   variables en orden aleatorio. Así cumple por construcción todas las reglas del Event Calculus
   y no hace falta un simulador aparte. La prueba cruzada ya demostraba que el modelo y
   `reglas.pl` dicen lo mismo.
2. **El resolutor es el juez.** Un caso es válido si el resolutor v2 llega al culpable real y a
   una explicación con los mentirosos reales. El generador no tiene un criterio de unicidad propio
   que pudiera discrepar del resolutor.
3. **Primero sobran testimonios y después se quitan.** Se parte de todos los testimonios
   verdaderos posibles y se eliminan los que no hacen falta. Así sale un conjunto mínimo: cada
   testimonio que queda es necesario.

## Reparto del trabajo

| Parte | Lenguaje | Por qué |
|---|---|---|
| Validar la especificación, completar lo que falta según la dificultad, CLI y ficheros | Python | es lo que conecta con el LLM (punto 4) y con la interfaz (punto 6) |
| Inventar la historia, las mentiras y los testimonios, y comprobar la unicidad | Prolog | es razonamiento: usa el modelo, el Event Calculus y el resolutor |

Se comunican en JSON a través de `janus_swi`: `generador:generar_json(EntradaJSON, SalidaJSON)`.

## Las fases

```
especificación (JSON parcial)
   │  Python: especificacion.completar()
   ▼
plan (JSON completo: reparto, nº de mentirosos, tipos de testimonio, anchura de la hora...)
   │  Prolog: generador:generar_json/2   (hasta max_intentos intentos)
   ▼
1. elegir el crimen ─► 2. inventar la historia ─► 3. mentiras ─► 4. reserva de testimonios
                                                                   │
            6. comprobación final ◄─ 5. minimizar (+ redundancia en fácil) ◄─┘
   │
   ▼
caso_XX.pl + solucion_XX.pl + enunciado + resumen
```

### 0. Validar y completar (Python)

`especificacion.completar(espec, catalogo, semilla)`:

- **Rechaza lo inválido:**
  - campos desconocidos;
  - salas que no existen;
  - horas que no son múltiplo de 15 min;
  - contradicciones (el arma del crimen fuera de la lista de armas, la víctima entre los
    sospechosos...);
  - hechos fijos imposibles según el mapa, como ir de la cocina a la biblioteca en un solo
    intervalo (se calcula con la distancia entre salas).
- **Normaliza nombres:** `"Llave inglesa"` → `llave_inglesa`.
- **Completa según la tabla de dificultad** (`DIFICULTADES`, la misma tabla que
  `docs/especificacion_caso.md`): número de sospechosos, mentirosos, tipos de testimonio, anchura
  del intervalo de la hora y testimonios redundantes. El reparto que falta sale del catálogo del
  escenario.

### 1. Elegir el crimen

Lo que el plan no fija se elige al azar:
- el culpable, entre los sospechosos que no son `no_culpable`;
- la sala;
- el arma;
- la hora: entre las 21:30 y las 22:30, para que haya tiempo de coger el arma antes y de irse
  después.

Mentirosos: primero los fijados. Si faltan, el culpable (es quien tiene motivo para mentir) y
después inocentes al azar.

### 2. Inventar la historia: labeling aleatorio con inercia

Se crea el modelo del resolutor v2 **sin ningún hecho del caso**: ni estado inicial ni
testimonios, todo está por decidir. Al modelo se le añaden:

- el culpable y la hora del crimen;
- los hechos fijos del plan (`en(P, T, S)`, armas iniciales);
- **restricciones de realismo**, que solo usa el generador:
  - nadie más está en la sala del crimen a la hora del crimen (no hay testigos directos) ni
    después (nadie ve el cuerpo antes de que se descubra);
  - el culpable se va de la sala justo después del crimen;
  - la víctima no coge armas.

Después se asignan las variables (`etiquetar_aleatorio/1`):

- **Orden:** primero el arma homicida, después el culpable, después la víctima y luego el resto,
  instante a instante. Lo más restringido va primero: si una elección no permite llegar al
  crimen, la propagación lo detecta enseguida.
- **Valores:** en orden aleatorio, con **inercia**. Con probabilidad 0,6 (personas) o 0,9 (armas)
  se prueba primero el valor del instante anterior, es decir, quedarse donde se estaba. Así la
  gente se mueve unas 3 veces en la noche y no en cada instante.
- **Búsqueda completa:** si un valor no lleva a ninguna noche, se vuelve atrás y se prueban los
  demás. El trabajo está limitado en **inferencias**, no en segundos, para que con la misma
  semilla salga siempre lo mismo en cualquier ordenador.

La historia se guarda como si fuera un caso con su solución (`initially/1`, `happens/2`,
`culpable/1`, `mentiroso/1`). Así `verificacion.pl` sirve para saber qué es verdad en ella.

### 3. Mentiras

Una mentira por mentiroso, de los tipos permitidos por la dificultad, y que tiene que ser
**falsa** en la historia (se comprueba con `testimonio_cierto/3`):

- **El culpable** miente sobre la hora del crimen. Se sitúa en otra sala: "yo estaba en S",
  "estaba con P en S" o "estaba solo en S".
- **Un inocente** miente sobre cualquier momento.
- Nadie se sitúa en la sala del crimen.

Se prueban hasta 3 opciones por mentiroso. Si ninguna sirve, se prueba otro crimen.

### 4. Reserva de testimonios verdaderos

Son todos los testimonios verdaderos posibles de los tipos permitidos (`candidato/4`), menos:
- los del culpable sobre momentos que le delatan (cuando está en la sala del crimen o lleva el
  arma);
- los del mentiroso sobre el instante en que miente (se contradiría a sí mismo).

Con la reserva completa más las mentiras, el caso **tiene que ser válido**. Si no lo es, la
historia no tiene información suficiente: por ejemplo, un inocente estuvo solo y sin que nadie
le viera cerca del crimen. En ese caso se prueba otro crimen.

### 5. Minimizar

**Propiedad clave (monotonía):** añadir un testimonio verdadero nunca estropea un caso válido.
Solo descarta explicaciones, y la real sigue siendo posible, porque la historia real lo cumple.
Al revés, si sin un grupo de testimonios el caso sigue siendo válido, ese grupo sobra entero.

Se prueba a quitar primero grupos grandes (1/4 de la reserva) y después cada vez más pequeños,
hasta probar uno a uno. Por la monotonía, el resultado es **mínimo**: si se quita cualquier
testimonio, el caso deja de ser válido. Es la misma idea que el núcleo de `motivo_v2`, en sentido
contrario: allí se busca un conjunto mínimo que *descarta* a un sospechoso; aquí, uno que deja un
único culpable.

La reserva está ordenada de menos a más interesante: "yo estaba en S", "vi a P en S",
negativos, armas. Como se intenta quitar primero lo del principio, tienden a quedarse los
testimonios más interesantes. Así la dificultad también decide qué tipos de testimonio aparecen.

En los casos **fáciles** se devuelven después algunos testimonios de los que sobraban
(redundancia). Si la especificación pide `num_testimonios`, se añaden hasta llegar a ese número.

### 6. Validez y comprobación final

`valido/3`:
1. `explicaciones_v2/1` da las explicaciones con el menor número de mentirosos;
2. todas tienen el mismo culpable, el real;
3. la explicación real (los mentirosos reales) está entre ellas, así que el número mínimo de
   mentirosos coincide con el real;
4. en los fáciles, además, el v1 llega al mismo culpable (se resuelve con razonamiento de
   distancias).

Al final se ejecuta `comprobar` (verificacion.pl) sobre el caso y la historia, y se cuentan los
`ERROR`: tiene que dar 0.

## Por qué la abducción se hizo más rápida

Cada comprobación de validez llama a `explicaciones_v2`, decenas de veces por caso. En el
resolutor, ahora los modelos base (reglas, pistas y estado inicial) se construyen **una vez por
hora del crimen**, y cada hipótesis de mentirosos les añade sus testimonios dentro de `findall/3`.
Al terminar, la vuelta atrás los deshace. Lo mismo se hace en los motivos de descarte y en el
tablero (ver `docs/resolutor_v2.md`).

## Resultados

Semillas 1–5 de cada ejemplo de `generator/ejemplos/` (portátil normal):

| Dificultad | Casos válidos | Intentos | Tiempo por caso | Testimonios | v1 |
|---|---|---|---|---|---|
| fácil | 5/5 | 1 | 0,4–2,7 s | 4–5 (`at`) | resuelve los 5 |
| media | 5/5 | 1 | 6–21 s | 3–6 (`at`, `no_at`, `solo`) | no llega a solución única |
| difícil | 5/5 | 1–2 | 23–92 s | 6–11 (todos los tipos) | no llega a solución única |

Los 15 casos pasan además `pruebas.pl` (50 pruebas, 0 fallos): la solución pasa `comprobar`, el
resolutor v2 (y el v1 en los fáciles) llega al culpable y la noche que reconstruye el v2 pasa
`comprobar`. En `generados/` hay dos casos de cada dificultad.

El tiempo crece con la dificultad porque cada comprobación de validez prueba más hipótesis de
mentirosos: 1 con 0 mentirosos; 1 + n con 1; 1 + n + n(n−1)/2 con 2, para n testigos.

## Limitaciones y posibles mejoras

- Los textos salen de plantillas, sin artículos ("aparece el cuerpo de conde en comedor"). El
  LLM del punto 4 puede redactarlos mejor a partir del caso, sin cambiar los hechos.
- El generador mide la dificultad por construcción: mentirosos, anchura de la hora, tipos de
  testimonio y redundancia. Falta medirla a posteriori, por ejemplo con el tamaño de los motivos
  de descarte; eso es el punto 5 (evaluación).
- La reserva puede ser grande (cientos de testimonios), pero la minimización por grupos la reduce
  con pocas comprobaciones.
- Las mentiras son siempre sobre dónde estaba alguien. No hay mentiras sobre armas.
