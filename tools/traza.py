#!/usr/bin/env python3
# traza.py: separa codigo y datos en la ROM del 68000 (el FD1094 solo descifra lo que se ejecuta).
#   Recorre el codigo desde los vectores; los punteros a rutina en inmediatos, lea y tablas se prueban por verosimilitud.
import sys,struct
from capstone import *
from capstone.m68k import *
md=Cs(CS_ARCH_M68K,CS_MODE_BIG_ENDIAN|CS_MODE_M68K_000);md.detail=True
SZ=0x80000
IO=[(0x400000,0x411000),(0x440000,0x440800),(0x840000,0x841000),(0xc00000,0xc00020),(0xe40000,0xe44000),(0xfe0000,0xfe0040),(0xffc000,0x1000000)]
class Traza:
    def __init__(s,d):
        s.raw=open(d+'/cruda.bin','rb').read()
        s.v={e:open(d+'/d%s.bin'%e,'rb').read() for e in('00','cc','aa','51','39')}
        s.ins={}          # pc -> (estado, bytes, mnem, op_str, insn)
        s.own={}          # palabra -> pc de la instruccion
        s.cache={}
    def dec(s,e,pc):
        k=(e,pc)
        if k not in s.cache:
            i=next(md.disasm(s.v[e][pc:pc+10],pc,1),None)
            s.cache[k]=i if i and i.mnemonic not in('dc.w','dc','invalid') and '([' not in i.op_str and ' * ' not in i.op_str else None      # sin modos del 68020
        return s.cache[k]
    def suces(s,i):
        """(sigue, destinos)"""
        m=i.mnemonic.split('.')[0];o=i.op_str;n=i.address+i.size
        op=i.operands
        def dest():
            x=op[-1]
            if x.type==M68K_OP_BR_DISP:return (i.address+2+x.br_disp.disp)
            if x.type==M68K_OP_IMM:return x.imm&0xffffffff
            if x.address_mode in(M68K_AM_ABSOLUTE_DATA_LONG,M68K_AM_ABSOLUTE_DATA_SHORT):return x.imm&0xffffff
            if x.address_mode==M68K_AM_PCI_DISP:return i.address+2+x.mem.disp
            return None
        if m in('rts','rte','rtr','illegal','reset') :return False,[]
        if m=='bra' or m=='jmp':d=dest();return False,[d] if d is not None else []
        if m=='jsr' or m=='bsr' or(m[0]=='b' and m not in('btst','bset','bclr','bchg')) or m.startswith('db'):
            d=dest();return True,[d] if d is not None else []
        return True,[]
    def malo(s,i):
        """inverosimil"""
        w=struct.unpack('>H',bytes(i.bytes[:2]))[0]
        if w<8 or(0x40<=w<0x48 and 2<=i.bytes[2]>>4<8):return True                      # ori.b #x,dn: casi siempre son datos
        m=i.mnemonic.split('.')[0]
        if m in('illegal','trapv','chk','reset','stop','rtr','sbcd','nbcd','trap','negx','rtd','bkpt','movec','moves') or m.startswith('f') or m.startswith('pmove'):return True
        for x in i.operands:
            if x.address_mode in(M68K_AM_ABSOLUTE_DATA_LONG,M68K_AM_ABSOLUTE_DATA_SHORT):
                a=x.imm&0xffffff
                if x.address_mode==M68K_AM_ABSOLUTE_DATA_SHORT:
                    a=x.imm&0xffff
                    if a<0xc000:return True
                elif a>=SZ and not any(l<=a<h for l,h in IO):return True
        return False
    DATOS=[(0x1e9a0,0x1e9c6)]            # guion de animacion de Mr. Big: parece una tabla de saltos y no lo es (test/datos.py)
    def prueba(s,e,pc,mx=4000):
        """recorre en seco; devuelve el conjunto de instrucciones nuevas o None si choca"""
        nuevo={};pila=[pc];ocup={}
        while pila:
            p=pila.pop()
            while True:
                if p in nuevo or p in s.ins:break
                if p&1 or not 0<=p<SZ-10 or p in s.own or p in ocup:return None
                i=s.dec(e,p)
                if i is None or s.malo(i):return None
                if any(p<h and p+i.size>l for l,h in s.DATOS):return None
                nuevo[p]=(e,i)
                for w in range(p,p+i.size,2):
                    if w in s.own or w in ocup or(w!=p and w in nuevo):return None
                    ocup[w]=p
                sig,ds=s.suces(i)
                for d in ds:
                    if d&1 or d>=SZ:return None
                    pila.append(d)
                if len(nuevo)>mx:return None
                if not sig:break
                p+=i.size
        return nuevo
    def anade(s,n):
        for p,(e,i) in n.items():
            s.ins[p]=(e,i)
            for w in range(p,p+i.size,2):s.own[w]=p
    def semilla(s,e,pc):
        if pc in s.ins:return True
        n=s.prueba(e,pc)
        if n is None:return False
        s.anade(n);return True
    def forzada(s,e,pc):
        """como semilla, pero acepta lo raro y se detiene donde choca (codigo que sabemos que se ejecuta)"""
        pila=[pc]
        while pila:
            p=pila.pop()
            while p not in s.ins and 0<=p<SZ-10:
                i=s.dec(e,p)
                if i is None:print('?? ilegal en %05x (%s)'%(p,e));break
                s.anade({p:(e,i)})
                sig,ds=s.suces(i);pila+=ds
                if not sig:break
                p+=i.size
    def candidatos(s):
        c={}
        for p,(e,i) in list(s.ins.items()):
            for x in i.operands:
                a=None
                if x.type==M68K_OP_IMM and i.mnemonic.endswith('.l'):a=x.imm&0xffffffff
                elif x.type==M68K_OP_MEM and x.address_mode==M68K_AM_ABSOLUTE_DATA_LONG and i.mnemonic[:3] in('lea','pea'):a=x.imm&0xffffff
                elif x.type==M68K_OP_MEM and x.address_mode==M68K_AM_PCI_DISP and i.mnemonic[:3] in('lea','pea'):a=p+2+x.mem.disp
                elif x.type==M68K_OP_IMM and i.mnemonic=='movea.l':a=x.imm&0xffffffff
                if a is not None and 0x4c0<=a<SZ and not a&1:c.setdefault(a,'i%05x'%p)
        return c
    def tablas_jmp(s):
        """jmp/jsr X(pc,dn): la tabla que sigue son bra.w / jmp d(pc)"""
        for p,(e,i) in list(s.ins.items()):
            if i.mnemonic in('jmp','jsr') and i.operands[0].address_mode==M68K_AM_PCI_INDEX_8_BIT_DISP:
                w=s.v[e];a=p+2+struct.unpack('b',w[p+3:p+4])[0];fin=0x80000
                while a<fin:
                    j=s.dec(e,a)
                    if a in s.own and a not in s.ins:break
                    if j is None or j.mnemonic not in('bra.w','jmp','bra.b','rts','nop'):
                        s.semilla(e,a);break
                    if j.mnemonic[:3] in('bra','jmp'):
                        d=s.suces(j)[1]
                        if not d:break
                        if d[0]>a:fin=min(fin,d[0])
                    s.semilla(e,a)
                    a+=j.size
    def tablas_despl(s):
        """tablas de desplazamientos: lea T,a0 ... adda.w (a0,d0.w),a0; jmp (a0)"""
        r=s.raw
        for p,(e,i) in list(s.ins.items()):
            if i.mnemonic!='lea.l' or not i.op_str.endswith('a0') or p<0x1b900:continue
            x=i.operands[0]
            T=x.imm&0xffffff if x.address_mode==M68K_AM_ABSOLUTE_DATA_LONG else p+2+x.mem.disp if x.address_mode==M68K_AM_PCI_DISP else None
            if T is None or not 0x1b900<=T<0x20000 or T in s.own:continue
            a=T;fin=T+64;ds=[]
            while a<fin and a not in s.own:
                o=struct.unpack('>h',r[a:a+2])[0];d=T+o
                if o&1 or not 0<abs(o)<0x2000 or d in range(T,a+2):break
                if d not in s.ins and s.prueba('51',d) is None:break
                ds.append(d);a+=2
                if d>T:fin=min(fin,d)
            if len(ds)>=2:
                for d in ds:s.semilla('51',d)
    def cierra(s,tablas=True):
        """repite hasta que no aparece codigo nuevo"""
        while 1:
            n0=len(s.ins)
            for a in sorted(s.candidatos()):s.semilla('51',a)
            s.tablas_jmp();s.tablas_despl()
            for q,(e,i) in list(s.ins.items()):      # campos $02 y $54 de los objetos: siempre son rutinas
                if i.mnemonic=='move.l' and i.operands[0].type==M68K_OP_IMM and i.operands[1].address_mode==M68K_AM_REGI_ADDR_DISP and i.operands[1].mem.disp in(2,0x54):
                    a=i.operands[0].imm&0xffffffff
                    if 0x4c0<=a<0x24000 and a not in s.ins:s.forzada('51',a)
            if tablas and n0==len(s.ins):
                for w in range(0x400,0x7fffc,2):
                    if w in s.own or w+2 in s.own:continue
                    v=struct.unpack('>I',s.raw[w:w+4])[0]
                    if 0x4c0<=v<0x24000 and not v&1 and v not in s.ins and v not in s.own:
                        i=s.dec('51',v)
                        if i and i.mnemonic[:3] not in('ori','and','bcl','bch','eor'):s.semilla('51',v)
            if n0==len(s.ins):break
    def huecos(s,a=0x4c0,b=0x22000):
        g=[];q=None
        for w in range(a,b,2):
            if w in s.own:
                if q is not None:g.append((q,w));q=None
            elif q is None:q=w
        return g
    def rellena(s):
        """lo que queda entre rutinas: se acepta si desde el hueco se decodifica un tramo entero verosimil"""
        r=[]
        for a,b in s.huecos():
            p=a
            while p<b:
                if p in s.own:p+=2;continue
                x=s.prueba('51',p)
                if x and len(x)>=4 and not x[p][1].mnemonic.startswith(('ori','andi','bset.b d','btst.l')):s.anade(x);r.append((p,len(x)))
                p+=2
        return r
