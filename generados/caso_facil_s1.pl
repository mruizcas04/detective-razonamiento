:- encoding(utf8).
% =====================================================================
%  CASO GENERADO (dificultad: facil, semilla: 1)
%
%  Enunciado:
%   A las 23:00 aparece el cuerpo de conde en comedor.
%   El forense situa la muerte a las 22:15. El arma es revolver.
%   - ana dice que a las 21:30 estaba en biblioteca con pablo.
%   - elena dice que a las 21:30 estaba en biblioteca con ana.
%   - ana dice que a las 22:15 estaba en vestibulo con elena.
%   - ana dice que a las 23:00 estaba en vestibulo.
%
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(elena).
sospechoso(ana).
sospechoso(pablo).
arma(llave_inglesa).
arma(veneno).
arma(revolver).

% ---------- Estado inicial (21:00) ----------
initially(at(conde,biblioteca)).
initially(at(elena,biblioteca)).
initially(at(ana,biblioteca)).
initially(at(pablo,vestibulo)).
initially(arma_en(llave_inglesa,vestibulo)).
initially(arma_en(veneno,vestibulo)).
initially(arma_en(revolver,biblioteca)).

% ---------- Testimonios ----------
testimonio(ana,at(pablo,biblioteca),2).   % 21:30
testimonio(elena,at(ana,biblioteca),2).   % 21:30
testimonio(ana,at(elena,vestibulo),5).   % 22:15
testimonio(ana,at(ana,vestibulo),8).   % 23:00

% ---------- Pistas fiables ----------
pista(cuerpo(conde,comedor,8)).
pista(arma_homicida(revolver)).
pista(hora_crimen(5)).
