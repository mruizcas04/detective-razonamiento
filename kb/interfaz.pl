:- encoding(utf8).
% =====================================================================
%  PUENTE CON LA INTERFAZ (Streamlit)
%  La interfaz no razona: le pide a Prolog los datos del caso, el
%  veredicto, los motivos de descarte, el tablero y la noche, y solo
%  los dibuja. Todo se devuelve como JSON (términos estructurados, sin
%  texto): las frases las escribe la interfaz.
%
%  Cada petición empieza cargando el caso desde su fichero, después de
%  borrar el caso anterior (también la solución, si la había): así el
%  resolutor nunca ve una solución, y da igual qué caso se consultó antes
%  o si el generador acaba de dejar otro caso en memoria.
%
%  Uso (desde Python, generator/prolog.py):
%     interfaz:consulta_json(Fichero, '{"que": "veredicto"}', Salida)
%  Peticiones (campo "que"):
%     caso                         reparto, estado inicial, testimonios y pistas
%     veredicto                    explicaciones más sencillas y culpable único
%     motivos   + mentirosos       por qué se descarta a cada sospechoso
%     contradiccion                por qué no puede ser que nadie mienta
%     tablero   + mentirosos, culpable   dónde pudo estar cada uno
%     solucion  + fichero          lo que pasó de verdad (solucion_XX.pl)
% =====================================================================

:- module(interfaz, [consulta_json/3, cargar_caso/1]).

:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- if(exists_source(library(json))).
:- use_module(library(json)).
:- else.
:- use_module(library(http/json)).
:- endif.

% ---------------------------------------------------------------------
%  1. Cargar un caso
% ---------------------------------------------------------------------
% Los hechos del caso y de la solución viven en el módulo user (allí
% los leen las reglas y los resolutores).
predicado_de_caso(victima(_)).
predicado_de_caso(sospechoso(_)).
predicado_de_caso(arma(_)).
predicado_de_caso(initially(_)).
predicado_de_caso(testimonio(_, _, _)).
predicado_de_caso(pista(_)).
predicado_de_caso(happens(_, _)).          % (de la solución)
predicado_de_caso(culpable(_)).            % (de la solución)
predicado_de_caso(mentiroso(_)).           % (de la solución)

borrar_caso :-
    forall(predicado_de_caso(H), retractall(user:H)).

% cargar_caso(+Fichero): borra el caso anterior y añade los hechos del
% fichero. Se leen término a término (en vez de consult/1) para no
% mezclar los ficheros cargados ni avisar de cláusulas redefinidas.
cargar_caso(Fichero) :-
    borrar_caso,
    anadir_hechos(Fichero).

anadir_hechos(Fichero) :-
    setup_call_cleanup(
        open(Fichero, read, S, [encoding(utf8)]),
        leer_hechos(S),
        close(S)).

leer_hechos(S) :-
    read_term(S, T, []),
    (   T == end_of_file
    ->  true
    ;   anadir_hecho(T),
        leer_hechos(S)
    ).

anadir_hecho((:- _)) :- !.                 % directivas (encoding)
anadir_hecho(T) :-
    (   predicado_de_caso(T)
    ->  assertz(user:T)
    ;   true                               % otra cosa: se ignora
    ).

% ---------------------------------------------------------------------
%  2. Peticiones
% ---------------------------------------------------------------------
consulta_json(Fichero, PeticionTxt, SalidaTxt) :-
    atom_json_dict(PeticionTxt, Peticion, [value_string_as(atom)]),
    cargar_caso(Fichero),
    (   catch(responder(Peticion.que, Peticion, Salida), E, true)
    ->  (   var(E) -> true
        ;   term_string(E, Txt), Salida = _{error: Txt}
        )
    ;   Salida = _{error: "la consulta ha fallado"}
    ),
    borrar_caso,
    atom_json_dict(SalidaTxt, Salida, [width(0)]).

% --- Datos del caso (lo que ve el detective)
responder(caso, _, _{victima: V, sospechosos: Ss, armas: As,
                     salas: Salas, puertas: Puertas, horas: Horas,
                     personas_inicio: PI, armas_inicio: AI,
                     testimonios: Ts, pistas: Pistas}) :-
    user:victima(V),
    findall(S, user:sospechoso(S), Ss),
    findall(A, user:arma(A), As),
    findall(S, user:sala(S), Salas),
    findall([A, B], user:puerta(A, B), Puertas),
    findall(H, ( user:instante(T), user:hora(T, H) ), Horas),
    findall(_{persona: P, sala: S}, user:initially(at(P, S)), PI),
    findall(D, ( user:initially(F), arma_inicial(F, D) ), AI),
    findall(_{testigo: W, instante: T, hora: H, afirmacion: D},
            ( user:testimonio(W, F, T), user:hora(T, H), afirmacion(F, D) ),
            Ts),
    pistas(Pistas).

