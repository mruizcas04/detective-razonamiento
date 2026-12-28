:- encoding(utf8).
% =====================================================================
%  RESOLUTOR
%  Deduce el culpable y el arma a partir del caso, SIN ver la solución.
%
%  Reglas que usa (las del Event Calculus de reglas.pl más una
%  convención del juego):
%    - en cada instante cada persona está en una sala; en un intervalo
%      solo puede quedarse o pasar a una sala conectada;
%    - el culpable coge el arma del crimen allí donde esté (su acción de
%      ese intervalo, sin moverse), se la queda y mata con ella en otro
%      intervalo (tampoco se mueve);
%    - un inocente puede mover como mucho UN arma: la coge en su sala y la
%      deja en otra (cada una es su acción de ese intervalo). Cada arma la
%      mueve como mucho un inocente. También puede mover el arma del
%      crimen antes de que la coja el culpable;
%    - la víctima, muerta, ya no se mueve, y no toca armas.
%
%  Idea: con esa convención, cada hecho habla de UNA persona en UN
%  instante ("Ana estaba en la cocina a las 22:00", "Luis no estaba en el
%  salón"). Fijada una hipótesis (culpable, arma, hora del crimen), cada
%  persona se razona por separado: ¿hay un recorrido por el mapa que pase
%  por salas permitidas en todos los instantes? Se calcula hacia delante
%  (adelante/2), sin búsqueda. Mover un arma solo añade condiciones a
%  quien la mueve, así que sigue sin haber búsqueda: dónde pudo dejar
%  cada inocente cada arma se calcula con una pasada hacia delante
%  (soltadas/5) y solo queda elegir quién movió qué (un emparejamiento
%  pequeño).
%  (Versiones anteriores, en el historial de git: el v1 comparaba
%  distancias entre pares de observaciones; el v2 usaba CLP(FD) porque
%  los inocentes también podían mover armas, y eso unía a todas las
%  personas en un solo problema.)
%
%  Abducción: se busca el menor número de mentirosos que deja algún par
%  (culpable, arma) posible. Los testimonios de los mentirosos no se usan.
%
%  Uso (con cargar.pl):  ?- resolver('cases/caso_01.pl').
% =====================================================================

:- module(resolutor,
          [ resolver/0,
            explicaciones/1,
            solucion_unica/3,
            motivo/3,
            tablero/4,
            noche/4
          ]).

:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(ordsets)).
:- use_module(library(aggregate)).
:- use_module(library(random)).
:- use_module(library(solution_sequences)).

% Máximo de mentirosos que se consideran (limita la búsqueda)
max_mentiras(2).

% ---------------------------------------------------------------------
%  1. El caso
% ---------------------------------------------------------------------
% Los hechos del escenario y del caso (sala/1, testimonio/3, ...) están
% en el módulo user.
ultimo_instante(TMax) :- aggregate_all(max(T), instante(T), TMax).

salas(Ss) :- findall(S, sala(S), Ss0), sort(Ss0, Ss).

sala_arma(A, S) :- initially(arma_en(A, S)).

% crimen(-Victima, -Sala, -InstanteCuerpo): dónde y cuándo aparece el cuerpo
crimen(V, S, Tb) :- pista(cuerpo(V, S, Tb)).

% horas_crimen(-Ts): instantes en los que pudo ocurrir el crimen según el
% forense: una hora exacta, hora_crimen(T), o un intervalo,
% hora_crimen(T1, T2). Solo los anteriores al cuerpo y al último instante.
horas_crimen(Ts) :-
    crimen(_, _, Tb),
    ultimo_instante(TMax),
    (   pista(hora_crimen(T1, T2)) -> true
    ;   pista(hora_crimen(T1)) -> T2 = T1
    ),
    findall(T, ( between(T1, T2, T), T < Tb, T < TMax ), Ts).

% Armas posibles: la que dice el forense o, si no lo dice, cualquiera
armas_posibles(As) :-
    (   pista(arma_homicida(A)) -> As = [A] ; findall(A, arma(A), As) ).

% hechos(+Ms, -Hechos): lo que se cree si los mentirosos son Ms: dónde
% estaba cada uno al empezar y los testimonios de los demás. Las pistas
% no están aquí: son fiables y siempre se cumplen.
hechos(Ms, Hechos) :-
    findall(ini_pos(P, S), initially(at(P, S)), H1),
    findall(testimonio(W, F, T), ( testimonio(W, F, T), \+ memberchk(W, Ms) ), H2),
    append(H1, H2, Hechos).

