:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO 8 (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(jorge,pasillo,despacho),0).   % 21:00
happens(move(tomas,laboratorio,pasillo),0).   % 21:00
happens(take(lucia,cuchillo,biblioteca),0).   % 21:00
happens(move(diego,aula_magna,pasillo),1).   % 21:15
happens(move(lucia,biblioteca,pasillo),1).   % 21:15
happens(move(diego,pasillo,laboratorio),2).   % 21:30
happens(move(irene,laboratorio,pasillo),2).   % 21:30
happens(move(lucia,pasillo,laboratorio),2).   % 21:30
happens(kill(lucia,diego,cuchillo,laboratorio),3).   % 21:45
happens(move(irene,pasillo,biblioteca),4).   % 22:00
happens(move(lucia,laboratorio,pasillo),4).   % 22:00
happens(move(jorge,despacho,biblioteca),5).   % 22:15
happens(move(lucia,pasillo,cafeteria),5).   % 22:15
happens(move(tomas,pasillo,biblioteca),6).   % 22:30
happens(move(lucia,cafeteria,pasillo),7).   % 22:45

culpable(lucia).
mentiroso(lucia).
