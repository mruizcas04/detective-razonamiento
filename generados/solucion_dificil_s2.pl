:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(ana,comedor,cocina),0).   % 21:00
happens(move(luis,invernadero,salon),0).   % 21:00
happens(move(pablo,salon,vestibulo),0).   % 21:00
happens(take(marta,veneno,vestibulo),1).   % 21:15
happens(move(conde,invernadero,salon),2).   % 21:30
happens(move(luis,salon,invernadero),2).   % 21:30
happens(move(marta,vestibulo,salon),2).   % 21:30
happens(move(diego,vestibulo,biblioteca),3).   % 21:45
happens(kill(marta,conde,veneno,salon),3).   % 21:45
happens(move(marta,salon,vestibulo),4).   % 22:00
happens(drop(marta,veneno,vestibulo),6).   % 22:30
happens(move(marta,vestibulo,comedor),7).   % 22:45
happens(move(pablo,vestibulo,comedor),7).   % 22:45

culpable(marta).
mentiroso(luis).
mentiroso(marta).
