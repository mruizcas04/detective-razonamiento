:- encoding(utf8).
% =====================================================================
%  RESOLUTOR
%  Deduce el culpable a partir del caso (estado inicial, testimonios y
%  pistas), SIN ver la solución. Razonamiento abductivo:
%    1. Supone un conjunto de mentirosos (empezando por ninguno).
%    2. Con los testimonios restantes, calcula dónde pudo estar cada uno.
%    3. Busca quién pudo coger el arma y estar con la víctima a la hora
%       del crimen.
%    4. Se queda con la explicación más sencilla: el menor número de
%       mentirosos que deja algún culpable posible (principio de
%       parsimonia).
%  Uso:  ?- resolver.
% =====================================================================

% Máximo de mentirosos que se consideran (limita la búsqueda)
max_mentiras(2).

% ---------------------------------------------------------------------
%  1. Observaciones: lo que sabemos de dónde estaba cada uno
% ---------------------------------------------------------------------
% observacion(+Mentirosos, ?Persona, ?Instante, ?Sala, ?Fuente)
% Los testimonios de los mentirosos se descartan por completo.

% Posición al principio de la noche
observacion(_, P, 0, S, inicial) :-
    initially(at(P, S)).

% "El testigo W dice que P estaba en S en el instante T"
observacion(Ms, P, T, S, testimonio(W)) :-
    testimonio(W, at(P, S), T),
    \+ memberchk(W, Ms).

% Si W dice que vio a X en S, W afirma también que él estaba en S
observacion(Ms, W, T, S, presencia(X)) :-
    testimonio(W, at(X, S), T),
    W \== X,
    \+ memberchk(W, Ms).

% Dónde apareció el cuerpo (pista fiable)
observacion(_, V, T, S, pista) :-
    pista(cuerpo(V, S, T)).

% ---------------------------------------------------------------------
%  2. Razonamiento espacio-temporal
% ---------------------------------------------------------------------
% Se puede estar en S1 en T1 y en S2 en T2 si la distancia entre las
% salas no supera el número de intervalos entre los dos instantes
% (un movimiento como mucho por intervalo).
alcanzable(S1, T1, S2, T2) :-
    distancia(S1, S2, D),
    D =< abs(T1 - T2).

% P pudo estar en S en el instante T sin contradecir ninguna observación
compatible(Ms, P, S, T) :-
    forall(observacion(Ms, P, To, So, _),
           alcanzable(S, T, So, To)).

% Dos observaciones sobre la misma persona que no pueden ser ciertas
% a la vez (no da tiempo a ir de una sala a la otra)
contradiccion(Ms, P, obs(T1, S1, F1), obs(T2, S2, F2)) :-
    observacion(Ms, P, T1, S1, F1),
    observacion(Ms, P, T2, S2, F2),
    T1 @=< T2,
    obs(T1, S1, F1) @< obs(T2, S2, F2),
    \+ alcanzable(S1, T1, S2, T2).

% Una hipótesis de mentirosos es coherente si no deja contradicciones
coherente(Ms) :-
    \+ contradiccion(Ms, _, _, _).

% ---------------------------------------------------------------------
%  3. El crimen y la oportunidad
% ---------------------------------------------------------------------
% crimen(-Sala, -Instante, -Arma, -SalaInicialArma, -Victima)
crimen(Sala, Tc, Arma, SalaArma, V) :-
    pista(cuerpo(V, Sala, _)),
    pista(hora_crimen(Tc)),
    pista(arma_homicida(Arma)),
    initially(arma_en(Arma, SalaArma)).

% P tuvo oportunidad si pudo:
%   - estar en la sala del arma en T1 y cogerla (sigue allí en T1+1),
%   - llegar a la sala del crimen a la hora del crimen,
%   - y seguir allí justo después (matar es una acción más).
oportunidad(Ms, P) :-
    crimen(SC, Tc, _, SA, V),
    P \== V,
    TMax is Tc - 1,
    between(0, TMax, T1),
    T2 is T1 + 1,
    compatible(Ms, P, SA, T1),
    compatible(Ms, P, SA, T2),
    alcanzable(SA, T2, SC, Tc),
    compatible(Ms, P, SC, Tc),
    T3 is Tc + 1,
    ( instante(T3) -> compatible(Ms, P, SC, T3) ; true ),
    !.

% ---------------------------------------------------------------------
%  4. Abducción: la explicación más sencilla
% ---------------------------------------------------------------------
testigos(Ws) :-
    (   setof(W, F^T^testimonio(W, F, T), Ws) -> true ; Ws = [] ).

% combinacion(+K, +Lista, -Subconjunto): subconjuntos de tamaño K
combinacion(0, _, []) :- !.
combinacion(K, [X|Xs], [X|Ys]) :- K1 is K - 1, combinacion(K1, Xs, Ys).
combinacion(K, [_|Xs], Ys) :- K > 0, combinacion(K, Xs, Ys).

