:- encoding(utf8).
% =====================================================================
%  REGLAS GENERALES DEL MUNDO (Event Calculus)
%  Valen para cualquier caso y cualquier escenario.
% =====================================================================

% Hechos que se definen en otros ficheros (escenario, caso, solución).
% Declararlos como dinámicos evita errores si un fichero no los define.
:- dynamic initially/1, happens/2, testimonio/3, pista/1,
           culpable/1, mentiroso/1.
:- discontiguous initiates/3, terminates/3.

% El reparto lo declara cada caso (caso_XX.pl): quién es la víctima,
% quiénes son los sospechosos y qué armas hay esa noche. El escenario
% solo fija el lugar (salas y mapa) y el horario.
:- dynamic victima/1, sospechoso/1, arma/1.

persona(P) :- victima(P).
persona(P) :- sospechoso(P).

% ---------------------------------------------------------------------
%  1. Núcleo del Event Calculus
% ---------------------------------------------------------------------
%  Fluentes (lo que puede ser verdad en un instante):
%    at(Persona, Sala)       la persona está en la sala
%    has(Persona, Arma)      la persona lleva el arma
%    arma_en(Arma, Sala)     el arma está en la sala
%    alive(Persona)          la persona está viva
%
%  Convención: un evento que ocurre en el instante T tiene efecto
%  a partir de T+1.

% Estado inicial: lo que dice el caso, más que todos empiezan vivos
estado_inicial(F) :- initially(F).
estado_inicial(alive(P)) :- persona(P).

% Un fluente se cumple en T si era cierto al principio
% y ningún evento lo ha terminado antes de T...
holdsAt(F, T) :-
    estado_inicial(F),
    \+ clipped(-1, F, T).

% ...o si un evento anterior lo inició y nada lo ha terminado desde
% entonces (ley de inercia).
holdsAt(F, T) :-
    happens(E, T1),
    T1 < T,
    initiates(E, F, T1),
    \+ clipped(T1, F, T).

% clipped(T1, F, T2): algún evento termina F estrictamente entre T1 y T2
clipped(T1, F, T2) :-
    happens(E, T),
    T1 < T, T < T2,
    terminates(E, F, T).

% ---------------------------------------------------------------------
%  2. Efectos de los eventos
% ---------------------------------------------------------------------
%  move(P, De, A)            P se mueve de la sala De a la sala A
%  take(P, Arma, Sala)       P coge un arma de la sala
%  drop(P, Arma, Sala)       P deja un arma en la sala
%  kill(P, V, Arma, Sala)    P mata a V con el arma en la sala

initiates(move(P, _, A), at(P, A), _).
terminates(move(P, De, _), at(P, De), _).

initiates(take(P, Arma, _), has(P, Arma), _).
terminates(take(_, Arma, Sala), arma_en(Arma, Sala), _).

initiates(drop(_, Arma, Sala), arma_en(Arma, Sala), _).
terminates(drop(P, Arma, _), has(P, Arma), _).

terminates(kill(_, V, _, _), alive(V), _).

% ---------------------------------------------------------------------
%  3. Precondiciones: cuándo es posible cada evento
% ---------------------------------------------------------------------

% Solo te mueves a una sala conectada a la tuya, y solo si estás vivo
posible(move(P, De, A), T) :-
    holdsAt(alive(P), T),
    holdsAt(at(P, De), T),
    conectada(De, A).

% Solo coges un arma si estás en la sala donde está
posible(take(P, Arma, Sala), T) :-
    holdsAt(alive(P), T),
    holdsAt(at(P, Sala), T),
    holdsAt(arma_en(Arma, Sala), T).

% Solo dejas un arma que llevas, en la sala donde estás, y si estás vivo
posible(drop(P, Arma, Sala), T) :-
    holdsAt(alive(P), T),
    holdsAt(at(P, Sala), T),
    holdsAt(has(P, Arma), T).

% Para matar: asesino y víctima en la misma sala, víctima viva
% y el asesino lleva el arma
posible(kill(P, V, Arma, Sala), T) :-
    P \= V,
    holdsAt(alive(V), T),
    holdsAt(at(P, Sala), T),
    holdsAt(at(V, Sala), T),
    holdsAt(has(P, Arma), T).

% Quién realiza cada evento
actor(move(P, _, _), P).
actor(take(P, _, _), P).
actor(drop(P, _, _), P).
actor(kill(P, _, _, _), P).

% ---------------------------------------------------------------------
%  4. Consultas útiles
% ---------------------------------------------------------------------

% donde_estaba(?Persona, ?T, ?Sala)
donde_estaba(P, T, Sala) :-
    instante(T),
    persona(P),
    holdsAt(at(P, Sala), T).

% distancia(+A, +B, -N): número mínimo de puertas entre dos salas
% (búsqueda en anchura). Útil para razonar sobre coartadas.
distancia(A, A, 0) :- !.
distancia(A, B, N) :-
    distancia_bfs([A], [A], B, 1, N).

distancia_bfs(Frontera, _Visitadas, B, D, D) :-
    member(S, Frontera), conectada(S, B), !.
distancia_bfs(Frontera, Visitadas, B, D, N) :-
    findall(X,
            ( member(S, Frontera), conectada(S, X),
              \+ member(X, Visitadas) ),
            Nuevas0),
    sort(Nuevas0, Nuevas),
    Nuevas \= [],
    append(Visitadas, Nuevas, Visitadas2),
    D2 is D + 1,
    distancia_bfs(Nuevas, Visitadas2, B, D2, N).
