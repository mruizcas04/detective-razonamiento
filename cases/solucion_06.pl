:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO 6 (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(carmen,restaurante,coche_cama),0).   % 21:00
happens(move(diego,coche_cama,restaurante),0).   % 21:00
happens(move(jorge,furgon,segunda_clase),0).   % 21:00
happens(move(tomas,furgon,segunda_clase),0).   % 21:00
happens(move(carmen,coche_cama,segunda_clase),1).   % 21:15
happens(move(diego,restaurante,coche_cama),1).   % 21:15
happens(move(tomas,segunda_clase,furgon),1).   % 21:15
happens(move(diego,coche_cama,segunda_clase),2).   % 21:30
happens(move(jorge,segunda_clase,coche_cama),2).   % 21:30
happens(move(lucia,segunda_clase,furgon),2).   % 21:30
happens(take(carmen,cuchillo,segunda_clase),2).   % 21:30
happens(kill(carmen,diego,cuchillo,segunda_clase),3).   % 21:45
happens(move(carmen,segunda_clase,coche_cama),4).   % 22:00
happens(move(irene,locomotora,primera_clase),4).   % 22:00
happens(move(carmen,coche_cama,restaurante),6).   % 22:30
happens(move(irene,primera_clase,locomotora),7).   % 22:45
happens(move(lucia,furgon,segunda_clase),7).   % 22:45

culpable(carmen).
mentiroso(carmen).
mentiroso(tomas).
