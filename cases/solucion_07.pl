:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO 7 (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(sofia,despacho,pasillo),0).   % 21:00
happens(move(luis,aula_magna,pasillo),1).   % 21:15
happens(move(pablo,despacho,pasillo),1).   % 21:15
happens(take(sofia,llave_inglesa,pasillo),1).   % 21:15
happens(move(marta,pasillo,despacho),2).   % 21:30
happens(move(pablo,pasillo,biblioteca),2).   % 21:30
happens(move(luis,pasillo,aula_magna),3).   % 21:45
happens(move(sofia,pasillo,aula_magna),3).   % 21:45
happens(kill(sofia,luis,llave_inglesa,aula_magna),4).   % 22:00
happens(move(pablo,biblioteca,despacho),5).   % 22:15
happens(move(sofia,aula_magna,pasillo),5).   % 22:15
happens(move(pablo,despacho,biblioteca),6).   % 22:30
happens(move(marta,despacho,pasillo),7).   % 22:45

culpable(sofia).
