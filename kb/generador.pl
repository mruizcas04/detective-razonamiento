:- encoding(utf8).
% =====================================================================
%  GENERADOR DE CASOS
%  Recibe un plan concreto (lo prepara generator/ en Python a partir de
%  la especificación) e inventa un caso con un único culpable:
%
%   1. Elige el crimen: culpable, sala, arma y hora (lo que el plan no
%      fija se elige al azar).
%   2. Inventa la historia real con el MISMO modelo CLP(FD) del
%      resolutor v2, pero asignando las variables en orden aleatorio.
%      Así la historia cumple por construcción todas las reglas del
%      Event Calculus (una acción por intervalo, coger el arma en su
%      sala, ...) y los hechos fijos del plan.
%   3. Inventa las mentiras (una por mentiroso).
%   4. Reúne los testimonios VERDADEROS que se podrían dar (reserva) y
%      comprueba con el resolutor que con todos ellos el caso es válido.
%   5. Quita los que sobran (minimización): el resultado es un conjunto
%      en el que cada testimonio es necesario. En los casos fáciles se
%      devuelven algunos de los que sobraban.
%   6. Comprueba el caso final con verificacion.pl y el resolutor.
%
%  Un caso es VÁLIDO si la explicación más sencilla del resolutor v2
%  (menor número de mentirosos) da siempre el mismo culpable, el real, y
%  la explicación real (los mentirosos reales) está entre ellas.
%
%  Uso desde Prolog (cargando generar.pl):
%     ?- generar_json('{"victima": "conde", ...}', Salida).
%  Desde Python: generator/ (python -m generator ...).
% =====================================================================

:- module(generador, [generar/2, generar_json/2]).

:- use_module(library(clpfd)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(random)).
% La librería de JSON cambió de sitio en SWI-Prolog 10: se carga la que haya
:- if(exists_source(library(json))).
:- use_module(library(json)).
:- else.
:- use_module(library(http/json)).
:- endif.

% Usa piezas internas del resolutor v2 (resolutor_v2:crear_modelo/3,
% ...) y los hechos y reglas del módulo user (holdsAt/2, sala/1, ...).

% ---------- Parámetros ----------
% Probabilidad de que una persona se quede en la misma sala al pasar
% de un instante al siguiente (si no, se elige al azar entre las
% posibles). Con 0.6 cada persona se mueve unas 3 veces en la noche.
p_quedarse_persona(0.6).
% Igual para las armas: casi siempre siguen donde estaban.
p_quedarse_arma(0.9).
% Límite de trabajo para inventar una historia (en inferencias, no en
% segundos, para que con la misma semilla salga siempre lo mismo). Si se
% supera, se prueba con otro crimen.
limite_historia(20000000).
% Opciones de mentira que se prueban por mentiroso.
opciones_mentira(3).

% ---------------------------------------------------------------------
%  0. Entrada y salida en JSON
% ---------------------------------------------------------------------
% generar_json(+Entrada, -Salida): Entrada y Salida son textos JSON.
% Si no se encuentra ningún caso, Salida tiene un campo "error".
generar_json(Entrada, Salida) :-
    atom_json_dict(Entrada, Plan, [value_string_as(atom)]),
    (   catch(generar(Plan, Res), E, error_a_resultado(E, Res))
    ->  true
    ;   campo(max_intentos, Plan, N),
        format(string(Msg),
               "no se ha encontrado ningun caso valido en ~w intentos", [N]),
        Res = _{error: Msg}
    ),
    with_output_to(string(Salida),
                   json_write_dict(current_output, Res, [width(0)])).

error_a_resultado(E, _{error: Msg}) :-
    term_string(E, Msg).

% Campos del plan (un dict). campo_opcional/3 falla si vale null.
campo(K, Plan, V) :- get_dict(K, Plan, V).
campo_opcional(K, Plan, V) :- get_dict(K, Plan, V), V \== null.

