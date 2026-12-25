"""cuadros.py: los 1.855 cuadros de animacion ($5A974) troceados en sprites de Mega Drive (de 1x1 a 4x4 tiles).
Cada cuadro: h, w, piezas [(x,y,a,b)] (en tiles a,b) y los nibbles originales; 0 y 15 son transparentes."""
import struct,numpy as np
T=0x5a974
def lee(cruda,spr):
    r=cruda;n=struct.unpack('>H',r[T:T+2])[0]//6;F=[];S=np.frombuffer(spr,'u1');N=np.empty(len(S)*2,'u1');N[0::2]=S>>4;N[1::2]=S&15
    for i in range(n):
        o,a=struct.unpack('>HI',r[T+i*6:T+i*6+6]);h,d=r[T+o],r[T+o+1];F.append((a,h,d))
    return F,N
def pixeles(N,a,h,d):
    """matriz h x 2d con los nibbles; cada linea acaba en un 15 que cierra palabra"""
    w=d*2;im=np.zeros((h,w),'u1')
    for y in range(h):
        p=(a+d*(y+1))*2;l=N[p:p+w].copy()
        if len(l)<w:l=np.pad(l,(0,w-len(l)))
        k=np.nonzero(l[3::4]==15)[0]
        if len(k):l[k[0]*4+3:]=0
        im[y]=l
    im[im==15]=0;return im
def cubre(o,cp,B=6):
    """rejilla ocupada -> (coste, piezas) con el menor numero de tiles + cp por pieza; busqueda en haz"""
    R,C=o.shape;haz={o.tobytes():(0,())};mej=(1e9,())
    while haz:
        sig={}
        for st,(c,ps) in haz.items():
            l=np.frombuffer(st,bool).reshape(R,C);r,q=divmod(int(l.argmax()),C)
            for h in range(1,min(4,R-r)+1):
                for w in range(1,5):
                    for c0 in range(max(0,q-w+1),min(q,C-w)+1):
                        z=l[r:r+h,c0:c0+w]
                        if not z[-1].any() or not z[:,-1].any() or not z[:,0].any() or h*w-int(z.sum())>6:continue
                        l2=l.copy();l2[r:r+h,c0:c0+w]=False;c2=c+h*w+cp
                        if not l2.any():
                            if c2<mej[0]:mej=(c2,ps+((c0,r,w,h),))
                        else:
                            b=l2.tobytes()
                            if b not in sig or sig[b][0]>c2:sig[b]=(c2,ps+((c0,r,w,h),))
        haz=dict(sorted(sig.items(),key=lambda t:t[1][0]+t[0].count(1)*(1+cp/12))[:B])
    return mej
def trocea(im,cp=5,B=20,T=8):
    """cp: lo que cuesta un sprite en tiles; la consola solo admite 80 en pantalla. B y T: lo que se busca"""
    ys,xs=np.nonzero(im)
    if not len(ys):return []
    y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1;c=[];b=None
    for oy in range(8):
        for ox in range(8):
            Y=y0-oy;X=x0-ox;R=(y1-Y+7)//8;K=(x1-X+7)//8;q=np.zeros((R*8,K*8),bool);q[y0-Y:y1-Y,x0-X:x1-X]=im[y0:y1,x0:x1]!=0;o=q.reshape(R,8,K,8).any((1,3));c.append((o.sum()+R*K*.05,Y,X,o))
    c.sort(key=lambda t:t[0])
    for _,Y,X,o in c[:T]:
        m=cubre(o,cp,B)
        if b is None or m[0]<b[0]:b=(m[0],[(int(X+a*8),int(Y+r*8),w,h) for a,r,w,h in m[1]])
    return b[1]
CP=(5,3,2,1)                                    # de menos piezas a menos octetos
def tiles(im,P):
    """nibbles de las piezas en orden de Mega Drive: (n,8,8)"""
    H,W=im.shape;q=np.zeros((H+80,W+80),'u1');q[40:40+H,40:40+W]=im;o=[]
    for x,y,w,h in P:
        for i in range(w):
            for j in range(h):o.append(q[40+y+j*8:48+y+j*8,40+x+i*8:48+x+i*8])
    return np.array(o,'u1') if o else np.zeros((0,8,8),'u1')
def _uno(a):
    N,k=a;im=pixeles(N,*k);o=[]
    for cp in CP:
        P=trocea(im,cp)
        if not o or sum(w*h for *_,w,h in P)<len(o[-1][1]):o.append((P,tiles(im,P)))
    return k,o
def todos(cruda,spr):
    """F: cuadros; D: para cada dibujo, sus troceados posibles [(piezas, tiles)], cada uno con mas piezas y menos octetos que el anterior"""
    from multiprocessing import Pool
    F,N=lee(cruda,spr);u=sorted(set(F));g=[]
    with Pool() as p:R=p.map(_trozo,[(cruda,spr,u[i::16]) for i in range(16)])
    D={}
    for r in R:
        for k,o in r:D[k]=o
    return F,D
def _trozo(a):
    c,s,u=a;_,N=lee(c,s);return [_uno((N,k)) for k in u]
if __name__=='__main__':
    import sys,time,collections;d=sys.argv[1];t0=time.time();F,D=todos(open(d+'/cruda.bin','rb').read(),open(d+'/sprites.bin','rb').read());D={k:o[0] for k,o in D.items()}
    n=[len(v[1]) for v in D.values()];p=[len(v[0]) for v in D.values()]
    print(len(F),'cuadros',len(D),'distintos',sum(n),'tiles',sum(n)*32,'octetos; piezas',sum(p),'max',max(p),'tiles max',max(n),'%.1fs'%(time.time()-t0))
    print('raw',sum(k[1]*k[2] for k in D))
