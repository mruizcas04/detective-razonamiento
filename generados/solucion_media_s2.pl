:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(ana,vestibulo,salon),0).   % 21:00
happens(move(luis,vestibulo,biblioteca),0).   % 21:00
happens(move(conde,biblioteca,vestibulo),1).   % 21:15
happens(take(diego,llave_inglesa,invernadero),1).   % 21:15
happens(move(ana,salon,vestibulo),2).   % 21:30
happens(move(conde,vestibulo,salon),2).   % 21:30
happens(move(diego,invernadero,salon),2).   % 21:30
happens(move(marta,invernadero,cocina),2).   % 21:30
happens(kill(diego,conde,llave_inglesa,salon),3).   % 21:45
happens(move(ana,vestibulo,biblioteca),4).   % 22:00
happens(move(diego,salon,invernadero),4).   % 22:00
happens(move(luis,biblioteca,vestibulo),4).   % 22:00
happens(move(ana,biblioteca,vestibulo),5).   % 22:15
happens(move(luis,vestibulo,comedor),5).   % 22:15
happens(move(ana,vestibulo,comedor),7).   % 22:45
happens(move(luis,comedor,cocina),7).   % 22:45
happens(move(marta,cocina,comedor),7).   % 22:45

culpable(diego).
mentiroso(diego).
