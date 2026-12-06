# Resolutor v2 (CLP(FD))

Fichero: `kb/resolutor_v2.pl`. Desde la consola: `swipl cargar.pl` y `?- resolver('cases/caso_01.pl').`
(un resumen; las explicaciones completas las muestra la interfaz web).

## Idea

El **v1** (ya quitado del código; está en el historial de git, commit b4c71ff) razonaba con
pares de observaciones: si dos afirmaciones sobre la misma persona están más lejos en el mapa
que los intervalos que hay entre ellas, una es falsa. Nunca construía una historia.

El **v2** busca una **noche completa** que cumpla todas las reglas a la vez. Cada dato
desconocido es una variable de CLP(FD) y cada regla de `reglas.pl` es una restricción.

- Un sospechoso **pudo hacerlo** si existe al menos una noche completa en la que mata a la víctima.
- Queda **descartado** si no existe ninguna.

La abducción es la misma que en el v1: se prueba con 0, 1 y 2 mentirosos, y nos quedamos con
el menor número que deja algún culpable posible. Los testimonios de los mentirosos no se usan.

### El culpable como variable

Para cada hipótesis de mentirosos no se crea un modelo por sospechoso, sino uno solo (por cada
hora posible del crimen) con el culpable como **variable** (`culpables_posibles/3`):

- Si la propagación ya falla al crear el modelo, no hay ninguna noche con esos mentirosos y no
  hace falta probar a nadie.
- Si no, el dominio de la variable `Culpable` dice qué sospechosos siguen siendo candidatos. Solo
  para ellos se busca una noche completa: la propagación no basta para asegurar que exista.

En el caso 5 (6 sospechosos, 5 armas, 6 hipótesis, 2 horas) la propagación sola ya lo decide
todo: en las hipótesis falsas el modelo falla y en la buena el dominio del culpable queda en
`{elena}`. El veredicto bajó de 15 s a 0,9 s, con los mismos resultados en todas las hipótesis
de todos los casos (comprobado comparando con el método anterior, sospechoso a sospechoso).

### Modelos reutilizables

Construir el modelo (variables, tablas, restricciones de las reglas) cuesta más que añadirle
unos cuantos hechos. Por eso, cuando hay que hacer muchas comprobaciones sobre la misma base, se
construye **un modelo base por hora del crimen** (`modelos/3`) y cada comprobación le añade sus
hechos dentro de `findall/3` o de `\+ \+`. Al terminar, la vuelta atrás de Prolog deshace lo
añadido (CLP(FD) guarda los cambios de los dominios en el *trail*) y el modelo queda como estaba
para la siguiente.

| Dónde | Base | Lo que añade cada comprobación |
|---|---|---|
| Abducción (`explicaciones_v2`) | reglas + pistas + estado inicial | los testimonios de quienes no mienten en esa hipótesis |
| Motivos (`nucleo/3`) | reglas + pistas + culpable | los hechos que quedan al quitar uno |
| Tablero | todo el caso + culpable | el candidato que se comprueba |

Los modelos base no se construyen con `findall/3`, porque haría copias de las variables con
restricciones. Se usa una recursión normal.

## Variables (instantes 0..8)

| Variable | Dominio | Significado |
|---|---|---|
| `Pos[P,T]` | 1..6 | sala de la persona P en T (también la víctima) |
| `Sala[A,T]` | 1..6 | sala donde está físicamente el arma A |
| `Portador[A,T]` | 0..5 | quién la lleva (0 = nadie, está en el suelo) |
| `Culpable` | sospechosos | quién mata |

Los eventos no son variables: se deducen comparando T con T+1. Si la sala de una persona
cambia, hay un `move`. Si el portador pasa de 0 a i, hay un `take`. Si pasa de i a 0, hay un `drop`.

## Restricciones y regla del Event Calculus de la que salen

| Restricción en CLP(FD) | Regla |
|---|---|
| `tuples_in` con los pares (sala, sala) permitidos: misma sala o conectada | `posible(move)` |
| `element/3`: si `Portador = i`, `Sala[A] = Pos[i]` | llevar un arma |
| Tabla de transiciones del arma `(P0, P1, S0, S1)`: en el suelo no se mueve; coger y dejar no la mueven; si la llevas se mueve contigo; no pasa de mano en mano | `take`, `drop`, inercia de `arma_en` |
| Coger exige estar en la sala del arma | `posible(take)` |
| Suma de booleanos `mueve + coge + deja + mata ≤ 1` por persona e intervalo | una acción por intervalo |
| La víctima no hace nada desde la hora del crimen | `alive` |
| Culpable y víctima en la sala del cuerpo a la hora del crimen; el culpable lleva el arma | `posible(kill)` y pistas |
| `initially/1` fija los valores en T = 0 | estado inicial |
| Testigo que no miente: la persona y el testigo están en esa sala | testimonios |

