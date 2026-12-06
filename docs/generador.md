# Generador de casos

Ficheros:
- `generator/` (Python): `especificacion.py`, `prolog.py`, `__main__.py`
- `kb/generador.pl` (Prolog)
- `cargar.pl`: carga todo el sistema (también lo usa Python)

Uso:

```bash
python -m generator generator/ejemplos/media.json --semilla 1 --cantidad 3
swipl -g "pruebas('generados')" -t halt pruebas.pl     # probar lo generado
```

## Idea

Generar un caso es el problema **inverso** de resolverlo. El resolutor recibe testimonios y
deduce el culpable y el arma. El generador elige un culpable y un arma y tiene que encontrar
testimonios con los que **solo** ese par sea posible.

Tres ideas sostienen el diseño:

1. **La historia real se inventa con las mismas piezas del resolutor**: las condiciones del
   crimen y los recorridos de cada persona (`docs/resolutor.md`), eligiendo al azar. Así cumple
   por construcción las reglas del Event Calculus y no hace falta un simulador aparte. La prueba
   cruzada ya demuestra que los recorridos y `reglas.pl` dicen lo mismo.
2. **El resolutor es el juez.** Un caso es válido si el resolutor llega al culpable y al arma
   reales y a una explicación con los mentirosos reales. El generador no tiene un criterio de unicidad propio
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
caso_XX.pl + solucion_XX.pl + resumen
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
  del intervalo de la hora, si el forense dice el arma (solo en fácil) y testimonios redundantes. El reparto que falta sale del catálogo del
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

### 2. Inventar la historia: un recorrido al azar por persona

1. **Las armas:** cada una empieza en una sala (las del plan, fijas; las demás, al azar).
2. **Cuándo coge el culpable el arma:** un instante `Tt` al azar entre los anteriores al crimen
   con el que el culpable tiene algún recorrido posible.
3. **Las condiciones de cada persona:** las del crimen (`resolutor:condiciones_hipotesis/5`:
   el culpable en la sala del arma en `Tt` y `Tt+1` y en la del crimen en `Tc` y `Tc+1`; la
   víctima en la sala del crimen desde `Tc`), los hechos fijos del plan y unas condiciones de
   **realismo** que solo usa el generador: nadie más está en la sala del crimen desde la hora
   del crimen (no hay testigos directos) hasta el último instante, cuando alguien puede
   descubrir el cuerpo; el culpable se va justo después del crimen.
4. **Un recorrido por persona** (`resolutor:recorrido/3`): en cada instante, con probabilidad
   0,6 se queda en la sala (**inercia**: así la gente se mueve unas 3 veces en la noche) y si no
   va a una sala al azar. Solo elige salas desde las que se puede seguir cumpliendo todas sus
   condiciones (lo calcula `atras/2`), así que nunca se queda atascado: **no hay búsqueda ni
   vuelta atrás**. Las personas no dependen unas de otras, así que cada una se elige por separado.
5. Los eventos salen de los recorridos (`move`), más el `take` y el `kill` del culpable.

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
testimonio, el caso deja de ser válido. Es la misma idea que el núcleo de `motivo/3`, en sentido
contrario: allí se busca un conjunto mínimo que *descarta* a un sospechoso o un arma; aquí, uno que
deja un único par (culpable, arma).

La reserva está ordenada de menos a más interesante: "yo estaba en S", "vi a P en S",
negativos, armas. Como se intenta quitar primero lo del principio, tienden a quedarse los
testimonios más interesantes. Así la dificultad también decide qué tipos de testimonio aparecen.

En los casos **fáciles** se devuelven después algunos testimonios de los que sobraban
(redundancia). Si la especificación pide `num_testimonios`, se añaden hasta llegar a ese número.

### 6. Validez y comprobación final

`valido/3`:
1. `resolutor:explicaciones/1` da las explicaciones con el menor número de mentirosos;
2. todas tienen el mismo culpable y la misma arma, los reales;
3. la explicación real (los mentirosos reales) está entre ellas, así que el número mínimo de
   mentirosos coincide con el real.

Al final se ejecuta `comprobar` (verificacion.pl) sobre el caso y la historia, y se cuentan los
`ERROR`: tiene que dar 0.

## Resultados

Semillas 1–5 de cada ejemplo de `generator/ejemplos/` (portátil normal):

| Dificultad | Casos válidos | Intentos | Tiempo por caso | Testimonios |
|---|---|---|---|---|
| fácil (con el arma) | 5/5 | 1 | < 0,1 s | 3–7 (`at`) |
| media | 5/5 | 1 | 0–0,2 s | 3–9 (`at`, `no_at`, `solo`, `arma_en`) |
| difícil | 5/5 | 1–3 | 0,2–0,7 s | 6–15 (`at`, `no_at`, `solo`, `arma_en`) |

Los 15 casos pasan además `pruebas.pl`: la solución pasa `comprobar`, el resolutor llega al
culpable y al arma, y la noche que reconstruye pasa `comprobar`. Los casos no se guardan en el
repositorio: se pueden volver a generar con la misma semilla.

Con el resolutor v2 (CLP(FD)) el mismo generador tardaba 0,4–2,7 s en fácil, 6–21 s en media y
23–92 s en difícil (sin tener que descubrir el arma): cada comprobación de validez buscaba
noches con `labeling`.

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
