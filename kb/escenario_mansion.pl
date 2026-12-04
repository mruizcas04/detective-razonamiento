:- encoding(utf8).
% =====================================================================
%  ESCENARIO: LA MANSIÓN
%  Conocimiento fijo del escenario: salas, mapa y tiempo. No cambia
%  entre casos que usen este escenario. El reparto (víctima,
%  sospechosos y armas) lo declara cada caso; aquí solo hay un
%  catálogo del que el generador elige si no se le dice nada.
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

% ---------- Catálogo de reparto ----------
% No son los personajes de un caso: son las opciones por defecto del
% generador. Un caso puede usar otros nombres (las armas no tienen
% reglas propias: todas se cogen, se llevan, se dejan y se usan igual).
% (Víctimas en masculino porque las plantillas de texto dicen "muerto".)
catalogo_victima(conde).    catalogo_victima(marques).
catalogo_victima(coronel).

catalogo_sospechoso(ana).    catalogo_sospechoso(luis).
catalogo_sospechoso(marta).  catalogo_sospechoso(pablo).
catalogo_sospechoso(elena).  catalogo_sospechoso(jorge).
catalogo_sospechoso(sofia).  catalogo_sospechoso(diego).

catalogo_arma(cuchillo).     catalogo_arma(candelabro).
catalogo_arma(abrecartas).   catalogo_arma(veneno).
catalogo_arma(cuerda).       catalogo_arma(revolver).
catalogo_arma(llave_inglesa).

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
