:- encoding(utf8).
% =====================================================================
%  ESCENARIO: LA MANSIÓN
%  Conocimiento fijo del escenario: salas, mapa, personajes, armas
%  y tiempo. No cambia entre casos que usen este escenario.
% =====================================================================
%
%   invernadero ── salón ── vestíbulo ── biblioteca
%        │                      │
%      cocina ─────────────── comedor
%

% ---------- Salas y mapa ----------
sala(vestibulo).  sala(salon).      sala(comedor).
sala(cocina).     sala(biblioteca). sala(invernadero).

puerta(vestibulo, salon).      puerta(vestibulo, comedor).
puerta(vestibulo, biblioteca). puerta(salon, invernadero).
puerta(comedor, cocina).       puerta(cocina, invernadero).

% Las puertas se pueden cruzar en los dos sentidos
conectada(A, B) :- puerta(A, B).
conectada(A, B) :- puerta(B, A).

% ---------- Personajes y armas ----------
victima(conde).

sospechoso(ana).
sospechoso(luis).
sospechoso(marta).
sospechoso(pablo).

persona(P) :- victima(P).
persona(P) :- sospechoso(P).

arma(cuchillo).
arma(candelabro).
arma(abrecartas).

% ---------- Tiempo ----------
% Instantes discretos cada 15 minutos: 0 = 21:00, 1 = 21:15, ..., 8 = 23:00.
% Entre un instante y el siguiente, cada persona hace como mucho una acción.
instante(T) :- between(0, 8, T).

% hora(+T, -Hora): convierte un instante en texto, p. ej. 6 -> '22:30'
hora(T, Hora) :-
    Minutos is 21 * 60 + T * 15,
    H is Minutos // 60,
    M is Minutos mod 60,
    format(atom(Hora), '~w:~|~`0t~d~2+', [H, M]).
