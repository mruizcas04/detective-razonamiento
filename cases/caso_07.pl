:- encoding(utf8).
% =====================================================================
%  CASO 7: "Noche de exámenes" (nivel fácil, escenario: universidad)
%  Generado con python -m generator (dificultad facil, semilla 2).
%  Lo que paso de verdad esta en el fichero de solucion.
% =====================================================================

% ---------- Mapa y reparto ----------
escenario(universidad).
victima(luis).
sospechoso(marta).
sospechoso(sofia).
sospechoso(pablo).
arma(revolver).
arma(llave_inglesa).
arma(abrecartas).

% ---------- Estado inicial (21:00) ----------
initially(arma_en(revolver,biblioteca)).
initially(arma_en(llave_inglesa,pasillo)).
initially(arma_en(abrecartas,laboratorio)).
initially(at(luis,aula_magna)).
initially(at(marta,pasillo)).
initially(at(sofia,despacho)).
initially(at(pablo,despacho)).

% ---------- Testimonios ----------
testimonio(sofia,at(sofia,pasillo),1).   % 21:15
testimonio(marta,at(luis,pasillo),2).   % 21:30
testimonio(marta,at(marta,despacho),6).   % 22:30
testimonio(pablo,at(marta,despacho),6).   % 22:30

% ---------- Pistas fiables ----------
pista(cuerpo(luis,aula_magna,8)).
pista(hora_crimen(4)).
pista(arma_homicida(llave_inglesa)).
