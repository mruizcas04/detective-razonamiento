:- encoding(utf8).
% =====================================================================
%  GENERADOR DE CASOS
%  Recibe un plan concreto (lo prepara generator/ en Python a partir de
%  la especificación) e inventa un caso con un único culpable y una
%  única arma:
%
%   1. Elige el crimen: culpable, sala, arma y hora (lo que el plan no
%      fija se elige al azar).
%   2. Inventa la historia real: dónde empieza cada arma y, persona a
%      persona, un recorrido al azar por el mapa que cumple las
%      condiciones del crimen y los hechos fijos del plan. Usa las mismas
%      piezas del resolutor (condiciones y recorridos), así que la
%      historia cumple por construcción las reglas del Event Calculus.
%   3. Inventa las mentiras (una por mentiroso).
%   4. Reúne los testimonios VERDADEROS que se podrían dar (reserva) y
%      comprueba con el resolutor que con todos ellos el caso es válido.
%   5. Quita los que sobran (minimización): el resultado es un conjunto
%      en el que cada testimonio es necesario. En los casos fáciles se
%      devuelven algunos de los que sobraban.
%   6. Comprueba el caso final con verificacion.pl y el resolutor.
%
%  Un caso es VÁLIDO si la explicación más sencilla del resolutor (menor
%  número de mentirosos) da siempre el mismo par (culpable, arma), el
%  real, y la explicación real (los mentirosos reales) está entre ellas.
%
%  Uso desde Prolog (cargando cargar.pl):
%     ?- generar_json('{"victima": "conde", ...}', Salida).
%  Desde Python: generator/ (python -m generator ...).
% =====================================================================

:- module(generador, [generar/2, generar_json/2]).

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

% Usa piezas internas del resolutor (resolutor:dominios/3, ...) y los
% hechos y reglas del módulo user (holdsAt/2, sala/1, ...).

% ---------- Parámetros ----------
% Probabilidad de que una persona se quede en la misma sala al pasar
% de un instante al siguiente (si no, se elige al azar entre las
% posibles). Con 0.6 cada persona se mueve unas 3 veces en la noche.
p_quedarse(0.6).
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
    campo(escenario, Plan, E),
    campo(victima, Plan, V),
    campo(sospechosos, Plan, Ss),
    campo(armas, Plan, As),
    assertz(user:escenario(E)),
    assertz(user:victima(V)),
    forall(member(S, Ss), assertz(user:sospechoso(S))),
    forall(member(A, As), assertz(user:arma(A))).

limpiar_caso :-
    retractall(user:escenario(_)),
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
    % Pistas: el cuerpo aparece al final de la noche (la historia la usa
    % para saber dónde es el crimen); el arma solo se da si el plan lo
    % pide (casos fáciles)
    resolutor:ultimo_instante(TMax),
    assertz(user:pista(cuerpo(V, SalaC, TMax))),
    inventar_historia(Plan, Crimen),
    assertz(user:culpable(C)),
    forall(member(L, Ms), assertz(user:mentiroso(L))),
    pista_hora(Plan, Tc, PistaHora),
    assertz(user:pista(PistaHora)),
    (   campo(pista_arma, Plan, true)
    ->  assertz(user:pista(arma_homicida(ArmaC)))
    ;   true
    ),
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
    resolutor:ultimo_instante(TMax),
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
%  3. La historia real
% ---------------------------------------------------------------------
% Primero se coloca cada arma en una sala (las del plan, fijas; las
% demás al azar). Después se elige cuándo coge el culpable el arma (Tt),
% qué armas mueven los inocentes (elegir_movimientos/7) y se reúnen las
% condiciones de todas las personas: las del crimen
% (resolutor:condiciones_hipotesis/5), las de los movimientos de armas
% (resolutor:condiciones_mov/2), las posiciones fijas del plan y las de
% realismo. Con eso cada persona tiene, en cada instante, las salas
% permitidas, y se elige un recorrido al azar entre ellas
% (resolutor:recorrido/3, que nunca se queda atascado). Las personas no
% dependen unas de otras: no hace falta búsqueda.
inventar_historia(Plan, crimen(C, _, SalaC, ArmaC, Tc)) :-
    campo(armas_iniciales, Plan, Fijas),
    findall(S, user:sala(S), Salas),
    forall(user:arma(A),
           (   (   memberchk([A, S], Fijas) -> true ; random_member(S, Salas) ),
               assertz(user:initially(arma_en(A, S)))
           )),
    campo(posiciones, Plan, Posiciones),
    findall(en(P, T, S), member([P, S, T], Posiciones), Fijos),
    realismo(C, SalaC, Tc, Realismo),
    append(Fijos, Realismo, Base),
    (   campo_opcional(movimientos, Plan, NMov) -> true ; NMov = 0 ),
    % Cuándo coge el arma: un instante al azar entre los posibles
    Tc1 is Tc - 1,
    numlist(0, Tc1, Ts0),
    random_permutation(Ts0, Ts),
    member(Tt, Ts),
    elegir_movimientos(NMov, C, ArmaC, Tt, Base, ST, Movs),
    resolutor:condiciones_hipotesis(C, Tc, Tt, ST, CH),
    append(CH, Base, CondsC),
    resolutor:hay_recorrido(C, CondsC),
    !,
    resolutor:condiciones_movs(Movs, CM),
    append(CM, CondsC, Conds),
    p_quedarse(PQ),
    findall(P, user:persona(P), Ps),
    maplist(resolutor:recorrido_de(Conds, PQ), Ps, Recorridos),
    forall(member(P-[S0|_], Recorridos), assertz(user:initially(at(P, S0)))),
    resolutor:eventos(Recorridos, C, ArmaC, Tc, Tt, ST, Movs, Eventos),
    forall(member(E, Eventos), assertz(user:E)).

