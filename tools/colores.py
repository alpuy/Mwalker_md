"""colores.py: reparte las paletas del juego (de 8 y de 14 colores) en las lineas de 15 colores de la Mega Drive."""
import numpy as np
from fondos import md,demd
P3=np.sqrt(np.array([3.,4.,2.]))
def dist(a,b):return (((a[:,None]-b[None])*P3)**2).sum(2)
def medias(X,w,k,ini,it=12):
    """k-medias ponderadas; los centros se ajustan a colores que existen en la consola"""
    C=ini.copy()
    for _ in range(it):
        d=dist(X,C);a=d.argmin(1);N=C.copy()
        for j in range(k):
            m=a==j;s=w[m].sum()
            if s>0:N[j]=(X[m]*w[m,None]).sum(0)/s
            else:N[j]=X[(d.min(1)*w).argmax()]
        if np.allclose(N,C):break
        C=N
    Q=np.array([demd(md(c)) for c in C]);return Q
def siembra(X,w,k,rnd):
    C=[X[rnd.choice(len(X),p=w/w.sum())]]
    while len(C)<k:
        d=dist(X,np.array(C)).min(1)*w;C.append(X[rnd.choice(len(X),p=d/d.sum())] if d.sum()>0 else X[rnd.randint(len(X))])
    return np.array(C)
def reparte(G,libres,fijas,rnd,vueltas=14,fija_en=None):
    """G: lista de (colores Nx3, pesos N). libres: numero de lineas por decidir; fijas: lineas ya puestas.
    fija_en[i]: indices de linea permitidos. Devuelve lineas y a que linea va cada grupo"""
    n=len(G);k=libres+len(fijas)
    L=[siembra(np.concatenate([g[0] for g in G]),np.concatenate([g[1] for g in G])+1e-9,15,rnd) for _ in range(libres)]+list(fijas);mej=None
    for v in range(vueltas):
        E=np.array([[(dist(c,l).min(1)*w).sum() for l in L] for c,w in G])
        if fija_en:
            for i,p in enumerate(fija_en):
                if p is not None:
                    for j in range(k):
                        if j not in p:E[i,j]=1e18
        a=E.argmin(1);e=E.min(1).sum()
        if mej is None or e<mej[0]-1e-6:mej=(e,[l.copy() for l in L],a.copy())
        elif v>5:break
        for j in range(libres):
            m=[G[i] for i in range(n) if a[i]==j]
            if not m:L[j]=siembra(np.concatenate([g[0] for g in G]),np.concatenate([g[1] for g in G])+1e-9,15,rnd);continue
            X=np.concatenate([g[0] for g in m]);w=np.concatenate([g[1] for g in m])+1e-9;L[j]=medias(X,w,15,L[j] if v else siembra(X,w,15,rnd))
    return mej
def _r(a):
    G,l,f,s,fe=a;return reparte(G,l,f,np.random.RandomState(s),fija_en=fe)
def mejor(G,libres,fijas,fija_en=None,n=24,pool=None):
    t=[(G,libres,fijas,s,fija_en) for s in range(n)];R=pool.map(_r,t,1) if pool else map(_r,t);return min(R,key=lambda x:x[0])
