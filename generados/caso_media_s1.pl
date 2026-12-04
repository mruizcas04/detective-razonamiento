:- encoding(utf8).
% =====================================================================
%  CASO GENERADO (dificultad: media, semilla: 1)
%
%  Enunciado:
%   A las 23:00 aparece el cuerpo de conde en comedor.
%   El forense situa la muerte entre las 22:15 y las 22:30. El arma es revolver.
%   - ana dice que a las 21:30 estaba en vestibulo y no habia nadie mas.
%   - ana dice que a las 21:45 estaba en vestibulo y no habia nadie mas.
%   - marta dice que a las 22:15 estaba en salon y pablo no estaba alli.
%   - pablo dice que a las 22:15 estaba en salon.
%
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(luis).
sospechoso(marta).
sospechoso(ana).
sospechoso(pablo).
arma(llave_inglesa).
arma(veneno).
arma(revolver).

% ---------- Estado inicial (21:00) ----------
initially(at(conde,comedor)).
initially(at(luis,invernadero)).
initially(at(marta,invernadero)).
initially(at(ana,vestibulo)).
initially(at(pablo,biblioteca)).
initially(arma_en(llave_inglesa,cocina)).
initially(arma_en(veneno,vestibulo)).
initially(arma_en(revolver,biblioteca)).

% ---------- Testimonios ----------
testimonio(ana,solo(vestibulo),2).   % 21:30
testimonio(ana,solo(vestibulo),3).   % 21:45
testimonio(marta,no(at(pablo,salon)),5).   % 22:15
testimonio(pablo,at(pablo,salon),5).   % 22:15

% ---------- Pistas fiables ----------
pista(cuerpo(conde,comedor,8)).
pista(arma_homicida(revolver)).
pista(hora_crimen(5,6)).
