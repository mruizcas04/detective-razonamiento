:- encoding(utf8).
% =====================================================================
%  CASO GENERADO (dificultad: dificil, semilla: 1)
%
%  Enunciado:
%   A las 23:00 aparece el cuerpo de conde en comedor.
%   El forense situa la muerte entre las 21:45 y las 22:15. El arma es veneno.
%   - ana dice que a las 21:45 estaba en salon con jorge.
%   - luis dice que a las 22:15 estaba en vestibulo y sofia no estaba alli.
%   - pablo dice que a las 22:15 estaba en vestibulo con jorge.
%   - sofia dice que a las 22:15 estaba en vestibulo con luis.
%   - ana dice que a las 22:30 estaba en salon con jorge.
%   - jorge dice que a las 22:30 estaba en cocina y no habia nadie mas.
%
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(luis).
sospechoso(jorge).
sospechoso(ana).
sospechoso(pablo).
sospechoso(sofia).
arma(veneno).
arma(cuerda).
arma(llave_inglesa).

% ---------- Estado inicial (21:00) ----------
initially(at(conde,invernadero)).
initially(at(luis,vestibulo)).
initially(at(jorge,invernadero)).
initially(at(ana,vestibulo)).
initially(at(pablo,biblioteca)).
initially(at(sofia,salon)).
initially(arma_en(veneno,cocina)).
initially(arma_en(cuerda,cocina)).
initially(arma_en(llave_inglesa,comedor)).

% ---------- Testimonios ----------
testimonio(ana,at(jorge,salon),3).   % 21:45
testimonio(luis,no(at(sofia,vestibulo)),5).   % 22:15
testimonio(pablo,at(jorge,vestibulo),5).   % 22:15
testimonio(sofia,at(luis,vestibulo),5).   % 22:15
testimonio(ana,at(jorge,salon),6).   % 22:30
testimonio(jorge,solo(cocina),6).   % 22:30

% ---------- Pistas fiables ----------
pista(cuerpo(conde,comedor,8)).
pista(arma_homicida(veneno)).
pista(hora_crimen(3,5)).