% ---------------------------------------------------------------------
%  2. Lo que exige cada hecho y cada hipótesis
% ---------------------------------------------------------------------
%   en(P, T, S)      P está en la sala S en el instante T
%   fuera(P, T, S)   P no está en S en T
%   arma(A, T, S)    el arma A está en el suelo de S en T
condiciones(ini_pos(P, S), [en(P, 0, S)]).
condiciones(testimonio(W, at(P, S), T), [en(P, T, S)|Cs]) :-
    testigo_en(W, P, T, S, Cs).
condiciones(testimonio(W, no(at(P, S)), T), [fuera(P, T, S)|Cs]) :-
    testigo_en(W, P, T, S, Cs).
condiciones(testimonio(W, solo(S), T), [en(W, T, S)|Cs]) :-
    findall(fuera(Q, T, S), ( persona(Q), Q \== W ), Cs).     % ni el cuerpo
condiciones(testimonio(W, arma_en(A, S), T), [en(W, T, S), arma(A, T, S)]).

% Si el testigo habla de otra persona, él también estaba en esa sala
testigo_en(W, P, _, _, []) :- W == P, !.
testigo_en(W, _, T, S, [en(W, T, S)]).

de_arma(arma(_, _, _)).

% condiciones_personas(+Hechos, -Pos): solo las condiciones sobre personas
condiciones_personas(Hechos, Pos) :-
    maplist(condiciones, Hechos, Css),
    append(Css, Cs),
    exclude(de_arma, Cs, Pos).

% La víctima está en la sala del crimen desde la hora del crimen Tc y ya
% no se mueve.
condiciones_victima(Tc, CV) :-
    crimen(V, SC, _),
    ultimo_instante(TMax),
    findall(en(V, T, SC), between(Tc, TMax, T), CV).

% El culpable C está en la sala del crimen en Tc y en Tc+1: matar es su
% acción de ese intervalo y no se mueve.
condiciones_crimen(C, Tc, [en(C, Tc, SC), en(C, Tc1, SC)|CV]) :-
    crimen(_, SC, _),
    Tc1 is Tc + 1,
    condiciones_victima(Tc, CV).

% Hipótesis completa: además, C coge el arma A en Tt en la sala ST donde
% está entonces (y no se mueve en ese intervalo). Sin ST, la sala inicial
% del arma.
condiciones_hipotesis(C, A, Tc, Tt, CH) :-
    sala_arma(A, SA),
    condiciones_hipotesis(C, Tc, Tt, SA, CH).

condiciones_hipotesis(C, Tc, Tt, ST, [en(C, Tt, ST), en(C, Tt1, ST)|CC]) :-
    Tt1 is Tt + 1,
    condiciones_crimen(C, Tc, CC).

% Un inocente P mueve el arma X: la coge en S0 en T1 y la deja en S2 en T2
% (en S0 en T1 y T1+1, en S2 en T2 y T2+1).
condiciones_mov(mov(P, _, S0, T1, S2, T2),
                [en(P, T1, S0), en(P, T11, S0), en(P, T2, S2), en(P, T21, S2)]) :-
    T11 is T1 + 1,
    T21 is T2 + 1.

condiciones_movs(Movs, Cs) :-
    maplist(condiciones_mov, Movs, Css),
    append(Css, Cs).

% ---------------------------------------------------------------------
%  3. Recorridos de una persona
% ---------------------------------------------------------------------
% dominios(+P, +Conds, -Ds): para cada instante, la lista ordenada de
% salas donde P puede estar según las condiciones.
dominios(P, Conds, Ds) :-
    ultimo_instante(TMax),
    salas(Todas),
    include(sobre(P), Conds, Mias),
    findall(D, ( between(0, TMax, T), permitidas(Mias, T, Todas, D) ), Ds).

sobre(P, Cond) :- arg(1, Cond, Q), Q == P.

