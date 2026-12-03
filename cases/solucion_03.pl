:- encoding(utf8).
% =====================================================================
%  SOLUCIÓN DEL CASO 3 (el resolutor NO debe cargar este fichero)
% =====================================================================

% ---------- Luis: el culpable ----------
happens(take(luis, cuchillo, cocina),               4).  % 22:00
happens(move(luis, cocina, invernadero),            5).  % 22:15
happens(kill(luis, conde, cuchillo, invernadero),   6).  % 22:30
happens(move(luis, invernadero, salon),             7).  % 22:45

% ---------- Marta: del comedor a la cocina ----------
happens(move(marta, comedor, cocina),               3).  % 21:45

% Ana se queda en el salón y Pablo en la biblioteca toda la noche.

culpable(luis).
% Nadie miente.
