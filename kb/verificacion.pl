:- encoding(utf8).
% =====================================================================
%  VERIFICACIÓN DE UN CASO CON SU SOLUCIÓN
%  Comprueba que la historia real (solucion_XX.pl) es coherente con
%  las reglas del mundo y con el caso (caso_XX.pl).
%  Uso:  ?- comprobar.
% =====================================================================

comprobar :-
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

% Un testimonio "vi a P en S" es cierto si P estaba en S y el testigo
% también (o si el testigo habla de sí mismo).
testimonio_cierto(W, at(P, S), T) :-
    holdsAt(at(P, S), T),
    ( W == P -> true ; holdsAt(at(W, S), T) ).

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
