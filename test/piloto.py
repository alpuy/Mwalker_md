import random
import sys;sys.path[:0]=[__import__('os').path.dirname(__import__('os').path.abspath(__file__))]
import partida as pm
def dirs(dx,dy,ux=10,uy=8):
    k=[]
    if dx>ux:k.append('der')
    if dx<-ux:k.append('izq')
    if dy>uy:k.append('abajo')
    if dy<-uy:k.append('arriba')
    return k
class Piloto:
    def __init__(s,m,sem=0):
        s.m=m;s.t=0;s.quieto=0;s.ant=(0,0);s.esq=0;s.plan=0;s.bailes=0;s.sem=sem;s.ult=0;s.px=s.py=0;s.rumbo=1;s.veto={};s.at=s.uat=0;s.r=random.Random(sem);s.obj=s.des=0;s.vis={}
    def pos(s,a):m=s.m;return m.w(a+16),m.w(a+18)
    def teclas(s):
        m=s.m;s.t+=1;x,y=s.pos(0xc000);E=[]
        a=0xc000+6*96
        if m.b(0xe126)==12 and m.b(a)&0x80 and m.L(0xff0002+a)==0x1eb30:      # el robot verde de la fase 12: pegado a el y golpeando
            p=s.pos(a);dx,dy=p[0]-x,p[1]-y;t=s.t%(20+4*(s.sem%4))
            return (tuple(dirs(dx,dy,6,6)) if abs(dx)>40 or abs(dy)>20 or t<4 else ())+(('b',) if t in(6,7,8) else ())
        for k in range(7,22):
            a=0xc000+k*96
            if m.b(a)&0xa0==0x80 and (m.b(0xe126)>=5 or not 0x1ee50<=m.L(0xff0000+a+2)<0x1f000) and s.veto.get(k,0)<s.t:      # ni tapas de alcantarilla ni el mono
                p=s.pos(a)
                if p!=(0,0) and abs(p[0]-x)<330 and abs(p[1]-y)<230:E.append((abs(p[0]-x)+2*abs(p[1]-y),p,k))
        f=m.b(0xe126)
        if f!=getattr(s,'f0',None):s.f0=f;s.tf=s.t
        if s.t-s.tf>6000 and (s.t//900)%2 and s.meta():E=[e for e in E if e[0]<60 and m.L(0xff0000+0xc000+e[2]*96+2)!=0x1c24e]   # lleva mucho: a por los ninos, sin perseguir a nadie
        s.quieto=s.quieto+1 if abs(s.ant[0]-x)+abs(s.ant[1]-y)<1 else 0
        s.ant=(x,y);cel=(x//24,y//24);s.vis[cel]=s.vis.get(cel,0)+1
        cerca=[e for e in E if e[0]<150]
        if len(cerca)>=4 and s.bailes<1 and s.t-s.ult>600:s.bailes+=1;s.ult=s.t;s.b=s.t+6
        if getattr(s,'b',0)>s.t:return ('c',)
        if E:
            d,p,k=min(E)
            if k!=s.obj:s.obj=k;s.des=s.t
            if s.t-s.des>200:s.nv=getattr(s,'nv',{});s.nv[k]=s.nv.get(k,0)+1;s.veto[k]=s.t+150*(min(s.nv[k],6) if m.b(0xe126)==6 else 1);s.des=s.t           # uno que no cae: lo deja un rato
            dx,dy=p[0]-x,p[1]-y
            if abs(dx)<46 and abs(dy)<26:
                return tuple(dirs(dx,dy,4,4) if s.t%16<6 else [])+(('b',) if s.t%16 in(7,8,9) else ())
            k=dirs(dx,dy)
        else:
            obj=s.meta()
            if obj:k=dirs(obj[0]-x,obj[1]-y)
            else:                                                       # explora: sigue en diagonal hasta topar y cambia
                if not s.t%40:
                    if abs(x-s.px)+abs(y-s.py)<14:s.rumbo=(s.rumbo+1)%4
                    s.px,s.py=x,y
                return (('izq','arriba'),('izq','abajo'),('der','abajo'),('der','arriba'))[s.rumbo]
        if s.quieto>12:                                                # atascado: rodea al azar, cada vez mas lejos
            s.at=s.at+1 if s.t-s.uat<150 else 1;s.uat=s.t;s.esq=min(22+12*s.at,100);s.quieto=0;s.plan=s.r.randrange(4) if s.at>2 else (s.plan+1)%4
        if s.esq:
            s.esq-=1;k=[('arriba',),('izq',),('abajo',),('der',)][(s.plan+s.sem)%4]
        return tuple(k)
    def meta(s):
        m=s.m;x,y=s.pos(0xc000);o=[]
        for k in range(22,67):
            a=0xc000+k*96;t=m.L(0xff0000+a+2)
            if m.b(a)&0x80 and 0x1f000<=t<0x20000 and m.w(a+16):p=s.pos(a);o.append((abs(p[0]-x)+2*abs(p[1]-y),p))
        if not o:                                                       # y si no quedan ninos, a por el mono
            for k in range(6,22):
                a=0xc000+k*96
                if m.b(a)&0x80 and 0x1ee50<=m.L(0xff0000+a+2)<0x1f000:return s.pos(a)
        return min(o)[1] if o else None
def arranca(rom=pm.ROM):
    from md import MD
    return MD(rom,sim=pm.TR+'/simbolos.pkl')
