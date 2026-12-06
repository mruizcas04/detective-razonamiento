:- encoding(utf8).
% =====================================================================
%  PRUEBAS DE TODOS LOS CASOS
%  Uso (desde la carpeta del proyecto; sale con error si alguna falla):
%    swipl -g pruebas -t halt pruebas.pl                 % los de cases/
%    swipl -g "pruebas('generados')" -t halt pruebas.pl  % los de otra carpeta
%
%  Para cada caso_XX.pl con su solucion_XX.pl:
%   1. comprobar: la solución respeta las reglas y cuadra con el caso.
%   2. El resolutor, sin ver la solución, llega a su culpable y su arma.
%   3. Prueba cruzada: la noche que reconstruye el resolutor pasa
%      comprobar (los recorridos del resolutor y el Event Calculus
%      coinciden).
% =====================================================================

:- consult(cargar).

pruebas :-
    pruebas(cases).

pruebas(Dir) :-
    atomic_list_concat([Dir, '/caso_*.pl'], Patron),
    expand_file_name(Patron, Casos),
    maplist(probar_caso, Casos, Resultados),
    append(Resultados, Todos),
    include(==(fallo), Todos, Fallos),
    length(Todos, N), length(Fallos, NF),
    format("~n=== Resumen: ~w pruebas, ~w fallos ===~n", [N, NF]),
    NF =:= 0.

probar_caso(FCaso, [R1, R2, R3]) :-
    format("~n##### ~w~n", [FCaso]),
    % --- 1. La solución es correcta
    fichero_solucion(FCaso, FSol),
    cargar_caso(FCaso),
    interfaz:anadir_hechos(FSol),
    sin_errores('comprobar(solucion) sin ERROR', R1),
    culpable(Real),
    once(happens(kill(_, _, ArmaReal, _), _)),
    % --- 2. El resolutor, cargando solo el caso
    cargar_caso(FCaso),
    statistics(cputime, T0),
    (   solucion_unica(C, A, Ms) -> true ; C = 'sin solucion unica', A = '-' ),
    statistics(cputime, T1),
    Seg is T1 - T0,
    format(atom(Desc), 'resolutor: ~w con ~w (esperado ~w con ~w, ~2f s)',
           [C, A, Real, ArmaReal, Seg]),
    prueba(Desc, C-A == Real-ArmaReal, R2),
    % --- 3. Prueba cruzada
    (   nonvar(Ms)
    ->  noche(Ms, C, A, Eventos),
        forall(member(E, Eventos), assertz(E)),
        assertz(culpable(C)),
        forall(member(M, Ms), assertz(mentiroso(M))),
        sin_errores('noche del resolutor pasa comprobar', R3)
    ;   prueba('noche del resolutor pasa comprobar', fail, R3)
    ),
    interfaz:borrar_caso.

% Ejecuta comprobar sin mostrarlo; muestra solo las líneas con ERROR
sin_errores(Desc, R) :-
    lineas_error(Ls),
    forall(member(L, Ls), format("    ~s~n", [L])),
    prueba(Desc, Ls == [], R).

prueba(Desc, Goal, R) :-
    (   call(Goal)
    ->  R = ok,    format("  ok     ~w~n", [Desc])
    ;   R = fallo, format("  FALLO  ~w~n", [Desc])
    ).