permitidas(Mias, T, Todas, D) :-
    findall(S, member(en(_, T, S), Mias), En0), sort(En0, En),
    (   En == [] -> D0 = Todas
    ;   En = [_] -> D0 = En
    ;   D0 = []                             % en dos salas a la vez
    ),
    findall(S, member(fuera(_, T, S), Mias), Fuera0), sort(Fuera0, Fuera),
    ord_subtract(D0, Fuera, D).

% adelante(+Ds, -Fs): Fs[t] son las salas a las que la persona puede
% haber llegado en t cumpliendo todo lo anterior. Falla si un instante se
% queda sin salas: entonces no hay ningún recorrido posible.
adelante([D0|Ds], [D0|Fs]) :-
    D0 \== [],
    adelante(D0, Ds, Fs).

adelante(_, [], []).
adelante(F, [D|Ds], [F1|Fs]) :-
    un_paso(F, V),
    ord_intersection(V, D, F1),
    F1 \== [],
    adelante(F1, Ds, Fs).

% atras(+Ds, -Bs): lo mismo desde el final (desde Bs[t] se puede seguir
% hasta las 23:00). Las puertas van en los dos sentidos, así que es
% adelante/2 con los instantes al revés.
atras(Ds, Bs) :-
    reverse(Ds, R),
    adelante(R, BR),
    reverse(BR, Bs).

% Salas donde se puede estar un instante después: quedarse o cruzar una puerta
un_paso(F, V) :-
    findall(X, ( member(S, F), ( X = S ; conectada(S, X) ) ), V0),
    sort(V0, V).

% posibles(+Ds, -Ps): Ps[t] son las salas por las que pasa ALGÚN
% recorrido completo (se puede llegar y se puede seguir).
posibles(Ds, Ps) :-
    adelante(Ds, Fs),
    atras(Ds, Bs),
    maplist(ord_intersection, Fs, Bs, Ps).

hay_recorrido(P, Conds) :-
    dominios(P, Conds, Ds),
    adelante(Ds, _).

% recorrido(+Ds, +Azar, -Salas): un recorrido concreto. Siempre elige una
% sala desde la que se puede seguir (de atras/2), así que nunca se queda
% atascado. Azar = no: se queda quieto siempre que puede (para enseñar
% una noche sin movimientos de más). Azar = P (número): se queda quieto
% con probabilidad P y si no elige al azar (para el generador).
recorrido(Ds, Azar, [S0|Ss]) :-
    atras(Ds, [B0|Bs]),
    elegir(Azar, B0, S0),
    seguir(Azar, S0, Bs, Ss).

seguir(_, _, [], []).
seguir(Azar, S, [B|Bs], [S1|Ss]) :-
    un_paso([S], V),
    ord_intersection(V, B, Opciones),
    (   ord_memberchk(S, Opciones), quedarse(Azar)
    ->  S1 = S
    ;   elegir(Azar, Opciones, S1)
    ),
    seguir(Azar, S1, Bs, Ss).

quedarse(no).
quedarse(P) :- number(P), random(R), R < P.

elegir(no, [S|_], S).
elegir(P, Ss, S) :- number(P), random_member(S, Ss).

% ---------------------------------------------------------------------
%  4. ¿Es posible una hipótesis?
% ---------------------------------------------------------------------
% contexto(+Hechos, -ctx(Pos, Obs)): las condiciones sobre personas y lo
% que se vio de cada arma (Obs: Arma-[T-Sala, ...], en orden de tiempo).
% Falla si alguna persona no tiene ningún recorrido.
contexto(Hechos, ctx(Pos, Obs)) :-
    maplist(condiciones, Hechos, Css),
    append(Css, Cs),
    partition(de_arma, Cs, CsArmas, Pos),
    findall(X-Os, ( arma(X),
                    findall(T-S, member(arma(X, T, S), CsArmas), Os0),
                    msort(Os0, Os) ),
            Obs),
    forall(persona(P), hay_recorrido(P, Pos)).

% estado_obs(+X, +Os, -E): lo que dicen las observaciones del arma X.
%   quieta(M)            todas en su sala inicial (M: la última vez que se vio)
%   movida(S2, A0, B, M2) la vieron en su sala hasta A0 y en otra sala S2
%                        desde B hasta M2: alguien la llevó de una a otra
% Falla si no se explica con un solo movimiento (vista en dos salas que
% no son la suya, o en su sala después de verla en otra).
estado_obs(X, Os, E) :-
    sala_arma(X, S0),
    partition(vista_en(S0), Os, En0, Fuera),
    pairs_keys(En0, T0s),
    max_list([0|T0s], A0),
    (   Fuera == []
    ->  E = quieta(A0)
    ;   pairs_values(Fuera, Ss), sort(Ss, [S2]),
        pairs_keys(Fuera, T2s), min_list(T2s, B), max_list(T2s, M2),
        A0 < B,
        E = movida(S2, A0, B, M2)
    ).

