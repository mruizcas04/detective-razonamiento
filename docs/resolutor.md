# Resolutor

Fichero: `kb/resolutor.pl`. Desde la consola: `swipl cargar.pl` y `?- resolver('cases/caso_01.pl').`

El resolutor recibe un caso (reparto, estado inicial, testimonios y pistas) y, sin ver la
solución, deduce **quién mató y con qué arma**, cuántos testigos mienten y por qué descarta a
cada sospechoso y a cada arma.

## La regla que lo hace sencillo

Además de las reglas del Event Calculus de `reglas.pl` (una acción por intervalo, moverse solo
a una sala vecina, coger un arma en la sala donde está...), el juego tiene una convención:

> **Solo el culpable toca un arma.** La coge en su sala (esa es su acción de ese intervalo, así
> que no se mueve), se la queda y mata con ella en otro intervalo (tampoco se mueve). Las demás
> armas no se mueven en toda la noche. La víctima, una vez muerta, no se mueve.

Con esta regla, **cada hecho habla de una sola persona en un solo instante**:

| Hecho | Condición |
|---|---|
| `initially(at(P, S))` | `P` está en `S` en el instante 0 |
| `testimonio(W, at(P, S), T)` | `P` está en `S` en `T` (y `W` también) |
| `testimonio(W, no(at(P, S)), T)` | `P` no está en `S` en `T` (y `W` está en `S`) |
| `testimonio(W, solo(S), T)` | `W` está en `S` en `T` y ninguna otra persona está en `S` |
| `testimonio(W, arma_en(A, S), T)` | `W` está en `S` en `T`, y el arma `A` sigue en su sala en `T` |

El último tipo es el único que habla de armas. Si `A` no es el arma del crimen, solo puede ser
cierto si `S` es su sala inicial (no se mueve). Si es el arma del crimen, dice que el culpable
todavía no la había cogido en `T`.

Una **hipótesis** es (culpable `C`, arma `A`, hora del crimen `Tc`, instante en que la coge `Tt`).
Añade condiciones solo a dos personas:

- `C` está en la sala del arma en `Tt` y `Tt+1`, y en la sala del crimen en `Tc` y `Tc+1`;
- la víctima está en la sala del crimen desde `Tc` hasta el final.

Como ninguna condición une a dos personas, **cada persona se razona por separado**.

## Recorridos de una persona

Para una persona, las condiciones dan, en cada instante, la lista de salas permitidas
(`dominios/3`). La pregunta es si existe un **recorrido** por el mapa que pase por salas
permitidas en todos los instantes, sabiendo que en cada intervalo solo se puede quedar o pasar a
una sala vecina.

Se responde hacia delante, sin búsqueda (`adelante/2`):

```
F[0] = salas permitidas en 0
F[t] = (salas de F[t-1] y sus vecinas) ∩ salas permitidas en t
```

Si algún `F[t]` queda vacío, no hay recorrido. Si no, lo hay. Es exacto, porque cada paso solo
depende del anterior (una cadena). Lo mismo hacia atrás (`atras/2`) da desde qué salas se puede
seguir hasta el final. La intersección de las dos (`posibles/2`) son las salas por las que pasa
**algún** recorrido completo: es lo que dibuja el tablero.

Para el culpable, la misma idea dice en qué instantes `Tt` pudo coger el arma: tiene que poder
llegar a la sala del arma en `Tt` (`F[Tt]`) y poder seguir desde allí en `Tt+1` (`B[Tt+1]`), y
nadie puede haber visto el arma en el suelo después de `Tt` (`culpable_posible/6`).

## Abducción: la explicación más sencilla

Los testimonios pueden ser mentira. Se prueba con 0, 1 y 2 mentirosos (`max_mentiras/1`) y nos
quedamos con el menor número que deja algún par (culpable, arma) posible. Los testimonios de los
mentirosos de cada hipótesis no se usan. `explicaciones/1` devuelve todas las explicaciones con
ese número mínimo, como `expl(Mentirosos, Culpable, Arma)`. El caso tiene solución única si
todas dan el mismo par (`solucion_unica/3`). Puede haber varias explicaciones con el mismo
culpable: en el caso 4 puede mentir Ana o Pablo, pero en las dos fue Pablo con el candelabro.

