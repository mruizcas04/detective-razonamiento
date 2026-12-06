:- encoding(utf8).
% =====================================================================
%  SOLUCIÓN DEL CASO 5 (el resolutor NO debe cargar este fichero)
% =====================================================================

% ---------- Elena: la culpable ----------
happens(take(elena, cuerda, invernadero),             1).  % 21:15
happens(move(elena, invernadero, salon),              2).  % 21:30
happens(move(elena, salon, vestibulo),                3).  % 21:45
happens(move(elena, vestibulo, biblioteca),           4).  % 22:00
happens(kill(elena, marques, cuerda, biblioteca),     5).  % 22:15
happens(move(elena, biblioteca, vestibulo),           6).  % 22:30
happens(move(elena, vestibulo, comedor),              7).  % 22:45

% ---------- Luis: de la cocina al comedor ----------
happens(move(luis, cocina, comedor),                  2).  % 21:30

% ---------- Pablo: del vestíbulo al comedor ----------
happens(move(pablo, vestibulo, comedor),              3).  % 21:45

% ---------- Marta: va a la biblioteca y encuentra el cuerpo ----------
happens(move(marta, comedor, vestibulo),              6).  % 22:30
happens(move(marta, vestibulo, biblioteca),           7).  % 22:45

% Ana y Jorge se quedan en el salón toda la noche.

culpable(elena).
mentiroso(elena).   % dice que a las 22:15 estaba en la cocina
