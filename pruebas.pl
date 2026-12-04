:- encoding(utf8).
% =====================================================================
%  PRUEBAS DE TODOS LOS CASOS
%  Uso (desde la carpeta del proyecto):
%    swipl pruebas.pl
%    ?- pruebas.
%  o sin entrar en Prolog (sale con error si alguna prueba falla):
%    swipl -g pruebas -t halt pruebas.pl
%
%  Para cada cases/caso_XX.pl con su cases/solucion_XX.pl:
%   1. comprobar: la solución respeta las reglas y cuadra con el caso.
%   2. El resolutor v1 llega al culpable de la solución (solo en los
%      casos que entiende; en el resto su respuesta es informativa).
%   3. El resolutor v2 llega al culpable de la solución.
%   4. Prueba cruzada: la noche que reconstruye el v2 pasa comprobar
%      (el modelo CLP(FD) y las reglas del Event Calculus coinciden).
% =====================================================================

:- consult('kb/escenario_mansion').
:- consult('kb/reglas').
:- consult('kb/verificacion').
:- consult('kb/resolutor').
:- consult('kb/resolutor_v2').

% pruebas: los casos de cases/. pruebas(Dir): los de otra carpeta (por
% ejemplo los generados: swipl -g "pruebas('generados')" -t halt pruebas.pl)
pruebas :-
    pruebas(cases).

pruebas(Dir) :-
    atomic_list_concat([Dir, '/caso_*.pl'], Patron),
    expand_file_name(Patron, Casos),
    maplist(probar_caso, Casos, Resultados),
    append(Resultados, Todos),
    include(==(fallo), Todos, Fallos),
    exclude(==(info), Todos, Contadas),
    length(Contadas, N), length(Fallos, NF),
    format("~n=== Resumen: ~w pruebas, ~w fallos ===~n", [N, NF]),
    NF =:= 0.

probar_caso(FCaso, [R1, R2, R3, R4]) :-
    file_base_name(FCaso, Base),                 % caso_01.pl
    file_name_extension(Nombre, _, Base),        % caso_01
    atom_concat(caso_, XX, Nombre),              % 01
    file_directory_name(FCaso, Dir),
    atomic_list_concat([Dir, '/solucion_', XX, '.pl'], FSol),
    format("~n##### Caso ~w~n", [XX]),
    consult(FCaso),
    % --- 1. La solución es correcta
    consult(FSol),
    errores_comprobar(E1),
    prueba('comprobar(solucion) sin ERROR', E1 =:= 0, R1),
    culpable(Real),
    unload_file(FSol),
    % --- 2 y 3. Los dos resolutores
    medir(solucion_unica(C1, _), T1),
    (   caso_para_v1
    ->  prueba_culpable('resolutor v1', T1, C1, Real, R2)
    ;   % El v1 no entiende este caso: su respuesta solo es informativa
        ( var(C1) -> Txt1 = 'sin solucion unica' ; Txt1 = C1 ),
        format("  info   resolutor v1: ~w (no cuenta: el caso usa testimonios o pistas que el v1 no entiende)~n",
               [Txt1]),
        R2 = info
    ),
    medir(solucion_unica_v2(C2, Ms2), T2),
    prueba_culpable('resolutor v2', T2, C2, Real, R3),
    % --- 4. Prueba cruzada
    (   nonvar(C2)
    ->  noche_v2(Ms2, C2, Eventos),
        forall(member(E, Eventos), assertz(E)),
        assertz(culpable(C2)),
        forall(member(M, Ms2), assertz(mentiroso(M))),
        errores_comprobar(E4),
        retractall(happens(_, _)),
        retractall(culpable(_)),
        retractall(mentiroso(_)),
        prueba('noche del v2 pasa comprobar', E4 =:= 0, R4)
    ;   prueba('noche del v2 pasa comprobar', fail, R4)
    ),
    unload_file(FCaso).

% El v1 solo entiende testimonios at/2 y una hora del crimen exacta
caso_para_v1 :-
    forall(testimonio(_, F, _), F = at(_, _)),
    pista(hora_crimen(_)).

% Ejecuta comprobar sin mostrarlo y cuenta las líneas con ERROR
errores_comprobar(N) :-
    with_output_to(string(S), comprobar),
    split_string(S, "\n", "", Lineas),
    include(linea_con_error, Lineas, Errores),
    length(Errores, N),
    forall(member(L, Errores), format("    ~s~n", [L])).

linea_con_error(L) :- sub_string(L, _, _, _, "ERROR").

medir(Goal, Tiempo) :-
    statistics(cputime, T0),
    ( call(Goal) -> true ; true ),
    statistics(cputime, T1),
    Tiempo is T1 - T0.

prueba_culpable(Nombre, T, C, Real, R) :-
    (   var(C) -> Txt = 'sin solucion unica' ; Txt = C ),
    format(atom(Desc), '~w: ~w (esperado ~w, ~2f s)', [Nombre, Txt, Real, T]),
    prueba(Desc, C == Real, R).

prueba(Desc, Goal, R) :-
    (   call(Goal)
    ->  R = ok,    format("  ok     ~w~n", [Desc])
    ;   R = fallo, format("  FALLO  ~w~n", [Desc])
    ).