% ---------------------------------------------------------------------
%  1. Bucle principal
% ---------------------------------------------------------------------
generar(Plan, Res) :-
    statistics(cputime, T0),
    campo(semilla, Plan, Semilla),
    set_random(seed(Semilla)),
    preparar_reparto(Plan),
    campo(max_intentos, Plan, Max),
    between(1, Max, Intento),
    intento(Plan, Caso),
    !,
    statistics(cputime, T1),
    Segundos is round((T1 - T0) * 10) / 10,
    resultado(Plan, Caso, Intento, Segundos, Res).

% El reparto (víctima, sospechosos, armas) se declara en user, como en
% un fichero de caso. Antes se borra cualquier caso anterior.
preparar_reparto(Plan) :-
    limpiar_caso,
    campo(victima, Plan, V),
    campo(sospechosos, Plan, Ss),
    campo(armas, Plan, As),
    assertz(user:victima(V)),
    forall(member(S, Ss), assertz(user:sospechoso(S))),
    forall(member(A, As), assertz(user:arma(A))).

limpiar_caso :-
    retractall(user:victima(_)),
    retractall(user:sospechoso(_)),
    retractall(user:arma(_)),
    limpiar_noche.

limpiar_noche :-
    retractall(user:initially(_)),
    retractall(user:testimonio(_, _, _)),
    retractall(user:pista(_)),
    retractall(user:happens(_, _)),
    retractall(user:culpable(_)),
    retractall(user:mentiroso(_)).

% intento(+Plan, -Caso): un intento completo. Falla si algo no sale (la
% historia no se puede construir, ninguna mentira sirve, ...).
intento(Plan, caso(Crimen, Ms, PistaHora, Testimonios)) :-
    limpiar_noche,
    elegir_crimen(Plan, Crimen),
    Crimen = crimen(C, V, SalaC, ArmaC, Tc),
    elegir_mentirosos(Plan, C, Ms),
    % Pistas: el cuerpo aparece al final de la noche
    resolutor_v2:ultimo_instante(TMax),
    assertz(user:pista(cuerpo(V, SalaC, TMax))),
    assertz(user:pista(arma_homicida(ArmaC))),
    assertz(user:pista(hora_crimen(Tc))),        % provisional (ver 2)
    inventar_historia(Plan, Crimen, M),
    guardar_historia(M, C, Ms),
    pista_hora(Plan, Tc, PistaHora),
    retractall(user:pista(hora_crimen(_))),
    assertz(user:pista(PistaHora)),
    elegir_testimonios(Plan, Crimen, Ms, Testimonios).

% ---------------------------------------------------------------------
%  2. El crimen y los mentirosos
% ---------------------------------------------------------------------
elegir_crimen(Plan, crimen(C, V, SalaC, ArmaC, Tc)) :-
    campo(victima, Plan, V),
    campo(sospechosos, Plan, Ss),
    (   campo_opcional(culpable, Plan, C) -> true
    ;   campo(no_culpables, Plan, NoC),
        subtract(Ss, NoC, Posibles),
        random_member(C, Posibles)
    ),
    (   campo_opcional(sala_crimen, Plan, SalaC) -> true
    ;   findall(S, user:sala(S), Salas), random_member(SalaC, Salas)
    ),
    (   campo_opcional(arma_crimen, Plan, ArmaC) -> true
    ;   campo(armas, Plan, As), random_member(ArmaC, As)
    ),
    (   campo_opcional(hora_crimen, Plan, Tc) -> true
    ;   campo_opcional(intervalo, Plan, [T1, T2]) -> random_between(T1, T2, Tc)
    ;   random_between(2, 6, Tc)       % deja tiempo antes y después
    ).

% Mentirosos: los fijados en el plan; si faltan, primero el culpable (es
% quien más motivos tiene para mentir) y después inocentes al azar.
elegir_mentirosos(Plan, C, Ms) :-
    campo(mentirosos_fijos, Plan, Fijos),
    campo(num_mentirosos, Plan, N),
    length(Fijos, NF),
    (   NF < N, \+ memberchk(C, Fijos) -> M1 = [C|Fijos] ; M1 = Fijos ),
    campo(sospechosos, Plan, Ss),
    subtract(Ss, M1, Otros),
    random_permutation(Otros, Perm),
    length(M1, L1),
    Falta is max(0, N - L1),
    primeros(Falta, Perm, Extra),
    append(M1, Extra, Ms0),
    msort(Ms0, Ms).

