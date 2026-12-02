:- encoding(utf8).
% Carga la base de conocimiento, un caso y su solución.
% Uso (desde la carpeta del proyecto):
%   swipl comprobar.pl
%   ?- comprobar.
% Para otro caso, cambiad las dos últimas líneas.

:- consult('kb/escenario_mansion').
:- consult('kb/reglas').
:- consult('kb/verificacion').
:- consult('cases/caso_01').
:- consult('cases/solucion_01').
