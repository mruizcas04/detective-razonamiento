:- encoding(utf8).
% =====================================================================
%  CASO 3: "El cuchillo" (nivel medio, sin mentiras, testimonios nuevos)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece el conde muerto en el invernadero. El forense
%   sitúa la muerte a las 22:30 y el arma es el cuchillo, que estaba en
%   la cocina.
%   - Marta dice que a las 22:15 estaba con Luis y que él llevaba el cuchillo.
%   - Pablo dice que a las 22:30 estaba en la biblioteca y no había nadie más.
%   - Ana dice que a las 22:30 estaba en el salón y no había nadie más.
%   - Marta dice que a las 23:00 estaba en la cocina y que Luis no estaba.
%
%  Usa testimonios que el resolutor v1 no entiende (has, solo, no(at)):
%  sirve para compararlos. Lo que pasó de verdad está en solucion_03.pl.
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
testimonio(marta, has(luis, cuchillo),         5).   % 22:15
testimonio(pablo, solo(biblioteca),            6).   % 22:30
testimonio(ana,   solo(salon),                 6).   % 22:30
testimonio(marta, no(at(luis, cocina)),        8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(conde, invernadero, 8)).
pista(hora_crimen(6)).
pista(arma_homicida(cuchillo)).
