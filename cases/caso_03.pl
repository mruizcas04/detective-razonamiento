:- encoding(utf8).
% =====================================================================
%  CASO 3: "Muerte en el invernadero" (nivel medio, sin mentiras)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece el conde muerto en el invernadero. El forense
%   sitúa la muerte a las 22:30. No se sabe con qué arma.
%   - Marta dice que a las 21:45 estaba en el comedor y vio allí el candelabro.
%   - Marta dice que a las 22:00 estaba en la cocina con Luis.
%   - Pablo dice que a las 22:30 estaba en la biblioteca y no había nadie más.
%   - Ana dice que a las 22:30 estaba en el salón y no había nadie más.
%   - Marta dice que a las 22:30 estaba en la cocina y no había nadie más.
%   - Marta dice que a las 23:00 estaba en la cocina y que Luis no estaba.
%
%  Hay que descubrir también el arma: el abrecartas está demasiado lejos
%  y el candelabro seguía en el comedor cuando Luis ya estaba en la
%  cocina. Lo que pasó de verdad está en solucion_03.pl.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(ana).  sospechoso(luis).  sospechoso(marta).  sospechoso(pablo).
arma(cuchillo).   arma(candelabro).  arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(conde, invernadero)).
initially(at(ana,   salon)).
initially(at(pablo, biblioteca)).
initially(at(luis,  cocina)).
initially(at(marta, comedor)).

initially(arma_en(cuchillo,   cocina)).
initially(arma_en(candelabro, comedor)).
initially(arma_en(abrecartas, biblioteca)).

% ---------- Testimonios ----------
testimonio(marta, arma_en(candelabro, comedor), 3).  % 21:45
testimonio(marta, at(luis, cocina),            4).   % 22:00
testimonio(pablo, solo(biblioteca),            6).   % 22:30
testimonio(ana,   solo(salon),                 6).   % 22:30
testimonio(marta, solo(cocina),                6).   % 22:30
testimonio(marta, no(at(luis, cocina)),        8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(conde, invernadero, 8)).
pista(hora_crimen(6)).