## Por qué se descarta algo (núcleo de hechos)

`motivo(Ms, Cond, Hechos)` busca un **conjunto mínimo de hechos** que, con las reglas y las
pistas, hace imposible `Cond`: `culpable(P)` (P no pudo ser), `arma(A)` (no pudo ser con `A`) o
`alguna` (no hay ninguna noche: sirve para explicar por qué alguien miente). Se prueba a quitar
cada hecho: si sin él sigue siendo imposible, sobra. Lo que queda es irreducible (MUS, subconjunto
insatisfacible mínimo, por eliminación).

Ejemplos del caso 3:

- Marta: «a las 22:30 estaba en la cocina y no había nadie más». No pudo estar en el invernadero.
- El candelabro: Marta lo vio en el comedor a las 21:45, a las 22:00 Luis estaba en la cocina, y
  Ana y Pablo estaban en otras salas a las 22:30. Nadie pudo cogerlo a tiempo.
- El abrecartas: está en la biblioteca, demasiado lejos para Luis, el único que pudo llegar
  al invernadero.

## Tablero y noche

- `tablero(Ms, C, A, T)`: para cada persona y cada instante, las salas posibles (juntando todas
  las horas del crimen y todos los momentos de coger el arma que son posibles). Para cada arma,
  si está en su sala o la lleva el culpable. También da las horas a las que pudo ser el crimen.
- `noche(Ms, C, A, Eventos)`: una noche concreta como lista de `happens/2`. Cada persona sigue
  un recorrido que se queda quieto siempre que puede (`recorrido/3`), y se añaden el `take` y
  el `kill`.

El generador usa las mismas piezas: `recorrido/3` con probabilidad de quedarse (0,6) inventa la
historia real, persona a persona.

## Pruebas

`swipl -g pruebas -t halt pruebas.pl` ejecuta, para cada caso:

1. `comprobar` con la solución, sin ningún ERROR.
2. El resolutor encuentra el culpable y el arma de la solución.
3. **Prueba cruzada:** la noche que reconstruye se pasa a `verificacion.pl` y no puede dar ningún
   ERROR. Así se comprueba que los recorridos del resolutor y las reglas del Event Calculus dicen
   lo mismo.

## Versiones (para el informe)

Las versiones anteriores están en el historial de git.

| | v1 (commit b4c71ff) | v2, CLP(FD) (commit 7a06683) | actual |
|---|---|---|---|
| Idea | distancias entre pares de observaciones | modelo de restricciones de la noche entera | recorridos posibles de cada persona |
| Armas | sin disponibilidad | cualquiera puede cogerlas, dejarlas y pasarlas | solo el culpable coge una |
| Qué descubre | culpable | culpable | culpable **y arma** |
| Tipos de testimonio | `at` | 6 (también `no(arma_en)` y `has`) | 4 |
| Búsqueda | no | sí (`labeling`; el orden de las variables era crítico) | no |
| Líneas | 223 | 812 | 435 |
| Caso 5, salida completa (veredicto, motivos, tablero y noche) | — | ~18 s | ~0,1 s |

Por qué v2 necesitaba CLP(FD): si cualquiera puede mover armas, un arma une a todas las personas
que la tocan (dónde está depende de quién la lleva, y quién la lleva de dónde está cada uno). El
problema deja de separarse por personas y hace falta buscar. Al restringir las armas al culpable,
ese acoplamiento desaparece y cada persona vuelve a ser una cadena que se resuelve hacia delante.

## Limitaciones conocidas

- El núcleo de hechos es *un* motivo mínimo, no el único. Si dos testimonios dicen lo mismo,
  aparece solo uno de ellos.
- La regla de las armas es una convención del juego: no se pueden representar historias en las
  que un inocente mueve un arma (por ejemplo, para incriminar a otro).