% Sin lambdas de yall: con goal expansion (p. ej. al cargar desde Python)
% una variable externa no declarada, como S0, se copiaria y quedaria libre.
vista_en(S0, _-S) :- S == S0.

desde(quieta(M), M).
desde(movida(_, A0, _, _), A0).

% posible(+Hechos, ?C, ?A): existe una noche que cumple los hechos en la
% que C mata con el arma A.
posible(Hechos, C, A) :-
    contexto(Hechos, Ctx),
    Cache = cache([]),
    crimen(V, _, _),
    horas_crimen(Horas),
    member(Tc, Horas),
    culpable_y_victima(Ctx, V, Tc, C, FB),
    armas_posibles(As),
    member(A, As),
    once(armas_ok(Ctx, Cache, C, A, Tc, FB)).

% culpable_y_victima(+Ctx, +V, +Tc, ?C, -Fs-Bs): la víctima tiene recorrido
% si muere en Tc, y C puede estar en la sala del crimen en Tc y Tc+1. Fs y
% Bs: dónde puede estar C (hacia delante y hacia atrás) con eso.
culpable_y_victima(ctx(Pos, _), V, Tc, C, Fs-Bs) :-
    condiciones_victima(Tc, CV),
    append(CV, Pos, PosV),
    hay_recorrido(V, PosV),
    sospechoso(C),
    condiciones_crimen(C, Tc, CC),
    append(CC, Pos, PosC),
    dominios(C, PosC, Ds),
    adelante(Ds, Fs),
    atras(Ds, Bs).

% armas_ok(+Ctx, +Cache, +C, +A, +Tc, +FB): las armas cuadran con la
% hipótesis. Las que no son la del crimen y se vieron fuera de su sala
% necesitan un inocente que las moviera; el arma del crimen la coge C,
% en su sala inicial o donde la dejó un inocente.
armas_ok(Ctx, Cache, C, A, Tc, FB) :-
    Ctx = ctx(_, Obs),
    necesarias(Obs, A, Nec),
    libres(C, Libres),
    memberchk(A-OsA, Obs),
    estado_obs(A, OsA, EA),
    (   EA = quieta(M),                          % la coge en su sala
        sala_arma(A, S0),
        toma_posible(FB, S0, M, Tc, _),
        asignar(Ctx, Cache, Nec, Libres, _)
    ;   select(PA, Libres, Libres1),             % un inocente se la acercó
        movida_al_culpable(Ctx, Cache, PA, A, EA, FB, Tc, _, _),
        asignar(Ctx, Cache, Nec, Libres1, _)
    ),
    !.

% Los sospechosos que pueden mover armas: todos menos el culpable
libres(C, Libres) :-
    findall(P, ( sospechoso(P), P \== C ), Libres).

% necesarias(+Obs, +A, -Nec): armas (que no son A) vistas fuera de su
% sala: X-movida(...). Falla si alguna es imposible.
necesarias(Obs, A, Nec) :-
    findall(X-E, ( member(X-Os, Obs), X \== A,
                   (   estado_obs(X, Os, E0) -> E = E0 ; E = imposible ) ),
            Es),
    \+ memberchk(_-imposible, Es),
    include(hay_que_mover, Es, Nec).

hay_que_mover(_-movida(_, _, _, _)).

% toma_posible(+Fs-Bs, +S, +M, +Tc, -Tt): C puede coger en S el arma en Tt
% (después de la última vez que se vio en el suelo, M, y antes del crimen):
% está en S en Tt y puede seguir desde S en Tt+1.
toma_posible(Fs-Bs, S, M, Tc, Tt) :-
    TUlt is Tc - 1,
    between(M, TUlt, Tt),
    nth0(Tt, Fs, F), ord_memberchk(S, F),
    T1 is Tt + 1,
    nth0(T1, Bs, B), ord_memberchk(S, B).

