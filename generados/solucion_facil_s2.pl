:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(marta,salon,vestibulo),0).   % 21:00
happens(move(diego,vestibulo,biblioteca),2).   % 21:30
happens(take(marta,llave_inglesa,vestibulo),2).   % 21:30
happens(move(conde,invernadero,salon),3).   % 21:45
happens(move(luis,salon,vestibulo),3).   % 21:45
happens(move(marta,vestibulo,salon),3).   % 21:45
happens(kill(marta,conde,llave_inglesa,salon),4).   % 22:00
happens(move(marta,salon,vestibulo),5).   % 22:15
happens(move(diego,biblioteca,vestibulo),6).   % 22:30
happens(move(marta,vestibulo,biblioteca),6).   % 22:30
happens(move(luis,vestibulo,comedor),7).   % 22:45

culpable(marta).
