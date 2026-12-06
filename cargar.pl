:- encoding(utf8).
% =====================================================================
%  CARGA TODO EL SISTEMA
%  Escenario, reglas, verificación, resolutor, generador y puente con la
%  interfaz. Lo usan Python (generator/prolog.py) y pruebas.pl.
%
%  Desde la consola (en la carpeta del proyecto):
%    swipl cargar.pl
%    ?- resolver('cases/caso_01.pl').     % solo el caso, sin la solución
%    ?- comprobar('cases/caso_01.pl').    % el caso con su solución
%    ?- generar_json('{"victima": "conde", ...}', Salida).
% =====================================================================

:- consult('kb/escenario_mansion').
:- consult('kb/reglas').
:- consult('kb/verificacion').
:- consult('kb/resolutor_v2').
:- consult('kb/generador').
:- consult('kb/interfaz').

% resolver(+Caso): carga el caso (nunca la solución) y lo resuelve
resolver(Caso) :-
    cargar_caso(Caso),
    resolver_v2.

% comprobar(+Caso): carga el caso con su solución y los comprueba
comprobar(Caso) :-
    fichero_solucion(Caso, Sol),
    cargar_caso(Caso),
    interfaz:anadir_hechos(Sol),
    comprobar.

% fichero_solucion(+Caso, -Solucion): cases/caso_01.pl -> cases/solucion_01.pl
fichero_solucion(Caso, Sol) :-
    file_directory_name(Caso, Dir),
    file_base_name(Caso, Base),
    atom_concat(caso_, Resto, Base),
    atomic_list_concat([Dir, '/solucion_', Resto], Sol).
