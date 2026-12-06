:- encoding(utf8).
% =====================================================================
%  CASO 1: "La biblioteca" (nivel fácil, sin mentiras)
%  Escenario: la mansión
%
%  Enunciado:
%   A las 23:00 aparece Víctor muerto en la biblioteca. El forense
%   sitúa la muerte a las 22:30 y el arma es el abrecartas.
%   - Pablo dice que a las 21:30 estaba en el salón con Ana.
%   - Ana dice que a las 21:30 estaba en el salón con Pablo.
%   - Luis dice que a las 22:00 estaba en la cocina con Marta.
%   - Marta dice que a las 22:00 estaba en la cocina con Luis.
%   - Luis dice que a las 22:30 estaba en el salón con Pablo.
%   - Pablo dice que a las 22:30 estaba en el salón con Luis.
%
%  Este fichero es lo que ve el resolutor. Lo que pasó de verdad
%  está en solucion_01.pl.
% =====================================================================

% ---------- Reparto ----------
escenario(mansion).
victima(victor).
sospechoso(ana).  sospechoso(luis).  sospechoso(marta).  sospechoso(pablo).
arma(cuchillo).   arma(candelabro).  arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(victor, biblioteca)).
initially(at(ana,   salon)).
initially(at(pablo, salon)).
initially(at(luis,  cocina)).
initially(at(marta, comedor)).

initially(arma_en(cuchillo,   cocina)).
initially(arma_en(candelabro, comedor)).
initially(arma_en(abrecartas, biblioteca)).

% ---------- Testimonios ----------
% testimonio(Testigo, Lo_que_afirma, Instante)
% "El testigo afirma que en ese instante se cumplía eso"
testimonio(pablo, at(ana,   salon),  2).   % 21:30
testimonio(ana,   at(pablo, salon),  2).
testimonio(luis,  at(marta, cocina), 4).   % 22:00
testimonio(marta, at(luis,  cocina), 4).
testimonio(luis,  at(pablo, salon),  6).   % 22:30
testimonio(pablo, at(luis,  salon),  6).

% ---------- Pistas fiables (nunca mienten) ----------
pista(cuerpo(victor, biblioteca, 8)).   % el cuerpo aparece a las 23:00
pista(hora_crimen(6)).                 % el forense: 22:30
pista(arma_homicida(abrecartas)).