% La pista de la hora: exacta o un intervalo que contiene la hora real
% (en una posición al azar, para que no sea siempre el centro).
pista_hora(Plan, Tc, P) :-
    resolutor_v2:ultimo_instante(TMax),
    (   campo_opcional(intervalo, Plan, [T1, T2])
    ->  intervalo_a_pista(T1, T2, P)
    ;   campo_opcional(hora_crimen, Plan, _)
    ->  P = hora_crimen(Tc)
    ;   campo(anchura, Plan, W), W > 1
    ->  Lo is max(1, Tc - W + 1),
        Hi is min(Tc, TMax - W),
        random_between(Lo, Hi, T1),
        T2 is T1 + W - 1,
        P = hora_crimen(T1, T2)
    ;   P = hora_crimen(Tc)
    ).

intervalo_a_pista(T, T, hora_crimen(T)) :- !.
intervalo_a_pista(T1, T2, hora_crimen(T1, T2)).

% ---------------------------------------------------------------------
%  3. La historia real: el modelo del resolutor con labeling aleatorio
% ---------------------------------------------------------------------
% Se crea el modelo de CLP(FD) del resolutor v2 sin ningún hecho del
% caso (no hay testimonios ni estado inicial: todo está por decidir),
% con el culpable fijado, los hechos fijos del plan y unas restricciones
% de realismo. Después se asignan las variables en orden aleatorio.
inventar_historia(Plan, crimen(C, V, SalaC, ArmaC, Tc), M) :-
    resolutor_v2:crear_modelo([], Tc, M),
    resolutor_v2:imponer_condicion(M, culpable(C)),
    campo(posiciones, Plan, Posiciones),
    maplist(fijar_posicion(M), Posiciones),
    campo(armas_iniciales, Plan, ArmasIni),
    maplist(fijar_arma_inicial(M), ArmasIni),
    realismo(M, C, V, SalaC, Tc),
    orden_aleatorio(M, C, V, ArmaC, Pares),
    limite_historia(Lim),
    call_with_inference_limit(once(etiquetar_aleatorio(Pares)), Lim, R),
    R \== inference_limit_exceeded.

fijar_posicion(M, [P, S, T]) :-
    resolutor_v2:imponer_condicion(M, en(P, T, S)).
fijar_arma_inicial(M, [A, S]) :-
    resolutor_v2:imponer_condicion(M, arma(A, 0, sala(S))).

% Restricciones de realismo (solo para inventar la historia; el
% resolutor no las conoce ni las necesita):
%  - Nadie más que el culpable y la víctima está en la sala del crimen
%    a la hora del crimen (no hay testigos directos) ni después (nadie
%    ve el cuerpo antes de que se descubra).
%  - El culpable se va de la sala justo después del crimen.
%  - La víctima no coge armas.
realismo(noche(Pos, ArmasM, _, _, _), C, V, SalaC, Tc) :-
    resolutor_v2:num_sala(SalaC, NC),
    resolutor_v2:num_persona(V, IV),
    resolutor_v2:ultimo_instante(TMax),
    maplist(fuera_de_la_escena(C, V, NC, Tc, TMax), Pos),
    maplist(victima_sin_armas(IV), ArmasM).

fuera_de_la_escena(C, V, NC, Tc, TMax, P-Fila) :-
    (   P == V
    ->  true
    ;   (   P == C -> Desde is Tc + 2 ; Desde = Tc ),
        (   Desde =< TMax
        ->  numlist(Desde, TMax, Ts),
            maplist(no_esta_en(Fila, NC), Ts)
        ;   true
        )
    ).

no_esta_en(Fila, NC, T) :-
    nth0(T, Fila, X),
    X #\= NC.

