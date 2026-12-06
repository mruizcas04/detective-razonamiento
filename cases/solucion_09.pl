:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO 9 (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(julia,biblioteca,despacho),0).   % 21:00
happens(move(lucia,laboratorio,pasillo),0).   % 21:00
happens(move(victor,pasillo,laboratorio),0).   % 21:00
happens(move(jorge,laboratorio,pasillo),1).   % 21:15
happens(take(victor,candelabro,laboratorio),1).   % 21:15
happens(move(jorge,pasillo,biblioteca),2).   % 21:30
happens(move(lucia,pasillo,despacho),2).   % 21:30
happens(move(elena,cafeteria,pasillo),3).   % 21:45
happens(move(lucia,despacho,pasillo),3).   % 21:45
happens(move(victor,laboratorio,pasillo),3).   % 21:45
happens(move(elena,pasillo,biblioteca),4).   % 22:00
happens(move(jorge,biblioteca,pasillo),4).   % 22:00
happens(move(victor,pasillo,biblioteca),4).   % 22:00
happens(move(jorge,pasillo,aula_magna),5).   % 22:15
happens(kill(victor,elena,candelabro,biblioteca),5).   % 22:15
happens(move(victor,biblioteca,despacho),6).   % 22:30

culpable(victor).
mentiroso(lucia).
mentiroso(victor).
