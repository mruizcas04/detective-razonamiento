:- encoding(utf8).
% =====================================================================
%  CASO 3: "La hora incierta" (nivel difícil, una mentira,
%  hora del crimen como intervalo)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece Julia muerta en la biblioteca. El forense
%   solo sabe que murió entre las 22:00 y las 22:30. No se sabe con qué
%   arma.
%   - Luis dice que a las 21:45 estaba en la cocina y el cuchillo estaba allí.
%   - Luis dice que a las 22:00 estaba en el comedor con Marta.
%   - Marta dice que a las 22:30 estaba en el comedor con Luis.
%   - Ana dice que a las 22:00 estaba en el salón y no había nadie más.
%   - Pablo dice que a las 22:00 estaba en el salón con Ana.
%   - Marta dice que a las 23:00 estaba en la biblioteca y el abrecartas
%     estaba allí.
% =====================================================================

% ---------- Reparto ----------
escenario(mansion).
victima(julia).
sospechoso(ana).  sospechoso(luis).  sospechoso(marta).  sospechoso(pablo).
arma(cuchillo).   arma(candelabro).  arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(julia, biblioteca)).
initially(at(ana,   salon)).
initially(at(pablo, vestibulo)).
initially(at(luis,  cocina)).
initially(at(marta, comedor)).

initially(arma_en(cuchillo,   cocina)).
initially(arma_en(candelabro, comedor)).
initially(arma_en(abrecartas, biblioteca)).

% ---------- Testimonios ----------
testimonio(luis,  arma_en(cuchillo, cocina),         3).   % 21:45
testimonio(luis,  at(marta, comedor),                4).   % 22:00
testimonio(marta, at(luis,  comedor),                6).   % 22:30
testimonio(ana,   solo(salon),                       4).   % 22:00
testimonio(pablo, at(ana,   salon),                  4).   % 22:00
testimonio(marta, arma_en(abrecartas, biblioteca),   8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(julia, biblioteca, 8)).
pista(hora_crimen(4, 6)).                  % entre las 22:00 y las 22:30
