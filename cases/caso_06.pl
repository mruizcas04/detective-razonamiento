:- encoding(utf8).
% =====================================================================
%  CASO 6: "El último vagón" (nivel difícil, escenario: tren)
%  Generado con python -m generator (dificultad dificil, semilla 3).
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Mapa y reparto ----------
escenario(tren).
victima(diego).
sospechoso(jorge).
sospechoso(irene).
sospechoso(lucia).
sospechoso(tomas).
sospechoso(carmen).
arma(cuchillo).
arma(cuerda).
arma(llave_inglesa).

% ---------- Estado inicial (21:00) ----------
initially(arma_en(cuchillo,segunda_clase)).
initially(arma_en(cuerda,furgon)).
initially(arma_en(llave_inglesa,furgon)).
initially(at(diego,coche_cama)).
initially(at(jorge,furgon)).
initially(at(irene,locomotora)).
initially(at(lucia,segunda_clase)).
initially(at(tomas,furgon)).
initially(at(carmen,restaurante)).

% ---------- Testimonios ----------
testimonio(lucia,arma_en(cuchillo,segunda_clase),1).   % 21:15
testimonio(jorge,at(carmen,segunda_clase),2).   % 21:30
testimonio(lucia,at(carmen,segunda_clase),2).   % 21:30
testimonio(carmen,solo(primera_clase),3).   % 21:45
testimonio(jorge,at(jorge,coche_cama),3).   % 21:45
testimonio(lucia,at(tomas,furgon),3).   % 21:45
testimonio(tomas,at(lucia,furgon),6).   % 22:30
testimonio(tomas,at(tomas,locomotora),8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(diego,segunda_clase,8)).
pista(hora_crimen(1,3)).
