:- encoding(utf8).
% =====================================================================
%  CASO 2: "La coartada de la cocina" (nivel medio, una mentira)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece Carmen muerta en la biblioteca. El forense
%   sitúa la muerte a las 22:30. No se sabe con qué arma.
%   - Luis dice que a las 21:45 estaba en la cocina y el cuchillo estaba allí.
%   - Ana dice que a las 22:00 estaba en el salón y el abrecartas estaba allí.
%   - Ana dice que a las 22:30 estaba en el salón con Pablo.
%   - Pablo dice que a las 22:30 estaba en el salón con Ana.
%   - Luis dice que a las 22:15 estaba en la cocina.
%   - Marta dice que a las 22:15 estaba en la cocina con Luis.
% =====================================================================

% ---------- Reparto ----------
escenario(mansion).
victima(carmen).
sospechoso(ana).  sospechoso(luis).  sospechoso(marta).  sospechoso(pablo).
arma(cuchillo).   arma(candelabro).  arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(carmen, biblioteca)).
initially(at(ana,   salon)).
initially(at(pablo, salon)).
initially(at(luis,  cocina)).
initially(at(marta, comedor)).

initially(arma_en(cuchillo,   cocina)).
initially(arma_en(candelabro, comedor)).
initially(arma_en(abrecartas, salon)).

% ---------- Testimonios ----------
testimonio(luis,  arma_en(cuchillo, cocina),  3).   % 21:45
testimonio(ana,   arma_en(abrecartas, salon), 4).   % 22:00
testimonio(ana,   at(pablo, salon),  6).   % 22:30
testimonio(pablo, at(ana,   salon),  6).
testimonio(luis,  at(luis,  cocina), 5).   % 22:15
testimonio(marta, at(luis,  cocina), 5).

% ---------- Pistas fiables ----------
pista(cuerpo(carmen, biblioteca, 8)).
pista(hora_crimen(6)).