% --- Veredicto del resolutor
responder(veredicto, _, _{explicaciones: Ex, culpables: Cs, culpable: C,
                          mentirosos_minimos: K, max_mentiras: Max}) :-
    resolutor_v2:explicaciones_v2(Expls),
    findall(_{mentirosos: Ms, culpable: C1}, member(Ms-C1, Expls), Ex),
    findall(C1, member(_-C1, Expls), Cs0),
    sort(Cs0, Cs),
    (   Cs = [C] -> true ; C = null ),
    (   Expls = [Ms0-_|_] -> length(Ms0, K) ; K = null ),
    resolutor_v2:max_mentiras(Max).

% --- Motivos de descarte de cada sospechoso, si mienten Ms
% Un sospechoso que pudo hacerlo sale con "pudo": true. El núcleo es un
% conjunto mínimo de hechos que, con las reglas y las pistas, lo hace
% imposible (motivo_v2/3).
responder(motivos, Pet, Filas) :-
    Ms = Pet.mentirosos,
    resolutor_v2:bases_abduccion(Bases),
    resolutor_v2:culpables_posibles(Bases, Ms, Cs),
    findall(Fila,
            ( user:sospechoso(P), fila_motivo(Ms, Cs, P, Fila) ),
            Filas).

% --- Si todos dicen la verdad no hay ninguna noche: ¿por qué?
responder(contradiccion, _, _{hay_noche: false, nucleo: Hechos}) :-
    resolutor_v2:hechos([], Hs),
    resolutor_v2:nucleo(Hs, [], Nucleo),
    !,
    maplist(hecho, Nucleo, Hechos).
responder(contradiccion, _, _{hay_noche: true, nucleo: []}).

% --- Tablero: dónde pudo estar cada persona y cada arma
responder(tablero, Pet, _{personas: FP, armas: FA, horas_crimen: Horas,
                          armas_sin_datos: SinDatos}) :-
    Ms = Pet.mentirosos, C = Pet.culpable,
    resolutor_v2:tablero_v2(Ms, C, tablero(FilasP, FilasA, Horas)),
    resolutor_v2:crimen_v2(_, _, V, _),
    min_list(Horas, TMin), max_list(Horas, TMax),
    findall(_{persona: P, celdas: Celdas},
            ( member(P-Fila, FilasP),
              findall(_{instante: T, salas: Salas, vida: Vida},
                      ( member(T-Salas, Fila),
                        vida(P, V, T, TMin, TMax, Vida) ),
                      Celdas) ),
            FP),
    findall(_{arma: A, celdas: Celdas},
            ( member(A-Fila, FilasA),
              findall(_{instante: T, estados: Ests},
                      ( member(T-Es, Fila), maplist(estado_arma, Es, Ests) ),
                      Celdas) ),
            FA),
    findall(A, user:arma(A), Todas),
    pairs_keys(FilasA, ConFila),
    subtract(Todas, ConFila, SinDatos).

% --- La solución (lo que pasó de verdad). Solo la interfaz la carga, y
% se borra al terminar la petición.
responder(solucion, Pet, Noche) :-
    anadir_hechos(Pet.fichero),
    findall(happens(E, T), user:happens(E, T), Eventos0),
    sort(2, @=<, Eventos0, Eventos),
    user:culpable(C),
    findall(M, user:mentiroso(M), Ms),
    % Las mentiras: los testimonios que son falsos en la noche real
    % (testimonio_cierto/3 de verificacion.pl)
    findall(_{testigo: W, instante: T, hora: H, afirmacion: D},
            ( user:testimonio(W, F, T), \+ user:testimonio_cierto(W, F, T),
              user:hora(T, H), afirmacion(F, D) ),
            Mentiras),
    retractall(user:happens(_, _)),        % noche_json/2 los vuelve a poner
    noche_json(Eventos, Noche0),
    Noche = Noche0.put(_{culpable: C, mentirosos: Ms, mentiras: Mentiras}).

% ---------------------------------------------------------------------
%  3. De términos a JSON
% ---------------------------------------------------------------------
arma_inicial(arma_en(A, S), _{arma: A, sala: S}).
arma_inicial(has(P, A), _{arma: A, persona: P}).

