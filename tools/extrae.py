#!/usr/bin/env python3
"""Lee el zip de mwalk y deja en build/ las ROM entrelazadas y las vistas descifradas del FD1094.
uso: extrae.py mwalk.zip DIR"""
import sys,os,zipfile,zlib
def tab(o):
    # permutacion de 16 bits como dos tablas de 256
    hi=[0]*256;lo=[0]*256
    for i,b in enumerate(o):
        m=1<<(15-i)
        for v in range(256):
            if b>=8:
                if v>>(b-8)&1:hi[v]|=m
            elif v>>b&1:lo[v]|=m
    return hi,lo
def P(*o):
    h,l=tab(o);return lambda v:h[v>>8]|l[v&255]
A=P(15,9,10,13,3,12,0,14,6,5,2,11,8,1,4,7);B=P(15,10,13,12,11,14,9,8,7,6,0,4,3,2,1,5);C=P(13,14,7,0,8,6,4,2,1,15,3,11,12,10,5,9)
D=P(2,14,13,12,9,10,11,8,7,6,5,4,3,15,1,0);E=P(10,2,13,7,8,0,3,14,6,15,1,11,9,4,5,12);F=P(15,14,13,12,11,1,9,8,7,10,5,6,3,2,4,0)
G=P(15,13,14,5,6,0,9,10,4,11,1,2,12,3,7,8);H=P(15,14,13,6,11,10,9,5,7,12,8,4,3,2,1,0);I=P(13,15,14,12,11,10,9,8,7,6,5,4,3,2,1,0)
J=P(15,14,13,12,11,2,9,8,10,6,5,4,3,0,1,7);K=P(15,14,13,12,11,10,4,8,7,6,5,9,1,2,3,0);L=P(13,14,15,12,11,10,9,8,7,6,5,4,3,2,1,0)
M=P(15,14,13,12,9,8,11,10,7,6,5,4,3,2,1,0);N=P(15,14,13,12,11,10,9,8,4,5,7,6,3,2,1,0);O=P(15,14,13,12,11,10,9,8,7,6,5,4,0,3,2,1);Q=P(12,15,14,13,11,10,9,8,7,6,5,4,3,2,1,0)
MASK={0x013A,0x033A,0x053A,0x073A,0x083A,0x093A,0x0B3A,0x0D3A,0x0F3A}
def descifra(rom,key,st):
    out=bytearray(len(rom));b=lambda v,n:v>>n&1
    a1,a2,a3=key[1],key[2],key[3]
    for bit,(x,y,z) in enumerate(((4,0x80,0x80),(1,0x10,1),(0x80,0x40,4),(0x20,2,0x20),(0x42,8,0),(8,0,0x18),(0x10,0x24,0),(0,1,0x42))):
        if st>>bit&1:a1^=x;a2^=y;a3^=z
    cache={}
    for o in range(0,len(rom),2):
        w=o>>1;g1,g2,g3=a1,a2,a3
        mk=key[(w&0x1fff)|0x1000] if w&0xffc==0 and w>=4 else key[w&0x1fff]
        kF=b(mk,7) if w&0x1000 else b(mk,6)
        if w<4:
            g3=0
            if w<=2:g2=0
            if w<=1:g1=0;kF=0
        v=rom[o]<<8|rom[o+1];k=(v,mk,kF)
        if w>=4 and k in cache:v=cache[k]
        else:
            x0,x1,s2,s0a,s0b,s3,s1,s4=1^b(g1,5),1^b(g1,2),1^b(g1,0),1^b(g2,5),1^b(g2,2),1^b(g3,6),1^b(g3,4),1^b(g3,2)
            k0a,k0b,k0c=b(mk,0)^b(g3,1),b(mk,0)^b(g1,7),b(mk,0)^b(g1,1);k1a,k1b=b(mk,1)^b(g2,7),b(mk,1)^b(g1,3);k2a,k2b=b(mk,2)^b(g3,7),b(mk,2)^b(g1,4)
            k3a,k3b=b(mk,3)^b(g2,0),b(mk,3)^b(g3,3);k4a,k4b=b(mk,4)^b(g2,3),b(mk,4)^b(g3,0);k5a,k5b=b(mk,5)^b(g3,5),b(mk,5)^b(g1,6);k6a,k6b=b(mk,6)^b(g2,1),b(mk,6)^b(g2,6);k7a=b(mk,7)^b(g2,4)
            if v&0x8000:
                v=A(v)
                if not x1 and ~v&0x800:v^=0x3002
                if ~v&0x20:v^=0x44
                if not k1b and ~v&0x400:v^=0x890
                if not s2 and not k0c:v^=0x308
                v^=0x6561
                if not k2b:v=B(v)
            if v&0x4000:
                v=C(v)
                if not x0 and v&0x10:v^=0x468
                if not k3a and v&0x100:v^=0x81
                if not k6a and v&4:v^=0x100
                if not k5b and not k0b:v^=0x3012
                v^=0x3523
                if not s0b:v=D(v)
            if v&0x2000:
                v=E(v)
                if not k4a and v&0x800:v^=0x10c
                if not k1a and v&0x80:v^=0x1000
                if not k7a and v&0x400:v^=0xa21
                if not k4b and not k0a:v^=0x80
                if not s0a and not k6b:v^=0xc000
                v^=0x99a5
                if not k5b:v=F(v)
            if v&0xe000:
                v=G(v)^0x17ff
                if not s4:v=H(v)
                if not s3:v=I(v)
                if not s2:v=J(v)
                if not k3b:v=K(v)
                if not k2a:v=L(v)
                if not s1:v=M(v)
                if not k5a:v=N(v)
                if not s0a:v=O(v)
            v=Q(v)
            if v&0xb080==0x8000:v^=0x4000
            if v&0xf000==0xc000:v^=0x80
            if v&0xb100==0:v^=0x4000
            if v&0xfffe in MASK or kF and (v&0xff80==0x4e80 or v&0xf0f8==0x50c8 or v&0xf000==0x6000):v=0xffff
            if w>=4:cache[k]=v
        out[o]=v>>8;out[o+1]=v&255
    return bytes(out)