% movida_al_culpable(...): el inocente PA mueve el arma del crimen A a una
% sala S2 en T2 y C la coge allí en Tt (después de T2 y de la última vez
% que se vio en S2).
movida_al_culpable(Ctx, Cache, PA, A, EA, FB, Tc, S2, Tt) :-
    soltadas(Ctx, Cache, PA, A, Drops),
    member(S2-T2, Drops),
    (   EA = movida(S2F, _, B, M2) -> S2 == S2F, T2 < B ; M2 = 0 ),
    TMin is max(T2 + 1, M2),
    toma_posible(FB, S2, TMin, Tc, Tt),
    !.

% asignar(+Ctx, +Cache, +Nec, +Libres, -Asig): un inocente distinto para
% cada arma que hay que mover, que pudo dejarla donde se vio a tiempo.
asignar(_, _, [], _, []).
asignar(Ctx, Cache, [X-movida(S2, _, B, _)|Xs], Libres, [X-P|Ps]) :-
    select(P, Libres, Libres1),
    soltadas(Ctx, Cache, P, X, Drops),
    once(( member(S2-T2, Drops), T2 < B )),
    asignar(Ctx, Cache, Xs, Libres1, Ps).

% soltadas(+Ctx, +Cache, +P, +X, -Drops): dónde y cuándo pudo P dejar el
% arma X (S2-T2), cogiéndola en su sala después de la última vez que se
% vio allí. Se guarda en Cache: no depende de la hipótesis.
soltadas(Ctx, Cache, P, X, Drops) :-
    arg(1, Cache, L),
    (   memberchk(P-X-D0, L)
    ->  Drops = D0
    ;   Ctx = ctx(Pos, Obs),
        memberchk(X-Os, Obs),
        (   estado_obs(X, Os, E) -> desde(E, A0) ; A0 = 0 ),
        calcular_soltadas(Pos, P, X, A0, Drops),
        nb_setarg(1, Cache, [P-X-Drops|L])
    ).

% calcular_soltadas(+Pos, +P, +X, +A0, -Drops): una pasada hacia delante
% con dos fases: sin el arma (Fs, lo normal) y llevándola (Hs). P la coge
% en su sala S0 en T1 >= A0 (está en S0 en T1 y T1+1), la lleva, y la deja
% en S2 en T2 (en S2 en T2 y T2+1) si desde ahí puede seguir hasta el
% final (Bs).
calcular_soltadas(Pos, P, X, A0, Drops) :-
    sala_arma(X, S0),
    dominios(P, Pos, Ds),
    adelante(Ds, Fs),
    atras(Ds, Bs),
    llevando(Ds, Fs, S0, A0, Hs),
    ultimo_instante(TMax),
    findall(S2-T2, ( nth0(T2, Hs, H), T2 < TMax,
                     member(S2, H), S2 \== S0,
                     T21 is T2 + 1, nth0(T21, Bs, B), ord_memberchk(S2, B) ),
            Drops).

% Hs[t]: salas donde P puede estar en t llevando el arma: o acaba de
% cogerla (en S0, la cogió en t-1) o la lleva desde antes y se ha movido.
llevando([_|Ds], [F0|Fs], S0, A0, [[]|Hs]) :-
    llevando(Ds, Fs, F0, [], 1, S0, A0, Hs).

llevando([], _, _, _, _, _, _, []).
llevando([D|Ds], Fs, FAnt, HAnt, T, S0, A0, [H|Hs]) :-
    un_paso(HAnt, V),
    ord_intersection(V, D, H1),
    TAnt is T - 1,
    (   TAnt >= A0, ord_memberchk(S0, FAnt), ord_memberchk(S0, D)
    ->  ord_add_element(H1, S0, H)
    ;   H = H1
    ),
    T1 is T + 1,
    (   Fs = [F|Fs1] -> true ; F = [], Fs1 = [] ),
    llevando(Ds, Fs1, F, H, T1, S0, A0, Hs).

% ---------------------------------------------------------------------
%  5. Abducción: la explicación más sencilla
% ---------------------------------------------------------------------
testigos(Ws) :-
    (   setof(W, F^T^testimonio(W, F, T), Ws) -> true ; Ws = [] ).

