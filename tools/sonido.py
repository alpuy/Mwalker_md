"""sonido.py: del programa de sonido original solo se aprovechan los datos (secuencias, voces, envolventes): una copia tal cual que lee src/sonido.s.
Las muestras se pasan a la frecuencia del DAC (8.878 Hz), se recortan a lo que dura la nota y se guardan en 4 bits:
bloques de 17 octetos = tabla de pasos + 32 diferencias. t_dif: 24 tablas de 256 x (d1, d1+d2 -> por separado) que usa el motor."""
import numpy as np
FS=7670454/144/6;TIC=129.5
REF=90
NIV=24;PASO=np.array([.5*2**(i/3.3) for i in range(NIV)]);FORMA=np.array([0,.35,.75,1.25,1.95,2.9,4.3,6.4]);FORMA=np.r_[FORMA,-FORMA];FORMA[8]=-.35*.5
DELTA=np.clip(np.round(PASO[:,None]*FORMA[None]),-127,127).astype(int)
def tabla_dif():
    o=bytearray()
    for t in range(NIV):
        for b in range(256):o+=bytes((int(DELTA[t,b>>4])&255,int(DELTA[t,b&15])&255))
    return bytes(o)
def tabla_vol():
    """32 niveles de 1,5 dB: muestra con signo -> muestra atenuada"""
    x=np.arange(256);x=np.where(x>127,x-256,x);return b''.join((np.round(x*10**(-1.5*i/20)).astype(int)&255).astype('u1').tobytes() for i in range(32))
def nivel(v):
    """volumen de la placa (0-255) -> escalones de 1,5 dB"""
    return 99 if v<2 else int(round(20*np.log10(REF/v)/1.5))
def desvio(p):return int(round(20*np.log10(120/p)/1.5))
class Sec:
    def __init__(s,r):s.r=r;s.uso={}
    def w(s,a):return s.r[a]|s.r[a+1]<<8
    def cabeceras(s):
        for c in range(1,128):
            if s.w(0xa5b+2*c) in(0xb5b,0xb65,0xb68):yield s.w(0x95b+2*c),8
        for i in range(1,31):
            if i not in(26,27,29,30):yield s.w(0x3ad+2*(i-1)),8
    def busca(s):
        r,w=s.r,s.w
        for p,n in s.cabeceras():
            for j in range(r[p]):
                q=p+1+8*j
                if w(q)>>8>=0xf3:s.anda(w(q+4))
        return s.uso
    def anda(s,p):
        r,w=s.r,s.w;sm=0;pil=[];lz={};vis=set();n=0
        while n<20000:
            n+=1;b=r[p]
            if b<0xe0:
                t=r[p+1] or 256;q=p+2
                while r[q]==0xe3:t+=r[q+1];q+=2
                if b and sm:s.uso[(sm,b)]=max(s.uso.get((sm,b),0),t)
                p+=2;continue
            h=w(0x10e2+2*(b-0xe0));p+=1;a=r[p]
            if h==0x1172:sm=a;p+=1
            elif h==0x73b:pil.append(p+2);p=w(p)
            elif h==0x750:
                if not pil:return
                p=pil.pop()
            elif h==0x6e2:
                q=w(p)
                if (q,tuple(pil)) in vis:return
                vis.add((q,tuple(pil)));p=q
            elif h==0x6ce:
                p+=1
                if not lz.get(a):lz[a]=r[p]
                p+=1;lz[a]-=1;p=p+2 if lz[a]==0 else w(p)
            elif h in(0x1198,0x119f,0x118e,0x11a3):return
            elif h==0x112d:p+=1+a
            elif h in(0x1122,0x70c):pass
            else:p+=1
def codifica(x):
    """x -> bloques de 17 octetos; busca la tabla de cada bloque con el error real (lazo cerrado)"""
    x=np.asarray(x,float);x=np.r_[x,np.zeros(-len(x)%32)];o=bytearray();y0=0;D=DELTA;T=np.arange(NIV);ya=np.zeros(len(x))
    for b in range(0,len(x),32):
        y=np.full(NIV,y0);e=np.zeros(NIV);C=np.zeros((NIV,32),int);Y=np.zeros((NIV,32),int)
        for i in range(32):
            c=y[:,None]+D;err=np.abs(c-x[b+i])+np.where(np.abs(c)>127,1e6,0);k=err.argmin(1);y=c[T,k];C[:,i]=k;Y[:,i]=y;e+=(y-x[b+i])**2
        t=int(e.argmin());y0=int(y[t]);o.append(t);k=C[t];o+=bytes(int(v) for v in k[0::2]<<4|k[1::2]);ya[b:b+32]=Y[t]
    return bytes(o),x-ya
