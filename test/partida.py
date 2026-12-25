"""partida.py: juega una fase (0-12) en la ROM convertida con un piloto al azar y energia infinita."""
import sys,os,random,pickle;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from md import *
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));TR=os.environ.get('MWTRAB',R+'/build');ROM=os.environ.get('MWROM',R+'/moonwalker.md')
class Partida:
    def __init__(s,fase,semilla=1,dios=1,rom=ROM):
        s.arranca(fase,semilla,dios,rom)
        if fase and os.environ.get('MWREAL'):s.real(fase,rom)
    def real(s,fase,rom):
        """MWREAL=1: llega a la fase jugando la anterior. Al arrancar directamente en la 2a o la 3a de una ronda, el juego se queda sobre las vinetas y
           con otras pantallas: no vale para medir. Guarda el estado al llegar, para la proxima vez"""
        import zlib,ctypes as C
        m=s.m;l=m.l;l.retro_serialize_size.restype=C.c_size_t;n=l.retro_serialize_size();f=os.environ.get('MWEST','/tmp')+'/real2_%08x_%d_%d.st'%(zlib.crc32(open(rom,'rb').read()),fase+1,m.cd)
        if not os.path.exists(f):
            from piloto import Piloto
            for sem in range(2,12):
                q=Partida.__new__(Partida);q.arranca(fase-1,sem,1,rom);o=q.m;L=Piloto(o,sem)
                for i in range(18000):
                    e=o.b(0xe037);q.paso(('start',) if e==17 and i%40<5 else L.teclas() if i>5 else ())
                    if o.b(0xe126)==fase+1 and (fase<12 or o.L((o.sim['R_TXT']&0xffff)+0xe80)==0x7ffd6c5b):break      # en la 13, con el jefe delante
                else:continue
                b=C.create_string_buffer(n);o.l.retro_serialize(b,C.c_size_t(n));open(f,'wb').write(b.raw);break
            else:raise SystemExit('no se llega a la fase %d'%(fase+1))
        b=open(f,'rb').read();assert l.retro_unserialize(b,C.c_size_t(n));s.ini=m.f
    def arranca(s,fase,semilla,dios,rom):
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