% combinacion(+K, +Lista, -Subconjunto): subconjuntos de tamaño K
combinacion(0, _, []) :- !.
combinacion(K, [X|Xs], [X|Ys]) :- K1 is K - 1, combinacion(K1, Xs, Ys).
combinacion(K, [_|Xs], Ys) :- K > 0, combinacion(K, Xs, Ys).

% explicaciones(-Es): lista de expl(Mentirosos, Culpable, Arma) con el
% menor número de mentirosos posible. Vacía si no hay ninguna con
% max_mentiras/1 mentirosos o menos.
explicaciones(Es) :-
    testigos(Ws),
    max_mentiras(Max),
    between(0, Max, K),
    findall(expl(Ms, C, A),
            ( combinacion(K, Ws, Ms),
              hechos(Ms, Hs),
              distinct(C-A, posible(Hs, C, A)) ),
            Es),
    Es \== [],
    !.
explicaciones([]).

% solucion_unica(-C, -A, -Ms): el caso tiene un único par (culpable,
% arma) posible; Ms es una explicación con el menor número de mentirosos.
solucion_unica(C, A, Ms) :-
    explicaciones(Es),
    findall(C1-A1, member(expl(_, C1, A1), Es), Pares),
    sort(Pares, [C-A]),
    memberchk(expl(Ms, C, A), Es).

% ---------------------------------------------------------------------
%  6. Por qué se descarta algo: núcleo de hechos incompatibles
% ---------------------------------------------------------------------
% motivo(+Ms, +Cond, -Nucleo): si los mentirosos son Ms, ninguna noche
% cumple Cond: culpable(P) (P no pudo ser), arma(A) (no pudo ser con A)
% o alguna (no hay ninguna noche). Nucleo es un conjunto mínimo de
% hechos que, con las reglas y las pistas, ya lo impide. Falla si sí hay
% noche.
motivo(Ms, Cond, Nucleo) :-
    hechos(Ms, Hs),
    nucleo(Hs, Cond, Nucleo).

% Se prueba a quitar cada hecho: si sin él sigue sin haber noche, sobra.
% Los que quedan son todos necesarios.
nucleo(Hechos, Cond, Nucleo) :-
    \+ hay_noche(Hechos, Cond),
    nucleo(Hechos, [], Cond, Nucleo).

nucleo([], Necesarios, _, Necesarios).
nucleo([H|Hs], Necesarios, Cond, Nucleo) :-
    append(Necesarios, Hs, SinH),
    (   \+ hay_noche(SinH, Cond)
    ->  nucleo(Hs, Necesarios, Cond, Nucleo)
    ;   append(Necesarios, [H], Necesarios1),
        nucleo(Hs, Necesarios1, Cond, Nucleo)
    ).

hay_noche(Hs, culpable(C)) :- once(posible(Hs, C, _)).
hay_noche(Hs, arma(A))     :- once(posible(Hs, _, A)).
hay_noche(Hs, alguna)      :- once(posible(Hs, _, _)).

% ---------------------------------------------------------------------
%  7. Reconstrucción de la noche
% ---------------------------------------------------------------------
% opcion(+Hechos, +C, +A, -Tc, -op(Tt, ST, Movs)): una forma concreta en
% que pudo pasar: hora del crimen Tc; C coge A en Tt en la sala ST; Movs
% son los movimientos de armas de los inocentes (mov(P, X, S0, T1, S2, T2)).
% Primero las opciones con el arma del crimen sin mover.
opcion(Hechos, C, A, Tc, op(Tt, ST, Movs)) :-
    contexto(Hechos, Ctx),
    Ctx = ctx(Pos, Obs),
    Cache = cache([]),
    crimen(V, _, _),
    horas_crimen(Horas),
    member(Tc, Horas),
    culpable_y_victima(Ctx, V, Tc, C, FB),
    necesarias(Obs, A, Nec),
    libres(C, Libres),
    memberchk(A-OsA, Obs),
    estado_obs(A, OsA, EA),
    (   EA = quieta(M),
        sala_arma(A, ST),
        toma_posible(FB, ST, M, Tc, Tt),
        asignar_concreto(Ctx, Cache, Nec, Libres, Movs)
    ;   select(PA, Libres, Libres1),
        soltadas(Ctx, Cache, PA, A, Drops),
        member(ST-T2, Drops),
        (   EA = movida(S2F, _, B, M2) -> ST == S2F, T2 < B ; M2 = 0 ),
        TMin is max(T2 + 1, M2),
        toma_posible(FB, ST, TMin, Tc, Tt),
        desde(EA, A0),
        mov_concreto(Pos, PA, A, A0, ST, T2, MovA),
        asignar_concreto(Ctx, Cache, Nec, Libres1, Movs0),
        Movs = [MovA|Movs0]
    ).