% ----- Armas que mueven los inocentes (nivel 2) -----
% elegir_movimientos(+N, +C, +ArmaC, +Tt, +Base, -ST, -Movs): hasta N
% movimientos mov(P, X, S0, T1, S2, T2): el inocente P coge el arma X en
% su sala inicial S0 en T1 y la deja en otra sala S2 en T2. Cada inocente
% mueve como mucho un arma y cada arma se mueve como mucho una vez (lo
% mismo que supone el resolutor). Las armas se prueban en orden al azar,
% así que a veces se mueve el arma del crimen: entonces la deja antes de
% que el culpable la coja (T2 < Tt) y ST, la sala donde el culpable la
% coge, es S2. Si no, ST es la sala inicial del arma.
elegir_movimientos(N, C, ArmaC, Tt, Base, ST, Movs) :-
    findall(P, ( user:sospechoso(P), P \== C ), Inocentes0),
    random_permutation(Inocentes0, Inocentes),
    findall(X, user:arma(X), Armas0),
    random_permutation(Armas0, Armas),
    movimientos(Armas, N, Inocentes, ArmaC, Tt, Base, Movs),
    (   memberchk(mov(_, ArmaC, _, _, S2, _), Movs)
    ->  ST = S2
    ;   resolutor:sala_arma(ArmaC, ST)
    ).

movimientos(_, 0, _, _, _, _, []) :- !.
movimientos([], _, _, _, _, _, []) :- !.
movimientos(_, _, [], _, _, _, []) :- !.
movimientos([X|Xs], N, [P|Ps], ArmaC, Tt, Base, Movs) :-
    (   movimiento(P, X, ArmaC, Tt, Base, Mov)
    ->  Movs = [Mov|Movs1],
        N1 is N - 1,
        movimientos(Xs, N1, Ps, ArmaC, Tt, Base, Movs1)
    ;   movimientos(Xs, N, [P|Ps], ArmaC, Tt, Base, Movs)
    ).

% movimiento(+P, +X, +ArmaC, +Tt, +Base, -Mov): un movimiento al azar que
% P puede hacer (tiene recorrido con sus condiciones); hasta 20 intentos.
% Dejarla en T2 exige T2 >= T1 + 2 (la lleva al menos un instante, y
% cambia de sala) y T2 + 1 <= último instante.
movimiento(P, X, ArmaC, Tt, Base, Mov) :-
    resolutor:ultimo_instante(TMax),
    (   X == ArmaC -> T2Max is Tt - 1 ; T2Max is TMax - 1 ),
    T1Max is T2Max - 2,
    T1Max >= 0,
    resolutor:sala_arma(X, S0),
    findall(S, ( user:sala(S), S \== S0 ), Otras),
    between(1, 20, _),
    random_between(0, T1Max, T1),
    T2Min is T1 + 2,
    random_between(T2Min, T2Max, T2),
    random_member(S2, Otras),
    Mov = mov(P, X, S0, T1, S2, T2),
    resolutor:condiciones_mov(Mov, CM),
    append(CM, Base, Conds),
    resolutor:hay_recorrido(P, Conds),
    !.