pistas(_{victima: V, sala: S, instante_cuerpo: Tb, hora_cuerpo: Hb,
         arma: A, horas_crimen: Ts, texto_horas: Txt}) :-
    resolutor_v2:crimen_v2(S, A, V, Tb),
    user:hora(Tb, Hb),
    resolutor_v2:horas_crimen(Ts),
    (   user:pista(hora_crimen(T1, T2))
    ->  user:hora(T1, H1), user:hora(T2, H2), Txt = [H1, H2]
    ;   user:pista(hora_crimen(T)), user:hora(T, H), Txt = [H]
    ).

afirmacion(at(P, S),           _{tipo: at, persona: P, sala: S}).
afirmacion(no(at(P, S)),       _{tipo: no_at, persona: P, sala: S}).
afirmacion(solo(S),            _{tipo: solo, sala: S}).
afirmacion(arma_en(A, S),      _{tipo: arma_en, arma: A, sala: S}).
afirmacion(no(arma_en(A, S)),  _{tipo: no_arma_en, arma: A, sala: S}).
afirmacion(has(P, A),          _{tipo: has, persona: P, arma: A}).

hecho(ini_pos(P, S), _{tipo: ini_pos, persona: P, sala: S}).
hecho(ini_arma(A, S), _{tipo: ini_arma, arma: A, sala: S}).
hecho(testimonio(W, F, T), _{tipo: testimonio, testigo: W, instante: T,
                             hora: H, afirmacion: D}) :-
    user:hora(T, H),
    afirmacion(F, D).

evento(move(P, De, A), _{tipo: move, persona: P, de: De, a: A}).
evento(take(P, Ar, S), _{tipo: take, persona: P, arma: Ar, sala: S}).
evento(drop(P, Ar, S), _{tipo: drop, persona: P, arma: Ar, sala: S}).
evento(kill(P, V, Ar, S), _{tipo: kill, persona: P, victima: V, arma: Ar,
                            sala: S}).

estado_arma(sala(S), _{sala: S}).
estado_arma(lleva(P), _{lleva: P}).

% vida(+P, +Victima, +T, +TMin, +TMax, -Vida): si la víctima está viva en T
% (el crimen tiene efecto en el instante siguiente)
vida(P, V, T, _, TMax, muerto)       :- P == V, T > TMax, !.
vida(P, V, T, TMin, _, quiza_muerto) :- P == V, T > TMin, !.
vida(_, _, _, _, _, vivo).

% ---------------------------------------------------------------------
%  4. Motivos
% ---------------------------------------------------------------------
fila_motivo(_, Cs, P, _{persona: P, pudo: true, nucleo: []}) :-
    memberchk(P, Cs), !.
fila_motivo(Ms, _, P, _{persona: P, pudo: false, nucleo: Hechos}) :-
    resolutor_v2:motivo_v2(Ms, P, Nucleo),
    maplist(hecho, Nucleo, Hechos).

% ---------------------------------------------------------------------
%  5. Una noche concreta: eventos y dónde está cada cosa en cada instante
% ---------------------------------------------------------------------
% Los eventos se añaden un momento a user:happens/2 para preguntar a las
% reglas del Event Calculus (holdsAt/2) por el estado en cada instante,
% y se quitan después.
noche_json(Eventos, _{eventos: Evs, estados: Estados}) :-
    findall(_{instante: T, hora: H, evento: D},
            ( member(happens(E, T), Eventos), user:hora(T, H), evento(E, D) ),
            Evs),
    setup_call_cleanup(
        forall(member(happens(E, T), Eventos), assertz(user:happens(E, T))),
        findall(Estado, ( user:instante(T), estado_en(T, Estado) ), Estados),
        retractall(user:happens(_, _))).

estado_en(T, _{instante: T, hora: H, personas: Ps, armas: As}) :-
    user:hora(T, H),
    findall(_{persona: P, sala: S, vivo: Vivo},
            ( user:persona(P), once(user:holdsAt(at(P, S), T)),
              ( user:holdsAt(alive(P), T) -> Vivo = true ; Vivo = false ) ),
            Ps),
    findall(D, ( user:arma(A), donde_arma(A, T, D) ), As).

donde_arma(A, T, _{arma: A, sala: S, lleva: P}) :-
    user:holdsAt(has(P, A), T), !,
    once(user:holdsAt(at(P, S), T)).
donde_arma(A, T, _{arma: A, sala: S, lleva: null}) :-
    once(user:holdsAt(arma_en(A, S), T)).
