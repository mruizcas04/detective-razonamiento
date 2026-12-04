:- encoding(utf8).
% =====================================================================
%  RESOLUTOR v2 (CLP(FD))
%  Deduce el culpable a partir del caso, SIN ver la solución, igual que
%  el v1, pero reconstruyendo la noche completa: la sala de cada persona
%  y la posición de cada arma en cada instante.
%
%  Idea: cada dato desconocido de la noche es una variable de CLP(FD) y
%  cada regla del mundo (reglas.pl) es una restricción. Un sospechoso
%  PUDO hacerlo si existe al menos una noche completa que cumple todas
%  las restricciones y en la que él mata a la víctima.
%
%  Abducción: igual que el v1, se busca el menor número de mentirosos
%  que deja algún culpable posible. Los testimonios de los mentirosos
%  no se usan (pueden ser verdad o mentira).
%
%  Es un módulo para que sus predicados auxiliares no choquen con los
%  del v1 y se puedan cargar los dos a la vez. Los hechos del escenario
%  y del caso (sala/1, testimonio/3, ...) se leen del módulo user.
%
%  Uso:  ?- resolver_v2.
% =====================================================================

:- module(resolutor_v2,
          [ resolver_v2/0,
            explicaciones_v2/1,
            solucion_unica_v2/2,
            motivo_v2/3,
            tablero_v2/3,
            noche_v2/3
          ]).

:- use_module(library(clpfd)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(ordsets)).
:- use_module(library(aggregate)).

% Máximo de mentirosos que se consideran (como en el v1)
max_mentiras(2).

% ---------------------------------------------------------------------
%  1. El mundo en números
% ---------------------------------------------------------------------
% CLP(FD) solo trabaja con enteros: cada sala y cada persona se
% representan por su posición en la lista (1, 2, 3...).

salas(Ss)    :- findall(S, sala(S), Ss).
personas(Ps) :- findall(P, persona(P), Ps).
armas(As)    :- findall(A, arma(A), As).

ultimo_instante(TMax) :- aggregate_all(max(T), instante(T), TMax).

num_sala(S, N)    :- salas(Ss),    nth1(N, Ss, S).
num_persona(P, N) :- personas(Ps), nth1(N, Ps, P).

% Pares de salas [A, B] entre las que se puede pasar en un intervalo:
% quedarse en la misma sala o cruzar una puerta.
adyacencias(Ady) :-
    salas(Ss),
    findall([I, J],
            ( nth1(I, Ss, A), nth1(J, Ss, B),
              ( A == B ; conectada(A, B) ) ),
            Ady).

% crimen_v2(-Sala, -Arma, -Victima, -InstanteCuerpo)
crimen_v2(Sala, Arma, V, Tb) :-
    pista(cuerpo(V, Sala, Tb)),
    pista(arma_homicida(Arma)),
    horas_crimen([_|_]).

% horas_crimen(-Ts): instantes en los que pudo ocurrir el crimen según
% el forense: una hora exacta, hora_crimen(T), o un intervalo,
% hora_crimen(T1, T2). Solo cuentan los anteriores a la aparición del
% cuerpo y al último instante (el crimen tiene que tener efecto).
horas_crimen(Ts) :-
    pista(cuerpo(_, _, Tb)),
    ultimo_instante(TMax),
    (   pista(hora_crimen(T1, T2)) -> true
    ;   pista(hora_crimen(T1)) -> T2 = T1
    ),
    findall(T, ( between(T1, T2, T), T < Tb, T < TMax ), Ts).

% ---------------------------------------------------------------------
%  2. Hechos del caso
% ---------------------------------------------------------------------
% Lo que el caso afirma sobre la noche, como lista de términos. Las
% pistas no están aquí: son fiables y siempre se imponen (sección 3).
%   ini_pos(P, S)          P estaba en S al empezar la noche
%   ini_arma(A, S)         el arma A estaba en S al empezar la noche
%   testimonio(W, F, T)    testimonio de un testigo que no miente

hechos(Ms, Hechos) :-
    hechos_iniciales(H1),
    testimonios_creidos(Ms, H2),
    append(H1, H2, Hechos).

% Estado inicial (lo que dice el caso sobre las 21:00)
hechos_iniciales(Hechos) :-
    findall(ini_pos(P, S), initially(at(P, S)), H1),
    findall(ini_arma(A, S), initially(arma_en(A, S)), H2),
    append(H1, H2, Hechos).

% Testimonios de los que no mienten (los de Ms no se usan)
testimonios_creidos(Ms, Hechos) :-
    findall(testimonio(W, F, T),
            ( testimonio(W, F, T), \+ memberchk(W, Ms) ),
            Hechos).

% ---------------------------------------------------------------------
%  3. El modelo: variables y restricciones
% ---------------------------------------------------------------------
% Una noche es el término
%   noche(Pos, Armas, Culpable, Acciones, Tc)
% donde
%   Pos       lista Persona-Fila. Fila = [X0, X1, ..., X8]: Xt es el
%             número de la sala donde está la persona en el instante t.
%   Armas     lista Arma-Salas-Portadores, también una variable por
%             instante: la sala donde está físicamente el arma y quién
%             la lleva (0 = nadie, está en el suelo).
%   Culpable  número de la persona que mata.
%   Acciones  booleanos (0/1): si cada persona se mueve, coge, deja o
%             mata en cada intervalo.
%   Tc        instante del crimen. No es una variable de CLP(FD): si el
%             forense da un intervalo, se crea un modelo para cada hora
%             posible (ver existe_noche/3).
%
% Los eventos (move, take, drop, kill) no son variables: se deducen
% comparando el instante T con T+1. Por ejemplo, si la sala de Ana
% cambia entre T y T+1, Ana se movió en T (efecto en T+1, como en
% el Event Calculus).

