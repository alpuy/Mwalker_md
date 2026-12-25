#!/usr/bin/env python3
"""desensambla.py CARPETA inicio-fin ...: lista tramos del programa original ya descifrado (direcciones en hexadecimal).
CARPETA es la de trabajo de construye.py (build/). Necesita capstone (pip install capstone). La primera vez tarda: recorre todo el codigo."""
import sys,os,pickle;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
def carga(d):
    f=d+'/ins.pkl'
    if not os.path.exists(f):
        import traza
        t=traza.carga(d);t.rellena();t.cierra();pickle.dump({p:(e,i.mnemonic,i.op_str,i.size) for p,(e,i) in t.ins.items()},open(f,'wb'))
    return pickle.load(open(f,'rb'))
if __name__=='__main__':
    d=sys.argv[1];I=carga(d);raw=open(d+'/cruda.bin','rb').read()
    for r in sys.argv[2:]:
        p,b=[int(x,16) for x in r.split('-')];print('---')
        while p<b:
            if p in I:print('%05x %s %s'%(p,I[p][1],I[p][2]));p+=I[p][3]
            else:
                q=p
                while p<b and p not in I:p+=2
                print('%05x dc %s%s'%(q,raw[q:min(p,q+32)].hex(),'...+%d'%(p-q) if p-q>32 else ''))
