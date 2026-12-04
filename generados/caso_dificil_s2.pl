:- encoding(utf8).
% =====================================================================
%  CASO GENERADO (dificultad: dificil, semilla: 2)
%
%  Enunciado:
%   A las 23:00 aparece el cuerpo de conde en salon.
%   El forense situa la muerte entre las 21:15 y las 21:45. El arma es veneno.
%   - diego dice que a las 21:30 estaba con marta y marta llevaba el arma veneno.
%   - luis dice que a las 21:45 estaba en vestibulo con diego.
%   - marta dice que a las 21:45 estaba en biblioteca.
%   - luis dice que a las 22:00 estaba en invernadero y pablo no estaba alli.
%   - pablo dice que a las 22:15 estaba en vestibulo y el arma veneno no estaba alli.
%   - pablo dice que a las 22:30 estaba con marta y marta llevaba el arma veneno.
%   - pablo dice que a las 22:45 estaba en vestibulo y el arma veneno estaba alli.
%
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Reparto ----------
victima(conde).
sospechoso(luis).
sospechoso(ana).
sospechoso(diego).
sospechoso(pablo).
sospechoso(marta).
arma(veneno).
arma(llave_inglesa).
arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(at(conde,invernadero)).
initially(at(luis,invernadero)).
initially(at(ana,comedor)).
initially(at(diego,vestibulo)).
initially(at(pablo,salon)).
initially(at(marta,vestibulo)).
initially(arma_en(veneno,vestibulo)).
initially(arma_en(llave_inglesa,cocina)).
initially(arma_en(abrecartas,vestibulo)).

% ---------- Testimonios ----------
testimonio(diego,has(marta,veneno),2).   % 21:30
testimonio(luis,at(diego,vestibulo),3).   % 21:45
testimonio(marta,at(marta,biblioteca),3).   % 21:45
testimonio(luis,no(at(pablo,invernadero)),4).   % 22:00
testimonio(pablo,no(arma_en(veneno,vestibulo)),5).   % 22:15
testimonio(pablo,has(marta,veneno),6).   % 22:30
testimonio(pablo,arma_en(veneno,vestibulo),7).   % 22:45

% ---------- Pistas fiables ----------
pista(cuerpo(conde,salon,8)).
pista(arma_homicida(veneno)).
pista(hora_crimen(1,3)).
