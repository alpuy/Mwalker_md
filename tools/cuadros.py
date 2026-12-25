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
def trocea(im):
    ys,xs=np.nonzero(im)
    if not len(ys):return []
    y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1;mej=None
    for oy in range(0,8,2 if y1-y0>24 else 1):
        for ox in range(0,8,2 if x1-x0>24 else 1):
            Y=y0-oy;X=x0-ox;R=(y1-Y+7)//8;C=(x1-X+7)//8;q=np.zeros((R*8,C*8),bool);q[y0-Y:y1-Y,x0-X:x1-X]=im[y0:y1,x0:x1]!=0
            o=q.reshape(R,8,C,8).any((1,3));t=int(o.sum())
            if mej is None or(t+R*C*.05)<mej[0]:mej=(t+R*C*.05,Y,X,o)
    _,Y,X,o=mej;R,C=o.shape;libre=o.copy();P=[]
    while libre.any():
        # la celda libre de arriba a la izquierda y el mejor rectangulo que la contiene
        r,c=np.argwhere(libre)[0];b=None
        for h in range(1,min(4,R-r)+1):
            for w in range(1,5):
                for c0 in range(max(0,c-w+1),min(c,C-w)+1):
                    n=int(libre[r:r+h,c0:c0+w].sum());g=n-.55*(h*w-n)-1.6+(.02*n)
                    if b is None or g>b[0]:b=(g,c0,w,h)
        _,c0,w,h=b
        # quita filas o columnas del borde que ya no aportan
        while h>1 and not libre[r+h-1,c0:c0+w].any():h-=1
        while w>1 and not libre[r:r+h,c0+w-1].any():w-=1
        while w>1 and not libre[r:r+h,c0].any():c0+=1;w-=1
        libre[r:r+h,c0:c0+w]=False;P.append((int(X+c0*8),int(Y+r*8),w,h))
    return P
def tiles(im,P):
    """nibbles de las piezas en orden de Mega Drive: (n,8,8)"""
    H,W=im.shape;q=np.zeros((H+80,W+80),'u1');q[40:40+H,40:40+W]=im;o=[]
    for x,y,w,h in P:
        for i in range(w):
            for j in range(h):o.append(q[40+y+j*8:48+y+j*8,40+x+i*8:48+x+i*8])
    return np.array(o,'u1') if o else np.zeros((0,8,8),'u1')
def _uno(a):
    N,k=a;im=pixeles(N,*k);P=trocea(im);return k,P,tiles(im,P)
def todos(cruda,spr):
    from multiprocessing import Pool
    F,N=lee(cruda,spr);u=sorted(set(F));g=[]
    with Pool() as p:R=p.map(_trozo,[(cruda,spr,u[i::16]) for i in range(16)])
    D={}
    for r in R:
        for k,P,t in r:D[k]=(P,t)
    return F,D
def _trozo(a):
    c,s,u=a;_,N=lee(c,s);return [_uno((N,k)) for k in u]
if __name__=='__main__':
    import sys,time,collections;d=sys.argv[1];t0=time.time();F,D=todos(open(d+'/cruda.bin','rb').read(),open(d+'/sprites.bin','rb').read())
    n=[len(v[1]) for v in D.values()];p=[len(v[0]) for v in D.values()]
    print(len(F),'cuadros',len(D),'distintos',sum(n),'tiles',sum(n)*32,'octetos; piezas',sum(p),'max',max(p),'tiles max',max(n),'%.1fs'%(time.time()-t0))
    print('raw',sum(k[1]*k[2] for k in D))
