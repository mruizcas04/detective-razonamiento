:- encoding(utf8).
% =====================================================================
%  CASO 9: "El claustro" (nivel difícil, escenario: universidad)
%  Generado con python -m generator (dificultad dificil, semilla 1).
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Mapa y reparto ----------
escenario(universidad).
victima(elena).
sospechoso(jorge).
sospechoso(luis).
sospechoso(lucia).
sospechoso(victor).
sospechoso(julia).
arma(revolver).
arma(veneno).
arma(candelabro).

% ---------- Estado inicial (21:00) ----------
initially(arma_en(revolver,despacho)).
initially(arma_en(veneno,pasillo)).
initially(arma_en(candelabro,laboratorio)).
initially(at(elena,cafeteria)).
initially(at(jorge,laboratorio)).
initially(at(luis,laboratorio)).
initially(at(lucia,laboratorio)).
initially(at(victor,pasillo)).
initially(at(julia,biblioteca)).

% ---------- Testimonios ----------
testimonio(jorge,at(victor,laboratorio),1).   % 21:15
testimonio(lucia,at(lucia,despacho),1).   % 21:15
testimonio(luis,at(victor,laboratorio),3).   % 21:45
testimonio(jorge,solo(biblioteca),4).   % 22:00
testimonio(jorge,at(lucia,pasillo),5).   % 22:15
testimonio(julia,solo(despacho),5).   % 22:15
testimonio(victor,at(julia,despacho),5).   % 22:15
testimonio(luis,solo(laboratorio),7).   % 22:45

% ---------- Pistas fiables ----------
pista(cuerpo(elena,biblioteca,8)).
pista(hora_crimen(3,5)).