% Realismo (solo para inventar la historia; el resolutor no lo conoce):
% nadie más que el culpable y la víctima está en la sala del crimen
% desde la hora del crimen (no hay testigos directos) hasta que alguien
% descubre el cuerpo en el último instante. El culpable se va justo
% después del crimen.
realismo(C, SalaC, Tc, Conds) :-
    resolutor:ultimo_instante(TMax),
    user:victima(V),
    T2 is TMax - 1,
    findall(fuera(P, T, SalaC),
            ( user:persona(P), P \== V,
              ( P == C -> T1 is Tc + 2 ; T1 = Tc ),
              between(T1, T2, T) ),
            Conds).

% ---------------------------------------------------------------------
%  4. Testimonios
% ---------------------------------------------------------------------
elegir_testimonios(Plan, Crimen, Ms, Final) :-
    campo(tipos, Plan, Tipos),
    Crimen = crimen(C, _, _, A, _),
    Ctx = ctx(C, A, Ms),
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
% instante T y sería verdad. Tipos: at, no_at, solo, arma_en (los de la
% lista cerrada de CLAUDE.md).
candidato(Tipos, W, T, F) :-
    user:sospechoso(W),
    resolutor:ultimo_instante(TMax),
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
    resolutor:ultimo_instante(TMax),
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
% explicación más sencilla del resolutor da un único par (culpable,
% arma), el real, y la explicación real está entre las más sencillas.
valido(ctx(C, A, Ms), Mentiras, Verdaderos) :-
    append(Mentiras, Verdaderos, Todos),
    poner_testimonios(Todos),
    resolutor:explicaciones(Es),
    Es \== [],
    forall(member(expl(_, C1, A1), Es), C1-A1 == C-A),
    memberchk(expl(Ms, C, A), Es).

poner_testimonios(Ts) :-
    retractall(user:testimonio(_, _, _)),
    forall(member(testimonio(W, F, T), Ts),
           assertz(user:testimonio(W, F, T))).

% ----- Minimización -----
% AÑADIR un testimonio verdadero nunca estropea un caso válido (solo
% descarta explicaciones, y la real sigue siendo posible). Por eso, si
% sin un grupo de testimonios el caso sigue siendo válido, se puede
% quitar el grupo entero. Se prueba primero con grupos grandes (1/4 de
% la reserva) y después cada vez más pequeños, hasta probar uno a uno.
% Al final, cada testimonio que queda es necesario.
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
    user:lineas_error(LsError),              % verificacion.pl
    length(LsError, Errores),
    length(Ts, NT),
    findall(Tipo, ( member(testimonio(_, F, _), Ts), tipo(F, Tipo) ), Tipos0),
    sort(Tipos0, Tipos),
    user:hora(Tc, HoraC),
    texto_pista_hora(PistaHora, TxtHora),
    with_output_to(string(TextoCaso), escribir_caso(Plan)),
    with_output_to(string(TextoSol), escribir_solucion),
    Res = _{caso: TextoCaso, solucion: TextoSol,
            culpable: C, mentirosos: Ms, victima: V, sala_crimen: SalaC,
            arma_crimen: ArmaC, hora_crimen: HoraC, pista_hora: TxtHora,
            num_testimonios: NT, tipos: Tipos, intentos: Intento,
            segundos: Segundos, errores_comprobar: Errores}.

tipo(at(_, _), at).
tipo(no(at(_, _)), no_at).
tipo(solo(_), solo).
tipo(arma_en(_, _), arma_en).

texto_pista_hora(hora_crimen(T), Txt) :-
    user:hora(T, H), format(atom(Txt), 'a las ~w', [H]).
texto_pista_hora(hora_crimen(T1, T2), Txt) :-
    user:hora(T1, H1), user:hora(T2, H2),
    format(atom(Txt), 'entre las ~w y las ~w', [H1, H2]).

escribir_caso(Plan) :-
    campo(dificultad, Plan, Dif),
    campo(semilla, Plan, Semilla),
    format(":- encoding(utf8).~n"),
    format("% =====================================================================~n"),
    format("%  CASO GENERADO (dificultad: ~w, semilla: ~w)~n", [Dif, Semilla]),
    format("%  Lo que paso de verdad esta en el fichero de solucion.~n"),
    format("% =====================================================================~n~n"),
    format("% ---------- Mapa y reparto ----------~n"),
    forall(user:escenario(E), format("~q.~n", [escenario(E)])),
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
