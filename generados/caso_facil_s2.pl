:- encoding(utf8).
% =====================================================================
%  CASO GENERADO (dificultad: facil, semilla: 2)
%
%  Enunciado:
%   A las 23:00 aparece el cuerpo de conde en salon.
%   El forense situa la muerte a las 22:00. El arma es llave_inglesa.
%   - luis dice que a las 21:15 estaba en salon.
%   - diego dice que a las 21:45 estaba en biblioteca.
%   - luis dice que a las 22:00 estaba en vestibulo.
%   - luis dice que a las 22:30 estaba en vestibulo con marta.
%   - diego dice que a las 23:00 estaba en vestibulo.
%
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(luis).
sospechoso(marta).
sospechoso(diego).
arma(revolver).
arma(llave_inglesa).
arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(conde,invernadero)).
initially(at(luis,salon)).
initially(at(marta,salon)).
initially(at(diego,vestibulo)).
initially(arma_en(revolver,vestibulo)).
initially(arma_en(llave_inglesa,vestibulo)).
initially(arma_en(abrecartas,vestibulo)).

% ---------- Testimonios ----------
testimonio(luis,at(luis,salon),1).   % 21:15
testimonio(diego,at(diego,biblioteca),3).   % 21:45
testimonio(luis,at(luis,vestibulo),4).   % 22:00
testimonio(luis,at(marta,vestibulo),6).   % 22:30
testimonio(diego,at(diego,vestibulo),8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(conde,salon,8)).
pista(arma_homicida(llave_inglesa)).
pista(hora_crimen(4)).
