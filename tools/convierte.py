"""convierte.py: graficos de la recreativa -> datos para la Mega Drive.
   escena = juego de tiles, tablas codigo->tile y colores; 0-4 las rondas, 5 titulo, 6 retratos, 7 y 8 pantallas sueltas, 9 paisaje del final."""
import struct,os,collections,pickle,hashlib,numpy as np
from multiprocessing import Pool
import cuadros,colores
from fondos import *
ESC=[0x03,0x01,0x65,0x02,0x03,0x04,0x46,0x43,0x62,0x04]
W=lambda *v:struct.pack('>%dH'%len(v),*[x&0xffff for x in v]);L=lambda *v:struct.pack('>%dI'%len(v),*v)
MAXSPR=2125000                                 # octetos para los dibujos de los sprites, sin contar los que van en huecos
NM=6;GM=[0,4,5]                                # momentos: 0, 4 y 5 el juego en la primera, segunda y tercera fase de la ronda; 1 vinetas; 2 mapa; 3 paso de las vinetas al juego
PVDP=[(0,1,2)]*9+[(1,)]*2+[(3,)]*3        # paletas de cada cuadro del VDP
def lee_usos(f):
    fo=collections.defaultdict(set);so=set();cu=collections.defaultdict(dict)
    def ran(q):
        for x in q:
            a=x.split('-');yield from range(int(a[0],16),int(a[-1],16)+1)
    for l in open(f):
        t=l.split()
        if t[0]=='fondo':fo[(int(t[1]),int(t[2]))]=set(ran(t[3:]))
        elif t[0]=='sombra':so=set(ran(t[3:]))
        elif t[0]=='cuadros':cu[(int(t[1]),int(t[2]))]={int(a):int(b) for a,b in(x.split(':') for x in t[3:])}
    return fo,so,cu
def lee_pesos(d,f="/pesos.txt"):
    """lo medido en pantalla: (escena, t|s, paleta) -> peso de cada color, con lo pequeno y lo breve algo realzados"""
    o={}
    for l in open(d+f):
        t=l.split()
        if t[0]=='#':continue
        v=np.array(t[5:],float)
        if t[2]=='s':v=v[1:15]
        if v.sum():o[(int(t[0]),int(t[1]),t[2],int(t[3]))]=v/v.sum()*v.sum()**.75*(float(t[4])/100)**.5
    pa=[l.split()[1:] for l in open(d+'/paredes.txt') if l[0]!='#'];return o,{int(x) for x in pa[0]},{int(x,16) for x in pa[1]}
def tile4(px):
    """(n,8,8) de 0-15 -> octetos"""
    p=np.asarray(px,'u1');return (p[:,:,0::2]<<4|p[:,:,1::2]).astype('u1').reshape(len(p),32)
