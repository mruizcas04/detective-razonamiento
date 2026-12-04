:- encoding(utf8).
% =====================================================================
%  VERIFICACIÓN DE UN CASO CON SU SOLUCIÓN
%  Comprueba que la historia real (solucion_XX.pl) es coherente con
%  las reglas del mundo y con el caso (caso_XX.pl).
%  Uso:  ?- comprobar.
% =====================================================================

comprobar :-
    format("~n=== 0. Reparto y estado inicial del caso ===~n"),
    comprobar_reparto,
    format("~n=== 1. La historia respeta las reglas del mundo ===~n"),
    comprobar_narrativa,
    format("~n=== 2. Testimonios ===~n"),
    comprobar_testimonios,
    format("~n=== 3. Pistas ===~n"),
    comprobar_pistas,
    format("~n=== 4. Culpable ===~n"),
    comprobar_culpable,
    format("~n=== 5. Tablero: quien estaba donde ===~n"),
    mostrar_tablero.

% ---------- 0. Reparto ----------
% El caso declara su reparto (victima/1, sospechoso/1, arma/1). Se
% comprueba que está completo y que todo lo que nombra el caso existe.
comprobar_reparto :-
    findall(V, victima(V), Vs),
    findall(P, sospechoso(P), Ss),
    findall(A, arma(A), As),
    format("  victima: ~w | sospechosos: ~w | armas: ~w~n", [Vs, Ss, As]),
    (   Vs = [_] -> true
    ;   format("  ERROR tiene que haber exactamente una victima: ~w~n", [Vs])
    ),
    (   Ss = [] -> format("  ERROR no hay sospechosos~n") ; true ),
    (   As = [] -> format("  ERROR no hay armas~n") ; true ),
    forall(( victima(X), sospechoso(X) ),
           format("  ERROR ~w es a la vez victima y sospechoso~n", [X])),
    forall(( member(L, [Vs, Ss, As]), msort(L, O), \+ sort(L, O) ),
           format("  ERROR hay nombres repetidos en ~w~n", [L])),
    % Cada persona empieza en exactamente una sala
    forall(persona(P),
           (   findall(S, initially(at(P, S)), [S]), sala(S) -> true
           ;   format("  ERROR ~w tiene que empezar en exactamente una sala~n", [P])
           )),
    % Cada arma empieza en el suelo de una sala o en manos de una persona
    forall(arma(A),
           (   findall(D, inicio_arma(A, D), [D]) -> true
           ;   format("  ERROR el arma ~w tiene que empezar en exactamente un sitio~n", [A])
           )),
    % Todo lo que se nombra en el caso está declarado
    forall(( nombre_usado(Tipo, X, Donde), \+ declarado(Tipo, X) ),
           format("  ERROR ~w no es ~w del caso (aparece en ~w)~n", [X, Tipo, Donde])),
    forall(( pista(cuerpo(X, _, _)), \+ victima(X) ),
           format("  ERROR el cuerpo es de ~w, que no es la victima~n", [X])).

inicio_arma(A, sala(S))   :- initially(arma_en(A, S)), sala(S).
inicio_arma(A, lleva(P))  :- initially(has(P, A)), persona(P).

declarado(persona, X) :- persona(X).
declarado(sala, X)    :- sala(X).
declarado(arma, X)    :- arma(X).
declarado(instante, X) :- instante(X).

% nombre_usado(-Tipo, -Nombre, -Donde): cada nombre que aparece en el caso
nombre_usado(Tipo, X, initially(F)) :-
    initially(F), nombre_en_fluente(F, Tipo, X).
nombre_usado(persona, W, testimonio(W, F, T)) :-
    testimonio(W, F, T).
nombre_usado(instante, T, testimonio(W, F, T)) :-
    testimonio(W, F, T).
nombre_usado(Tipo, X, testimonio(W, F, T)) :-
    testimonio(W, F, T), nombre_en_afirmacion(F, Tipo, X).
nombre_usado(Tipo, X, pista(P)) :-
    pista(P), nombre_en_pista(P, Tipo, X).

nombre_en_fluente(at(P, S), Tipo, X)      :- member(Tipo-X, [persona-P, sala-S]).
nombre_en_fluente(arma_en(A, S), Tipo, X) :- member(Tipo-X, [arma-A, sala-S]).
nombre_en_fluente(has(P, A), Tipo, X)     :- member(Tipo-X, [persona-P, arma-A]).

nombre_en_afirmacion(no(F), Tipo, X)    :- !, nombre_en_fluente(F, Tipo, X).
nombre_en_afirmacion(solo(S), sala, S)  :- !.
nombre_en_afirmacion(F, Tipo, X)        :- nombre_en_fluente(F, Tipo, X).

nombre_en_pista(cuerpo(V, S, T), Tipo, X) :-
    member(Tipo-X, [persona-V, sala-S, instante-T]).
nombre_en_pista(arma_homicida(A), arma, A).
nombre_en_pista(hora_crimen(T), instante, T).
nombre_en_pista(hora_crimen(T1, T2), instante, T) :- member(T, [T1, T2]).

% ---------- 1. Narrativa ----------
comprobar_narrativa :-
    findall(T-E, happens(E, T), Eventos0),
    msort(Eventos0, Eventos),
    forall(member(T-E, Eventos), comprobar_evento(E, T)),
    forall(( happens(E1, T), happens(E2, T), E1 @< E2,
             actor(E1, P), actor(E2, P) ),
           format("  ERROR: ~w hace dos cosas en el instante ~w~n", [P, T])).

