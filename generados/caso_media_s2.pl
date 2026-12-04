:- encoding(utf8).
% =====================================================================
%  CASO GENERADO (dificultad: media, semilla: 2)
%
%  Enunciado:
%   A las 23:00 aparece el cuerpo de conde en salon.
%   El forense situa la muerte entre las 21:45 y las 22:00. El arma es llave_inglesa.
%   - ana dice que a las 21:45 estaba en vestibulo y no habia nadie mas.
%   - diego dice que a las 21:45 estaba en vestibulo con ana.
%   - luis dice que a las 22:15 estaba en vestibulo y ana no estaba alli.
%   - marta dice que a las 22:15 estaba en cocina y no habia nadie mas.
%
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(luis).
sospechoso(ana).
sospechoso(marta).
sospechoso(diego).
arma(revolver).
arma(llave_inglesa).
arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(conde,biblioteca)).
initially(at(luis,vestibulo)).
initially(at(ana,vestibulo)).
initially(at(marta,invernadero)).
initially(at(diego,invernadero)).
initially(arma_en(revolver,biblioteca)).
initially(arma_en(llave_inglesa,invernadero)).
initially(arma_en(abrecartas,salon)).

% ---------- Testimonios ----------
testimonio(ana,solo(vestibulo),3).   % 21:45
testimonio(diego,at(ana,vestibulo),3).   % 21:45
testimonio(luis,no(at(ana,vestibulo)),5).   % 22:15
testimonio(marta,solo(cocina),5).   % 22:15

% ---------- Pistas fiables ----------
pista(cuerpo(conde,salon,8)).
pista(arma_homicida(llave_inglesa)).
pista(hora_crimen(3,4)).
