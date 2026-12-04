:- encoding(utf8).
% =====================================================================
%  SOLUCION DEL CASO GENERADO (el resolutor NO debe cargar este fichero)
% =====================================================================

happens(move(pablo,vestibulo,biblioteca),1).   % 21:15
happens(take(pablo,revolver,biblioteca),2).   % 21:30
happens(move(conde,biblioteca,vestibulo),3).   % 21:45
happens(move(elena,biblioteca,vestibulo),3).   % 21:45
happens(move(pablo,biblioteca,vestibulo),3).   % 21:45
happens(move(ana,biblioteca,vestibulo),4).   % 22:00
happens(move(conde,vestibulo,comedor),4).   % 22:00
happens(move(pablo,vestibulo,comedor),4).   % 22:00
happens(kill(pablo,conde,revolver,comedor),5).   % 22:15
happens(move(pablo,comedor,vestibulo),6).   % 22:30

culpable(pablo).
