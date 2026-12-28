:- encoding(utf8).
% =====================================================================
%  PUENTE CON LA INTERFAZ (Streamlit)
%  La interfaz no razona: le pide a Prolog los datos del caso, el
%  veredicto, los motivos de descarte y el tablero, y solo los dibuja. Todo se devuelve como JSON (términos estructurados, sin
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
%     veredicto                    explicaciones más sencillas, culpable y arma
%     motivos   + mentirosos       por qué se descarta cada sospechoso y cada arma
%     contradiccion                por qué no puede ser que nadie mienta
%     tablero   + mentirosos, culpable, arma   dónde pudo estar cada uno
%     solucion  + fichero          lo que pasó de verdad (solucion_XX.pl)
% =====================================================================

:- module(interfaz, [consulta_json/3, cargar_caso/1]).

:- use_module(library(lists)).
:- use_module(library(apply)).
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
predicado_de_caso(escenario(_)).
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
responder(caso, _, _{escenario: E, victima: V, sospechosos: Ss, armas: As,
                     salas: Salas, puertas: Puertas, horas: Horas,
                     personas_inicio: PI, armas_inicio: AI,
                     testimonios: Ts, pistas: Pistas}) :-
    user:escenario_actual(E),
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

% --- Veredicto del resolutor: las explicaciones más sencillas y, si
% todas dan el mismo par, el culpable y el arma (si no, null)
responder(veredicto, _, _{explicaciones: Ex, pares: Pares, culpable: C, arma: A,
                          mentirosos_minimos: K, max_mentiras: Max}) :-
    resolutor:explicaciones(Es),
    findall(_{mentirosos: Ms, culpable: C1, arma: A1},
            member(expl(Ms, C1, A1), Es), Ex),
    findall(C1-A1, member(expl(_, C1, A1), Es), Ps0),
    sort(Ps0, Ps),
    findall(_{culpable: C1, arma: A1}, member(C1-A1, Ps), Pares),
    (   Ps = [C-A] -> true ; C = null, A = null ),
    (   Es = [expl(Ms0, _, _)|_] -> length(Ms0, K) ; K = null ),
    resolutor:max_mentiras(Max).

% --- Motivos de descarte de cada sospechoso y cada arma, si mienten Ms.
% Lo que pudo ser sale con "pudo": true. El núcleo es un conjunto mínimo
% de hechos que, con las reglas y las pistas, lo hace imposible
% (resolutor:motivo/3).
responder(motivos, Pet, _{sospechosos: FilasS, armas: FilasA}) :-
    Ms = Pet.mentirosos,
    resolutor:hechos(Ms, Hs),
    findall(C-A, resolutor:posible(Hs, C, A), Pares),
    findall(Fila, ( user:sospechoso(P), fila_motivo(Ms, Pares, culpable(P), Fila) ),
            FilasS),
    findall(Fila, ( user:arma(A), fila_motivo(Ms, Pares, arma(A), Fila) ), FilasA).

% --- Si todos dicen la verdad no hay ninguna noche: ¿por qué?
responder(contradiccion, _, _{hay_noche: false, nucleo: Hechos}) :-
    resolutor:motivo([], alguna, Nucleo),
    !,
    maplist(hecho, Nucleo, Hechos).
responder(contradiccion, _, _{hay_noche: true, nucleo: []}).

% --- Tablero: dónde pudo estar cada persona y cada arma
responder(tablero, Pet, _{personas: FP, armas: FA, horas_crimen: Horas}) :-
    Ms = Pet.mentirosos, C = Pet.culpable, A = Pet.arma,
    resolutor:tablero(Ms, C, A, tablero(FilasP, FilasA, Horas)),
    resolutor:crimen(V, _, _),
    min_list(Horas, TMin), max_list(Horas, TMax),
    findall(_{persona: P, celdas: Celdas},
            ( member(P-Fila, FilasP),
              findall(_{instante: T, salas: Salas, vida: Vida},
                      ( member(T-Salas, Fila),
                        vida(P, V, T, TMin, TMax, Vida) ),
                      Celdas) ),
            FP),
    findall(_{arma: X, celdas: Celdas},
            ( member(X-Fila, FilasA),
              findall(_{instante: T, estados: Ests},
                      ( member(T-Es, Fila), maplist(estado_arma, Es, Ests) ),
                      Celdas) ),
            FA).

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

% El arma es null si el forense no la conoce (hay que descubrirla)
pistas(_{victima: V, sala: S, instante_cuerpo: Tb, hora_cuerpo: Hb,
         arma: A, horas_crimen: Ts, texto_horas: Txt}) :-
    resolutor:crimen(V, S, Tb),
    (   user:pista(arma_homicida(A)) -> true ; A = null ),
    user:hora(Tb, Hb),
    resolutor:horas_crimen(Ts),
    (   user:pista(hora_crimen(T1, T2))
    ->  user:hora(T1, H1), user:hora(T2, H2), Txt = [H1, H2]
    ;   user:pista(hora_crimen(T)), user:hora(T, H), Txt = [H]
    ).

afirmacion(at(P, S),           _{tipo: at, persona: P, sala: S}).
afirmacion(no(at(P, S)),       _{tipo: no_at, persona: P, sala: S}).
afirmacion(solo(S),            _{tipo: solo, sala: S}).
afirmacion(arma_en(A, S),      _{tipo: arma_en, arma: A, sala: S}).

hecho(ini_pos(P, S), _{tipo: ini_pos, persona: P, sala: S}).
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
fila_motivo(Ms, Pares, Cond, Fila) :-
    Cond =.. [Que, X],                      % culpable(P) o arma(A)
    (   ( Que == culpable -> memberchk(X-_, Pares) ; memberchk(_-X, Pares) )
    ->  Fila = _{nombre: X, pudo: true, nucleo: []}
    ;   resolutor:motivo(Ms, Cond, Nucleo),
        maplist(hecho, Nucleo, Hechos),
        Fila = _{nombre: X, pudo: false, nucleo: Hechos}
    ).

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
