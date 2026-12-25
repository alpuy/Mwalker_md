"""perfil.py cd fase semilla cuadros: en que rutina se va cada refresco (ciclos del 68000), y dibujos por segundo.
   cd: 1 con Mega CD, 0 sin el. fase: 0-12"""
import sys,os;os.environ['MWCD']=sys.argv[1]
import partida as pm,numpy as np,bisect,collections;from piloto import Piloto
fa,se,n=map(int,sys.argv[2:5]);P=pm.Partida(fa,se);m=P.m;L=Piloto(m,se);T=np.zeros(0x43000);D=[];pasos=0;v=0
for i in range(n+700):                                      # las primeras son vinetas y carga
    P.paso(L.teclas())
    if i==700:m.on[0]=1;m.cic[:]=0
    c=m.var('v_cuad')
    if i>700:T+=m.cic[:0x43000];pasos+=int(m.cic[0xb38//2]>0);m.cic[:]=0;D.append(c!=v)
    v=c
N=len(D);S=sorted((x,k) for k,x in m.sim.items() if 0x80000<=x<0x86000 and '.' not in k);C=collections.Counter()
for a in np.nonzero(T)[0]:
    x=2*int(a);C[S[bisect.bisect(S,(x,'~'))-1][1] if x>=0x80000 else 'JUEGO %05x'%(x&~255)]+=T[a]/7/N      # el nucleo cuenta en ciclos maestros
q=[sum(D[k:k+60]) for k in range(0,N-59,60)]
print('fase %d  dibujos/s %.1f  peor segundo %d  pasos por refresco %.2f'%(fa+1,59.92*sum(D)/N,min(q),pasos/N))
for k,x in C.most_common(30):print('%8d  %s'%(x,k))
