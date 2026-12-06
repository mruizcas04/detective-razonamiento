:- encoding(utf8).
% =====================================================================
%  RESOLUTOR
%  Deduce el culpable y el arma a partir del caso, SIN ver la solución.
%
%  Reglas que usa (las del Event Calculus de reglas.pl más una
%  convención del juego):
%    - en cada instante cada persona está en una sala; en un intervalo
%      solo puede quedarse o pasar a una sala conectada;
%    - solo el culpable toca un arma: la coge en su sala (su acción de
%      ese intervalo, sin moverse), la lleva y mata con ella en otro
%      intervalo (tampoco se mueve). Las demás armas no se mueven;
%    - la víctima, muerta, ya no se mueve.
%
%  Idea: con esa convención, cada hecho habla de UNA persona en UN
%  instante ("Ana estaba en la cocina a las 22:00", "Luis no estaba en el
%  salón"). Fijada una hipótesis (culpable, arma, hora del crimen), cada
%  persona se razona por separado: ¿hay un recorrido por el mapa que pase
%  por salas permitidas en todos los instantes? Se calcula hacia delante
%  (adelante/2), sin búsqueda.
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

% Hipótesis completa: además, C coge el arma A en su sala en Tt (y no se
% mueve en ese intervalo).
condiciones_hipotesis(C, A, Tc, Tt, [en(C, Tt, SA), en(C, Tt1, SA)|CC]) :-
    sala_arma(A, SA),
    Tt1 is Tt + 1,
    condiciones_crimen(C, Tc, CC).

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
% posible(+Hechos, ?C, ?A): existe una noche que cumple los hechos en la
% que C mata con el arma A.
posible(Hechos, C, A) :-
    posible(Hechos, C, A, _, _).

% posible(+Hechos, ?C, ?A, ?Tc, -Tts): ... a la hora Tc. Tts son los
% instantes en los que C pudo coger el arma.
posible(Hechos, C, A, Tc, Tts) :-
    maplist(condiciones, Hechos, Css),
    append(Css, Cs),
    partition(de_arma, Cs, Armas, Pos),
    % Las armas que no son la del crimen no se mueven: si alguien vio una
    % fuera de su sala, ninguna hipótesis lo explica
    forall(member(arma(X, _, S), Armas), sala_arma(X, S)),
    % Cada persona tiene que tener algún recorrido; la hipótesis solo
    % añade condiciones al culpable y a la víctima
    forall(persona(P), hay_recorrido(P, Pos)),
    crimen(V, _, _),
    horas_crimen(Horas),
    member(Tc, Horas),
    condiciones_victima(Tc, CV),
    append(CV, Pos, PosV),
    hay_recorrido(V, PosV),
    sospechoso(C),
    condiciones_crimen(C, Tc, CC),
    append(CC, Pos, PosC),
    armas_posibles(As),
    member(A, As),
    culpable_posible(PosC, Armas, C, A, Tc, Tts).

% culpable_posible(+Pos, +Armas, +C, +A, +Tc, -Tts): con las condiciones
% Pos (que ya incluyen las del crimen), C pudo coger A y matar con ella
% en Tc. Tts: los instantes Tt < Tc en que pudo cogerla: C está en la
% sala del arma en Tt y en Tt+1, y nadie vio el arma en el suelo después
% de Tt (en el suelo hasta Tt; desde Tt+1 la lleva C).
culpable_posible(Pos, Armas, C, A, Tc, Tts) :-
    sala_arma(A, SA),
    findall(T, member(arma(A, T, _), Armas), Vistos),
    max_list([0|Vistos], TMin),
    dominios(C, Pos, Ds),
    adelante(Ds, Fs),
    atras(Ds, Bs),
    TUlt is Tc - 1,
    findall(Tt, ( between(TMin, TUlt, Tt),
                  nth0(Tt, Fs, F), ord_memberchk(SA, F),        % puede llegar
                  T1 is Tt + 1,
                  nth0(T1, Bs, B), ord_memberchk(SA, B) ),      % y seguir
            Tts),
    Tts \== [].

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
% tablero(+Ms, +C, +A, -tablero(FilasP, FilasA, Horas)): con mentirosos
% Ms, culpable C y arma A, lo que es posible en ALGUNA noche compatible
% con el caso:
%   FilasP: Persona-[T-Salas, ...]   salas donde pudo estar en T
%   FilasA: Arma-[T-Estados, ...]    estados: sala(S) o lleva(P)
%   Horas:  instantes en los que pudo ocurrir el crimen
% Se juntan todas las opciones de hora del crimen (Tc) y de cuándo se
% cogió el arma (Tt).
tablero(Ms, C, A, tablero(FilasP, FilasA, Horas)) :-
    hechos(Ms, Hs),
    findall(Tc-Tts, posible(Hs, C, A, Tc, Tts), Opciones),
    Opciones \== [],
    pairs_keys(Opciones, Horas),
    findall(Tc-Tt, ( member(Tc-Tts, Opciones), member(Tt, Tts) ), Tomas),
    condiciones_personas(Hs, Pos),
    findall(P-Fila, ( persona(P), fila_persona(P, C, A, Pos, Tomas, Fila) ), FilasP),
    findall(X-Fila, ( arma(X), fila_arma(X, C, A, Tomas, Fila) ), FilasA).

fila_persona(P, C, A, Pos, Tomas, Fila) :-
    findall(Ps, ( member(Tc-Tt, Tomas),
                  condiciones_hipotesis(C, A, Tc, Tt, CH),
                  append(CH, Pos, Pos1),
                  dominios(P, Pos1, Ds),
                  posibles(Ds, Ps) ),
            [L|Ls]),
    foldl(unir_instantes, Ls, L, U),
    findall(T-Ss, nth0(T, U, Ss), Fila).

unir_instantes(L, Acc, U) :- maplist(ord_union, Acc, L, U).

% Un arma que no es la del crimen no se mueve. La del crimen está en su
% sala hasta que la cogen (Tt) y después la lleva el culpable.
fila_arma(X, C, A, Tomas, Fila) :-
    sala_arma(X, S),
    ultimo_instante(TMax),
    findall(T-Es, ( between(0, TMax, T),
                    findall(E, estado_arma(X, S, C, A, Tomas, T, E), Es0),
                    sort(Es0, Es) ),
            Fila).

estado_arma(X, S, _, A, _, _, sala(S)) :- X \== A.
estado_arma(A, S, _, A, Tomas, T, sala(S)) :- once(( member(_-Tt, Tomas), T =< Tt )).
estado_arma(A, _, C, A, Tomas, T, lleva(C)) :- once(( member(_-Tt, Tomas), T > Tt )).

% noche(+Ms, +C, +A, -Eventos): una noche completa posible, como lista de
% happens(Evento, T) (los mismos eventos que solucion_XX.pl, así que
% verificacion.pl la puede comprobar). Nadie se mueve sin necesidad.
noche(Ms, C, A, Eventos) :-
    hechos(Ms, Hs),
    once(posible(Hs, C, A, Tc, [Tt|_])),
    condiciones_personas(Hs, Pos),
    condiciones_hipotesis(C, A, Tc, Tt, CH),
    append(CH, Pos, Pos1),
    findall(P, persona(P), Ps),
    maplist(recorrido_de(Pos1, no), Ps, Recorridos),
    eventos(Recorridos, C, A, Tc, Tt, Eventos).

recorrido_de(Conds, Azar, P, P-Salas) :-
    dominios(P, Conds, Ds),
    recorrido(Ds, Azar, Salas).

% eventos(+Recorridos, +C, +A, +Tc, +Tt, -Eventos): los move/3 de los
% recorridos, más coger el arma (Tt) y el crimen (Tc), ordenados
eventos(Recorridos, C, A, Tc, Tt, Eventos) :-
    crimen(V, SC, _),
    sala_arma(A, SA),
    findall(T-move(P, De, Hacia),
            ( member(P-Salas, Recorridos),
              nth0(T, Salas, De), T1 is T + 1, nth0(T1, Salas, Hacia),
              De \== Hacia ),
            Movimientos),
    msort([Tt-take(C, A, SA), Tc-kill(C, V, A, SC)|Movimientos], Ordenados),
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
