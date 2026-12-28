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
    comprobar_culpable.

% lineas_error(-Ls): ejecuta comprobar sin mostrarlo y devuelve las
% líneas con ERROR (lo usan las pruebas y el generador)
lineas_error(Ls) :-
    with_output_to(string(S), comprobar),
    split_string(S, "\n", "", Lineas),
    include(con_error, Lineas, Ls).

con_error(L) :- sub_string(L, _, _, _, "ERROR").

% ---------- 0. Reparto ----------
% El caso declara su reparto (victima/1, sospechoso/1, arma/1). Se
% comprueba que está completo y que todo lo que nombra el caso existe.
comprobar_reparto :-
    findall(V, victima(V), Vs),
    findall(P, sospechoso(P), Ss),
    findall(A, arma(A), As),
    format("  victima: ~w | sospechosos: ~w | armas: ~w~n", [Vs, Ss, As]),
    % El mapa: como mucho uno declarado, y que exista (si no hay, la mansión)
    findall(E, escenario(E), Es),
    (   ( Es = [] ; Es = [E1], mapa(E1) ) -> true
    ;   format("  ERROR escenario desconocido o repetido: ~w~n", [Es])
    ),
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
    % Cada arma empieza en el suelo de exactamente una sala
    forall(arma(A),
           (   findall(S, initially(arma_en(A, S)), [S]), sala(S) -> true
           ;   format("  ERROR el arma ~w tiene que empezar en exactamente una sala~n", [A])
           )),
    forall(initially(has(P, A)),
           format("  ERROR ~w no puede empezar con ~w: las armas empiezan en una sala~n", [P, A])),
    % Los testimonios son de la lista cerrada
    forall(( testimonio(W, F, T), \+ tipo_testimonio(F) ),
           format("  ERROR testimonio de un tipo desconocido: ~w~n", [testimonio(W, F, T)])),
    % Todo lo que se nombra en el caso está declarado
    forall(( nombre_usado(Tipo, X, Donde), \+ declarado(Tipo, X) ),
           format("  ERROR ~w no es ~w del caso (aparece en ~w)~n", [X, Tipo, Donde])),
    forall(( pista(cuerpo(X, _, _)), \+ victima(X) ),
           format("  ERROR el cuerpo es de ~w, que no es la victima~n", [X])).

tipo_testimonio(at(_, _)).
tipo_testimonio(no(at(_, _))).
tipo_testimonio(solo(_)).
tipo_testimonio(arma_en(_, _)).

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
           format("  ERROR: ~w hace dos cosas en el instante ~w~n", [P, T])),
    comprobar_armas.

% Reglas del juego para las armas (nivel 2):
%  - el culpable coge solo el arma con la que mata y se la queda;
%  - un inocente puede mover como mucho un arma: la coge y la deja
%    después en otra sala (antes de las 23:00);
%  - cada arma la mueve como mucho un inocente; la víctima no toca armas.
comprobar_armas :-
    forall(( happens(take(P, A, _), _), culpable(P),
             \+ happens(kill(P, _, A, _), _) ),
           format("  ERROR: el culpable ~w coge ~w y no mata con ella~n", [P, A])),
    forall(( happens(drop(P, A, _), _), culpable(P) ),
           format("  ERROR: el culpable ~w deja ~w (se queda el arma)~n", [P, A])),
    forall(( happens(take(P, A, _), _), victima(P) ),
           format("  ERROR: la victima ~w coge ~w~n", [P, A])),
    forall(( sospechoso(P), \+ culpable(P),
             findall(A, happens(take(P, A, _), _), [_, _|_]) ),
           format("  ERROR: ~w mueve mas de un arma~n", [P])),
    forall(( happens(take(P, A, S1), T1), \+ culpable(P) ),
           (   happens(drop(P, A, S2), T2), T2 > T1, S2 \== S1
           ->  true
           ;   format("  ERROR: ~w coge ~w y no la deja en otra sala~n", [P, A])
           )),
    forall(( arma(A), findall(P, ( happens(take(P, A, _), _), \+ culpable(P) ), [_, _|_]) ),
           format("  ERROR: ~w la mueve mas de un inocente~n", [A])).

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
% él estaba allí.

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