def carga(d,cov=[]):
    t=Traza(d)
    t.forzada('51',0x4c0);t.forzada('39',0x1d04);t.forzada('51',0x8a8);t.forzada('51',0x9c8);t.forzada('51',0x11124)
    for a in(0x806e,0x372e,0x3768,0x4402,0x1c514,0x1c790,0x1c7ec,0x1c848,0x1dab0,0x20064,0x20068,0x2006c,0x8b58,0xbec6,0x1d1aa,0x1d1c6,0x1d2e2,0xc5fc,0x1e9c6):   # rutinas a las que se llega por caminos que no se siguen
        t.forzada('51',a)
    for l in cov:
        for x in open(l):
            e,p=x.split()[:2];e=e.lower();p=int(p,16)
            if e in('51','39') and p>=0x4c0:t.forzada(e,p)
    t.cierra()
    return t
if __name__=='__main__':
    t=carga(sys.argv[1])
    cov={}
    for l in sys.argv[2:]:
        for x in open(l):e,p=x.split()[:2];cov[int(p,16)]=e.lower()
    f=[p for p in sorted(cov) if p not in t.ins and p>=0x4c0]
    print(len(t.ins),'instrucciones',len(t.own)*2,'bytes; cubierto en marcha',len(cov),'no hallado',len(f),[hex(p) for p in f if p-2 not in cov and p-4 not in cov and p-6 not in cov][:80])
    r=t.rellena();t.cierra();f=[p for p in sorted(cov) if p not in t.ins and p>=0x4c0]
    print('relleno',len(r),'->',len(t.ins),'sin hallar',len(f),[hex(x) for x in f][:20])
    print(' '.join('%05x+%d'%x for x in r))