% explicaciones(-Lista): pares Mentirosos-Culpable con el menor número
% de mentirosos posible. Lista vacía si no hay ninguna explicación.
explicaciones(Expls) :-
    testigos(Ws),
    max_mentiras(Max),
    between(0, Max, K),
    findall(Ms-C,
            ( combinacion(K, Ws, Ms),
              coherente(Ms),
              sospechoso(C),
              oportunidad(Ms, C) ),
            Expls),
    Expls \== [],
    !.
explicaciones([]).

% solucion_unica(-Culpable, -Mentirosos): el caso tiene un único
% culpable posible. La usará el generador para validar casos.
solucion_unica(C, Ms) :-
    explicaciones(Expls),
    findall(C1, member(_-C1, Expls), Cs0),
    sort(Cs0, [C]),
    memberchk(Ms-C, Expls).

% ---------------------------------------------------------------------
%  5. Explicaciones para el usuario
% ---------------------------------------------------------------------
% Por qué P queda descartado bajo la hipótesis Ms
motivo(Ms, P, lejos(To, So, F, D, N)) :-
    crimen(SC, Tc, _, _, _),
    observacion(Ms, P, To, So, F),
    \+ alcanzable(SC, Tc, So, To),
    distancia(SC, So, D),
    N is abs(Tc - To),
    !.
motivo(_, _, arma).

resolver :-
    (   crimen(SC, Tc, Arma, SA, V)
    ->  true
    ;   format("Faltan pistas del crimen (cuerpo, hora o arma)~n"), fail
    ),
    hora(Tc, Hc),
    format("~n=== El crimen ===~n"),
    format("  Victima: ~w | Sala: ~w | Hora: ~w | Arma: ~w (estaba en ~w)~n",
           [V, SC, Hc, Arma, SA]),
    format("~n=== Si todos dicen la verdad ===~n"),
    explicar_sin_mentiras,
    explicaciones(Expls),
    (   Expls == []
    ->  max_mentiras(Max),
        format("~nNo hay ninguna explicacion con ~w mentirosos o menos.~n", [Max])
    ;   format("~n=== Explicacion mas sencilla ===~n"),
        findall(Ms, member(Ms-_, Expls), Hs0), sort(Hs0, Hs),
        forall(member(Ms, Hs), explicar_hipotesis(Ms)),
        findall(C, member(_-C, Expls), Cs0), sort(Cs0, Cs),
        format("~n=== Veredicto ===~n"),
        (   Cs = [C]
        ->  format("  Culpable: ~w~n", [C])
        ;   format("  El caso NO tiene solucion unica. Posibles culpables: ~w~n", [Cs])
        )
    ).

explicar_sin_mentiras :-
    findall(P-O1-O2, contradiccion([], P, O1, O2), Contras),
    (   Contras == []
    ->  format("  Los testimonios no se contradicen entre si.~n")
    ;   forall(member(P-O1-O2, Contras),
               ( format("  Contradiccion sobre ~w:~n", [P]),
                 escribir_obs(O1), escribir_obs(O2) ))
    ),
    findall(C, ( sospechoso(C), oportunidad([], C) ), Cs),
    (   Cs == [], Contras == []
    ->  format("  Pero nadie pudo cometer el crimen: alguien miente.~n")
    ;   Contras \== []
    ->  format("  Por tanto, alguien miente.~n")
    ;   true
    ).

escribir_obs(obs(T, S, F)) :-
    hora(T, H),
    texto_fuente(F, TF),
    format("    - a las ~w en ~w (~w)~n", [H, S, TF]).

explicar_hipotesis(Ms) :-
    (   Ms == []
    ->  format("  Nadie miente.~n")
    ;   atomic_list_concat(Ms, ', ', Txt),
        format("  Mienten: ~w (se descartan sus testimonios)~n", [Txt])
    ),
    forall(sospechoso(P), explicar_sospechoso(Ms, P)).

explicar_sospechoso(Ms, P) :-
    (   oportunidad(Ms, P)
    ->  format("    ~w: PUDO HACERLO~n", [P])
    ;   motivo(Ms, P, M),
        texto_motivo(M, Txt),
        format("    ~w: descartado, ~w~n", [P, Txt])
    ).

texto_motivo(lejos(To, So, F, D, N), Txt) :-
    hora(To, H),
    texto_fuente(F, TF),
    format(atom(Txt),
           'a las ~w estaba en ~w (~w), a ~w puertas de la sala del crimen, y entre las dos horas solo hay ~w intervalo(s)',
           [H, So, TF, D, N]).
texto_motivo(arma, 'no pudo coger el arma y llegar a tiempo').

texto_fuente(inicial, 'al empezar la noche').
texto_fuente(pista, 'pista de la policia').
texto_fuente(testimonio(W), Txt) :- format(atom(Txt), 'segun ~w', [W]).
texto_fuente(presencia(X), Txt) :-
    format(atom(Txt), 'segun su propio testimonio: dice que estaba con ~w', [X]).
