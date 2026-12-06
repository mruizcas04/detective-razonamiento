:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO 4 (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(lucia,segunda_clase,coche_cama),0).   % 21:00
happens(take(lucia,revolver,coche_cama),1).   % 21:15
happens(move(elena,furgon,segunda_clase),2).   % 21:30
happens(move(lucia,coche_cama,restaurante),2).   % 21:30
happens(move(elena,segunda_clase,coche_cama),3).   % 21:45
happens(move(luis,coche_cama,segunda_clase),3).   % 21:45
happens(move(elena,coche_cama,restaurante),4).   % 22:00
happens(move(luis,segunda_clase,coche_cama),4).   % 22:00
happens(move(jorge,locomotora,primera_clase),5).   % 22:15
happens(kill(lucia,elena,revolver,restaurante),5).   % 22:15
happens(move(lucia,restaurante,coche_cama),6).   % 22:30
happens(move(lucia,coche_cama,restaurante),7).   % 22:45

culpable(lucia).
