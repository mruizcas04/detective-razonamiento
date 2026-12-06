:- encoding(utf8).
% =====================================================================
%  SOLUCIÓN DEL CASO 1 (el resolutor NO debe cargar este fichero)
%  Lo que pasó de verdad. Sirve para comprobar la base de conocimiento
%  y, más adelante, para comprobar si el resolutor acierta.
% =====================================================================

% ---------- Ana: la culpable ----------
happens(move(ana, salon, vestibulo),               3).  % 21:45
happens(move(ana, vestibulo, biblioteca),          4).  % 22:00
happens(take(ana, abrecartas, biblioteca),         5).  % 22:15
happens(kill(ana, victor, abrecartas, biblioteca),  6).  % 22:30
happens(move(ana, biblioteca, vestibulo),          7).  % 22:45

% ---------- Marta: del comedor a la cocina ----------
happens(move(marta, comedor, cocina),              3).

% ---------- Luis: de la cocina al salón ----------
happens(move(luis, cocina, invernadero),           4).
happens(move(luis, invernadero, salon),            5).

% ---------- Pablo: se queda en el salón toda la noche ----------

culpable(ana).
% En este caso nadie miente: no hay hechos mentiroso/1.