# las que suenan a todas horas van sin comprimir y ya atenuadas a su volumen de siempre: (muestra, nota) -> escalon
CRUDAS={(28,1):0,(29,1):4,(27,1):1,(21,1):5,(75,1):3,(30,1):0,(53,4):0,(8,1):4,(53,1):0,(53,2):0,(53,3):1,(56,1):2,(64,1):10,(3,1):2,(24,1):0}
def cruda(b,niv):
    """bloques comprimidos -> bloques de 34 octetos: $FFFF y 32 muestras"""
    o=bytearray();y=0
    for i in range(0,len(b),17):
        o+=b'\xff\xff'
        for v in b[i+1:i+17]:
            for k in(v>>4,v&15):y+=int(DELTA[b[i],k]);o.append(int(round(y*10**(-1.5*niv/20)))&255)
    return bytes(o)
def remuestrea(x,R):
    n=int(len(x)*FS/R);
    if R>FS*1.02:
        c=.46*FS/R;m=24;t=np.arange(-m,m+1);h=2*c*np.sinc(2*c*t)*np.hamming(2*m+1);x=np.convolve(x,h/h.sum(),'same')
    return np.interp(np.arange(n)*R/FS,np.arange(len(x)),x)
def _una(a):
    r,s,n,t=a;w=lambda a:r[a]|r[a+1]<<8;q=w(0x1377+2*(s-1));x=r[q:q+10];off=((x[1]<<3|x[2]>>5)&255)*0x2000+((x[2]&31)<<8);L=x[7]*256;d=r[off:off+L];f=d.find(255)
    d=np.frombuffer(d[:f if f>=0 else L],'u1').astype(int);v=np.where(d&128,d&127,-(d&127)).astype(float);R=26041*w(w(q+8)+4*(n-1))/2048
    lp=x[5]<<8|x[6];need=t/TIC
    if 256<=lp<len(v)-64:                                   # muestra con bucle: se repite hasta que acaba la nota
        while len(v)<need*R:v=np.r_[v,v[lp:]]
    y=remuestrea(v,R)[:int(need*FS)+32];k=min(len(y),96);y[-k:]*=np.linspace(1,0,k)
    a=np.abs(y);z=np.nonzero(a>1.5)[0];y=y[:(z[-1]+32 if len(z) else 32)]
    p=max(np.abs(y).max(),1);y=y*(120/p);b,e=codifica(y);return s,n,b,p,10*np.log10((y**2).mean()/max((e**2).mean(),1e-9))
def muestras(r,pool):
    u=Sec(r).busca();return pool.map(_una,[(r,s,n,t) for (s,n),t in sorted(u.items())],1)
def tonos(r):
    """nota * 32 + fraccion -> bloque y F-number para el reloj de la Mega Drive (la placa va a 8 MHz)"""
    w=lambda a:r[a]|r[a+1]<<8;o=[]
    for n in range(192):
        a=0xcf6+4*n;f=w(a);p=w(a+2)
        for k in range(32):
            if a+4>0xff6 :o.append(o[-1]);continue
            v=f+(r[p+k] if k else 0);b=v>>11&7;q=(v&2047)*8e6/7670454
            if q>=2047.5:q/=2;b+=1
            o.append(min(b,7)<<11|int(round(min(q,2047))))
    return np.array(o,'>u2').tobytes()
if __name__=='__main__':
    import sys,time;from multiprocessing import Pool
    t=time.time();r=open(sys.argv[1],'rb').read()
    with Pool() as p:M=muestras(r,p)
    for s,n,b,p,e in M:print('m%02d/%d %d oct pico %d snr %.1f'%(s,n,len(b),p,e),end='; ')
    print('\n',len(M),sum(len(m[2]) for m in M),'%.1fs'%(time.time()-t));T=np.frombuffer(tonos(r),'>u2');print([hex(x) for x in T[::32][:100]]);print(DELTA[:6])
