#!/usr/bin/env python3
"""prueba_asm.py ins.pkl : reensambla el programa original instruccion a instruccion y compara (necesita capstone solo para crear ins.pkl)"""
import sys,os,pickle,collections;H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H+'/../tools')
import asm68
I=pickle.load(open(sys.argv[1],'rb'));D=os.path.dirname(sys.argv[1]);V={e:open(D+'/d%s.bin'%e,'rb').read() for e in('51','39','cc','aa','00')}
a=asm68.Asm();a.regs={};a.cache={};a.sym={};a.ant={};a.glob='';a.ult=True;a.equ=set();a.largo=set();a.nl=a.sub=0;a.nd=False
mal=collections.Counter();ej={};n=0
for p,(e,m,o,z) in I.items():
    b=V[e][p:p+z];a.pc=p;ar=asm68.corta(o)
    if m[0]=='b' and m.split('.')[0] not in('btst','bset','bclr','bchg'):m=m.split('.')[0]+('.s' if z==2 else '.w')
    try:
        r=a.instr(m,ar)
        if m.startswith('move') and '#' in o and z==len(r) and r!=b and m[:5]=='movea':pass
    except Exception as x:r=repr(x)
    n+=1
    if r!=b:mal[m]+=1;ej.setdefault(m,(hex(p),m,o,b.hex(),r if isinstance(r,str) else r.hex()))
print(n,'instrucciones,',sum(mal.values()),'distintas');[print(mal[k],ej[k]) for k in list(mal)[:25]]
