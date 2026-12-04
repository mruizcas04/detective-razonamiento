:- encoding(utf8).
% =====================================================================
%  CASO 2: "El candelabro" (nivel medio, una mentira)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece el conde muerto en la biblioteca. El forense
%   sitúa la muerte a las 22:30 y el arma es el candelabro, que estaba
%   en el comedor.
%   - Ana dice que a las 22:30 estaba en el salón con Pablo.
%   - Pablo dice que a las 22:30 estaba en el salón con Ana.
%   - Luis dice que a las 22:15 estaba en la cocina.
%   - Marta dice que a las 22:15 estaba en la cocina con Luis.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(ana).  sospechoso(luis).  sospechoso(marta).  sospechoso(pablo).
arma(cuchillo).   arma(candelabro).  arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(conde, biblioteca)).
initially(at(ana,   salon)).
initially(at(pablo, salon)).
initially(at(luis,  cocina)).
initially(at(marta, comedor)).

initially(arma_en(cuchillo,   cocina)).
initially(arma_en(candelabro, comedor)).
initially(arma_en(abrecartas, biblioteca)).

% ---------- Testimonios ----------
testimonio(ana,   at(pablo, salon),  6).   % 22:30
testimonio(pablo, at(ana,   salon),  6).
testimonio(luis,  at(luis,  cocina), 5).   % 22:15
testimonio(marta, at(luis,  cocina), 5).

% ---------- Pistas fiables ----------
pista(cuerpo(conde, biblioteca, 8)).
pista(hora_crimen(6)).
pista(arma_homicida(candelabro)).
