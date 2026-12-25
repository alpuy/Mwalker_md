"""cobertura.py: juega la ROM convertida y apunta en datos/usos.txt los codigos de fondo, cuadros y sombras que el juego pide y las tablas no tienen.
   python3 cobertura.py semilla [fases]   (repetir tras reconstruir hasta que no salga nada nuevo)"""
import sys,os,collections;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import partida as pm;from piloto import Piloto;from casillas import Verifica;from md import MD
import numpy as np
from multiprocessing import Pool
def mira(m,v,C,F,Z,vacio):
    S=m.sim;V=lambda n:0xffffb280+S[n]
    e=m.w(V('v_esc'))
    if e>9 or not m.w(V('v_ver')):return
    tab=m.L(V('v_tab'));L=lambda a:int(v.rom[a//2])<<16|int(v.rom[a//2+1])
    for k in(0,1):
        mp=v.rom[L(tab+4+4*k)//2:][:8192];reg=m.w(V('v_reg')+2*k);wx=m.w(V('v_wx')+2*k);wy=m.w(V('v_wy')+2*k)
        for q in range(4):
            y0=wy//8;x0=wx//8;ys=[(y0+j)&63 for j in range(29) if ((y0+j)&63)>>5==q>>1];xs=[(x0+i)&127 for i in range(41) if ((x0+i)&127)>>6==(q&1)]
            if not ys or not xs:continue
            p=v.pag(reg>>(4*q)&15).reshape(32,64)[np.ix_([y&31 for y in ys],[x&63 for x in xs])]&0x1fff
            for c in np.unique(p[mp[p]==0]):
                if int(c):C[(e,k)].add(int(c))
    b=m.w(0xe130);T=S['d_cuadros'];com=S['d_comun']
    for i in range(80):
        o=m.b(b+0x630+i)
        if o>=0x80:break
        a=b+o*16
        if not m.L(a):continue
        f=m.w(a+12);co=m.b(a+14);pa=m.b(a+15)
        if f>=1855:continue
        r=L(T+f*4);n=int(v.rom[r//2]);ks=[int(v.rom[(r+10+8*j)//2]) for j in range(n)]
        if co==0x3f:
            if 0xffff not in ks:Z.add(f)
        else:
            K=pa if e<5 and m.d[com+pa] else (e+1)<<8|pa
            if K not in ks:F[(e,pa,f)]+=1
def f(a):
    fa,sem,n=a;C=collections.defaultdict(set);F=collections.Counter();Z=set();P=None
    if fa<0:m=MD(pm.ROM,sim=pm.TR+'/simbolos.pkl')
    else:P=pm.Partida(fa,sem);m=P.m
    v=Verifica(m);listo=Piloto(m,sem) if P and sem>=100 else None     # semilla 100 o mas: el piloto que busca enemigos y ninos
    for i in range(n):
        if P:
            if n>4000 and i>3000:P.dios=0
            P.paso(None if not listo or i%2400>2000 else listo.teclas())
        else:m.run()
        if i%3==0:mira(m,v,C,F,Z,None)
    return dict(C),F,Z
def apunta(R,fich):
    from convierte import lee_usos
    fo,so,cu=lee_usos(fich);n=[0,0,0]
    for C,F,Z in R:
        for k,c in C.items():n[0]+=len(c-fo[k]);fo[k]|=c
        n[1]+=len(Z-so);so|=Z
        for (e,p,q),v in F.items():
            if q not in cu[(e,p)]:n[2]+=1
            cu[(e,p)][q]=cu[(e,p)].get(q,0)+v
    def ran(s):
        s=sorted(s);o=[];i=0
        while i<len(s):
            j=i
            while j+1<len(s) and s[j+1]==s[j]+1:j+=1
            o.append('%x'%s[i] if i==j else '%x-%x'%(s[i],s[j]));i=j+1
        return ' '.join(o)
    with open(fich,'w') as g:
        g.write('# numeros observados jugando en la placa de referencia (sin graficos ni codigo del juego)\n')
        for (a,b),c in sorted(fo.items()):g.write('fondo %d %d %s\n'%(a,b,ran(c)))
        g.write('sombra - - %s\n'%ran(so))
        for (a,b),c in sorted(cu.items()):
            if c:g.write('cuadros %d %d %s\n'%(a,b,' '.join('%d:%d'%q for q in sorted(c.items()))))
    print('nuevos: codigos %d, sombras %d, cuadros %d'%tuple(n))
if __name__=='__main__':
    H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H+'/../tools');sem=int(sys.argv[1]);n=int(sys.argv[2])
    fs=eval(sys.argv[3]) if len(sys.argv)>3 else range(-1,13)
    with Pool(4) as p:R=p.map(f,[(q,sem,n*2 if q<0 else n) for q in fs],1)
    apunta(R,H+'/../datos/usos.txt')