victima_sin_armas(IV, _-_-Ports) :-
    maplist(#\=(IV), Ports).

% Orden de asignación (cada elemento es Variable-Anterior-Probabilidad,
% donde Anterior es la misma variable en el instante anterior):
%  1. El arma homicida, instante a instante (quién la lleva y dónde).
%  2. El culpable y después la víctima, instante a instante.
%  3. El resto, en orden cronológico (en cada instante, todas las
%     personas y después todas las armas).
% Lo primero es lo más restringido (el crimen); así, si una elección no
% permite llegar al crimen, se detecta pronto.
orden_aleatorio(noche(Pos, ArmasM, _, _, _), C, V, ArmaC, Pares) :-
    p_quedarse_persona(PP),
    p_quedarse_arma(PA),
    memberchk(ArmaC-SalasC-PortsC, ArmasM),
    cadena(PA, PortsC, CP),
    cadena(PA, SalasC, CS),
    intercalar(CP, CS, P1),
    memberchk(C-FilaC, Pos), cadena(PP, FilaC, P2),
    memberchk(V-FilaV, Pos), cadena(PP, FilaV, P3),
    exclude(es_clave([C, V]), Pos, PosResto),
    exclude(es_clave([ArmaC]), ArmasM, ArmasResto),
    maplist(cadena_persona(PP), PosResto, CadsP),
    maplist(cadenas_arma(PA), ArmasResto, CadsA0),
    append(CadsA0, CadsA),
    append(CadsP, CadsA, Cads),
    transpose(Cads, PorInstante),
    append(PorInstante, P4),
    append([P1, P2, P3, P4], Pares).

es_clave(Claves, Clave-_) :- atom(Clave), !, memberchk(Clave, Claves).
es_clave(Claves, Clave-_-_) :- memberchk(Clave, Claves).

% cadena(+Prob, +[X0, X1, ...], -[X0-ninguna-Prob, X1-X0-Prob, ...])
cadena(Prob, [X|Xs], [X-ninguna-Prob|Ps]) :-
    cadena(Prob, X, Xs, Ps).
cadena(_, _, [], []).
cadena(Prob, Ant, [X|Xs], [X-Ant-Prob|Ps]) :-
    cadena(Prob, X, Xs, Ps).

cadena_persona(PP, _-Fila, Cad) :- cadena(PP, Fila, Cad).
cadenas_arma(PA, _-Salas-Ports, [CP, CS]) :-
    cadena(PA, Ports, CP),
    cadena(PA, Salas, CS).

intercalar([], [], []).
intercalar([A|As], [B|Bs], [A, B|Cs]) :- intercalar(As, Bs, Cs).

% etiquetar_aleatorio(+Pares): labeling con los valores en orden
% aleatorio, salvo que con probabilidad Prob se prueba primero el valor
% del instante anterior (inercia: la gente y las armas tienden a
% quedarse donde están). Si un valor no lleva a ninguna noche, la vuelta
% atrás prueba los demás, así que la búsqueda es completa.
etiquetar_aleatorio([]).
etiquetar_aleatorio([X-Ant-Prob|Resto]) :-
    valores_en_orden(X, Ant, Prob, Vs),
    member(X, Vs),
    etiquetar_aleatorio(Resto).

valores_en_orden(X, Ant, Prob, Vs) :-
    fd_dom(X, Dom),
    findall(V, ( V in Dom, label([V]) ), Vs0),
    random_permutation(Vs0, Perm),
    (   integer(Ant),
        selectchk(Ant, Perm, Otros),
        random(R), R < Prob
    ->  Vs = [Ant|Otros]
    ;   Vs = Perm
    ).

% Guarda la historia en user como si fuera un caso con su solución:
% estado inicial (initially/1), eventos (happens/2), culpable y
% mentirosos. Así se puede usar verificacion.pl para saber qué es cierto.
guardar_historia(M, C, Ms) :-
    M = noche(Pos, ArmasM, _, _, _),
    resolutor_v2:salas(Ss),
    forall(member(P-[X0|_], Pos),
           ( nth1(X0, Ss, S), assertz(user:initially(at(P, S))) )),
    forall(member(A-[S0|_]-_, ArmasM),
           ( nth1(S0, Ss, S), assertz(user:initially(arma_en(A, S))) )),
    resolutor_v2:eventos(M, Eventos),
    forall(member(E, Eventos), assertz(user:E)),
    assertz(user:culpable(C)),
    forall(member(L, Ms), assertz(user:mentiroso(L))).

% ---------------------------------------------------------------------
%  4. Testimonios
% ---------------------------------------------------------------------
elegir_testimonios(Plan, Crimen, Ms, Final) :-
    campo(tipos, Plan, Tipos),
    Crimen = crimen(C, _, _, _, _),
    (   campo(exigir_v1, Plan, true) -> V1 = true ; V1 = false ),
    Ctx = ctx(C, Ms, V1),
    reserva(Tipos, Crimen, Reserva0),
    mentiras(Ms, Tipos, Crimen, Mentiras),
    % El mentiroso no dice también la verdad sobre el mismo instante en
    % que miente (se contradiría a sí mismo, demasiado evidente)
    exclude(contradice_su_mentira(Mentiras), Reserva0, Reserva),
    valido(Ctx, Mentiras, Reserva),             % con todos, ¿es válido?
    !,
    minimizar(Ctx, Mentiras, Reserva, Min),
    completar(Plan, Mentiras, Min, Reserva, Final0),
    ordenar_testimonios(Final0, Final),
    valido(Ctx, Final, []).                     % comprobación final

contradice_su_mentira(Mentiras, testimonio(W, _, T)) :-
    memberchk(testimonio(W, _, T), Mentiras).

% ----- Testimonios verdaderos posibles -----
% candidato(+Tipos, -W, -T, -F): el sospechoso W podría decir F sobre el
% instante T y sería verdad. Tipos: at, no_at, solo, arma_en,
% no_arma_en, has (los de la lista cerrada de CLAUDE.md).
candidato(Tipos, W, T, F) :-
    user:sospechoso(W),
    resolutor_v2:ultimo_instante(TMax),
    between(1, TMax, T),
    user:holdsAt(at(W, S), T),
    member(Tipo, Tipos),
    candidato_tipo(Tipo, W, S, T, F).

% "Vi a P en S" (P vivo) o "yo estaba en S"
candidato_tipo(at, W, S, T, at(P, S)) :-
    user:persona(P), P \== W,
    user:holdsAt(at(P, S), T),
    user:holdsAt(alive(P), T).
candidato_tipo(at, W, S, _, at(W, S)).
% "Estaba en S y P no estaba"
candidato_tipo(no_at, W, S, T, no(at(P, S))) :-
    user:sospechoso(P), P \== W,
    \+ user:holdsAt(at(P, S), T).
% "Estaba en S y no había nadie más"
candidato_tipo(solo, W, S, T, solo(S)) :-
    \+ ( user:persona(Q), Q \== W, user:holdsAt(at(Q, S), T) ).
% "Estaba en S y el arma A estaba allí"
candidato_tipo(arma_en, _, S, T, arma_en(A, S)) :-
    user:arma(A),
    user:holdsAt(arma_en(A, S), T).
% "Estaba en S y el arma A ya no estaba" (solo si empezó la noche allí)
candidato_tipo(no_arma_en, _, S, T, no(arma_en(A, S))) :-
    user:initially(arma_en(A, S)),
    \+ user:holdsAt(arma_en(A, S), T).
% "P llevaba el arma A" (P con el testigo, o el propio testigo)
candidato_tipo(has, W, S, T, has(P, A)) :-
    user:persona(P),
    ( P == W -> true ; user:holdsAt(at(P, S), T) ),
    user:holdsAt(has(P, A), T).

% El culpable no dice nada de los momentos que le delatan: cuando está
% en la sala del crimen o lleva el arma homicida.
autoinculpatorio(crimen(C, _, SalaC, ArmaC, _), W, T) :-
    W == C,
    (   user:holdsAt(at(C, SalaC), T)
    ;   user:holdsAt(has(C, ArmaC), T)
    ),
    !.

% reserva(+Tipos, +Crimen, -Reserva): todos los testimonios verdaderos
% posibles, ordenados de menos a más interesantes (al minimizar se
% intenta quitar primero los del principio, así que tienden a quedarse
% los más interesantes) y al azar dentro de cada grupo.
reserva(Tipos, Crimen, Reserva) :-
    findall(testimonio(W, F, T),
            ( candidato(Tipos, W, T, F),
              \+ autoinculpatorio(Crimen, W, T) ),
            L0),
    sort(L0, L1),                               % sin repetidos
    random_permutation(L1, L2),
    map_list_to_pairs(interes, L2, Pares),
    keysort(Pares, Ordenados),                  % estable: mantiene el azar
    pairs_values(Ordenados, Reserva).

interes(testimonio(W, at(W, _), _), 0) :- !.     % "yo estaba en S"
interes(testimonio(_, at(_, _), _), 1) :- !.
interes(testimonio(_, no(at(_, _)), _), 2) :- !.
interes(testimonio(_, solo(_), _), 2) :- !.
interes(_, 3).                                     % armas

% ----- Mentiras -----
% Una mentira por mentiroso. El culpable miente sobre la hora del crimen
% (se sitúa en otra sala); un inocente, sobre cualquier momento. Nunca
% se sitúa a nadie en la sala del crimen. Se prueban varias opciones al
% azar (al volver atrás, la siguiente).
mentiras([], _, _, []).
mentiras([L|Ls], Tipos, Crimen, [testimonio(L, F, T)|Ms]) :-
    findall(T-F, opcion_mentira(L, Tipos, Crimen, T, F), Ops0),
    sort(Ops0, Ops1),
    random_permutation(Ops1, Ops2),
    opciones_mentira(N),
    primeros(N, Ops2, Ops),
    member(T-F, Ops),
    mentiras(Ls, Tipos, Crimen, Ms).

opcion_mentira(L, Tipos, crimen(C, _, SalaC, _, Tc), T, F) :-
    resolutor_v2:ultimo_instante(TMax),
    (   L == C -> T = Tc ; between(1, TMax, T) ),
    user:holdsAt(at(L, SReal), T),
    user:sala(S2), S2 \== SReal, S2 \== SalaC,
    (   memberchk(at, Tipos), F = at(L, S2)                  % "yo estaba en S2"
    ;   memberchk(at, Tipos),                                % "estaba con P en S2"
        user:persona(P), P \== L,
        user:holdsAt(at(P, S2), T), user:holdsAt(alive(P), T),
        F = at(P, S2)
    ;   memberchk(solo, Tipos),                              % "estaba solo en S2"
        \+ ( user:persona(Q), user:holdsAt(at(Q, S2), T) ),
        F = solo(S2)
    ),
    \+ user:testimonio_cierto(L, F, T).

% ----- Validez -----
% valido(+Ctx, +Mentiras, +Verdaderos): con esos testimonios, la
% explicación más sencilla del resolutor v2 da un único culpable (el
% real) y la explicación real está entre las más sencillas. En los casos
% fáciles se exige además que el v1 llegue al mismo culpable.
valido(ctx(C, Ms, V1), Mentiras, Verdaderos) :-
    append(Mentiras, Verdaderos, Todos),
    poner_testimonios(Todos),
    resolutor_v2:explicaciones_v2(Expls),
    Expls \== [],
    forall(member(_-C1, Expls), C1 == C),
    memberchk(Ms-C, Expls),
    (   V1 == true
    ->  user:solucion_unica(Cv1, _), Cv1 == C
    ;   true
    ).

poner_testimonios(Ts) :-
    retractall(user:testimonio(_, _, _)),
    forall(member(testimonio(W, F, T), Ts),
           assertz(user:testimonio(W, F, T))).

% ----- Minimización -----
% Quitar testimonios verdaderos nunca crea explicaciones nuevas con menos
% mentirosos... al revés: AÑADIR un testimonio verdadero nunca estropea un
% caso válido (solo descarta explicaciones, y la real sigue siendo
% posible). Por eso, si sin un grupo de testimonios el caso sigue siendo
% válido, se puede quitar el grupo entero. Se prueba primero con grupos
% grandes (1/4 de la reserva) y después cada vez más pequeños, hasta
% probar uno a uno. Al final, cada testimonio que queda es necesario.
minimizar(Ctx, Mentiras, Reserva, Min) :-
    length(Reserva, N),
    B is max(1, N // 4),
    reducir(Ctx, Mentiras, Reserva, B, Min).

reducir(Ctx, Mentiras, Ts, B, Min) :-
    trozos(Ts, B, Trozos),
    foldl(quitar_si_sobra(Ctx, Mentiras), Trozos, Ts, Ts1),
    (   B =:= 1
    ->  Min = Ts1
    ;   B1 is max(1, B // 2),
        reducir(Ctx, Mentiras, Ts1, B1, Min)
    ).

quitar_si_sobra(Ctx, Mentiras, Trozo, Actual, Nuevo) :-
    subtract(Actual, Trozo, Resto),
    (   Resto \== Actual,
        valido(Ctx, Mentiras, Resto)
    ->  Nuevo = Resto
    ;   Nuevo = Actual
    ).

% trozos(+Lista, +B, -Trozos): partes consecutivas de tamaño B
trozos([], _, []) :- !.
trozos(L, B, [T|Ts]) :-
    length(T, B), append(T, R, L), !,
    trozos(R, B, Ts).
trozos(L, _, [L]).

% Completar: en los casos fáciles se devuelven testimonios de los que
% sobraban (redundancia); si el plan pide un número de testimonios, se
% añaden hasta llegar a él.
completar(Plan, Mentiras, Min, Reserva, Final) :-
    length(Mentiras, NM),
    length(Min, NMin),
    (   campo_opcional(num_testimonios, Plan, Obj)
    ->  Extra is max(0, Obj - NM - NMin)
    ;   campo(extra, Plan, Extra)
    ),
    subtract(Reserva, Min, Sobrantes),
    random_permutation(Sobrantes, SP),
    primeros(Extra, SP, Anadidos),
    append([Mentiras, Min, Anadidos], Final).

ordenar_testimonios(Ts, Ordenados) :-
    map_list_to_pairs(clave_testimonio, Ts, Pares),
    keysort(Pares, Ps),
    pairs_values(Ps, Ordenados).

clave_testimonio(testimonio(W, F, T), T-W-F).

primeros(N, L, P) :-
    length(L, Len),
    (   Len =< N -> P = L ; length(P, N), append(P, _, L) ).

% ---------------------------------------------------------------------
%  5. Resultado: textos de los ficheros y resumen
% ---------------------------------------------------------------------
resultado(Plan, caso(crimen(C, V, SalaC, ArmaC, Tc), Ms, PistaHora, Ts),
          Intento, Segundos, Res) :-
    poner_testimonios(Ts),
    errores_comprobar(Errores),
    (   user:solucion_unica(Cv1, _) -> V1 = Cv1 ; V1 = 'sin solucion unica' ),
    length(Ts, NT),
    findall(Tipo, ( member(testimonio(_, F, _), Ts), tipo(F, Tipo) ), Tipos0),
    sort(Tipos0, Tipos),
    user:hora(Tc, HoraC),
    texto_pista_hora(PistaHora, TxtHora),
    enunciado(Lineas),
    atomic_list_concat(Lineas, '\n', Enunciado),
    with_output_to(string(TextoCaso), escribir_caso(Plan, Lineas)),
    with_output_to(string(TextoSol), escribir_solucion),
    Res = _{caso: TextoCaso, solucion: TextoSol, enunciado: Enunciado,
            culpable: C, mentirosos: Ms, victima: V, sala_crimen: SalaC,
            arma_crimen: ArmaC, hora_crimen: HoraC, pista_hora: TxtHora,
            num_testimonios: NT, tipos: Tipos, intentos: Intento,
            segundos: Segundos, v1: V1, errores_comprobar: Errores}.

tipo(at(_, _), at).
tipo(no(at(_, _)), no_at).
tipo(solo(_), solo).
tipo(arma_en(_, _), arma_en).
tipo(no(arma_en(_, _)), no_arma_en).
tipo(has(_, _), has).

% Ejecuta comprobar (verificacion.pl) sin mostrarlo y cuenta los ERROR
errores_comprobar(N) :-
    with_output_to(string(S), user:comprobar),
    split_string(S, "\n", "", Lineas),
    include(linea_con_error, Lineas, Errores),
    length(Errores, N).

linea_con_error(L) :- sub_string(L, _, _, _, "ERROR").

texto_pista_hora(hora_crimen(T), Txt) :-
    user:hora(T, H), format(atom(Txt), 'a las ~w', [H]).
texto_pista_hora(hora_crimen(T1, T2), Txt) :-
    user:hora(T1, H1), user:hora(T2, H2),
    format(atom(Txt), 'entre las ~w y las ~w', [H1, H2]).

% Enunciado en lenguaje natural (plantillas del resolutor v2)
enunciado([L1, L2|Ls]) :-
    user:pista(cuerpo(V, S, Tb)), user:hora(Tb, Hb),
    user:pista(arma_homicida(A)),
    (   user:pista(hora_crimen(Tc)) -> PH = hora_crimen(Tc)
    ;   user:pista(hora_crimen(T1, T2)), PH = hora_crimen(T1, T2)
    ),
    texto_pista_hora(PH, TxtHora),
    format(atom(L1), 'A las ~w aparece el cuerpo de ~w en ~w.', [Hb, V, S]),
    format(atom(L2), 'El forense situa la muerte ~w. El arma es ~w.', [TxtHora, A]),
    findall(L, ( user:testimonio(W, F, T),
                 resolutor_v2:texto_hecho(testimonio(W, F, T), Txt),
                 format(atom(L), '- ~w.', [Txt]) ),
            Ls).

escribir_caso(Plan, Lineas) :-
    campo(dificultad, Plan, Dif),
    campo(semilla, Plan, Semilla),
    format(":- encoding(utf8).~n"),
    format("% =====================================================================~n"),
    format("%  CASO GENERADO (dificultad: ~w, semilla: ~w)~n", [Dif, Semilla]),
    format("%~n%  Enunciado:~n"),
    forall(member(L, Lineas), format("%   ~w~n", [L])),
    format("%~n%  Lo que paso de verdad esta en el fichero de solucion.~n"),
    format("% =====================================================================~n~n"),
    format("% ---------- Reparto ----------~n"),
    forall(user:victima(V), format("~q.~n", [victima(V)])),
    forall(user:sospechoso(S), format("~q.~n", [sospechoso(S)])),
    forall(user:arma(A), format("~q.~n", [arma(A)])),
    format("~n% ---------- Estado inicial (21:00) ----------~n"),
    forall(user:initially(F), format("~q.~n", [initially(F)])),
    format("~n% ---------- Testimonios ----------~n"),
    forall(user:testimonio(W, F, T),
           ( user:hora(T, H), format("~q.   % ~w~n", [testimonio(W, F, T), H]) )),
    format("~n% ---------- Pistas fiables ----------~n"),
    forall(user:pista(P), format("~q.~n", [pista(P)])).

escribir_solucion :-
    format(":- encoding(utf8).~n"),
    format("% =====================================================================~n"),
    format("%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)~n"),
    format("% =====================================================================~n~n"),
    findall(T-E, user:happens(E, T), Evs0),
    msort(Evs0, Evs),
    forall(member(T-E, Evs),
           ( user:hora(T, H), format("~q.   % ~w~n", [happens(E, T), H]) )),
    nl,
    forall(user:culpable(C), format("~q.~n", [culpable(C)])),
    forall(user:mentiroso(M), format("~q.~n", [mentiroso(M)])).
