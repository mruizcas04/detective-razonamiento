:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(take(pablo,revolver,biblioteca),2).   % 21:30
happens(move(ana,vestibulo,salon),3).   % 21:45
happens(move(conde,comedor,cocina),3).   % 21:45
happens(move(luis,invernadero,cocina),3).   % 21:45
happens(move(pablo,biblioteca,vestibulo),3).   % 21:45
happens(move(conde,cocina,comedor),4).   % 22:00
happens(move(marta,invernadero,salon),4).   % 22:00
happens(move(pablo,vestibulo,comedor),4).   % 22:00
happens(move(luis,cocina,invernadero),5).   % 22:15
happens(kill(pablo,conde,revolver,comedor),5).   % 22:15
happens(move(ana,salon,invernadero),6).   % 22:30
happens(move(pablo,comedor,cocina),6).   % 22:30
happens(move(marta,salon,invernadero),7).   % 22:45

culpable(pablo).
mentiroso(pablo).
