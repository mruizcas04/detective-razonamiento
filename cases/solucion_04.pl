:- encoding(utf8).
% =====================================================================
%  SOLUCIÓN DEL CASO 4 (el resolutor NO debe cargar este fichero)
% =====================================================================

% ---------- Pablo: el culpable, miente sobre dónde estaba ----------
happens(move(pablo, vestibulo, comedor),               0).  % 21:00
happens(take(pablo, candelabro, comedor),              1).  % 21:15
happens(move(pablo, comedor, vestibulo),               2).  % 21:30
happens(move(pablo, vestibulo, biblioteca),            3).  % 21:45
happens(kill(pablo, conde, candelabro, biblioteca),    4).  % 22:00
happens(move(pablo, biblioteca, vestibulo),            5).  % 22:15

% ---------- Luis: de la cocina al comedor ----------
happens(move(luis, cocina, comedor),                   3).  % 21:45

% ---------- Marta: va a la biblioteca y encuentra el cuerpo ----------
happens(move(marta, comedor, vestibulo),               6).  % 22:30
happens(move(marta, vestibulo, biblioteca),            7).  % 22:45

% Ana se queda en el salón toda la noche.

culpable(pablo).
mentiroso(pablo).