% crear_modelo(+Hechos, +Tc, -Noche)
crear_modelo(Hechos, Tc, noche(Pos, ArmasM, Culpable, Acciones, Tc)) :-
    crimen_v2(SalaC, ArmaC, V, Tb),
    ultimo_instante(TMax),
    salas(Ss), length(Ss, NS),
    personas(Ps), length(Ps, NP),
    armas(As),
    N is TMax + 1,
    % --- Variables con sus dominios
    maplist(fila_persona(N, NS), Ps, Pos),
    maplist(fila_arma(N, NS, NP), As, ArmasM),
    pairs_values(Pos, Filas),
    transpose(Filas, Columnas),          % Columnas: una lista por instante
    % --- Regla: solo te mueves a una sala conectada
    adyacencias(Ady),
    maplist(movimientos(Ady), Filas),
    % --- Reglas de las armas
    transiciones_arma(NP, Ady, TablaArma),
    maplist(reglas_arma(Columnas, TablaArma), ArmasM),
    % --- Una acción por persona y por intervalo; los muertos no actúan
    num_persona(V, IV),
    numlist(1, NP, Is),
    TUlt is TMax - 1,
    numlist(0, TUlt, Ts),
    Ctx = ctx(ArmasM, Culpable, Tc, IV),
    maplist(acciones_persona(Ctx, Ts), Is, Filas, AccsPorPersona),
    append(AccsPorPersona, Acciones),
    % --- El crimen (pistas fiables)
    findall(I, ( sospechoso(P), num_persona(P, I) ), ISosp),
    lista_dominio(ISosp, DomSosp),
    Culpable in DomSosp,
    num_sala(SalaC, NC),
    nth0(Tc, Columnas, XsTc),
    element(Culpable, XsTc, NC),         % el culpable está en la sala del crimen
    nth1(IV, Filas, FilaV),
    nth0(Tc, FilaV, NC),                 % la víctima también
    nth0(Tb, FilaV, NC),                 % y allí aparece el cuerpo
    memberchk(ArmaC-_-PortsC, ArmasM),
    nth0(Tc, PortsC, PortC),
    PortC #= Culpable,                   % el culpable lleva el arma homicida
    % --- Hechos del caso
    maplist(imponer_hecho(Pos, ArmasM), Hechos).

fila_persona(N, NS, P, P-Fila) :-
    length(Fila, N),
    Fila ins 1..NS.

fila_arma(N, NS, NP, A, A-Salas-Ports) :-
    length(Salas, N), Salas ins 1..NS,
    length(Ports, N), Ports ins 0..NP,
    % Al empezar la noche nadie lleva armas (salvo que el caso diga otra cosa)
    Ports = [P0|_],
    (   initially(has(Q, A)), num_persona(Q, IQ)
    ->  P0 #= IQ
    ;   P0 #= 0
    ).

% Entre dos instantes seguidos: misma sala o sala conectada.
% tuples_in/2 obliga a que cada par [Xt, Xt+1] esté en la tabla Ady.
movimientos(Ady, Fila) :-
    pares(Fila, Pares),
    tuples_in(Pares, Ady).

pares([X, Y|R], [[X, Y]|Ps]) :- pares([Y|R], Ps).
pares([_], []).

% Reglas de un arma:
%  1. Si alguien la lleva, el arma está en la sala de esa persona.
%     Se escribe con element/3: la sala del arma es el elemento Pa+1 de
%     la lista [Sa, X1, ..., XN] (Pa = 0: ella misma; Pa = i: la sala de
%     la persona i). element/3 propaga mejor que N implicaciones sueltas:
%     por ejemplo, si nadie que pueda llevarla puede estar en una sala,
%     quita esa sala del dominio del arma.
%  2. Cómo cambia de un instante al siguiente: tabla de transiciones
%     permitidas (ver transiciones_arma/3).
reglas_arma(Columnas, Tabla, _-Salas-Ports) :-
    maplist(portador_en_sala, Salas, Ports, Columnas),
    transiciones(Ports, Salas, Trans),
    tuples_in(Trans, Tabla).

portador_en_sala(Sa, Pa, Xs) :-
    Idx #= Pa + 1,
    element(Idx, [Sa|Xs], Sa).

% transiciones(+Ports, +Salas, -[[P0,P1,S0,S1], ...]) entre T y T+1
transiciones([P0, P1|Ps], [S0, S1|Ss], [[P0, P1, S0, S1]|Ts]) :-
    transiciones([P1|Ps], [S1|Ss], Ts).
transiciones([_], [_], []).

% Tabla de transiciones de un arma [P0, P1, S0, S1] (quién la lleva y
% dónde está en T y en T+1):
%   - en el suelo y sigue en el suelo: no se mueve           (0, 0, S, S)
%   - alguien la coge: sigue en la misma sala                (0, I, S, S)
%   - alguien la deja: se queda en la sala                   (I, 0, S, S)
%   - la sigue llevando: se mueve con él (sala conectada)    (I, I, A, B)
% No hay (I, J) con I \= J: un arma no pasa de mano en mano sin dejarla.
transiciones_arma(NP, Ady, Tabla) :-
    findall([P0, P1, S0, S1],
            ( member([S0, S1], Ady),
              (   S0 =:= S1, P0 = 0, P1 = 0
              ;   S0 =:= S1, P0 = 0, between(1, NP, P1)
              ;   S0 =:= S1, between(1, NP, P0), P1 = 0
              ;   between(1, NP, P0), P1 = P0
              ) ),
            Tabla).

% Acciones de la persona I en cada intervalo T -> T+1
acciones_persona(Ctx, Ts, I, Fila, Accs) :-
    maplist(acciones_intervalo(Ctx, I, Fila), Ts, AccsT),
    append(AccsT, Accs).

