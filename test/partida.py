"""partida.py: juega una fase (0-12) en la ROM convertida con un piloto al azar y energia infinita."""
import sys,os,random,pickle;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from md import *
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));TR=os.environ.get('MWTRAB',R+'/build');ROM=os.environ.get('MWROM',R+'/moonwalker.md')
class Partida:
    def __init__(s,fase,semilla=1,dios=1,rom=ROM):
        d=bytearray(open(rom,'rb').read());T=0x1b866;d[T:T+2]=d[T+2*fase:T+2*fase+2]
        s.m=m=MD(d,sim=TR+'/simbolos.pkl');s.r=random.Random(semilla);s.k=();s.dios=dios
        for i in range(200):m.run()
        for i in range(900):
            m.run(*(('start',) if i%60<6 and i<120 else ()))
            if m.w(0xe118)!=0xffff:break
        m.pb(0xe126,fase+1);s.ini=m.f
    def paso(s,k=None):
        m=s.m
        if k is None:
            if m.f%12==0:
                a=s.r.random();s.k=[]
                if a<.55:s.k.append('der')
                elif a<.75:s.k.append('izq')
                b=s.r.random()
                if b<.3:s.k.append('arriba')
                elif b<.6:s.k.append('abajo')
                if s.r.random()<.5:s.k.append('b')
                if s.r.random()<.03:s.k.append('c')
            k=s.k
        if s.dios:m.pb(0xda58,0x40);m.pb(0xe000,5)
        m.run(*k)