asignar_concreto(_, _, [], _, []).
asignar_concreto(Ctx, Cache, [X-movida(S2, A0, B, _)|Xs], Libres, [Mov|Movs]) :-
    select(P, Libres, Libres1),
    soltadas(Ctx, Cache, P, X, Drops),
    member(S2-T2, Drops), T2 < B,
    Ctx = ctx(Pos, _),
    mov_concreto(Pos, P, X, A0, S2, T2, Mov),
    asignar_concreto(Ctx, Cache, Xs, Libres1, Movs).

% mov_concreto(+Pos, +P, +X, +A0, +S2, +T2, -Mov): cuándo la cogió (T1):
% el primer instante con el que P tiene recorrido.
mov_concreto(Pos, P, X, A0, S2, T2, Mov) :-
    sala_arma(X, S0),
    TUlt is T2 - 2,
    between(A0, TUlt, T1),
    Mov = mov(P, X, S0, T1, S2, T2),
    condiciones_mov(Mov, CM),
    append(CM, Pos, Pos1),
    hay_recorrido(P, Pos1),
    !.

% tablero(+Ms, +C, +A, -tablero(FilasP, FilasA, Horas)): con mentirosos
% Ms, culpable C y arma A, lo que es posible en ALGUNA noche compatible
% con el caso:
%   FilasP: Persona-[T-Salas, ...]   salas donde pudo estar en T
%   FilasA: Arma-[T-Estados, ...]    estados: sala(S) o lleva(P)
%   Horas:  instantes en los que pudo ocurrir el crimen
% Se juntan las opciones (hora del crimen, cuándo y dónde se cogió el
% arma, quién movió cada arma); como mucho max_opciones/1.
max_opciones(300).

tablero(Ms, C, A, tablero(FilasP, FilasA, Horas)) :-
    hechos(Ms, Hs),
    max_opciones(N),
    findall(Tc-Op, limit(N, opcion(Hs, C, A, Tc, Op)), Opciones),
    Opciones \== [],
    pairs_keys(Opciones, Horas0),
    sort(Horas0, Horas),
    condiciones_personas(Hs, Pos),
    findall(P-Fila, ( persona(P), fila_persona(P, C, Pos, Opciones, Fila) ), FilasP),
    findall(X-Fila, ( arma(X), fila_arma(X, C, A, Opciones, Fila) ), FilasA).

% A P solo le afecta su parte de cada opción (dominios/3 solo mira las
% condiciones sobre P): se agrupan las opciones por esa parte y cada grupo
% se calcula una vez.
fila_persona(P, C, Pos, Opciones, Fila) :-
    findall(K, ( member(Tc-Op, Opciones), clave_persona(P, C, Tc, Op, K) ), Ks0),
    sort(Ks0, Ks),
    findall(Ps, ( member(K, Ks),
                  condiciones_clave(K, C, CK),
                  append(CK, Pos, Pos1),
                  dominios(P, Pos1, Ds),
                  posibles(Ds, Ps) ),
            [L|Ls]),
    foldl(unir_instantes, Ls, L, U),
    findall(T-Ss, nth0(T, U, Ss), Fila).

unir_instantes(L, Acc, U) :- maplist(ord_union, Acc, L, U).

% clave_persona(+P, +C, +Tc, +op(Tt, ST, Movs), -Clave): lo que importa a P
clave_persona(P, C, Tc, op(Tt, ST, _), culpable(Tc, Tt, ST)) :- P == C, !.
clave_persona(P, _, Tc, _, victima(Tc)) :- crimen(V, _, _), P == V, !.
clave_persona(P, _, _, op(_, _, Movs), mueve(M)) :-
    member(M, Movs), arg(1, M, Q), Q == P, !.
clave_persona(_, _, _, _, nada).

