:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(conde,invernadero,salon),0).   % 21:00
happens(move(ana,vestibulo,salon),1).   % 21:15
happens(move(sofia,salon,invernadero),1).   % 21:15
happens(move(jorge,invernadero,salon),2).   % 21:30
happens(move(luis,vestibulo,biblioteca),2).   % 21:30
happens(move(sofia,invernadero,cocina),2).   % 21:30
happens(move(conde,salon,vestibulo),3).   % 21:45
happens(move(jorge,salon,vestibulo),3).   % 21:45
happens(take(sofia,veneno,cocina),3).   % 21:45
happens(move(conde,vestibulo,comedor),4).   % 22:00
happens(move(luis,biblioteca,vestibulo),4).   % 22:00
happens(move(pablo,biblioteca,vestibulo),4).   % 22:00
happens(move(sofia,cocina,comedor),4).   % 22:00
happens(move(jorge,vestibulo,salon),5).   % 22:15
happens(kill(sofia,conde,veneno,comedor),5).   % 22:15
happens(move(sofia,comedor,vestibulo),6).   % 22:30
happens(drop(sofia,veneno,vestibulo),7).   % 22:45

culpable(sofia).
mentiroso(jorge).
mentiroso(sofia).
