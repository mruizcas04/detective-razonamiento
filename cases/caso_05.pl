:- encoding(utf8).
% =====================================================================
%  CASO 5: "Billete de ida" (nivel medio, escenario: tren)
%  Generado con python -m generator (dificultad media, semilla 2).
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Mapa y reparto ----------
escenario(tren).
victima(luis).
sospechoso(marta).
sospechoso(sofia).
sospechoso(pablo).
sospechoso(julia).
arma(llave_inglesa).
arma(revolver).
arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(arma_en(llave_inglesa,furgon)).
initially(arma_en(revolver,restaurante)).
initially(arma_en(abrecartas,locomotora)).
initially(at(luis,locomotora)).
initially(at(marta,segunda_clase)).
initially(at(sofia,locomotora)).
initially(at(pablo,restaurante)).
initially(at(julia,restaurante)).

% ---------- Testimonios ----------
testimonio(marta,solo(segunda_clase),2).   % 21:30
testimonio(julia,at(julia,furgon),3).   % 21:45
testimonio(pablo,no(at(julia,restaurante)),3).   % 21:45
testimonio(sofia,solo(locomotora),3).   % 21:45

% ---------- Pistas fiables ----------
pista(cuerpo(luis,primera_clase,8)).
pista(hora_crimen(2,3)).
