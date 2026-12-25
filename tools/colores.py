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
def conjuntas(a):
    """lineas compartidas por varios momentos: el dibujo usa siempre las mismas casillas, pero cada momento pone en ellas sus colores.
    X (N,3) colores; W (N,K) peso de cada color en cada momento; g (N) grupo; L lineas permitidas por grupo; nl lineas; s semilla;
    F (K,nl,15,3) casillas ya decididas (nan = libre). Devuelve error, colores (K,nl,15,3), linea de cada grupo y casilla de cada color"""
    X,W,g,L,nl,s,F=a;r=np.random.RandomState(s);N,K=W.shape;ng=g.max()+1;P=X*P3;T=W.sum(1);E=W+.03*T[:,None];mej=None;j=np.array([[l in L[i] for l in range(nl)] for i in range(ng)])
    a=np.array([r.choice(L[i]) for i in range(ng)]);C=np.zeros((K,nl,15,3));fi=~np.isnan(F[...,0]);F=np.where(fi[...,None],F,0)*P3
    for l in range(nl):
        m=a[g]==l
        if not m.any():m[:]=True
        C[:,l]=siembra(X[m],T[m]+1e-9,15,r)[None]*P3
    for it in range(40):
        if it>=25:C=np.array([demd(md(c)) for c in (C/P3).reshape(-1,3)]).reshape(C.shape)*P3
        C[fi]=F[fi]
        D=(W@(C**2).sum(3).reshape(K,-1))+(T*(P**2).sum(1))[:,None]
        for x in range(3):D-=2*(W*P[:,x:x+1])@C[...,x].reshape(K,-1)
        D=D.reshape(N,nl,15);q=D.argmin(2);e=D.min(2);G=np.zeros((ng,nl));np.add.at(G,g,e);G[~j]=1e18
        n=G.argmin(1);tot=G.min(1).sum()
        if it>=25 and(mej is None or tot<mej[0]):mej=(tot,(C/P3).copy(),n.copy(),q[np.arange(N),n[g]].copy())
        a=n;sl=a[g]*15+q[np.arange(N),a[g]];S=np.zeros((nl*15,K));np.add.at(S,sl,E);M=np.zeros((nl*15,K,3));np.add.at(M,sl,E[:,:,None]*P[:,None])
        for x in range(nl*15):
            if S[x].sum()>0:C[:,x//15,x%15]=M[x]/S[x][:,None]
            else:
                w=e[np.arange(N),a[g]]*(a[g]==x//15);C[:,x//15,x%15]=P[w.argmax()]
    return mej
def _r(a):
    G,l,f,s,fe=a;return reparte(G,l,f,np.random.RandomState(s),fija_en=fe)
def mejor(G,libres,fijas,fija_en=None,n=24,pool=None):
    t=[(G,libres,fijas,s,fija_en) for s in range(n)];R=pool.map(_r,t,1) if pool else map(_r,t);return min(R,key=lambda x:x[0])
