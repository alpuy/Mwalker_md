"""fondos.py: pantallas, tiles y colores de fondo de la recreativa ($332B0 listas de pantallas, $32F1C mapas de fase, $30EF2 paletas)."""
import struct,numpy as np,collections
# escena: (e070, fases). Las tres fases de una ronda comparten banco de tiles y paletas
RONDAS=[(0x03,(0x000,)),(0x01,(0x100,0x101,0x102)),(0x65,(0x200,0x201,0x202)),(0x02,(0x300,0x301,0x302)),(0x03,(0x400,0x401,0x402))]
class Placa:
    def __init__(s,d):
        s.r=open(d+'/cruda.bin','rb').read();s.d=d
        t=np.frombuffer(open(d+'/tiles.bin','rb').read(),'u1').reshape(3,-1);x=np.unpackbits(t,axis=1).reshape(3,-1,8)
        s.tp=(x[0]|x[1]<<1|x[2]<<2).reshape(-1,8,8)
        s.pal=np.frombuffer(s.r[0x30ef2:0x32ef2],'>u2').reshape(8,64,8)
    def W(s,a):return struct.unpack('>H',s.r[a:a+2])[0]
    def S(s,a):return struct.unpack('>h',s.r[a:a+2])[0]
    def L(s,a):return struct.unpack('>I',s.r[a:a+4])[0]
    def desc(s,p):
        """una pantalla comprimida ($20122): los 2048 octetos altos y luego los 2048 bajos"""
        r=s.r;o=bytearray()
        while len(o)<0x1000:
            c=r[p];v=r[p+1];p+=2;m=c>>6;n=(c&63)+1
            if m==3:o.append(v);o+=r[p:p+n-1];p+=n-1
            else:
                k=(-1,0,1)[m]
                for i in range(n):o.append(v);v=v+k&255
        a=np.frombuffer(bytes(o[:0x1000]),'u1');return a[:0x800].astype('u2')<<8|a[0x800:]
    def fin(s,p):
        """donde acaba una pantalla comprimida"""
        n=0
        while n<0x1000:
            c=s.r[p];p+=2;n+=(c&63)+1
            if c>>6==3:p+=c&63
        return p
    def paginas(s,st):
        """{numero de pagina: (direccion de origen, 2048 palabras)}"""
        a=s.L(0x332b0+((st>>8)*3+(st&255))*4);P={};d=0
        if a==0xffffffff:return P
        q=a
        while s.W(q)!=0xffff:
            if s.W(q)!=0xfffe:P[d]=(a+s.S(q),s.desc(a+s.S(q)))
            d+=1;q+=2
        return P
    def region(s,st):
        a=0x32f1c+(st>>8)*2;a+=s.S(a);a+=(st&255)*2;a+=s.S(a);n=lambda b:{x for v in b if v!=0xff for x in(v>>4,v&15)}
        return n(s.r[a:a+72]),n(s.r[a+72:a+144])
    def banco(s,e):
        d=((e<<4)|(e>>4))&255;return [(d&7)*4+i for i in range(4)]+[(d>>4&7)*4+i for i in range(4)]
    def paleta(s,e):
        P=np.concatenate([s.pal[e>>4&7],s.pal[e&7]]);P[0,0]=0x6677;return P       # 128 x 8; el juego pone el color 0 a este gris
    def bloques(s,a,base=0,pags=None):
        """lista de rectangulos ($7B3C, $7B14): {(pagina relativa, celda): palabra}. pags=None: una sola pagina"""
        r=s.r;C={};n=1
        if pags:n=s.W(a);a+=2
        for g in range(n):
            k=s.W(a);a+=2
            for _ in range(k):
                o,w,h,b=s.S(a),s.W(a+2),s.W(a+4),s.W(a+6);a+=8
                for j in range(h+1):
                    for i in range(w+1):C[(base+g,(o>>1)+j*64+i)]=b+r[a]&0xffff;a+=1
                a+=a&1
        return C,a
def listas(B):
    """pantallas que el juego compone con rectangulos sobre una pagina lisa: [(ronda o None, direccion del primer rectangulo, codigo de fondo, final, 2048 palabras)]"""
    o=[]
    def una(k,a,f):
        C,fin=B.bloques(a);v=np.full(2048,f,'u2')
        for (_,q),w in C.items():
            if 0<=q<2048:v[q]=w
        o.append((k,a+2,f,fin,v));return fin
    def grupo(k,a,quita=0):
        n=B.W(a)-quita;a+=2
        for _ in range(n):a=una(k,a,0)
        return a
    una(None,0x2510e,0x4c0)
    for k in range(5):una(k,grupo(k,B.L(B.L(0x838a+4*k))),0)              # vinetas del principio de cada ronda ($76E6)
    grupo(None,0x2a584,1);una(None,0x2c3f6,0)
    return o
def rgb5(v):return(v<<1&0x1e|v>>12&1,v>>3&0x1e|v>>13&1,v>>7&0x1e|v>>14&1)
def rgb(v):return np.array(rgb5(int(v)))*255/31
MDN=np.array([0,44,80,113,145,177,212,255])                                   # entre la salida real del VDP (0 52 87 116 144 172 206 255) y la lineal de casi todos los emuladores
def md(c):
    """color (r,g,b 0-255) -> palabra de CRAM mas parecida"""
    q=[int(np.abs(MDN-x).argmin()) for x in c];return q[2]<<9|q[1]<<5|q[0]<<1
def demd(w):return np.array([MDN[w>>1&7],MDN[w>>5&7],MDN[w>>9&7]],float)
