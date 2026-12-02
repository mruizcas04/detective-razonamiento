:- encoding(utf8).
% Carga la base de conocimiento, el resolutor y un caso (SIN solución).
% Uso (desde la carpeta del proyecto):
%   swipl resolver.pl
%   ?- resolver.
% Para otro caso, cambiad la última línea.

:- consult('kb/escenario_mansion').
:- consult('kb/reglas').
:- consult('kb/resolutor').
:- consult('cases/caso_01').