### Tipos de testimonio

Cada testimonio de un testigo que no miente es una restricción:

| Afirmación | Restricción |
|---|---|
| `at(P, S)` | `Pos[P,T] = S` y `Pos[W,T] = S` |
| `no(at(P, S))` | `Pos[P,T] ≠ S` y `Pos[W,T] = S` |
| `solo(S)` | `Pos[W,T] = S` y `Pos[Q,T] ≠ S` para todos los demás (víctima incluida) |
| `arma_en(A, S)` | `Portador[A,T] = 0`, `Sala[A,T] = S` y `Pos[W,T] = S` |
| `no(arma_en(A, S))` | `Portador[A,T] ≠ 0 ∨ Sala[A,T] ≠ S` y `Pos[W,T] = S` |
| `has(P, A)` | `Portador[A,T] = P` y `Pos[W,T] = Pos[P,T]` |

Si el testigo habla de sí mismo, solo se impone la primera parte. En `verificacion.pl` se
comprueba lo mismo con `holdsAt/2`.

### Hora del crimen como intervalo

La hora del crimen no es una variable de CLP(FD): se crea un modelo para cada instante del
intervalo del forense, igual que se prueba con cada sospechoso. Así el resto del modelo no
cambia. Además, el tablero dice a qué horas pudo ser el crimen. En el caso 4, si quien miente
es Ana, el crimen tuvo que ser a las 22:30.

## Búsqueda: el orden de las variables

La propagación no basta para saber si existe una noche: hay que asignar valor a todas las
variables (`labeling`) hasta encontrar una. El orden de asignación lo decide todo:

| Estrategia | Resultado (caso 1) |
|---|---|
| `labeling([ff], ...)`: primero la variable con menos valores | encontrar la noche de Ana: **más de 10 s** |
| Cronológica: todo el instante 0, luego el 1... | 0,03 s, pero algunas comprobaciones del tablero sobre armas tardan minutos |
| **Primero las armas implicadas, luego las personas implicadas, luego el resto** (la que usamos) | todas las comprobaciones en menos de 0,2 s (caso 1) |

Por qué funciona la última: las personas solo se influyen entre sí a través de las armas. Al
decidir quién lleva un arma, la sala de esa persona queda fijada, y si no puede estar allí se
detecta enseguida. Con las armas fijadas, cada persona es una cadena de restricciones entre
instantes seguidos y se resuelve casi sin volver atrás.

También ayudó **reforzar la propagación de las armas**. Al principio había implicaciones
sueltas, `(Portador #= i) #==> (Sala #= Pos_i)`. Al pasar a `element/3` y a una tabla de
transiciones (`tuples_in`), el tablero del caso 2 pasó de 51 s a 9 s, con el mismo resultado.

## Por qué se descarta a alguien (núcleo de hechos)

Para un sospechoso descartado, `motivo_v2/3` busca un **conjunto mínimo de hechos del caso**
que, junto con las reglas y las pistas, lo hace imposible. Se prueba a quitar cada hecho: si
sin él sigue sin haber noche, sobra. Lo que queda es irreducible: si se quita cualquiera de
esos hechos, ya hay una noche posible. Esta técnica se suele llamar "subconjunto
insatisfacible mínimo" (MUS) por eliminación.

A diferencia del v1, no solo detecta motivos de distancia. También detecta motivos como
"el arma estaba en otra sala y no pudo cogerla a tiempo", o que alguien la tenía.

## Reconstrucción de la noche (tablero)

`tablero_v2/3` da, para cada persona y arma en cada instante, todo lo que es posible en
**alguna** noche compatible con el caso:

1. La propagación ya elimina casi todo lo imposible. Lo que queda son los candidatos.
2. Cada noche encontrada demuestra muchos candidatos a la vez.
3. Para cada candidato aún sin demostrar se busca una noche que lo cumpla.

El modelo de cada hora se construye una sola vez y se reutiliza con todos los candidatos: las
restricciones de un candidato se añaden dentro de `findall/3`, que al terminar las deshace
(vuelta atrás) y se queda con una copia de la noche encontrada. Antes se reconstruía el modelo
en cada comprobación (en el caso 5, 177 comprobaciones).

Si queda una sola opción, es un hecho seguro. Por ejemplo, en el caso 1 Luis tuvo que estar
en el invernadero a las 22:15. Si quedan varias, el caso no permite saber cuál fue.

