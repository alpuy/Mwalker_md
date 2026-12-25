"""final.py: fuerza el final del juego en la ROM convertida y apunta en datos/usos.txt lo que pide. Tambien la derrota (GAME OVER)."""
import sys,os,collections;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import partida as pm,cobertura as co;from casillas import Verifica
from multiprocessing import Pool
def f(modo):
    C=collections.defaultdict(set);F=collections.Counter();Z=set()
    P=pm.Partida(12 if modo else 0,2,modo);m=P.m;v=Verifica(m);t=None;mal=0
    for i in range(8500):
        if modo and t is None and i>1000:
            m.pb(0xeb0b,1);m.pb(0xe1e0,m.b(0xe1e0)|1)
            for a in(0xc299,0xc2f9,0xc359):m.pb(a,0)
        P.paso(() if modo or t else None)
        if not modo and i>1200 and t is None:m.pb(0xe000,0);m.pb(0xda58,min(m.b(0xda58),1))
        if t is None and i>1000 and m.b(0xe070)!=3:t=i
        if i%3==0:co.mira(m,v,C,F,Z,None)
        if t and i-t>(6500 if modo else 900):break
    print('final' if modo else 'derrota',t);return dict(C),F,Z
if __name__=='__main__':
    with Pool(2) as p:R=p.map(f,[1,0])
    H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H+'/../tools');co.apunta(R,H+'/../datos/usos.txt')
