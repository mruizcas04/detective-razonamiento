:- encoding(utf8).
% =====================================================================
%  CASO 5: "La cuerda" (nivel difícil, reparto máximo: 6 sospechosos y 5 armas;
%  una mentira y hora del crimen como intervalo)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece el marqués muerto en la biblioteca. El forense
%   sitúa la muerte entre las 22:15 y las 22:30 y el arma es la cuerda,
%   que estaba en el invernadero.
%   - Luis dice que a las 21:15 estaba en la cocina y el cuchillo estaba allí.
%   - Ana dice que a las 21:45 estaba en el salón con Elena.
%   - Ana dice que a las 21:45 estaba con Elena y que ella llevaba la cuerda.
%   - Ana dice que a las 22:15 estaba en el salón con Jorge.
%   - Ana dice que a las 22:30 estaba en el salón y el veneno estaba allí.
%   - Jorge dice que a las 22:30 estaba en el salón con Ana.
%   - Luis dice que a las 22:15 estaba en el comedor con Marta.
%   - Luis dice que a las 22:15 estaba en el comedor con Pablo.
%   - Marta dice que a las 22:30 estaba en el comedor con Luis.
%   - Marta dice que a las 22:30 estaba en el comedor con Pablo.
%   - Elena dice que a las 22:15 estaba en la cocina.
%
%  Sirve para medir el resolutor con el reparto más grande que permite
%  la especificación. Lo que pasó de verdad está en solucion_05.pl.
% =====================================================================

% ---------- Reparto ----------
victima(marques).
sospechoso(ana).    sospechoso(luis).   sospechoso(marta).
sospechoso(pablo).  sospechoso(elena).  sospechoso(jorge).
arma(cuchillo).  arma(candelabro).  arma(abrecartas).
arma(veneno).    arma(cuerda).

% ---------- Estado inicial (21:00) ----------
initially(at(marques, biblioteca)).
initially(at(ana,     salon)).
initially(at(jorge,   salon)).
initially(at(luis,    cocina)).
initially(at(marta,   comedor)).
initially(at(pablo,   vestibulo)).
initially(at(elena,   invernadero)).

initially(arma_en(cuchillo,   cocina)).
initially(arma_en(candelabro, comedor)).
initially(arma_en(abrecartas, biblioteca)).
initially(arma_en(veneno,     salon)).
initially(arma_en(cuerda,     invernadero)).

% ---------- Testimonios ----------
testimonio(luis,  arma_en(cuchillo, cocina),   1).   % 21:15
testimonio(ana,   at(elena, salon),            3).   % 21:45
testimonio(ana,   has(elena, cuerda),          3).   % 21:45
testimonio(ana,   at(jorge, salon),            5).   % 22:15
testimonio(ana,   arma_en(veneno, salon),      6).   % 22:30
testimonio(jorge, at(ana, salon),              6).   % 22:30
testimonio(luis,  at(marta, comedor),          5).   % 22:15
testimonio(luis,  at(pablo, comedor),          5).   % 22:15
testimonio(marta, at(luis, comedor),           6).   % 22:30
testimonio(marta, at(pablo, comedor),          6).   % 22:30
testimonio(elena, at(elena, cocina),           5).   % 22:15

% ---------- Pistas fiables ----------
pista(cuerpo(marques, biblioteca, 8)).
pista(hora_crimen(5, 6)).
pista(arma_homicida(cuerda)).