def lee(f):
    if os.path.isdir(f):return {n:open(os.path.join(f,n),'rb').read() for n in os.listdir(f) if os.path.isfile(os.path.join(f,n))}
    with zipfile.ZipFile(f) as z:return {os.path.basename(n):z.read(n) for n in z.namelist()}
def par(h,l):
    o=bytearray(2*len(h));o[0::2]=h;o[1::2]=l;return bytes(o)
def main(z,d):
    f=lee(z);os.makedirs(d,exist_ok=True);w=lambda n,b:open(os.path.join(d,n),'wb').write(b)
    main=par(f['epr-13235.a6'],f['epr-13234.a5']);key=f['317-0159.key'];w('cruda.bin',main)
    for st in(0x51,0x39,0,0xaa,0xcc):w('d%02x.bin'%st,descifra(main,key,st))
    w('tiles.bin',f['mpr-13216.b1']+f['mpr-13217.b2']+f['mpr-13218.b3'])
    w('sprites.bin',b''.join(par(f[a],f[b]) for a,b in(('mpr-13231.a11','mpr-13224.b11'),('mpr-13230.a10','mpr-13223.b10'),('mpr-13229.a9','mpr-13222.b9'),('epr-13228.a8','epr-13221.b8'))))
    snd=bytearray(b'\xff'*0x200000)
    for n,o in(('epr-13225.a4',0),('mpr-13219.b4',0x80000),('mpr-13220.b5',0x100000),('mpr-13249.b6',0x180000)):snd[o:o+len(f[n])]=f[n]
    w('sonido.bin',bytes(snd))
if __name__=='__main__':main(*sys.argv[1:3])
