"""convierte.py: graficos de la recreativa -> datos para la Mega Drive.
   escena = juego de tiles, tablas codigo->tile y colores; 0-4 las rondas, 5 titulo, 6 retratos, 7 y 8 pantallas sueltas, 9 paisaje del final."""
import struct,os,collections,pickle,hashlib,numpy as np
from multiprocessing import Pool
import cuadros,colores
from fondos import *
ESC=[0x03,0x01,0x65,0x02,0x03,0x04,0x46,0x43,0x62,0x04]
W=lambda *v:struct.pack('>%dH'%len(v),*[x&0xffff for x in v]);L=lambda *v:struct.pack('>%dI'%len(v),*v)
MAXSPR=2155000                                 # octetos para los dibujos de los sprites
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
def tile4(px):
    """(n,8,8) de 0-15 -> octetos"""
    p=np.asarray(px,'u1');return (p[:,:,0::2]<<4|p[:,:,1::2]).astype('u1').reshape(len(p),32)
class Datos:
    """bloques de la ROM con alineacion y sin cruzar 128 K cuando hace falta"""
    def __init__(s,base):s.base=base;s.b=bytearray();s.sym={};s.ya={}
    def pon(s,x,n=None,dma=False,al=2):
        x=bytes(x)
        if dma:
            h=hashlib.md5(x).digest()
            if h in s.ya:return s.ya[h]
            al=32
        while (s.base+len(s.b))%al:s.b.append(0)
        a=s.base+len(s.b)
        if dma and len(x)<=0x20000 and a>>17!=(a+len(x)-1)>>17:s.b+=bytes(0x20000-(a&0x1ffff));a=s.base+len(s.b)
        s.b+=x
        if dma:s.ya[h]=a
        if n:s.sym[n]=a
        return a