Para las armas, el tablero solo incluye las que menciona el caso: el arma homicida y las que
aparecen en testimonios. De las demás solo se sabe dónde empezaron, y casi cualquiera pudo
moverlas. Demostrar cada imposibilidad sobre ellas era lo más lento del tablero (hasta 2 s
por casilla) y no aportaba información.

`noche_v2/3` devuelve una de esas noches como `happens/2`. Prefiere las noches "tranquilas":
primero asigna a 0 las acciones, así que nadie hace nada que no sea necesario. En el caso 1
coincide evento por evento con `solucion_01.pl`.

## Pruebas

`swipl -g pruebas -t halt pruebas.pl` ejecuta, para cada caso:

1. `comprobar` con la solución, sin ningún ERROR.
2. El resolutor encuentra el culpable de la solución.
3. **Prueba cruzada:** la noche que reconstruye se pasa a `verificacion.pl` y no puede
   dar ningún ERROR. Así se comprueba que el modelo de CLP(FD) y las reglas del Event
   Calculus dicen lo mismo.

## Comparación con el v1 (para el informe)

Datos medidos cuando el v1 todavía estaba en el código.

| | v1 | v2 |
|---|---|---|
| Qué construye | nada, compara pares de observaciones | noches completas |
| Disponibilidad del arma (otra persona la coge antes) | no la tiene en cuenta | sí |
| Una acción por intervalo (coger y moverse a la vez) | parcial | sí |
| La víctima tiene que estar en la sala del crimen | no | sí |
| Motivo de descarte | distancia | conjunto mínimo de hechos |
| Tipos de testimonio | solo `at` | los seis de la lista cerrada |
| Hora del crimen como intervalo | no | sí, y deduce a qué hora pudo ser |

Resultados y tiempos (segundos; "salida completa" incluye motivos, tablero y noche):

| Caso | v1 | v2 | v2 veredicto | v2 salida completa |
|---|---|---|---|---|
| 1 (sin mentiras) | ana | ana | 0,06 | ~1 |
| 2 (una mentira) | marta | marta | 0,05 | ~2 |
| 3 (testimonios nuevos) | sin solución única | luis | 0,05 | ~2 |
| 4 (mentira + intervalo) | sin solución única | pablo | 0,2 | ~12 |
| 5 (6 sospechosos, 5 armas, mentira + intervalo) | sin solución única | elena | 0,3 | ~18 |

En los casos 3, 4 y 5, el v1 ignora los testimonios que no son `at` (y no entiende la hora como
intervalo), así que no llega a un culpable único. En el caso 4, el v2 no puede saber si miente
Ana o Pablo, pero en las dos hipótesis el culpable es Pablo.

Evolución de los tiempos (segundos) con las mejoras (culpable como variable y modelos
reutilizables); las salidas son idénticas en todos los pasos:

| Caso | veredicto: inicial → culpable variable → modelos base | salida completa: inicial → … → modelos base |
|---|---|---|
| 1 | 0,2 → 0,03 → 0,06 | ~7 → ~3 → ~1 |
| 2 | 0,7 → 0,2 → 0,05 | ~11 → ~5 → ~2 |
| 3 | 0,2 → 0,03 → 0,05 | ~7 → ~2 → ~2 |
| 4 | 2,4 → 0,5 → 0,2 | ~44 → ~42 → ~12 |
| 5 | 15 → 0,9 → 0,3 | ~166 → ~103 → ~18 |

## Limitaciones conocidas

- La salida completa de los casos grandes tarda unos segundos (caso 4: ~12 s; caso 5: ~18 s).
  Casi todo se va en los motivos de descarte: cada núcleo por eliminación hace una comprobación
  por hecho del caso. En la interfaz conviene mostrar primero el veredicto y calcular motivos y
  tablero cuando se pidan. Si hiciera falta, QuickXplain (Junker, 2004) encuentra el mismo tipo
  de núcleo con menos comprobaciones.
- El núcleo de hechos es *un* motivo mínimo, no el único. Si dos testimonios dicen lo mismo,
  aparece solo uno de ellos.
- Si la víctima lleva un arma cuando la matan, el arma se queda con ella (los muertos no
  pueden dejar armas; en `reglas.pl` se añadió `alive` a `posible(drop)`).

## Nota técnica: lambdas de `library(yall)`

En `[X]>>memberchk(X, Lista)`, `Lista` se copia como una variable nueva salvo que se declare
con `\` o `/`. Por eso `memberchk` siempre tenía éxito. Este fallo hizo que una versión
intermedia tardara minutos. En el código no usamos lambdas.