condiciones_clave(culpable(Tc, Tt, ST), C, CH) :- condiciones_hipotesis(C, Tc, Tt, ST, CH).
condiciones_clave(victima(Tc), _, CV) :- condiciones_victima(Tc, CV).
condiciones_clave(mueve(M), _, CM) :- condiciones_mov(M, CM).
condiciones_clave(nada, _, []).

% Estados de cada arma en cada instante, juntando las opciones
fila_arma(X, C, A, Opciones, Fila) :-
    ultimo_instante(TMax),
    findall(T-Es, ( between(0, TMax, T),
                    findall(E, ( member(_-Op, Opciones), estado_arma(X, C, A, Op, T, E) ), Es0),
                    sort(Es0, Es) ),
            Fila).

% estado_arma(+X, +C, +A, +op(Tt, ST, Movs), +T, -E)
estado_arma(X, C, A, op(Tt, _, _), T, lleva(C)) :- X == A, T > Tt, !.
estado_arma(X, _, _, op(_, _, Movs), T, E) :-
    memberchk(mov(P, X, S0, T1, S2, T2), Movs),
    !,
    (   T =< T1 -> E = sala(S0)
    ;   T =< T2 -> E = lleva(P)
    ;   E = sala(S2)
    ).
estado_arma(X, _, _, _, _, sala(S)) :- sala_arma(X, S).

% noche(+Ms, +C, +A, -Eventos): una noche completa posible, como lista de
% happens(Evento, T) (los mismos eventos que solucion_XX.pl, así que
% verificacion.pl la puede comprobar). Nadie se mueve sin necesidad.
noche(Ms, C, A, Eventos) :-
    hechos(Ms, Hs),
    once(opcion(Hs, C, A, Tc, op(Tt, ST, Movs))),
    condiciones_personas(Hs, Pos),
    condiciones_hipotesis(C, Tc, Tt, ST, CH),
    condiciones_movs(Movs, CM),
    append([CH, CM, Pos], Pos1),
    findall(P, persona(P), Ps),
    maplist(recorrido_de(Pos1, no), Ps, Recorridos),
    eventos(Recorridos, C, A, Tc, Tt, ST, Movs, Eventos).

recorrido_de(Conds, Azar, P, P-Salas) :-
    dominios(P, Conds, Ds),
    recorrido(Ds, Azar, Salas).

% eventos(+Recorridos, +C, +A, +Tc, +Tt, +ST, +Movs, -Eventos): los move/3
% de los recorridos, los take/drop de los inocentes que mueven armas, el
% take del culpable (en ST, en Tt) y el crimen (Tc), ordenados.
eventos(Recorridos, C, A, Tc, Tt, Eventos) :-
    sala_arma(A, SA),
    eventos(Recorridos, C, A, Tc, Tt, SA, [], Eventos).

eventos(Recorridos, C, A, Tc, Tt, ST, Movs, Eventos) :-
    crimen(V, SC, _),
    findall(T-move(P, De, Hacia),
            ( member(P-Salas, Recorridos),
              nth0(T, Salas, De), T1 is T + 1, nth0(T1, Salas, Hacia),
              De \== Hacia ),
            Movimientos),
    findall(E, ( member(mov(P, X, S0, T1, S2, T2), Movs),
                 member(E, [T1-take(P, X, S0), T2-drop(P, X, S2)]) ),
            DeArmas),
    append([[Tt-take(C, A, ST), Tc-kill(C, V, A, SC)], DeArmas, Movimientos], Todos),
    msort(Todos, Ordenados),
    findall(happens(E, T), member(T-E, Ordenados), Eventos).

% ---------------------------------------------------------------------
%  8. Resumen en la consola (la interfaz web lo explica con detalle)
% ---------------------------------------------------------------------
resolver :-
    explicaciones(Es),
    (   Es == []
    ->  max_mentiras(Max),
        format("No hay ninguna explicacion con ~w mentirosos o menos.~n", [Max])
    ;   forall(member(expl(Ms, C, A), Es),
               format("Si mienten ~w, pudo ser ~w con ~w~n", [Ms, C, A])),
        findall(C-A, member(expl(_, C, A), Es), Ps0),
        sort(Ps0, Ps),
        (   Ps = [C-A]
        ->  format("Culpable: ~w, con ~w~n", [C, A])
        ;   format("El caso NO tiene solucion unica. Posibles: ~w~n", [Ps])
        )
    ).
