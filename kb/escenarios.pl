:- encoding(utf8).
% =====================================================================
%  ESCENARIOS: LOS MAPAS Y EL HORARIO
%  Conocimiento fijo: qué salas tiene cada mapa, qué puertas las unen y
%  cómo va el tiempo. El reparto (víctima, sospechosos y armas) lo
%  declara cada caso; aquí solo hay un catálogo de nombres del que el
%  generador elige si no se le dice nada.
%
%  Cada caso dice en qué mapa ocurre con escenario/1 (si no lo dice, en
%  la mansión). sala/1 y puerta/2 son las del mapa del caso cargado: el
%  razonamiento solo usa sala/1 y conectada/2, así que el resolutor y el
%  generador valen igual para cualquier mapa.
% =====================================================================

:- dynamic escenario/1.                 % lo declara el caso
% Cada mapa va en su bloque (sus salas y después sus puertas)
:- discontiguous sala_de/2, puerta_de/3.

mapa(mansion).
mapa(tren).
mapa(universidad).

escenario_actual(E) :- escenario(E), !.
escenario_actual(mansion).

sala(S) :- escenario_actual(E), sala_de(E, S).
puerta(A, B) :- escenario_actual(E), puerta_de(E, A, B).

% Las puertas se pueden cruzar en los dos sentidos
conectada(A, B) :- puerta(A, B).
conectada(A, B) :- puerta(B, A).

% ---------- La mansión ----------
% Un anillo de cinco salas y la biblioteca, que solo da al vestíbulo.
%
%   invernadero ── salón ── vestíbulo ── biblioteca
%        │                      │
%      cocina ─────────────── comedor
sala_de(mansion, vestibulo).   sala_de(mansion, salon).
sala_de(mansion, comedor).     sala_de(mansion, cocina).
sala_de(mansion, biblioteca).  sala_de(mansion, invernadero).

puerta_de(mansion, vestibulo, salon).      puerta_de(mansion, vestibulo, comedor).
puerta_de(mansion, vestibulo, biblioteca). puerta_de(mansion, salon, invernadero).
puerta_de(mansion, comedor, cocina).       puerta_de(mansion, cocina, invernadero).

% ---------- El tren ----------
% Seis vagones en fila: para ir de una punta a la otra hay que cruzarlos
% todos (5 pasos). Las distancias son largas: es fácil descartar a alguien.
%
%   locomotora ── primera clase ── restaurante ── coche cama ── segunda clase ── furgón
sala_de(tren, locomotora).     sala_de(tren, primera_clase).
sala_de(tren, restaurante).    sala_de(tren, coche_cama).
sala_de(tren, segunda_clase).  sala_de(tren, furgon).

puerta_de(tren, locomotora, primera_clase).
puerta_de(tren, primera_clase, restaurante).
puerta_de(tren, restaurante, coche_cama).
puerta_de(tren, coche_cama, segunda_clase).
puerta_de(tren, segunda_clase, furgon).

% ---------- La universidad ----------
% Un pasillo central que da a todas las salas, y una puerta entre la
% biblioteca y el despacho. Todo está a dos pasos como mucho: es difícil
% descartar a alguien por distancia.
%
%   aula magna    biblioteca ── despacho
%        │            │            │
%   ─────────────── pasillo ───────────────
%           │                   │
%      laboratorio          cafetería
sala_de(universidad, pasillo).      sala_de(universidad, aula_magna).
sala_de(universidad, biblioteca).   sala_de(universidad, despacho).
sala_de(universidad, laboratorio).  sala_de(universidad, cafeteria).

puerta_de(universidad, pasillo, aula_magna).
puerta_de(universidad, pasillo, biblioteca).
puerta_de(universidad, pasillo, despacho).
puerta_de(universidad, pasillo, laboratorio).
puerta_de(universidad, pasillo, cafeteria).
puerta_de(universidad, biblioteca, despacho).

% ---------- Catálogo de nombres ----------
% No son los personajes de un caso: son las opciones por defecto del
% generador, para la víctima y para los sospechosos. Un caso puede usar
% otros nombres (las armas no tienen reglas propias: todas siguen la
% misma regla).
catalogo_persona(ana).     catalogo_persona(luis).    catalogo_persona(marta).
catalogo_persona(pablo).   catalogo_persona(elena).   catalogo_persona(jorge).
catalogo_persona(sofia).   catalogo_persona(diego).   catalogo_persona(lucia).
catalogo_persona(carlos).  catalogo_persona(irene).   catalogo_persona(tomas).
catalogo_persona(julia).   catalogo_persona(victor).  catalogo_persona(carmen).
catalogo_persona(hugo).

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