def convierte(dirb,usos,base,log=print):
    B=Placa(dirb);r=B.r;fo,so,cu=lee_usos(usos);lis=listas(B);pool=Pool()
    F,D=cuadros.todos(r,open(dirb+'/sprites.bin','rb').read());nF=len(F)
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
    com=sorted(p for p in rr if len(rr[p])>1);X=[(PS(p),gg[p]*{1:2.5,39:3,45:1.5,142:.5}.get(p,1)) for p in com];w=sum(x[1].sum() for x in X)
    
    # las letras van siempre en la linea 3
    TX=[]
    for k,ep in enumerate(ESC[:7]):
        P=B.paleta(ep)
        for c in(0,1,3,4,5):TX.append((np.array([rgb(x) for x in P[c]]),np.array([0]+[1.]*7)*.0007))
    GG=[(a,b/w) for a,b in X]+TX;e,LL,_=colores.mejor(GG,2,[],[None]*len(X)+[[1]]*len(TX),n=128,pool=pool);log('lineas comunes, error %.1f, %d paletas'%(e**.5,len(com)))
    # el blanco y el negro hacen falta para textos y sombras: el negro es siempre el color 15 de la linea 3
    LL[1][14]=(0,0,0)
    GL={}
    for p in com:
        c=PS(p);wt=gg[p];ln=int(np.argmin([(colores.dist(c,l).min(1)*wt).sum() for l in LL]));GL[p]=(ln+2,tuple(int(x) for x in colores.dist(c,LL[ln]).argmin(1)+1))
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
            for c in cod[q]:h[c>>6&127]+=.25*np.bincount(px(c).ravel(),minlength=8)*(np.arange(8)>0 if q==0 else 1)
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
        LNS.append([np.array(x) for x in LN]);LI.append(li)
        for ln in range(li,4):desc+=[0x8000|md(c) for c in LN[ln]]
        asig=lambda C,ln:colores.dist(np.asarray(C,float),LN[ln]).argmin(1)+1
        lin={q:int(a[i]) for i,q in enumerate(Q)};er=[0,0]
        def linea(q,C,w):
            if q in lin:return lin[q]
            return int(np.argmin([(colores.dist(C,l).min(1)*w).sum() for l in LN]))
        T=[bytes(32)];ti={bytes(32):0};maps=[]
        for q in(0,1):
            M=np.zeros(8192,'u2');cs=sorted(cod[q])
            for c in cs:
                p=c>>6&127;C=np.array([rgb(x) for x in P[p]]);ln=linea(('t',p),C,np.ones(8));lut=asig(C,ln)
                if q==0:lut[0]=0
                d=tile4(lut[px(c)][None])[0].tobytes()
                if d not in ti:ti[d]=len(T);T.append(d)
                M[c]=ti[d]|(ln<<13 if ti[d] else 0)
            maps.append(S.pon(M.astype('>u2').tobytes()) if k<5 else len(MP));MP.append((M,cs)) if k>4 else 0
        for p in gs[k]:
            if gs[k][p].sum():spal[(k,p)]=(lin[('s',p)],tuple(fijo[p])) if p in fijo else (lin[('s',p)],tuple(int(x) for x in asig(PS(p),lin[('s',p)])))
        tx=bytearray();tl=[]
        for c in range(8):
            C=np.array([rgb(x) for x in P[c]]);ln=3;l=asig(C,ln);l[0]=0;l=[*l,*l];tl.append(ln<<13)
            tx+=bytes(int(l[i>>4])<<4|int(l[i&15]) for i in range(256))
        at=S.pon(b''.join(T),dma=False,al=32);cr=S.pon(W(*[x if x&0x8000 else x*2 for x in desc]))
        esc.append([at,maps,cr,S.pon(tx),S.pon(W(*tl)),len(T)])
        eb=sum((colores.dist(G[i][0],LN[a[i]]).min(1)*G[i][1]).sum() for i in range(len(G)) if Q[i][0]=='t')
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
    for a,v in sorted(ya.items()):
        q=v.reshape(8,4,16,4).transpose(0,2,1,3).reshape(128,16);ix=[]
        for x in q:
            x=x.astype('>u2').tobytes()
            if x not in bl:bl[x]=len(bl);bd+=x
            ix.append(bl[x])
        pg.append((a,W(*ix)))
    S.pon(bd,'d_bloques');S.pon(pg[0][1],'pag_cero');S.pon(pg[1][1],'pag_4c0');S.pon(b''.join(L(a,S.pon(x)) for a,x in pg[2:] if a<0x1000000)+L(0,0),'d_paginas')
    S.pon(b''.join(L(lis[a-0x1000000][1],S.sym['pag_4c0' if lis[a-0x1000000][2] else 'pag_cero'],lis[a-0x1000000][3],S.pon(x)) for a,x in pg if a>=0x1000000)+L(0),'d_listas');log('%d pantallas, %d bloques'%(len(pg),len(bl)))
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
            c=hechas[kk];OBJ.setdefault(c,{});OBJ[c][p]=OBJ[c].get(p,0)+n
        if not V:c=(key,-1,GL[com[0]][0],bytes((0,)+GL[com[0]][1]+(0,)));OBJ.setdefault(c,{com[0]:1});V.append((com[0],c))
        VV.append(V)
    # si no cabe todo, los dibujos con dos versiones de color casi iguales se quedan con una
    porq=collections.defaultdict(list);alias={};ah=0;pe=0.
    for c in OBJ:porq[c[0]].append(c)
    def ve(c):l=LNS[c[1]] if c[1]>=0 else np.concatenate([np.zeros((30,3)),LL[0],LL[1]]).reshape(4,15,3);return l[c[2]][np.frombuffer(c[3],'u1')[1:15].astype(int)-1]
    def coste(c,d):
        if d[1]>=0 and d[1]!=c[1] or d[1]<0 and d[2]==2 and c[1]>4:return None      # en las pantallas sueltas la linea 2 es propia
        h=np.bincount(D[c[0]][1].ravel(),minlength=16)[1:15];x=ve(d);y=ve(c)
        return sum(n**.5*((((PS(p)-x)*colores.P3)**2).sum(1)*h).sum()-n**.5*((((PS(p)-y)*colores.P3)**2).sum(1)*h).sum() for p,n in OBJ[c].items())
    tot=lambda:sum(len(D[c[0]][1])*32 for c in {(c[0],c[3]) for c in OBJ if c not in alias} for c in [c])
    cand=[]
    for q,cs in porq.items():
        for c in cs:
            for d in cs:
                if c is d:continue
                e=coste(c,d)
                if e is not None:cand.append((max(e,0)/max(1,len(D[q][1])*32),c,d))
    cand.sort(key=lambda x:x[0]);usado=set();T0=tot();quita=max(0,T0-MAXSPR);viv=collections.Counter((c[0],c[3]) for c in OBJ)
    for e,c,d in cand:
        if ah>=quita:break
        if c in alias or c in usado or d in alias:continue
        alias[c]=d;usado.add(d);viv[(c[0],c[3])]-=1;pe=e
        if not viv[(c[0],c[3])]:ah+=len(D[c[0]][1])*32
    log('sprites: %d octetos, sobran %d; %d versiones compartidas, la peor con error %.0f'%(T0,quita,len(alias),pe))
    if os.environ.get('MWINF'):
        R=collections.defaultdict(lambda:[0,0,0,0,0]);
        for c,us in OBJ.items():
            h=np.bincount(D[c[0]][1].ravel(),minlength=16)[1:15];d=alias.get(c,c);A,B_=ve(c),ve(d)
            for p,n in us.items():
                C=PS(p);x=R[p];x[0]+=n*h.sum();x[1]+=n*((((C-A)*colores.P3)**2).sum(1)*h).sum();x[2]+=n*((((C-B_)*colores.P3)**2).sum(1)*h).sum();x[3]+=c!=d;x[4]+=1
        for p,x in sorted(R.items(),key=lambda q:-q[1][2]):log('pal %d pix %.2g error %.0f -> %.0f compartidas %d/%d linea %s'%(p,x[0],(x[1]/max(1,x[0]))**.5,(x[2]/max(1,x[0]))**.5,x[3],x[4],GL.get(p,('-',))[0]))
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
            C=np.array([demd(B.W(0x6bd34+p*32+i*2)&0xeee) for i in range(1,16)],float);e=[(colores.dist(C,l).min(1)*w).sum() for l in LL];ln=int(np.argmin(e))
            lut=np.zeros(16,'u1');lut[1:]=colores.dist(C,LL[ln]).argmin(1)+1;V.append((0xf8+p,(ln+2)<<13,S.pon(tile4(lut[tl]),dma=True)))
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