QUICIO={0x15d4,0x15f3,0x15f4,0x15fb,0x1604,0x161a,0x161b,0x1621,0x1622,0x1627}  # ronda 3: el marco de las puertas, delante de quien sale
NINT=int(os.environ.get('MWINT','320'))             # intentos del reparto de colores
JN6,JNB=0xffffff0,0xffffff1                       # pantallas propias, en la lista de las del juego
MAXT=4543                                       # R_RAN llega hasta R_REF: 4544 tiles por escena, contando el vacio
def cabe(T,maps,CF):
    """si una escena pasa de MAXT tiles, une los que se ven casi igual en todas las fases de la ronda"""
    n=len(T);sobra=n-MAXT
    if sobra<=0:return T,maps,0
    ln=np.full(n,-1)
    for M in maps:
        for v in np.unique(M):
            i=int(v)&0x1fff;l=int(v)>>13&3;ln[i]=l if ln[i] in(-1,l) else 9
    b=np.frombuffer(b''.join(T),'u1').reshape(n,32);px=np.stack([b>>4,b&15],2).reshape(n,64);par=[]
    for l in range(4):
        I=np.flatnonzero(ln==l);I=I[I>0]
        if len(I)<2:continue
        pal=np.concatenate([np.full((len(CF),1,3),0.),CF[:,l]],1)*colores.P3;V=pal[:,px[I]].transpose(1,0,2,3).reshape(len(I),-1)
        V=np.concatenate([V,(px[I]==0)*2000.],1).astype('f4');q=(V**2).sum(1);D=q[:,None]+q[None]-2*V@V.T;D[np.tril_indices(len(I))]=1e18
        o=np.argpartition(D.ravel(),min(sobra*8,D.size-1))[:sobra*8]
        par+=[(max(0.,float(D.flat[x])),int(I[x//len(I)]),int(I[x%len(I)])) for x in o]
    al={};dest=set();peor=0
    for d,i,j in sorted(par):
        if len(al)==sobra:break
        if i in al or j in al or j in dest:continue
        al[j]=i;dest.add(i);peor=d
    q=np.cumsum([x not in al for x in range(n)])-1;m=np.array([q[al.get(x,x)] for x in range(n)])
    return [t for x,t in enumerate(T) if x not in al],[((M&0xe000)|m[M&0x1fff]).astype('u2') for M in maps],(peor/64/len(CF))**.5
class Datos:
    """bloques de la ROM con alineacion y sin cruzar 128 K cuando hace falta"""
    def __init__(s,base):s.base=base;s.b=bytearray();s.sym={};s.ya={};s.hue=[]
    def pon(s,x,n=None,dma=False,al=2):
        x=bytes(x)
        if dma:
            h=hashlib.md5(x).digest()
            if h in s.ya:return s.ya[h]
            al=32;q=[]
            for i,(a,b) in enumerate(s.hue):                                # en un hueco, si cabe: el que menos deje
                a=(a+31)&~31
                if a>>17!=(a+len(x)-1)>>17:a=(a+0x1ffff)&~0x1ffff
                if a+len(x)<=b:q.append((b-a-len(x),i,a))
            if q and x:
                _,i,a=min(q);b0,b1=s.hue.pop(i);s.hue+=[z for z in((b0,a),(a+len(x),b1)) if z[1]-z[0]>=128];s.b[a-s.base:a-s.base+len(x)]=x;s.ya[h]=a
                if n:s.sym[n]=a
                return a
        while (s.base+len(s.b))%al:s.b.append(0)
        a=s.base+len(s.b)
        if dma and len(x)<=0x20000 and a>>17!=(a+len(x)-1)>>17:s.hue.append((a,(a|0x1ffff)+1));s.b+=bytes(0x20000-(a&0x1ffff));a=s.base+len(s.b)
        s.b+=x
        if dma:s.ya[h]=a
        if n:s.sym[n]=a
        return a
def convierte(dirb,usos,base,log=print):
    B=Placa(dirb);r=B.r;fo,so,cu=lee_usos(usos);PE,PAR,PARC=lee_pesos(os.path.dirname(usos));PF=lee_pesos(os.path.dirname(usos),'/pesos_fase.txt')[0];lis=listas(B);pool=Pool()
    F,D=cuadros.todos(r,open(dirb+'/sprites.bin','rb').read());nF=len(F);DO=D;D={k:o[0] for k,o in DO.items()}
    PS=lambda p:np.array([rgb(B.W(0x593a4+p*28+i*2)) for i in range(14)])
    hist=[np.bincount(D[k][1].ravel(),minlength=16)[1:15].astype(float) for k in F]
    # --- lineas 2 y 3: comunes a todo el juego
    gg=collections.defaultdict(lambda:np.zeros(14));rr=collections.defaultdict(set);gs=[collections.defaultdict(lambda:np.zeros(14)) for _ in range(10)]
    for (k,p),fs in cu.items():
        for f,v in fs.items():
            h=hist[f]*v**.7;gs[k][p]+=h
            if k<5:
                gg[p]+=h
                if h.sum():rr[p].add(k)
    com=sorted(p for p in rr if len(rr[p])>1)
    # paletas del VDP de la placa (cautivos, anillos, HELP): van con las comunes
    vd=[np.array([demd(B.W(0x6bd34+p*32+i*2)&0xeee) for i in range(1,16)],float) for p in range(4)]
    X=[];Wt=[];gr=[];per=[];quien=[]
    suma=lambda k,m,qs:sum(v.sum() for (z,y,q,p),v in PE.items() if z==k and y==m and q in qs) or 1
    pes=[[suma(k,m,'s') for m in range(4)] for k in range(5)];vie=[sum(v.sum() for v in gs[k].values()) or 1 for k in range(5)];IMP=(1,.03,.03,.02)                          # el juego manda en que casilla usa cada color; los demas momentos solo ponen sus colores
    def mete(C,w,lin,q):
        for x,y in zip(C,w):X.append(x);Wt.append(y);gr.append(len(per))
        per.append(lin);quien.append(q)
    for p in com:
        w=np.zeros((14,20))
        for k in range(5):
            for m in range(4):
                if (k,m,'s',p) in PE:w[:,k*4+m]=PE[(k,m,'s',p)]/pes[k][m]*IMP[m]
            if not w[:,k*4:k*4+4].any() and p in gs[k]:w[:,k*4]=gs[k][p]/vie[k]*.15
        mete(PS(p),w,[0,1],p)
    WC=np.array(Wt);gc=np.array(gr)
    for p in range(4):
        w=np.zeros((15,20));w[:,::4]=.0012;mete(vd[p],w,[0,1],0xf8+p)
    for k,ep in enumerate(ESC[:5]):                                    # las letras van siempre en la linea 3
        P=B.paleta(ep)
        for c in(0,1,3,4,5):
            w=np.zeros((7,20));w[:,k*4:k*4+4]=np.array(IMP)*.0015;mete([rgb(x) for x in P[c][1:]],w,[1],(k,c))
    # el reparto de casillas sale de lo que se ve en cada ronda; luego cada momento ajusta los colores de las suyas
    NEG=np.full((5,2,15,3),np.nan);NEG[:,1,14]=0                       # el blanco y el negro hacen falta para textos y sombras
    X=np.array(X,float);WT=np.array(Wt).reshape(len(X),5,4)/np.array(IMP);W5=(WT*np.array([1,.12,.12,.04])).sum(2);gr=np.array(gr)
    e,C5,ln_,sl_=min(pool.map(colores.conjuntas,[(X,W5,gr,per,2,s,NEG) for s in range(NINT)],1),key=lambda x:x[0]);log('lineas comunes, error %.1f, %d paletas'%((e/5)**.5,len(com)))
    CL=np.repeat(C5[:,None],4,1);ocu=np.zeros((5,4,2,15),bool);ocu[:,:,1,14]=True      # casillas que hacen falta en cada momento
    casa=ln_[gr]*15+sl_
    for k in range(5):
        for m in range(4):
            for z in set(casa[WT[:,k,m]>0].tolist())-{29}:
                q=(casa==z)&(WT[:,k,m]>0);ocu[k,m,z//15,z%15]=True
                if m:CL[k,m,z//15,z%15]=demd(md((X[q]*WT[q,k,m][:,None]).sum(0)/WT[q,k,m].sum()))
    LLK=[CL[k,0] for k in range(5)];LL=[np.array([demd(md(c)) for c in CL[:,0,l].mean(0)]) for l in(0,1)];LL[1][14]=0;LLK+=[LL]*5
    GL={};TXL={}
    for i,q in enumerate(quien):
        z=tuple(int(x)+1 for x in sl_[gr==i])
        if type(q) is tuple:TXL[q]=(0,)+z
        else:GL[q]=(int(ln_[i])+2,z)
    S=Datos(base);spal={};LNS=[];LI=[];esc=[];MP=[];np_=B.paleta
    for k,ep in enumerate(ESC):
        P=B.paleta(ep);b=B.banco(ep);li=2 if k<5 else 3                 # lineas propias de la escena
        if k>4:P[0,0]=0
        if k==5:P[64:68]=np.frombuffer(r[0xb1be:0xb1fe],'>u2').reshape(4,8)        # letras del texto del final
        h=np.zeros((128,8));cod=[set(fo[(k,0)]),set(fo[(k,1)])]
        if k==5:                                                       # texto del final ($AAE4): desplazamiento, cuenta, letras
            a=0xaae4
            while B.W(a)<0x8000:n=r[a+4]+1;cod[0]|={0x1000+c for c in r[a+5:a+5+n]};a+=5+n+1&~1
        for st in(RONDAS[k][1] if k<5 else ()):
            fgp,bgp=B.region(st) if not(st==0x402) else (set(),set())
            for p,(a,v) in B.paginas(st).items():
                u,n=np.unique(v&0x1fff,return_counts=True)
                for w_,m in zip(u,n):h[w_>>6&127]+=m*np.bincount(B.tp[b[w_>>10&7]*1024+(w_&0x3ff)].ravel(),minlength=8)
                if p in fgp:cod[0]|=set(u.tolist())
                if p in bgp or p not in fgp:cod[1]|=set(u.tolist())
        for z,a,f,fin,v in lis:
            if k<5 and (z==k or a==0x25110):
                u,n=np.unique(v&0x1fff,return_counts=True);cod[0]|=set(u.tolist());cod[1]|=set(u.tolist())
                for w_,m in zip(u,n):
                    if w_ and w_!=f:h[w_>>6&127]+=2*m*np.bincount(B.tp[b[w_>>10&7]*1024+(w_&0x3ff)].ravel(),minlength=8)
        px=lambda c:B.tp[b[c>>10&7]*1024+(c&0x3ff)]
        for q in(0,1):
            if k<5:break
            for c in cod[q]:h[c>>6&127]+=.25*np.bincount(px(c).ravel(),minlength=8)*(np.arange(8)>0 if q==0 else 1)
        if k<5:
            hs=h.sum();h=h/hs*.05;X=[];Wt=[];gr=[];per=[];Q=[];IM=(1,.1,.1,.05,1,1);su=[sum(v.sum() for (z,y,q,p),v in PF.items() if z==k and y==m) or 1 for m in range(NM)]
            for p in range(128):
                hay=any(c>>6&127==p for c in cod[0]|cod[1]);w=np.zeros((8,NM))
                for m in range(NM):
                    if (k,m,'t',p) in PF:w[:,m]=PF[(k,m,'t',p)]/su[m]*IM[m]
                if not hay:continue
                m=[int(w.sum(0).argmax())] if w[:,1:4].sum() and not w[:,GM].sum() else GM;w[:,m]+=(h[p]*.3+1e-7)[:,None]
                for x,y in zip(P[p],w):X.append(rgb(x));Wt.append(y);gr.append(len(Q))
                per.append([0,1] if w[:,GM].sum()>1e-5 or not w[:,1:4].sum() else [0,1,2,3]);Q.append(('t',p))      # en juego, solo en las lineas que siguen los fundidos
            t=sum(x.sum() for x in gs[k].values()) or 1
            for p,wt in gs[k].items():
                if p in com or not wt.sum():continue
                w=np.zeros((14,NM))
                for m in range(NM):
                    if (k,m,'s',p) in PF:w[:,m]=PF[(k,m,'s',p)]/su[m]*IM[m]*1.5
                if not w.any():w[:,GM]=(wt/t*.05)[:,None]
                for x,y in zip(PS(p),w):X.append(x);Wt.append(y);gr.append(len(Q))
                per.append([0,1,2,3]);Q.append(('s',p))
            F_=np.full((NM,4,15,3),np.nan)
            for m in range(NM):
                q=0 if m in GM else m;z=ocu[k,m] if q else np.ones((2,15),bool);F_[m,2:][z]=CL[k,q][z]
            X=np.array(X,float);Wt=np.array(Wt);gr=np.array(gr)
            e,CF,ln_,sl_=min(pool.map(colores.conjuntas,[(X,Wt,gr,per,4,s_,F_) for s_ in range(NINT)],1),key=lambda x:x[0]);LN=CF[0];desc=[];log('escena %d: reparto de colores, error %.2f'%(k,e**.5))
            for m in range(NM):
                for ln in range(4):
                    for i in range(15):
                        cl=CF[m,ln,i];co=0x8000|md(cl)
                        if m not in GM or ln<2:                              # en el juego cada color sigue a una entrada de la paleta original (fundidos y ciclos)
                            z=np.flatnonzero((ln_[gr]==ln)&(sl_==i)&(Wt[:,m]>1e-6));z=[x for x in z if Q[gr[x]][0]=='t']
                            if z:
                                d=colores.dist(cl[None],X[z])[0];ww=Wt[z,m];y=int((d-ww/ww.max()*1500).argmin());x=z[y]
                                if d[y]<900:co=Q[gr[x]][1]*8+int((gr[:x]==gr[x]).sum());CF[m,ln,i]=demd(md(X[x]))
                        desc.append(co)
            lin={q:int(ln_[i]) for i,q in enumerate(Q)};casi={q:sl_[gr==i]+1 for i,q in enumerate(Q)};LI.append(2);fijo={}
            eb=sum((Wt[n]*(((X[n]-CF[:,ln_[gr[n]],sl_[n]])*colores.P3)**2).sum(1)).sum() for n in range(len(X)) if Q[gr[n]][0]=='t')
        else:
            G=[];Q=[];hs=h.sum()
            for p in range(128):
                if h[p].sum():G.append((np.array([rgb(x) for x in P[p]]),h[p]/hs));Q.append(('t',p))
            t=sum(x.sum() for p,x in gs[k].items()) or 1
            for p,wt in gs[k].items():
                if wt.sum():G.append((PS(p),wt/t*(3 if k==9 else .8)));Q.append(('s',p))
            fe=[[2,3] if q[0]=='s' and k<5 and q[1] in com else None for q in Q]
            e,LN,a=colores.mejor(G,li,LL[li-2:],fe,n=24,pool=pool)
            # el orden de los colores se elige para que la paleta de sprites con mas datos valga con los dibujos comunes
            fijo={}
            for ln in range(li if k>4 else 0):
                cand=[(sum(len(D[F[f]][1]) for f in cu.get((k,p),()) if any((z,p) in cu and f in cu[(z,p)] for z in range(5))),p) for p in gs[k] if p in com and gs[k][p].sum() and a[Q.index(('s',p))]==ln]
                if not cand or max(cand)[0]<100:continue
                p=max(cand)[1];g=GL[p][1];C=PS(p);wt=gs[k][p];uso=np.zeros(15);ne=LN[ln].copy();sale=np.zeros((15,3));puesto=set()
                for j in range(len(Q)):
                    if a[j]==ln:uso+=np.bincount(colores.dist(G[j][0],LN[ln]).argmin(1),weights=G[j][1],minlength=15)
                qa=colores.dist(C,LN[ln]).argmin(1);dado=set()
                for x in sorted(set(g)):
                    i=max((i for i in range(14) if g[i]==x),key=lambda i:wt[i]);sale[x-1]=ne[qa[i]];puesto.add(x-1);dado.add(int(qa[i]))
                resto=sorted((i for i in range(15) if i not in dado),key=lambda i:-uso[i])
                for x,i in zip([x for x in range(15) if x not in puesto],resto):sale[x]=ne[i]
                LN[ln]=sale;fijo[p]=g
            # cada color de las lineas 0 y 1 sigue a una entrada de la paleta original (fundidos y ciclos de color)
            desc=[];ent=[(p*8+i,G[j][0][i],G[j][1][i],a[j]) for j,(q,p) in enumerate(Q) if q in 'tx' and not(k==5 and 64<=p<68) for i in range(8) if G[j][1][i]>0]
            for ln in range(li):
                cand=[x for x in ent if x[3]==ln] or ent;E=np.array([x[1] for x in cand],float);ww=np.array([x[2] for x in cand])
                for i in range(15):
                    d=colores.dist(LN[ln][i][None],E)[0];j=int((d-ww/ww.max()*200).argmin())
                    if k>4 and LN[ln][i].sum()<60 and any(x[0]==0 for x in cand):j=[x[0] for x in cand].index(0)       # el fondo negro de los destellos
                    if d[j]>900:desc.append(0x8000|md(LN[ln][i]))                # solo sirve a sprites: color fijo
                    else:desc.append(cand[j][0]);LN[ln][i]=demd(md(E[j]))
            LI.append(li)
            for ln in range(li,4):desc+=[0x8000|md(c) for c in LN[ln]]
        LNS.append([np.array(x) for x in LN])
        asig=lambda C,ln:colores.dist(np.asarray(C,float),LN[ln]).argmin(1)+1
        if k>4:lin={q:int(a[i]) for i,q in enumerate(Q)}
        def linea(q,C,w):
            if q in lin:return lin[q]
            return int(np.argmin([(colores.dist(C,l).min(1)*w).sum() for l in LN]))
        vin={int(c) for z,a,f,fin,v in lis if k<5 and (z==k or a==0x25110) for c in np.unique(v&0x1fff)}   # las vinetas nunca tapan
        T=[bytes(32)];ti={bytes(32):0};maps=[]
        for q in(0,1):
            M=np.zeros(8192,'u2');cs=sorted(cod[q])
            for c in cs:
                p=c>>6&127;C=np.array([rgb(x) for x in P[p]]);ln=linea(('t',p),C,np.ones(8));lut=casi[('t',p)].copy() if k<5 and ('t',p) in casi else asig(C,ln)
                par=q==1 and c not in vin and (k in(0,4) and (p in PAR or c in PARC) or k==1 and c in QUICIO)
                if q==0 or par and C[0].sum()<60:lut[0]=0
                d=tile4(lut[px(c)][None])[0].tobytes()
                if d not in ti:ti[d]=len(T);T.append(d)
                if q==0 and k==3 and 0x1ccc<=c<=0x1dd3:par=1                     # los ataudes de la fase 10: delante de lo que llevan dentro
                M[c]=ti[d]|(ln<<13|par<<15 if ti[d] else 0)
            if k==4 and q==1:                                               # el jefe final usa el plano A: lo que lleva alli se funde con el B
                pa=B.paginas(0x401);jp=[pa[n][0] for n in(6,11,13)];v7=np.zeros((32,64),'u2');v7[8:17,16:]=pa[0][1].reshape(32,64)[23:,16:];jv=[];cm={}
                libre=iter([c for c in range(16,8192) if not M[c] and c not in cod[1]]);z8=lambda c:B.tp[b[c>>10&7]*1024+(c&0x3ff)]
                def lp(c):p=c>>6&127;C=np.array([rgb(x) for x in P[p]]);ln=linea(('t',p),C,np.ones(8));return C,ln,(casi[('t',p)] if ('t',p) in casi else asig(C,ln))
                for va,vb in((v7.ravel(),pa[6][1]),(pa[13][1],pa[11][1])):
                    vb=vb.copy()
                    for i in range(2048):
                        ca,cb=int(va[i]&0x1fff),int(vb[i]&0x1fff);t=z8(ca)>0
                        if not ca or not t.any():continue
                        if (ca,cb) not in cm:
                            Ca,la,ua=lp(ca);Cb,lb,ub=lp(cb);x=la if t.sum()>=32 else lb
                            if la!=lb:ua=asig(Ca,x);ub=asig(Cb,x)
                            d=tile4(np.where(t,np.asarray(ua)[z8(ca)],np.asarray(ub)[z8(cb)])[None])[0].tobytes()
                            if d not in ti:ti[d]=len(T);T.append(d)
                            c=cm[(ca,cb)]=next(libre);M[c]=ti[d]|x<<13
                        vb[i]=cm[(ca,cb)]
                    jv.append(vb)
                log('jefe final: %d casillas fundidas'%len(cm))
            maps.append(M if k<5 else len(MP));MP.append((M,cs)) if k>4 else 0
        if k<5:
            T,maps,peor=cabe(T,maps,CF[GM]);MM=maps;maps=[S.pon(M.astype('>u2').tobytes()) for M in maps]
            for q_,(M,a_) in enumerate(zip(MM,maps)):                                       # los codigos que no se usan dejan sitio para dibujos (celdas comprueba el limite por si acaso)
                oc_=M!=0;oc_[sorted(cod[1-q_])]=True;z_=np.flatnonzero(np.diff(np.concatenate([[1],oc_.astype(int),[1]])))  # ni los del otro plano: los fundidos copian pantallas de uno a otro
                S.hue+=[(a_+2*max(int(x),16),a_+2*int(y)) for x,y in zip(z_[::2],z_[1::2]) if y-x>=128]
            if peor:log('escena %d: tiles casi iguales fundidos hasta caber en R_RAN, el peor con error %.1f por pixel'%(k,peor))
        assert len(T)<=MAXT
        for p in gs[k]:
            if k<5 and gs[k][p].sum() and ('s',p) in casi:spal[(k,p)]=(lin[('s',p)],tuple(int(x) for x in casi[('s',p)]))
            elif k<5:pass
            elif gs[k][p].sum():spal[(k,p)]=(lin[('s',p)],tuple(fijo[p])) if p in fijo else (lin[('s',p)],tuple(int(x) for x in asig(PS(p),lin[('s',p)])))
        tx=bytearray();tl=[]
        for c in range(8):
            C=np.array([rgb(x) for x in P[c]]);ln=3;l=asig(C,ln) if (k,c) not in TXL else np.array(TXL[(k,c)]);l[0]=0;l=[*l,*l];tl.append(ln<<13)
            tx+=bytes(int(l[i>>4])<<4|int(l[i&15]) for i in range(256))
        at=S.pon(b''.join(T),dma=False,al=32);cr=S.pon(W(*[x if x&0x8000 else x*2 for x in desc]))      # rondas: un juego de 60 por momento
        esc.append([at,maps,cr,S.pon(tx),S.pon(W(*tl)),len(T)])
        if k>4:eb=sum((colores.dist(G[i][0],LN[a[i]]).min(1)*G[i][1]).sum() for i in range(len(G)) if Q[i][0]=='t')
        log('escena %d: %d tiles, error de fondo %.1f'%(k,len(T),eb**.5))
    # tablas de las pantallas fijas: casi vacias, se solapan donde no se molestan (la casilla 0 es siempre 0)
    N=8192;v=np.zeros(N*len(MP)+N,'u2');fijo_=np.zeros(len(v),bool);sit=[0]*len(MP);tope=0
    for i in sorted(range(len(MP)),key=lambda i:-len(MP[i][1])):
        M,cs=MP[i];c=np.array(sorted({0,*cs}))
        for o in range(0,len(v)-N):
            if (~fijo_[o+c]|(v[o+c]==M[c])).all():break
        v[o+c]=M[c];fijo_[o+c]=True;sit[i]=o;tope=max(tope,o+int(c[-1])+1)
    am=S.pon(v[:tope].astype('>u2').tobytes());log('tablas de pantallas fijas: %d octetos en lugar de %d'%(tope*2,N*2*len(MP)))
    S.pon(b''.join(L(a,*(m if k<5 else [am+2*sit[x] for x in m]),*q)+W(n)+bytes(6) for k,(a,m,*q,n) in enumerate(esc)),'d_escenas')
    # --- pantallas en bloques de 4x4
    bl={};bd=bytearray();pg=[];ya={}
    for k in range(5):
        for st in RONDAS[k][1]:
            for p,(a,v) in B.paginas(st).items():ya[a]=v
    ya[1]=np.zeros(2048,'u2');ya[2]=ya[1]+0x4c0
    for i,z in enumerate(lis):ya[0x1000000+i]=z[4]
    ya[JN6],ya[JNB]=jv
    for a,v in sorted(ya.items()):
        q=v.reshape(8,4,16,4).transpose(0,2,1,3).reshape(128,16);ix=[]
        for x in q:
            x=x.astype('>u2').tobytes()
            if x not in bl:bl[x]=len(bl);bd+=x
            ix.append(bl[x])
        pg.append((a,W(*ix)))
    jix=[dict(pg)[a] for a in(JN6,JNB)];pg=[x for x in pg if x[0] not in(JN6,JNB)]
    def pag(cl,x):return S.pon(W(cl)+x)+2                              # delante, su clase: 0 vacia, 1 primera vineta, 2 otra vineta, 3 mapa
    S.pon(bd,'d_bloques');S.sym['pag_cero']=pag(0,pg[0][1]);S.sym['pag_4c0']=pag(0,pg[1][1]);dp={a:pag(3,x) for a,x in pg[2:] if a<0x1000000};S.pon(b''.join(L(a,x) for a,x in dp.items())+L(0,0),'d_paginas')
    dl={a:pag(2 if a>0x1000000 else 1,x) for a,x in pg if a>=0x1000000}
    S.pon(b''.join(L(lis[a-0x1000000][1],S.sym['pag_4c0' if lis[a-0x1000000][2] else 'pag_cero'],lis[a-0x1000000][3],dl[a]) for a,x in pg if a>=0x1000000)+L(0),'d_listas')
    # fase 13: lo que va en el plano A, fundido con el B (jefe, en megacd.s)
    S.sym['pag_jo6'],S.sym['pag_job'],S.sym['pag_jod']=[dp[a] for a in jp];S.sym['pag_jn6'],S.sym['pag_jnb']=pag(3,jix[0]),pag(3,jix[1])
    # --- sprites
    visto=collections.defaultdict(set)
    for (k,p),fs in cu.items():
        for f in fs:visto[f].add((k,p))
    seen=sorted(visto);nv=0;ta=[]
    glob_=bytes(1 if p in com or p>=0xf8 else 0 for p in range(256));S.pon(glob_,'d_comun')
    VV=[];OBJ={}                                                       # OBJ[(dibujo,linea,lut)] = colores que se ven y peso de cada uso
    for f,key in enumerate(F):
        vs=visto.get(f)
        if not vs:vs=visto[min(seen,key=lambda s:abs(s-f))];vs=set(sorted(vs)[:1])
        V=[];hechas={}
        for k,p in sorted(vs):
            if p in com and k<5:kk=p;q=GL[p];z=-1
            elif (k,p) in spal:kk=(k+1)<<8|p;q=spal[(k,p)];z=k if q[0]<LI[k] else -1
            else:continue
            n=cu.get((k,p),{}).get(f,1)
            if kk not in hechas:
                lut=np.zeros(16,'u1');lut[1:15]=q[1];hechas[kk]=c=(key,z,q[0],lut.tobytes());V.append((kk,c))
            c=hechas[kk];OBJ.setdefault(c,{});OBJ[c][(k,p)]=OBJ[c].get((k,p),0)+n
        if not V:c=(key,-1,GL[com[0]][0],bytes((0,)+GL[com[0]][1]+(0,)));OBJ.setdefault(c,{(0,com[0]):1});V.append((com[0],c))
        VV.append(V)
    # si no cabe todo: primero, las paletas que se ven casi igual que otra usan la suya en todos sus cuadros (si fuera cuadro a cuadro,
    # el personaje cambiaria de color al moverse); y luego, dibujos en mas piezas con menos relleno, empezando por los que menos salen
    alias={}
    def ve(a,k):l=LNS[a[0]] if a[0]>=0 else np.concatenate([np.zeros((30,3)),LLK[k][0],LLK[k][1]]).reshape(4,15,3);return l[a[1]][np.frombuffer(a[2],'u1')[1:15].astype(int)-1]
    fin=lambda c:alias.get(c,c)
    asp=collections.defaultdict(list)
    for c in OBJ:asp[c[1:]].append(c)
    viv=collections.Counter((c[0],c[3]) for c in OBJ);par=[]
    for u,cs in asp.items():
        for v in asp:
            if v[2]==u[2] or v[0]>=0 and v[0]!=u[0] or v[0]<0 and v[1]==2 and u[0]>4:continue      # en las pantallas sueltas la linea 2 es propia
            a=sum(len(D[c[0]][1]) for c in cs if viv[(c[0],c[3])]==1 and (c[0],v[2]) in viv)*32
            if a<1500:continue
            e0=e1=0;w=1e-9
            for c in cs:
                h=np.bincount(D[c[0]][1].ravel(),minlength=16)[1:15]
                for (k,p),n in OBJ[c].items():
                    C=PS(p);x=n**.5*h;w+=x.sum();e0+=((((C-ve(u,k))*colores.P3)**2).sum(1)*x).sum();e1+=((((C-ve(v,k))*colores.P3)**2).sum(1)*x).sum()
            e0,e1=(e0/w)**.5,(e1/w)**.5
            if e1<=e0*1.02 or e1<40:par.append((e1-e0,a,u,v))
    usa=set();qui=set()
    for _,a,u,v in sorted(par,key=lambda x:x[0]):
        if u in qui or u in usa or v in qui:continue
        qui.add(u);usa.add(v)
        for c in asp[u]:alias[c]=(c[0],)+v
        log('sprites: %s se ven como %s, %d octetos'%(sorted({q for c in asp[u] for q in OBJ[c]}),sorted({q for c in asp[v] for q in OBJ[c]})[:3],a))
    nve=collections.Counter(k for k,_ in {(fin(c)[0],fin(c)[3]) for c in OBJ});sale=collections.Counter()
    for c,us in OBJ.items():sale[c[0]]+=sum(us.values())
    hue=sum(b-a for a,b in S.hue if b-a>=512);tope=MAXSPR+int(hue*.93);T0=tt=sum(len(D[k][1])*32*n for k,n in nve.items());pz0=sum(sale[k]*len(D[k][0]) for k in nve);niv=collections.Counter()
    pas=[]
    for k,n in nve.items():                                             # cada paso: lo que ahorra y las piezas que cuesta
        o=DO[k];i=0
        while i+1<len(o):
            m,g=min(((len(o[g][0])-len(o[i][0]))*(sale[k]+1)/((len(o[i][1])-len(o[g][1]))*32*n),g) for g in range(i+1,len(o)));pas.append((m,k,i,g));i=g
    for m,k,i,g in sorted(pas,key=lambda x:(x[0],x[1],x[2])):               # el orden de los empates, fijo: si no, cada compilacion sale distinta
        if tt<=tope:break
        if niv[k]==i:tt-=(len(DO[k][i][1])-len(DO[k][g][1]))*32*nve[k];niv[k]=g;D[k]=DO[k][g]
    log('sprites: %d octetos, %d en huecos, tope %d; quedan %d. Piezas +%.1f%%'%(T0,hue,tope,tt,100*sum(sale[k]*len(D[k][0]) for k in nve)/pz0-100));assert tt<=tope
    for f,key in enumerate(F):
        P_,t=D[key];h_,d_=key[1],key[2];V=[(kk,)+(alias.get(c,c)[2]<<13,np.frombuffer(alias.get(c,c)[3],'u1')) for kk,c in VV[f]]
        if f in so:V.append((0xffff,3<<13,None))
        o=W(len(V),len(P_),len(t),d_*2,h_)
        for kk,ln,lut in V:
            if not len(t):a=base
            elif lut is None:
                yy,xx=np.mgrid[0:8,0:8];a=S.pon(tile4(np.where((t>0)&((xx+yy)&1==0),15,0)),dma=True)
            else:a=S.pon(tile4(lut[t]),dma=True)
            o+=W(kk,ln)+L(a)
        n=0
        for x,y,w_,hh in P_:o+=W(y,x,((w_-1)<<2|(hh-1))<<8|(w_*8),n);n+=w_*hh
        ta.append(o);nv+=len(V)
    # --- los 14 cuadros del VDP de la placa (cautivos, anillos, HELP): ya son sprites de Mega Drive; solo cambian los colores
    px=np.frombuffer(r[0x6bdb6:0x6bdb6+256*32],'u1').reshape(-1,32);px=np.stack([px>>4,px&15],-1).reshape(-1,8,8)
    for f in range(14):
        an,al,o_=r[0x6bc7c+f*4],r[0x6bc7d+f*4],B.W(0x6bc7e+f*4);q=0x6bcb4+o_;P_=[];tl=[]
        for i in range(B.W(q)+1):
            t=B.W(q+4+i*4);a_,b_=(t>>14)+1,(t>>12&3)+1;P_.append((r[q+2+i*4],r[q+3+i*4],a_,b_));tl.append(px[t&0x7ff:][:a_*b_])
        tl=np.concatenate(tl);w=np.bincount(tl.ravel(),minlength=16)[1:].astype(float);V=[]
        for p in PVDP[f]:
            q=GL[0xf8+p];lut=np.zeros(16,'u1');lut[1:]=q[1];V.append((0xf8+p,q[0]<<13,S.pon(tile4(lut[tl]),dma=True)))
        o=W(len(V),len(P_),len(tl),an,al)+b''.join(W(k,l)+L(a) for k,l,a in V);n=0
        for x,y,w_,hh in P_:o+=W(y,x,((w_-1)<<2|(hh-1))<<8|(w_*8),n);n+=w_*hh
        ta.append(o)
    S.pon(b''.join(L(S.pon(o)) for o in ta),'d_cuadros');log('%d cuadros, %d versiones'%(nF,nv))
    # --- letras
    S.pon(tile4(B.tp[:512]),'d_letras',al=32)
    S.pon(bytes(int(t.any()) for t in B.tp[:512]),'d_vacias')
    S.sym['d_fin']=base+len(S.b);pool.terminate();return S
if __name__=='__main__':
    import sys,time;t=time.time();H=os.path.dirname(os.path.abspath(__file__))
    S=convierte(sys.argv[1],H+'/../datos/usos.txt',0x90000);pickle.dump((S.base,bytes(S.b),S.sym),open(sys.argv[2],'wb'));print({k:hex(v) for k,v in S.sym.items()},len(S.b),'%.0fs'%(time.time()-t))
