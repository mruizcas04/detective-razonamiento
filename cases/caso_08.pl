:- encoding(utf8).
% =====================================================================
%  CASO 8: "La tesis" (nivel medio, escenario: universidad)
%  Generado con python -m generator (dificultad media, semilla 3).
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Mapa y reparto ----------
escenario(universidad).
victima(diego).
sospechoso(jorge).
sospechoso(irene).
sospechoso(lucia).
sospechoso(tomas).
arma(cuerda).
arma(cuchillo).
arma(llave_inglesa).

% ---------- Estado inicial (21:00) ----------
initially(arma_en(cuerda,biblioteca)).
initially(arma_en(cuchillo,biblioteca)).
initially(arma_en(llave_inglesa,biblioteca)).
initially(at(diego,aula_magna)).
initially(at(jorge,pasillo)).
initially(at(irene,laboratorio)).
initially(at(lucia,biblioteca)).
initially(at(tomas,laboratorio)).

% ---------- Testimonios ----------
testimonio(lucia,at(irene,pasillo),3).   % 21:45
testimonio(irene,arma_en(llave_inglesa,biblioteca),6).   % 22:30
testimonio(tomas,arma_en(cuerda,biblioteca),8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(diego,laboratorio,8)).
pista(hora_crimen(2,3)).
