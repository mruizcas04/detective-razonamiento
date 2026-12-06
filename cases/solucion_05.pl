:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO 5 (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(take(julia,revolver,restaurante),0).   % 21:00
happens(move(julia,restaurante,primera_clase),1).   % 21:15
happens(move(pablo,restaurante,primera_clase),1).   % 21:15
happens(move(luis,locomotora,primera_clase),2).   % 21:30
happens(move(marta,segunda_clase,furgon),2).   % 21:30
happens(move(pablo,primera_clase,restaurante),2).   % 21:30
happens(move(marta,furgon,segunda_clase),3).   % 21:45
happens(move(pablo,restaurante,coche_cama),3).   % 21:45
happens(kill(julia,luis,revolver,primera_clase),3).   % 21:45
happens(move(julia,primera_clase,restaurante),4).   % 22:00
happens(move(pablo,coche_cama,restaurante),4).   % 22:00
happens(move(marta,segunda_clase,furgon),5).   % 22:15
happens(move(pablo,restaurante,coche_cama),5).   % 22:15
happens(move(marta,furgon,segunda_clase),7).   % 22:45

culpable(julia).
mentiroso(julia).
