:- encoding(utf8).
% Carga todo lo que necesita el generador: escenario, reglas,
% verificación, los dos resolutores y el generador. Lo usa generator/
% desde Python (python -m generator ...). También se puede usar desde
% Prolog:
%   swipl generar.pl
%   ?- generar_json('{"victima": "conde", ...}', Salida).
% (el formato del plan está en docs/generador.md)

:- consult('kb/escenario_mansion').
:- consult('kb/reglas').
:- consult('kb/verificacion').
:- consult('kb/resolutor').
:- consult('kb/resolutor_v2').
:- consult('kb/generador').
