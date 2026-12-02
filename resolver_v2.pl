:- encoding(utf8).
% Carga la base de conocimiento, el resolutor v2 (CLP(FD)) y un caso
% (SIN solución).
% Uso (desde la carpeta del proyecto):
%   swipl resolver_v2.pl
%   ?- resolver_v2.
% Para otro caso, cambiad la última línea.

:- consult('kb/escenario_mansion').
:- consult('kb/reglas').
:- consult('kb/resolutor_v2').
:- consult('cases/caso_01').
