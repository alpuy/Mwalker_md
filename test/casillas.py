"""casillas.py: comprueba que cada casilla visible de los dos planos es la que toca (pantalla -> tabla -> RAM -> VRAM -> tile)."""
import struct,numpy as np
class Verifica:
    def __init__(s,m):
        s.m=m;s.S=m.sim;s.rom=np.frombuffer(m.d,'>u2')
    def pag(s,p):
        m=s.m;a=m.L(0xffffbf40+4*p)&0xffffff;fl=m.w(0xffffb280+s.S['v_flag'])>>p&1
        if a>=0xff0000:v=(m.ram.astype('u2')[(a&0xffff)+1:(a&0xffff)+0x1000:2]<<8)|m.ram[(a&0xffff):(a&0xffff)+0x1000:2]
        elif a<0x80000:v=s.rom[a//2:a//2+2048]
        else:b=s.S['d_bloques']//2;ix=s.rom[a//2:a//2+128].astype(int);v=s.rom[(b+ix*16)[:,None]+np.arange(16)].reshape(8,16,4,4).transpose(0,2,1,3).reshape(2048)
        return v.astype('u2')|(fl<<15)
    def mira(s,margen=0):
        """lista de (plano,fila,columna,que falla)"""
        m=s.m;V=lambda n:0xffffb280+s.S[n];R=lambda a:m.w(a);o=[]
        if not R(V('v_ver')):return None
        tab=m.L(V('v_tab'));W=lambda a:int(s.rom[a//2]);L=lambda a:W(a)<<16|W(a+2);T=L(tab);vr=m.vram.reshape(-1,2);P=[s.pag(p) for p in range(16)]
        for k in(0,1):
            mp=L(tab+4+4*k)//2;reg=R(V('v_reg')+2*k);wx=R(V('v_wx')+2*k);wy=R(V('v_wy')+2*k);base=(0xc000,0xe000)[k]
            for j in range(29):
                y=(wy//8+j)&63
                for i in range(41):
                    x=(wx//8+i)&127;p=reg>>(8*(y>>5)+4*(x>>6))&15;c=int(P[p][(y&31)*64+(x&63)]);e=int(s.rom[mp+(c&0x1fff)]);q=(y&31)*128+(x&63)*2
                    n=R(0xffff6000+k*0x1000+q);v=int(m.vram[base+q+1])<<8|int(m.vram[base+q]);t=e&0x1fff
                    esp=0 if not t else e&0xe000|((c&0x8000) if k==0 else 0)
                    if (n&0xe000 if n&0x7ff else 0)!=esp or bool(n&0x7ff)!=bool(t):o.append((k,j,i,'tabla',hex(c),hex(n)));continue
                    if n!=v:o.append((k,j,i,'vram',hex(n),hex(v)));continue
                    if t:
                        a=(n&0x7ff)*32;d=m.vram[a:a+32].reshape(-1,2)[:,::-1].ravel().tobytes()
                        if d!=m.d[T+t*32:T+t*32+32]:o.append((k,j,i,'tile',t,n&0x7ff))
        return o
