:- encoding(utf8).
% =====================================================================
%  CASO 4: "El expreso nocturno" (nivel fácil, escenario: tren)
%  Generado con python -m generator (dificultad facil, semilla 1).
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Mapa y reparto ----------
escenario(tren).
victima(elena).
sospechoso(jorge).
sospechoso(luis).
sospechoso(lucia).
arma(llave_inglesa).
arma(veneno).
arma(revolver).

% ---------- Estado inicial (21:00) ----------
initially(arma_en(llave_inglesa,furgon)).
initially(arma_en(veneno,segunda_clase)).
initially(arma_en(revolver,coche_cama)).
initially(at(elena,furgon)).
initially(at(jorge,locomotora)).
initially(at(luis,coche_cama)).
initially(at(lucia,segunda_clase)).

% ---------- Testimonios ----------
testimonio(lucia,at(luis,coche_cama),1).   % 21:15
testimonio(jorge,at(jorge,locomotora),4).   % 22:00
testimonio(jorge,at(jorge,locomotora),5).   % 22:15
testimonio(jorge,at(jorge,primera_clase),6).   % 22:30
testimonio(luis,at(luis,coche_cama),6).   % 22:30

% ---------- Pistas fiables ----------
pista(cuerpo(elena,restaurante,8)).
pista(hora_crimen(5)).
pista(arma_homicida(revolver)).