acciones_intervalo(ctx(ArmasM, Culpable, Tc, IV), I, Fila, T, Bs) :-
    T1 is T + 1,
    nth0(T, Fila, X0),
    nth0(T1, Fila, X1),
    Mueve #<==> (X0 #\= X1),
    maplist(coger_dejar(I, T, X0), ArmasM, Coges, Dejas),
    (   T =:= Tc
    ->  Mata #<==> (Culpable #= I)
    ;   Mata = 0
    ),
    append([[Mueve, Mata], Coges, Dejas], Bs),
    (   I =:= IV, T >= Tc
    ->  sum(Bs, #=, 0)          % la víctima muerta no hace nada
    ;   sum(Bs, #=<, 1)         % como mucho una acción por intervalo
    ).

% Coge: el arma pasa del suelo a I, y solo si I está en su sala.
% Deja: el arma pasa de I al suelo (en la sala de I, por reglas_arma).
coger_dejar(I, T, X0, _-Salas-Ports, Coge, Deja) :-
    T1 is T + 1,
    nth0(T, Ports, P0),
    nth0(T1, Ports, P1),
    nth0(T, Salas, S0),
    Coge #<==> (P0 #= 0 #/\ P1 #= I),
    Coge #==> (X0 #= S0),
    Deja #<==> (P0 #= I #/\ P1 #= 0).

% lista_dominio(+[2,3,4], -Dom): Dom = 2\/3\/4
lista_dominio([I|Is], Dom) :-
    foldl(union_dominio, Is, I, Dom).
union_dominio(X, D0, D0 \/ X).

% Cada hecho del caso es una restricción
imponer_hecho(Pos, _, ini_pos(P, S)) :-
    posicion(Pos, P, 0, X),
    num_sala(S, N),
    X #= N.
imponer_hecho(_, ArmasM, ini_arma(A, S)) :-
    memberchk(A-[S0|_]-[P0|_], ArmasM),
    num_sala(S, N),
    S0 #= N,
    P0 #= 0.
imponer_hecho(Pos, ArmasM, testimonio(W, F, T)) :-
    afirmacion(F, W, T, Pos, ArmasM).

% afirmacion(+Afirmacion, +Testigo, +T, +Pos, +Armas): lo que impone un
% testimonio si el testigo no miente. Tipos (lista cerrada):
%   at(P, S)            "vi a P en S"         P en S y el testigo también
%   no(at(P, S))        "P no estaba en S"    P no en S; el testigo en S
%   solo(S)             "estaba solo en S"    el testigo en S y nadie más
%   arma_en(A, S)       "A estaba en S"       A en el suelo de S; testigo en S
%   no(arma_en(A, S))   "A no estaba en S"    A no en el suelo de S; testigo en S
%   has(P, A)           "P llevaba A"         P lleva A; el testigo con P
% Si el testigo habla de sí mismo (P = testigo), no se añade nada más.
afirmacion(at(P, S), W, T, Pos, _) :-
    en_sala(Pos, P, T, S),
    testigo_en(Pos, W, P, T, S).
afirmacion(no(at(P, S)), W, T, Pos, _) :-
    num_sala(S, N),
    posicion(Pos, P, T, X),
    X #\= N,
    testigo_en(Pos, W, P, T, S).
afirmacion(solo(S), W, T, Pos, _) :-
    en_sala(Pos, W, T, S),
    num_sala(S, N),
    nadie_mas(Pos, W, T, N).
afirmacion(arma_en(A, S), W, T, Pos, ArmasM) :-
    en_sala(Pos, W, T, S),
    memberchk(A-Salas-Ports, ArmasM),
    nth0(T, Salas, Sa), nth0(T, Ports, Pa),
    num_sala(S, N),
    Pa #= 0, Sa #= N.
afirmacion(no(arma_en(A, S)), W, T, Pos, ArmasM) :-
    en_sala(Pos, W, T, S),
    memberchk(A-Salas-Ports, ArmasM),
    nth0(T, Salas, Sa), nth0(T, Ports, Pa),
    num_sala(S, N),
    Pa #\= 0 #\/ Sa #\= N.
afirmacion(has(P, A), W, T, Pos, ArmasM) :-
    memberchk(A-_-Ports, ArmasM),
    nth0(T, Ports, Pa),
    num_persona(P, I),
    Pa #= I,
    (   W == P
    ->  true
    ;   posicion(Pos, P, T, X),
        posicion(Pos, W, T, Y),
        X #= Y
    ).

% en_sala(+Pos, +P, +T, +S): P está en S en el instante T
en_sala(Pos, P, T, S) :-
    num_sala(S, N),
    posicion(Pos, P, T, X),
    X #= N.

% El testigo W, si habla de otra persona P, estaba en S
testigo_en(_, W, P, _, _) :- W == P, !.
testigo_en(Pos, W, _, T, S) :- en_sala(Pos, W, T, S).

% nadie_mas(+Pos, +W, +T, +N): nadie salvo W está en la sala N en T
% (tampoco el cuerpo de la víctima)
nadie_mas([], _, _, _).
nadie_mas([Q-Fila|Resto], W, T, N) :-
    (   Q == W
    ->  true
    ;   nth0(T, Fila, X),
        X #\= N
    ),
    nadie_mas(Resto, W, T, N).

posicion(Pos, P, T, X) :-
    memberchk(P-Fila, Pos),
    nth0(T, Fila, X).

% Condiciones extra que se pueden imponer al buscar una noche
%   culpable(C)              C es quien mata
%   hora_crimen(T)           el crimen ocurre en T (se usa al crear el modelo)
%   horas(Ts)                el crimen ocurre en uno de los instantes Ts
%   en(P, T, S)              P está en S en el instante T
%   arma(A, T, sala(S))      el arma A está en el suelo de S en T
%   arma(A, T, lleva(P))     P lleva el arma A en T
imponer_condicion(_, hora_crimen(_)).
imponer_condicion(_, horas(_)).
imponer_condicion(noche(_, _, Culpable, _, _), culpable(C)) :-
    num_persona(C, I),
    Culpable #= I.
imponer_condicion(noche(Pos, _, _, _, _), en(P, T, S)) :-
    posicion(Pos, P, T, X),
    num_sala(S, N),
    X #= N.
imponer_condicion(noche(_, ArmasM, _, _, _), arma(A, T, sala(S))) :-
    memberchk(A-Salas-Ports, ArmasM),
    nth0(T, Salas, Sa), nth0(T, Ports, Pa),
    num_sala(S, N),
    Pa #= 0, Sa #= N.
imponer_condicion(noche(_, ArmasM, _, _, _), arma(A, T, lleva(P))) :-
    memberchk(A-_-Ports, ArmasM),
    nth0(T, Ports, Pa),
    num_persona(P, I),
    Pa #= I.

% ---------------------------------------------------------------------
%  4. Buscar una noche
% ---------------------------------------------------------------------
% La propagación de CLP(FD) reduce los dominios pero no basta para
% asegurar que existe una noche: hay que asignar valor a todas las
% variables (labeling) hasta encontrar una noche concreta, que es la
% prueba de que existe. Si labeling falla, no existe ninguna.
%
% El ORDEN en que se asignan las variables decide si la búsqueda tarda
% milisegundos o minutos (las estrategias que no funcionaron están en
% docs/resolutor_v2.md). El que usamos:
%   1. El culpable.
%   2. Las armas implicadas (el arma homicida y las que aparecen en las
%      condiciones), en orden cronológico: en cada instante, quién la
%      lleva y dónde está. Al decidir quién lleva un arma, la sala de esa
%      persona queda fijada, y si no puede estar allí se ve enseguida.
%   3. El resto de armas (normalmente se quedan en el suelo).
%   4. Las personas implicadas (culpable, víctima y las de las
%      condiciones) en orden cronológico, y después el resto.
% Las personas solo se influyen entre sí a través de las armas. Fijadas
% las armas, cada persona depende casi solo de sí misma (su fila es una
% cadena de restricciones entre instantes seguidos), así que el resto
% se asigna casi sin volver atrás.

% existe_noche(+Hechos, +Condiciones, -Noche)
% Si las condiciones no dicen quién es el culpable o a qué hora fue el
% crimen, se prueba con cada sospechoso y cada hora posible (para
% ordenar las variables hay que saber quién es el culpable, y la hora
% del crimen decide qué restricciones se crean).
existe_noche(Hechos, Conds, M) :-
    once(( completar_condiciones(Conds, Tc, Conds1),
           crear_modelo(Hechos, Tc, M),
           maplist(imponer_condicion(M), Conds1),
           variables(M, Conds1, Vs),
           labeling([], Vs) )).

% completar_condiciones(+Conds, -Tc, -Conds1): fija culpable y hora
completar_condiciones(Conds, Tc, Conds1) :-
    (   memberchk(culpable(_), Conds)
    ->  Conds0 = Conds
    ;   sospechoso(C), Conds0 = [culpable(C)|Conds]
    ),
    (   memberchk(hora_crimen(Tc), Conds0)
    ->  Conds1 = Conds0
    ;   memberchk(horas(Ts), Conds0)        % solo estas horas
    ->  member(Tc, Ts), Conds1 = [hora_crimen(Tc)|Conds0]
    ;   horas_crimen(Ts), member(Tc, Ts), Conds1 = [hora_crimen(Tc)|Conds0]
    ).

% Como existe_noche/3, pero prefiere noches "tranquilas": primero
% intenta que nadie haga nada (acciones a 0) y solo activa una acción
% si hace falta. Se usa para mostrar una noche al usuario.
noche_tranquila(Hechos, Conds, M) :-
    once(( completar_condiciones(Conds, Tc, Conds1),
           crear_modelo(Hechos, Tc, M),
           maplist(imponer_condicion(M), Conds1),
           M = noche(_, _, _, Acciones, _),
           variables(M, Conds1, Vs),
           labeling([], Acciones),
           labeling([], Vs) )).

% ---------- Modelos reutilizables ----------
% Construir el modelo es una parte importante del coste de cada
% comprobación. Cuando hay que hacer muchas con la misma base (abducción,
% motivos de descarte, tablero, generador), se construye un modelo por
% hora posible del crimen y cada comprobación le añade sus hechos dentro
% de findall/3 o de \+ \+: al terminar, la vuelta atrás deshace lo
% añadido y el modelo queda como estaba para la siguiente.

% modelos(+Hechos, +Conds, -Bases): lista de base(Tc, Conds1, Noche),
% una por cada hora posible del crimen (las que fijan las condiciones,
% hora_crimen(T) u horas(Ts), o si no las del forense), con los hechos
% y las condiciones ya impuestos y Conds1 = [hora_crimen(Tc)|Conds]. Las
% horas en las que la propagación ya falla no aparecen. Se construye sin
% findall/3, que haría copias de las variables con restricciones.
modelos(Hechos, Conds, Bases) :-
    (   memberchk(hora_crimen(T), Conds) -> Ts = [T]
    ;   memberchk(horas(Ts), Conds) -> true
    ;   horas_crimen(Ts)
    ),
    modelos(Ts, Hechos, Conds, Bases).

modelos([], _, _, []).
modelos([Tc|Ts], Hechos, Conds, Bases) :-
    Conds1 = [hora_crimen(Tc)|Conds],
    (   crear_modelo(Hechos, Tc, M),
        maplist(imponer_condicion(M), Conds1)
    ->  Bases = [base(Tc, Conds1, M)|Bases1]
    ;   Bases = Bases1
    ),
    modelos(Ts, Hechos, Conds, Bases1).

% etiquetar_noche(+Noche, +Conds): busca una noche completa (labeling)
% en un modelo. Si las condiciones no fijan el culpable, se prueba con
% cada sospechoso que queda en el dominio (el orden de las variables
% depende de quién es el culpable).
etiquetar_noche(M, Conds) :-
    M = noche(_, _, Culpable, _, _),
    (   memberchk(culpable(_), Conds)
    ->  Conds1 = Conds
    ;   valor(Culpable, I),
        num_persona(C, I),
        Culpable = I,
        Conds1 = [culpable(C)|Conds]
    ),
    variables(M, Conds1, Vs),
    labeling([], Vs).

% hay_noche(+Bases, +Hechos): con los hechos añadidos, existe una noche
% en el modelo de alguna hora. No deja nada añadido a los modelos.
hay_noche(Bases, Hechos) :-
    \+ \+ ( member(base(_, Conds, M), Bases),
            M = noche(Pos, ArmasM, _, _, _),
            maplist(imponer_hecho(Pos, ArmasM), Hechos),
            etiquetar_noche(M, Conds) ).

% variables(+Noche, +Condiciones, -Vs): variables en el orden de arriba
variables(noche(Pos, ArmasM, Culpable, _, _), Conds, Vs) :-
    crimen_v2(_, ArmaC, V, _),
    findall(A, member(arma(A, _, _), Conds), AsCond),
    list_to_set([ArmaC|AsCond], AsRel),
    partition(es_de(AsRel), ArmasM, ArmasRel, ArmasResto),
    findall(P, ( member(culpable(P), Conds)
               ; P = V
               ; member(en(P, _, _), Conds)
               ; member(arma(_, _, lleva(P)), Conds) ),
            PsRel0),
    list_to_set(PsRel0, PsRel),
    partition(es_de(PsRel), Pos, PosRel, PosResto),
    maplist(vars_arma, ArmasRel, VA1),
    maplist(vars_arma, ArmasResto, VA2),
    cronologico(PosRel, VP1),
    cronologico(PosResto, VP2),
    append([[Culpable] | VA1], VAs1),
    append(VA2, VAs2),
    append([VAs1, VAs2, VP1, VP2], Vs).

% es_de(+Nombres, +Elemento): la clave del elemento (Persona-Fila o
% Arma-Salas-Portadores) está en la lista de nombres
es_de(Nombres, Nombre-_) :- atom(Nombre), !, memberchk(Nombre, Nombres).
es_de(Nombres, Nombre-_-_) :- memberchk(Nombre, Nombres).

% Variables de un arma, instante a instante: quién la lleva y dónde está
vars_arma(_-Salas-Ports, Vs) :-
    maplist(portador_y_sala, Ports, Salas, Pares),
    append(Pares, Vs).

portador_y_sala(P, S, [P, S]).

% Filas de personas, instante a instante: todas en el 0, todas en el 1...
cronologico([], []) :- !.
cronologico(Pos, Vs) :-
    pairs_values(Pos, Filas),
    transpose(Filas, PorInstante),
    append(PorInstante, Vs).

% ---------------------------------------------------------------------
%  5. Abducción: la explicación más sencilla
% ---------------------------------------------------------------------
testigos(Ws) :-
    (   setof(W, F^T^testimonio(W, F, T), Ws) -> true ; Ws = [] ).

% combinacion(+K, +Lista, -Subconjunto): subconjuntos de tamaño K
combinacion(0, _, []) :- !.
combinacion(K, [X|Xs], [X|Ys]) :- K1 is K - 1, combinacion(K1, Xs, Ys).
combinacion(K, [_|Xs], Ys) :- K > 0, combinacion(K, Xs, Ys).

% C pudo ser el culpable si los mentirosos son Ms
puede_ser_culpable(Ms, C) :-
    hechos(Ms, Hs),
    existe_noche(Hs, [culpable(C)], _).

% culpables_posibles(+Ms, -Cs): todos los sospechosos que pudieron ser
% el culpable si los mentirosos son Ms (en el orden en que los declara
% el caso). Da lo mismo que probar puede_ser_culpable/2 con cada uno,
% pero crea un solo modelo por hora posible del crimen, con el culpable
% como variable:
%   - si la propagación ya falla, no hay ninguna noche con esos
%     mentirosos y no hace falta probar a nadie;
%   - si no, el dominio de la variable Culpable dice qué sospechosos
%     siguen siendo candidatos, y solo para ellos se busca una noche
%     completa (la propagación no basta para asegurar que exista).
% Los modelos base (reglas, pistas y estado inicial, sin testimonios)
% se construyen una vez y sirven para todas las hipótesis de mentirosos:
% los testimonios de cada hipótesis se añaden dentro de findall/3.
culpables_posibles(Ms, Cs) :-
    bases_abduccion(Bases),
    culpables_posibles(Bases, Ms, Cs).

bases_abduccion(Bases) :-
    hechos_iniciales(H0),
    modelos(H0, [], Bases).

culpables_posibles(Bases, Ms, Cs) :-
    testimonios_creidos(Ms, Ts),
    findall(C,
            ( member(base(Tc, _, M), Bases),
              M = noche(Pos, ArmasM, Culpable, _, _),
              maplist(imponer_hecho(Pos, ArmasM), Ts),
              valor(Culpable, I),            % cada candidato que queda
              num_persona(C, I),
              once(( Culpable = I,           % (valor/2 no ata la variable)
                     variables(M, [culpable(C), hora_crimen(Tc)], Vs),
                     labeling([], Vs) )) ),
            Cs0),
    findall(C, ( sospechoso(C), memberchk(C, Cs0) ), Cs).

% explicaciones_v2(-Lista): pares Mentirosos-Culpable con el menor
% número de mentirosos posible. Lista vacía si no hay ninguna.
explicaciones_v2(Expls) :-
    crimen_v2(_, _, _, _),
    bases_abduccion(Bases),
    testigos(Ws),
    max_mentiras(Max),
    between(0, Max, K),
    findall(Ms-C,
            ( combinacion(K, Ws, Ms),
              culpables_posibles(Bases, Ms, Cs),
              member(C, Cs) ),
            Expls),
    Expls \== [],
    !.
explicaciones_v2([]).

% solucion_unica_v2(-Culpable, -Mentirosos): mismo contrato que
% solucion_unica/2 del v1.
solucion_unica_v2(C, Ms) :-
    explicaciones_v2(Expls),
    findall(C1, member(_-C1, Expls), Cs0),
    sort(Cs0, [C]),
    memberchk(Ms-C, Expls).

% ---------------------------------------------------------------------
%  6. Por qué se descarta a alguien: núcleo de hechos incompatibles
% ---------------------------------------------------------------------
% motivo_v2(+Ms, +P, -Nucleo): P no pudo ser el culpable (si los
% mentirosos son Ms), y Nucleo es un conjunto mínimo de hechos del caso
% que, junto con las reglas y las pistas, ya lo hace imposible.
% Falla si P sí pudo hacerlo.
motivo_v2(Ms, P, Nucleo) :-
    hechos(Ms, Hs),
    nucleo(Hs, [culpable(P)], Nucleo).

% nucleo(+Hechos, +Conds, -Nucleo): falla si con Hechos y Conds hay
% alguna noche. Si no la hay, se prueba a quitar cada hecho; si sin él
% sigue sin haber ninguna noche, sobra y se quita. Los que quedan son
% todos necesarios (si se quita cualquiera, ya hay noche).
% Los modelos base solo llevan las reglas, las pistas y las condiciones;
% cada comprobación les añade los hechos que toca (ver hay_noche/2).
nucleo(Hechos, Conds, Nucleo) :-
    modelos([], Conds, Bases),
    \+ hay_noche(Bases, Hechos),
    nucleo(Hechos, [], Bases, Nucleo).

nucleo([], Necesarios, _, Necesarios).
nucleo([H|Hs], Necesarios, Bases, Nucleo) :-
    append(Necesarios, Hs, SinH),
    (   \+ hay_noche(Bases, SinH)
    ->  nucleo(Hs, Necesarios, Bases, Nucleo)
    ;   append(Necesarios, [H], Necesarios1),
        nucleo(Hs, Necesarios1, Bases, Nucleo)
    ).

% ---------------------------------------------------------------------
%  7. Reconstrucción de la noche
% ---------------------------------------------------------------------
% tablero_v2(+Ms, +C, -tablero(FilasPersonas, FilasArmas, Horas))
%   FilasPersonas: Persona-[T-Salas, ...]  salas donde pudo estar en T
%   FilasArmas:    Arma-[T-Estados, ...]   estados: sala(S) o lleva(P)
%   Horas:         instantes en los que pudo ocurrir el crimen
% Solo aparece lo que es posible en alguna noche compatible con el caso
% (con mentirosos Ms y culpable C).
%
% Armas: solo las que menciona el caso (el arma homicida y las de los
% testimonios). De las demás solo se sabe dónde empezaron, así que casi
% cualquiera pudo moverlas; demostrar cada imposibilidad sobre ellas
% era lo más lento del tablero y no aportaba nada.
%
% Cómo se calcula:
%  1. Se crea el modelo (uno por cada hora posible del crimen): la
%     propagación ya quita de los dominios casi todo lo imposible. Lo que
%     queda son los candidatos.
%  2. Cada noche que se encuentra demuestra a la vez muchos candidatos
%     (todo lo que pasa en ella es posible).
%  3. Para cada candidato aún sin demostrar se busca una noche que lo
%     cumpla. Si no existe, el candidato es imposible.
tablero_v2(Ms, C, tablero(FilasP, FilasA, Horas)) :-
    hechos(Ms, Hs),
    % Un modelo por hora del forense, que se reutiliza para todos los
    % candidatos (construirlo es una parte importante del coste). Solo
    % se quedan las horas en las que hay alguna noche: si no, cada
    % imposibilidad se demostraría una vez por cada hora del intervalo.
    modelos(Hs, [culpable(C)], Bases0),
    include(base_con_noche, Bases0, Bases),
    findall(Tc, member(base(Tc, _, _), Bases), Horas),
    findall(Afs, ( member(base(_, _, M), Bases), afirmaciones(M, Afs) ), Listas),
    append(Listas, Candidatos0),
    armas_del_caso(AsCaso),
    exclude(arma_sin_datos(AsCaso), Candidatos0, Candidatos1),
    sort(Candidatos1, Candidatos),
    % Una primera noche cualquiera (la de la primera hora posible)
    Bases = [base(_, Conds0, M0)|_],
    findall(Afs, once(( etiquetar_noche(M0, Conds0), afirmaciones(M0, Afs) )),
            [Vistos0]),
    foldl(comprobar_candidato(Bases), Candidatos, Vistos0, Posibles),
    filas_tablero(Posibles, AsCaso, FilasP, FilasA).

base_con_noche(base(_, Conds, M)) :-
    \+ \+ etiquetar_noche(M, Conds).

% armas_del_caso(-As): el arma homicida y las que salen en testimonios
armas_del_caso(As) :-
    crimen_v2(_, ArmaC, _, _),
    findall(A, ( testimonio(_, F, _), arma_de_afirmacion(F, A) ), As0),
    armas(Todas),
    include(mencionada([ArmaC|As0]), Todas, As).

mencionada(Lista, A) :- memberchk(A, Lista).

arma_de_afirmacion(arma_en(A, _), A).
arma_de_afirmacion(no(arma_en(A, _)), A).
arma_de_afirmacion(has(_, A), A).

arma_sin_datos(AsCaso, arma(A, _, _)) :- \+ memberchk(A, AsCaso).

% comprobar_candidato(+Bases, +Cand, +Vistos, -Vistos1)
% Busca, en el modelo de alguna hora, una noche que cumpla Cand. Las
% restricciones se añaden dentro de findall/3: al terminar se deshacen
% y el modelo queda como estaba para el siguiente candidato. Lo que se
% guarda es una copia de lo que pasa en la noche encontrada.
comprobar_candidato(Bases, Cand, Vistos, Vistos1) :-
    (   ord_memberchk(Cand, Vistos)
    ->  Vistos1 = Vistos
    ;   findall(Afs,
                once(( member(base(Tc, Conds, M), Bases),
                       hora_compatible(Cand, Tc),
                       imponer_condicion(M, Cand),
                       etiquetar_noche(M, [Cand|Conds]),
                       afirmaciones(M, Afs) )),
                [Nuevos])
    ->  ord_union(Vistos, Nuevos, Vistos1)
    ;   Vistos1 = Vistos
    ).

% Un candidato hora_crimen(T) solo se puede cumplir en el modelo de T
hora_compatible(hora_crimen(T), Tc) :- !, T =:= Tc.
hora_compatible(_, _).

% afirmaciones(+Noche, -Lista): todo lo que los dominios actuales
% permiten. Si la noche está completa (sin variables), es exactamente
% lo que pasa en ella.
afirmaciones(noche(Pos, ArmasM, _, _, Tc), [hora_crimen(Tc)|Afs]) :-
    salas(Ss), personas(Ps),
    findall(en(P, T, S),
            ( member(P-Fila, Pos),
              nth0(T, Fila, X),
              valor(X, N), nth1(N, Ss, S) ),
            A1),
    findall(arma(A, T, Estado),
            ( member(A-Salas-Ports, ArmasM),
              nth0(T, Ports, Pa), nth0(T, Salas, Sa),
              valor(Pa, IP),
              (   IP =:= 0
              ->  valor(Sa, NS), nth1(NS, Ss, S), Estado = sala(S)
              ;   nth1(IP, Ps, Q), Estado = lleva(Q)
              ) ),
            A2),
    append(A1, A2, Afs0),
    sort(Afs0, Afs).

% valor(+X, -V): cada valor que queda en el dominio de X
valor(X, V) :-
    fd_dom(X, Dom),
    V in Dom,
    label([V]).

filas_tablero(Posibles, As, FilasP, FilasA) :-
    personas(Ps), ultimo_instante(TMax),
    findall(P-Fila,
            ( member(P, Ps),
              findall(T-Salas,
                      ( between(0, TMax, T),
                        findall(S, member(en(P, T, S), Posibles), Salas) ),
                      Fila) ),
            FilasP),
    findall(A-Fila,
            ( member(A, As),
              findall(T-Ests,
                      ( between(0, TMax, T),
                        findall(E, member(arma(A, T, E), Posibles), Ests) ),
                      Fila) ),
            FilasA).

% noche_v2(+Ms, +C, -Eventos): una noche completa compatible con el caso,
% como lista de happens(Evento, Instante) ordenada por instante. Usa los
% mismos eventos que solucion_XX.pl, así que verificacion.pl la puede
% comprobar.
noche_v2(Ms, C, Eventos) :-
    hechos(Ms, Hs),
    noche_tranquila(Hs, [culpable(C)], M),
    eventos(M, Eventos).

eventos(noche(Pos, ArmasM, IC, _, Tc), Eventos) :-
    salas(Ss), personas(Ps),
    crimen_v2(SalaC, ArmaC, V, _),
    findall(T-move(P, De, A),
            ( member(P-Fila, Pos),
              nth0(T, Fila, X0), T1 is T + 1, nth0(T1, Fila, X1),
              X0 =\= X1,
              nth1(X0, Ss, De), nth1(X1, Ss, A) ),
            E1),
    findall(T-Ev,
            ( member(Arma-Salas-Ports, ArmasM),
              nth0(T, Ports, P0), T1 is T + 1, nth0(T1, Ports, P1),
              nth0(T, Salas, S0), nth1(S0, Ss, Sala),
              (   P0 =:= 0, P1 > 0
              ->  nth1(P1, Ps, Q), Ev = take(Q, Arma, Sala)
              ;   P0 > 0, P1 =:= 0
              ->  nth1(P0, Ps, Q), Ev = drop(Q, Arma, Sala)
              ) ),
            E2),
    nth1(IC, Ps, C),
    append([E1, E2, [Tc-kill(C, V, ArmaC, SalaC)]], E0),
    msort(E0, E),
    findall(happens(Ev, T), member(T-Ev, E), Eventos).

% ---------------------------------------------------------------------
%  8. Explicaciones para el usuario
% ---------------------------------------------------------------------
resolver_v2 :-
    (   crimen_v2(SC, Arma, V, _)
    ->  true
    ;   format("Faltan pistas del crimen (cuerpo, hora o arma)~n"), fail
    ),
    horas_crimen(Ts),
    texto_horas(Ts, Hc),
    format("~n=== El crimen ===~n"),
    format("  Victima: ~w | Sala: ~w | Hora: ~w | Arma: ~w~n",
           [V, SC, Hc, Arma]),
    explicaciones_v2(Expls),
    (   Expls == []
    ->  format("~n=== Si todos dicen la verdad ===~n"),
        explicar_hipotesis([]),
        max_mentiras(Max),
        format("~nNo hay ninguna explicacion con ~w mentirosos o menos.~n", [Max])
    ;   Expls = [Ms0-_|_],
        (   Ms0 \== []
        ->  format("~n=== Si todos dicen la verdad ===~n"),
            explicar_hipotesis([]),
            format("  Nadie pudo hacerlo: alguien miente.~n")
        ;   true
        ),
        format("~n=== Explicacion mas sencilla ===~n"),
        findall(Ms, member(Ms-_, Expls), Hs0), sort(Hs0, Hs),
        forall(member(Ms, Hs), explicar_hipotesis(Ms)),
        findall(C, member(_-C, Expls), Cs0), sort(Cs0, Cs),
        format("~n=== Veredicto ===~n"),
        (   Cs = [C]
        ->  format("  Culpable: ~w~n", [C]),
            forall(member(Ms-C, Expls),
                   ( mostrar_tablero(Ms, C), mostrar_noche(Ms, C) ))
        ;   format("  El caso NO tiene solucion unica. Posibles culpables: ~w~n", [Cs])
        )
    ).

explicar_hipotesis(Ms) :-
    texto_mentirosos(Ms, TM),
    format("  Mienten: ~w~n", [TM]),
    hechos(Ms, Hs),
    (   nucleo(Hs, [], Nucleo)            % solo si no hay ninguna noche
    ->  format("    Los hechos se contradicen: no hay ninguna noche posible con~n"),
        escribir_hechos(Nucleo)
    ;   forall(sospechoso(P), explicar_sospechoso(Ms, P))
    ).

explicar_sospechoso(Ms, P) :-
    (   puede_ser_culpable(Ms, P)
    ->  format("    ~w: PUDO HACERLO~n", [P])
    ;   motivo_v2(Ms, P, Nucleo),
        format("    ~w: descartado, no pudo hacerlo si a la vez~n", [P]),
        escribir_hechos(Nucleo)
    ).

escribir_hechos([]) :-
    format("      - (bastan las pistas de la policia)~n").
escribir_hechos([H|Hs]) :-
    forall(member(X, [H|Hs]),
           ( texto_hecho(X, Txt), format("      - ~w~n", [Txt]) )).

texto_hecho(ini_pos(P, S), Txt) :-
    format(atom(Txt), 'a las 21:00 ~w estaba en ~w (al empezar la noche)', [P, S]).
texto_hecho(ini_arma(A, S), Txt) :-
    format(atom(Txt), 'a las 21:00 el arma ~w estaba en ~w (al empezar la noche)', [A, S]).
texto_hecho(testimonio(W, F, T), Txt) :-
    hora(T, H),
    texto_afirmacion(F, W, Frase),
    format(atom(Txt), '~w dice que a las ~w ~w', [W, H, Frase]).

% texto_afirmacion(+Afirmacion, +Testigo, -Frase)
texto_afirmacion(at(W, S), W, F) :- !,
    format(atom(F), 'estaba en ~w', [S]).
texto_afirmacion(at(P, S), _, F) :-
    format(atom(F), 'estaba en ~w con ~w', [S, P]).
texto_afirmacion(no(at(W, S)), W, F) :- !,
    format(atom(F), 'no estaba en ~w', [S]).
texto_afirmacion(no(at(P, S)), _, F) :-
    format(atom(F), 'estaba en ~w y ~w no estaba alli', [S, P]).
texto_afirmacion(solo(S), _, F) :-
    format(atom(F), 'estaba en ~w y no habia nadie mas', [S]).
texto_afirmacion(arma_en(A, S), _, F) :-
    format(atom(F), 'estaba en ~w y el arma ~w estaba alli', [S, A]).
texto_afirmacion(no(arma_en(A, S)), _, F) :-
    format(atom(F), 'estaba en ~w y el arma ~w no estaba alli', [S, A]).
texto_afirmacion(has(W, A), W, F) :- !,
    format(atom(F), 'llevaba el arma ~w', [A]).
texto_afirmacion(has(P, A), _, F) :-
    format(atom(F), 'estaba con ~w y ~w llevaba el arma ~w', [P, P, A]).

texto_mentirosos([], nadie) :- !.
texto_mentirosos(Ms, Txt) :- atomic_list_concat(Ms, ', ', Txt).

% texto_horas(+Ts, -Txt): '22:30' o 'entre 22:00 y 22:30'
texto_horas([T], H) :- !, hora(T, H).
texto_horas(Ts, Txt) :-
    min_list(Ts, T1), max_list(Ts, T2),
    hora(T1, H1), hora(T2, H2),
    format(atom(Txt), 'entre ~w y ~w', [H1, H2]).

mostrar_tablero(Ms, C) :-
    tablero_v2(Ms, C, tablero(FilasP, FilasA, Horas)),
    texto_mentirosos(Ms, TM),
    format("~n=== Reconstruccion de la noche (mienten: ~w; culpable: ~w) ===~n", [TM, C]),
    format("  Donde pudo estar cada persona y cada arma. Con varias opciones,~n"),
    format("  los hechos del caso no permiten saber cual fue (marcado con ?).~n"),
    horas_crimen(TsForense),
    (   TsForense = [_, _|_]
    ->  maplist(hora, Horas, HsTxt),
        atomic_list_concat(HsTxt, ' / ', HTxt),
        format("~n  Hora del crimen: ~w~n", [HTxt])
    ;   true
    ),
    crimen_v2(_, _, V, _),
    format("~n  Personas~n"),
    forall(member(P-Fila, FilasP),
           ( estado_vida(P, V, Horas, Fila, Fila1), escribir_fila(P, Fila1) )),
    format("~n  Armas~n"),
    forall(member(A-Fila, FilasA), escribir_fila(A, Fila)),
    armas(Todas),
    pairs_keys(FilasA, ConFila),
    subtract(Todas, ConFila, SinDatos),
    (   SinDatos == []
    ->  true
    ;   atomic_list_concat(SinDatos, ', ', TxtSD),
        format("    sin datos (ningun hecho habla de ellas despues de las 21:00): ~w~n", [TxtSD])
    ).

% Marca los instantes en los que la víctima ya está muerta (o puede
% estarlo, si no se sabe exactamente a qué hora fue el crimen)
estado_vida(P, V, Horas, Fila, Fila1) :-
    min_list(Horas, TMin), max_list(Horas, TMax),
    findall(T-(Ops-Estado),
            ( member(T-Ops, Fila),
              (   P == V, T > TMax -> Estado = muerto
              ;   P == V, T > TMin -> Estado = quiza_muerto
              ;   Estado = vivo
              ) ),
            Fila1).

escribir_fila(Nombre, Fila) :-
    format("    ~w~n", [Nombre]),
    tramos(Fila, Tramos),
    forall(member(tramo(T0, T1, Ops), Tramos), escribir_tramo(T0, T1, Ops)).

% tramos(+[T-Ops...], -Tramos): junta instantes seguidos con lo mismo
tramos([], []).
tramos([T-Ops|R], [tramo(T, TF, Ops)|Ts]) :-
    mismo_tramo(Ops, R, T, TF, Resto),
    tramos(Resto, Ts).

mismo_tramo(Ops, [T1-Ops1|R], _, TF, Resto) :-
    Ops1 == Ops, !,
    mismo_tramo(Ops, R, T1, TF, Resto).
mismo_tramo(_, R, T, T, R).

escribir_tramo(T0, T1, Ops0) :-
    hora(T0, H0),
    (   T0 =:= T1
    ->  Rango = H0
    ;   hora(T1, H1), format(atom(Rango), '~w-~w', [H0, H1])
    ),
    (   Ops0 = Ops-Estado                       % fila de una persona
    ->  texto_salas(Ops, Txt),
        (   Estado == muerto       -> Sufijo = ' (muerto)'
        ;   Estado == quiza_muerto -> Sufijo = ' (vivo o muerto)'
        ;   Sufijo = ''
        )
    ;   Ops = Ops0,                             % fila de un arma
        texto_arma(Ops, Txt),
        Sufijo = ''
    ),
    (   Ops = [_, _|_] -> Duda = '  ?' ; Duda = '' ),
    format("      ~w~t~20|~w~w~w~n", [Rango, Txt, Sufijo, Duda]).

% "salon / vestibulo", o "cualquier sala" si son todas
texto_salas(Ss, Txt) :-
    (   salas(Todas), msort(Ss, Orden), msort(Todas, Orden)
    ->  Txt = 'cualquier sala'
    ;   atomic_list_concat(Ss, ' / ', Txt)
    ).

% "en cocina / comedor, o la lleva luis / marta"
texto_arma(Ops, Txt) :-
    findall(S, member(sala(S), Ops), Ss),
    findall(P, member(lleva(P), Ops), Ps),
    (   Ss == [] -> Partes0 = []
    ;   texto_salas(Ss, TS), format(atom(T1), 'en ~w', [TS]), Partes0 = [T1]
    ),
    (   Ps == [] -> Partes = Partes0
    ;   atomic_list_concat(Ps, ' / ', TP),
        format(atom(T2), 'la lleva ~w', [TP]),
        append(Partes0, [T2], Partes)
    ),
    atomic_list_concat(Partes, ', o ', Txt).

mostrar_noche(Ms, C) :-
    noche_v2(Ms, C, Eventos),
    format("~n=== Una noche completa compatible con el caso (puede haber otras) ===~n"),
    forall(member(happens(E, T), Eventos),
           ( hora(T, H), format("  ~w  ~w~n", [H, E]) )).