comprobar_evento(E, T) :-
    hora(T, H),
    (   \+ instante(T)
    ->  format("  ERROR ~w: instante fuera de rango ~w~n", [E, T])
    ;   posible(E, T)
    ->  format("  ok    ~w  ~w~n", [H, E])
    ;   format("  ERROR ~w  ~w no es posible en ese momento~n", [H, E])
    ).

% ---------- 2. Testimonios ----------
comprobar_testimonios :-
    forall(testimonio(W, F, T), comprobar_testimonio(W, F, T)).

comprobar_testimonio(W, F, T) :-
    hora(T, H),
    ( testimonio_cierto(W, F, T) -> Verdad = verdadero ; Verdad = falso ),
    (   Verdad == falso, \+ mentiroso(W)
    ->  Aviso = ' <-- ERROR: es falso y el testigo no figura como mentiroso'
    ;   Verdad == verdadero, mentiroso(W)
    ->  Aviso = ' <-- AVISO: figura como mentiroso pero dice la verdad'
    ;   Aviso = ''
    ),
    format("  ~w dice ~w a las ~w: ~w~w~n", [W, F, H, Verdad, Aviso]).

% Cuándo es cierto cada tipo de testimonio (lista cerrada; ver CLAUDE.md).
% Si el testigo habla de otra persona o de un arma, afirma también que
% él estaba allí (en has/2: que estaba con esa persona).

% "Vi a P en S"
testimonio_cierto(W, at(P, S), T) :-
    holdsAt(at(P, S), T),
    testigo_presente(W, P, S, T).
% "Estaba en S y P no estaba" (o, si P es el testigo, "yo no estaba en S")
testimonio_cierto(W, no(at(P, S)), T) :-
    \+ holdsAt(at(P, S), T),
    testigo_presente(W, P, S, T).
% "Estaba en S y no había nadie más" (tampoco un cuerpo)
testimonio_cierto(W, solo(S), T) :-
    holdsAt(at(W, S), T),
    \+ ( persona(Q), Q \== W, holdsAt(at(Q, S), T) ).
% "Estaba en S y el arma A estaba allí" (en el suelo, no la llevaba nadie)
testimonio_cierto(W, arma_en(A, S), T) :-
    holdsAt(arma_en(A, S), T),
    holdsAt(at(W, S), T).
% "Estaba en S y el arma A no estaba allí"
testimonio_cierto(W, no(arma_en(A, S)), T) :-
    \+ holdsAt(arma_en(A, S), T),
    holdsAt(at(W, S), T).
% "Estaba con P y P llevaba el arma A" (o "yo llevaba A")
testimonio_cierto(W, has(P, A), T) :-
    holdsAt(has(P, A), T),
    (   W == P
    ->  true
    ;   holdsAt(at(P, S), T),
        holdsAt(at(W, S), T)
    ).

testigo_presente(W, P, _, _) :- W == P, !.
testigo_presente(W, _, S, T) :- holdsAt(at(W, S), T).

% ---------- 3. Pistas ----------
comprobar_pistas :-
    forall(pista(P), comprobar_pista(P)).

comprobar_pista(cuerpo(V, S, T)) :- !,
    (   holdsAt(at(V, S), T), \+ holdsAt(alive(V), T)
    ->  format("  ok    cuerpo de ~w en ~w~n", [V, S])
    ;   format("  ERROR cuerpo de ~w: no esta muerto en ~w~n", [V, S])
    ).
comprobar_pista(hora_crimen(T)) :- !,
    hora(T, H),
    (   happens(kill(_, _, _, _), T)
    ->  format("  ok    el crimen ocurre a las ~w~n", [H])
    ;   format("  ERROR no hay crimen a las ~w~n", [H])
    ).
comprobar_pista(hora_crimen(T1, T2)) :- !,
    hora(T1, H1), hora(T2, H2),
    (   happens(kill(_, _, _, _), T), T1 =< T, T =< T2
    ->  hora(T, H),
        format("  ok    el crimen ocurre a las ~w (entre ~w y ~w)~n", [H, H1, H2])
    ;   format("  ERROR no hay crimen entre ~w y ~w~n", [H1, H2])
    ).
comprobar_pista(arma_homicida(A)) :- !,
    (   happens(kill(_, _, A, _), _)
    ->  format("  ok    arma homicida: ~w~n", [A])
    ;   format("  ERROR el crimen no se comete con ~w~n", [A])
    ).
comprobar_pista(P) :-
    format("  AVISO pista desconocida: ~w~n", [P]).

% ---------- 4. Culpable ----------
comprobar_culpable :-
    (   culpable(C), happens(kill(C, _, _, _), _)
    ->  format("  ok    ~w comete el crimen~n", [C])
    ;   format("  ERROR el culpable declarado no comete el crimen~n")
    ).

% ---------- 5. Tablero ----------
mostrar_tablero :-
    forall(instante(T), mostrar_instante(T)).

mostrar_instante(T) :-
    hora(T, H),
    format("  ~w |", [H]),
    forall(( sala(S),
             findall(Nombre,
                     ( persona(P), holdsAt(at(P, S), T), nombre(P, T, Nombre) ),
                     Ps),
             Ps \= [] ),
           ( atomic_list_concat(Ps, ', ', Texto),
             format(" ~w: ~w |", [S, Texto]) )),
    nl.

nombre(P, T, Nombre) :-
    (   holdsAt(alive(P), T)
    ->  Nombre = P
    ;   format(atom(Nombre), '~w (muerto)', [P])
    ).
