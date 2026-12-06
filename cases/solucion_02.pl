:- encoding(utf8).
% =====================================================================
%  SOLUCIÓN DEL CASO 2 (el resolutor NO debe cargar este fichero)
% =====================================================================

% ---------- Marta: la culpable, miente sobre dónde estaba ----------
happens(take(marta, candelabro, comedor),          2).  % 21:30
happens(move(marta, comedor, vestibulo),           3).  % 21:45
happens(move(marta, vestibulo, biblioteca),        4).  % 22:00
happens(kill(marta, carmen, candelabro, biblioteca), 6). % 22:30
happens(move(marta, biblioteca, vestibulo),        7).  % 22:45

% Ana y Pablo se quedan en el salón y Luis en la cocina toda la noche.

culpable(marta).
mentiroso(marta).
