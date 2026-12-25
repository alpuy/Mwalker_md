#!/usr/bin/env python3
"""asm68.py: ensamblador de 68000 minimo (sintaxis Motorola) para no depender de ningun compilador cruzado.

  etiqueta:   instr.t  op,op   ; comentario
  .local:     etiqueta local (cuelga de la ultima global)
  X equ N     org N   dc.b/w/l   ds.b/w/l   even   incbin "f"   macro/endm (\\1..\\9, \\@)   rept/endr   if/else/endif
  rsreset / X rs.w N     desplazamientos en RAM
Los saltos sin tamano se ajustan solos a .s o .w; las direcciones absolutas, a .w si caben. ensambla(texto) -> (bytes, simbolos)."""
import re,struct,os
class Error(Exception):pass
CC={c:i for i,c in enumerate('t f hi ls cc cs ne eq vc vs pl mi ge lt gt le'.split())};CC.update(hs=4,lo=5,ra=0)
SZ={'b':0,'w':1,'l':2}
R=re.compile(r'^(?:([A-Za-z_.$@][\w.$@]*)(?::|(?=\s|$)))?\s*(\S+)?\s*(.*)$')
def corta(s):
    """parte por comas fuera de parentesis y comillas"""
    o=[];n=0;q=None;c=''
    for ch in s:
        if q:
            c+=ch
            if ch==q:q=None
            continue
        if ch in'"\'':q=ch
        if ch=='(':n+=1
        if ch==')':n-=1
        if ch==','and n==0:o.append(c.strip());c=''
        else:c+=ch
    if c.strip():o.append(c.strip())
    return o
def sincom(l):
    q=None
    for i,ch in enumerate(l):
        if q:
            if ch==q:q=None
        elif ch in'"\'':q=ch
        elif ch==';':return l[:i]
    return l
TOK=re.compile(r"\$[0-9a-fA-F]+|%[01]+|0x[0-9a-fA-F]+|'[^']{1,4}'|\d+|[A-Za-z_.@][\w.$@]*|<<|>>|[-+*/&|^~()]")
class Asm:
    def __init__(s,sym=None,dirs=('.',)):s.pre=dict(sym or {});s.dirs=dirs
    # ---- expresiones
    def expr(s,t):
        k=(t,s.glob if '.' in t else '')
        py=s.cache.get(k)
        if py is None:
            o=[];pos=0;u=t.strip()
            while pos<len(u):
                if u[pos].isspace():pos+=1;continue
                m=TOK.match(u,pos)
                if not m:raise Error('expresion? '+t)
                x=m.group();pos=m.end()
                if x[0]=='$':o.append(str(int(x[1:],16)))
                elif x[0]=='%':o.append(str(int(x[1:],2)))
                elif x[0]=="'":o.append(str(int.from_bytes(x[1:-1].encode('latin1'),'big')))
                elif x=='/':o.append('//')
                elif x=='*'and(not o or o[-1] in('+','-','*','(','//')):o.append('S("*")')
                elif x[0].isalpha()or x[0] in'_.@':o.append('S(%r)'%((s.glob+x) if x[0]=='.' else x))
                else:o.append(x)
            py=s.cache[k]=compile(' '.join(o),t,'eval')
        return eval(py,{'S':s.val})
    def val(s,n):
        if n=='*':return s.pc
        if n in s.sym:return s.sym[n]
        if n in s.ant:s.mal=n;return s.ant[n]
        if s.ult:raise Error('simbolo sin definir: '+n)
        s.nd=True;return s.pc
    # ---- operandos -> (tipo, modo, reg, extension)
    def ea(s,t,sz):
        u=t.strip();l=u.lower()
        if l in s.regs:l=s.regs[l]
        m=re.fullmatch(r'([da])([0-7])|(sp)',l)
        if m:return('d',0,int(m[2]),b'') if m[1]=='d' else('a',1,7 if m[3] else int(m[2]),b'')
        if l in('sr','ccr','usp'):return(l,0,0,b'')
        if l[0]=='#':
            v=s.expr(u[1:]);return('#',7,4,struct.pack('>I',v&0xffffffff) if sz==2 else struct.pack('>H',v&(0xffff if sz else 0xff)),v)
        A=r'(a[0-7]|sp|[a-z_]\w*)'
        def ar(x):
            x=s.regs.get(x,x);m=re.fullmatch(r'a([0-7])|(sp)',x);return None if not m else 7 if m[2] else int(m[1])
        m=re.fullmatch(r'\('+A+r'\)(\+?)',l)
        if m and ar(m[1]) is not None:return('m',3 if m[2] else 2,ar(m[1]),b'')
        m=re.fullmatch(r'-\('+A+r'\)',l)
        if m and ar(m[1]) is not None:return('m',4,ar(m[1]),b'')
        m=re.fullmatch(r'(.*)\(([^()]*)\)',u)
        if m:
            d=m[1].strip();p=[x.strip().lower() for x in m[2].split(',')]
            b=ar(p[0])
            if b is not None or p[0]=='pc':
                pc=p[0]=='pc'
                v=s.expr(d) if d else 0
                if pc:v-=s.pc+s.off
                if len(p)==1:
                    if s.ult and not -32768<=v<=32767:raise Error('desplazamiento %d: %s'%(v,t))
                    return('m',7,2,struct.pack('>h',s.rec(v,16))) if pc else('m',5,b,struct.pack('>h',s.rec(v,16)))
                x=re.fullmatch(r'(\w+?)(?:\.([wl]))?',p[1]);r=s.regs.get(x[1],x[1]);w=(8 if r[0]=='a' else 0)|int(r[1])
                if s.ult and not -128<=v<=127:raise Error('indice %d: %s'%(v,t))
                e=struct.pack('>H',w<<12|(0x800 if x[2]=='l' else 0)|v&255)
                return('m',7,3,e) if pc else('m',6,b,e)
        m=re.fullmatch(r'(.*?)\.([wl])',u)
        f=None
        if m and not m[1].endswith('.'):u,f=m[1],m[2].lower()
        s.nd=False;v=s.expr(u)&0xffffffff;v24=v&0xffffff
        corto=v24<0x8000 or v24>=0xff8000
        if f is None:f='w' if corto and not s.nd and s.fijo(u) else 'l'
        return('m',7,0,struct.pack('>H',v&0xffff)) if f=='w' else('m',7,1,struct.pack('>I',v24))
    def fijo(s,u):
        """solo equ (no etiquetas) para que el tamano no baile"""
        return all(n in s.equ or not(n[0].isalpha() or n[0] in'_.') for n in TOK.findall(u))
    def rec(s,v,n):
        h=1<<(n-1);return (v+h&(1<<n)-1)-h
    def lista(s,t):
        m=0
        t=s.regs.get(t.lower(),t)
        for p in t.lower().split('/'):
            a,_,b=p.partition('-');b=b or a
            f=lambda x:(8 if x[0]=='a' else 0)+int(x[1]) if x!='sp' else 15
            for i in range(f(a),f(b)+1):m|=1<<i
        return m
    # ---- instrucciones
    def instr(s,mn,args):
        m,_,z=mn.lower().partition('.');s.off=2
        w=lambda *x:b''.join(struct.pack('>H',v&0xffff) for v in x)
        if z in SZ:sz=SZ[z]
        else:sz=1
        n=len(args);E=lambda t,q=None:s.ea(t,sz if q is None else q)
        em=lambda e:e[1]<<3|e[2]
        fij={'nop':0x4e71,'rts':0x4e75,'rte':0x4e73,'rtr':0x4e77,'trapv':0x4e76,'illegal':0x4afc,'reset':0x4e70}
        if m in fij:return w(fij[m])
        if m=='stop':return w(0x4e72,s.expr(args[0][1:]))
        if m=='trap':return w(0x4e40|s.expr(args[0][1:]))
        if m in('ext','swap'):
            r=E(args[0])[2];return w((0x4840 if m=='swap' else 0x4880 if sz==1 else 0x48c0)|r)
        if m=='exg':
            a,b=E(args[0]),E(args[1])
            if a[0]!=b[0] and a[0]=='a':a,b=b,a
            return w(0xc100|a[2]<<9|b[2]|(0x40 if b[0]=='d' else 0x48 if a[0]=='a' else 0x88))
        if m=='link':return w(0x4e50|E(args[0])[2],s.expr(args[1][1:]))
        if m=='unlk':return w(0x4e58|E(args[0])[2])
        if m=='moveq':
            v=s.expr(args[0][1:])
            if s.ult and not -128<=s.rec(v,32)<=127:raise Error('moveq %d'%v)
            return w(0x7000|E(args[1])[2]<<9|v&255)
        if m in('bra','bsr') or(m[0]=='b' and m[1:] in CC):
            c={'bra':0,'bsr':1}.get(m,CC.get(m[1:]));d=s.expr(args[0])-(s.pc+2)
            if z in('s','b'):
                if s.ult and(not -128<=d<=127 or d==0):raise Error('salto corto %d'%d)
                return w(0x6000|c<<8|d&255)
            k=(s.nl,s.sub)
            if z!='w' and k not in s.largo:
                if -128<=d<=127 and d!=0 or s.nd_si(args[0]):return w(0x6000|c<<8|d&255)
                s.largo.add(k);s.cambio=True
            if s.ult and not -32768<=d<=32767:raise Error('salto %d'%d)
            return w(0x6000|c<<8,d)
        if m[:2]=='db' and(m[2:] in CC):
            d=s.expr(args[1])-(s.pc+2);c=1 if m=='dbra' else CC[m[2:]]
            if s.ult and not -32768<=d<=32767:raise Error('dbcc lejos')
            return w(0x50c8|c<<8|E(args[0])[2],d)
        if m[0]=='s' and m[1:] in CC and n==1:e=E(args[0]);return w(0x50c0|CC[m[1:]]<<8|em(e))+e[3]
        if m in('jmp','jsr','pea'):
            e=E(args[0]);return w({'jmp':0x4ec0,'jsr':0x4e80,'pea':0x4840}[m]|em(e))+e[3]
        if m=='lea':e=E(args[0]);return w(0x41c0|E(args[1])[2]<<9|em(e))+e[3]
        if m in('clr','neg','negx','not','tst'):
            e=E(args[0]);return w({'clr':0x4200,'neg':0x4400,'negx':0x4000,'not':0x4600,'tst':0x4a00}[m]|sz<<6|em(e))+e[3]
        if m in('tas','nbcd'):e=E(args[0]);return w((0x4ac0 if m=='tas' else 0x4800)|em(e))+e[3]
        if m=='movem':
            ml=lambda t:re.fullmatch(r'((a[0-7]|d[0-7]|sp)([-/]|$))+',s.regs.get(t.lower(),t.lower()))
            s.off=4
            if ml(args[0]):
                l=s.lista(args[0]);e=E(args[1])
                if e[1]==4:l=int('{:016b}'.format(l)[::-1],2)
                return w(0x4880|(sz-1)<<6|em(e),l)+e[3]
            e=E(args[0]);return w(0x4c80|(sz-1)<<6|em(e),s.lista(args[1]))+e[3]
        if m=='movep':
            a,b=E(args[0]),E(args[1])
            if a[0]=='d':return w(0x0188|(sz-1)<<6|a[2]<<9|b[2])+(b[3] or b'\0\0')
            return w(0x0108|(sz-1)<<6|b[2]<<9|a[2])+(a[3] or b'\0\0')
        if m in('move','movea'):
            a=E(args[0]);s.off=2+len(a[3]);b=E(args[1])
            if b[0]=='sr':return w(0x46c0|em(a))+a[3]
            if b[0]=='ccr':return w(0x44c0|em(a))+a[3]
            if a[0]=='sr':return w(0x40c0|em(b))+b[3]
            if a[0]=='usp':return w(0x4e68|b[2])
            if b[0]=='usp':return w(0x4e60|a[2])
            if b[1]==7 and b[2]>1:raise Error('destino imposible')
            return w((1,3,2)[sz]<<12|b[2]<<9|b[1]<<6|em(a))+a[3]+b[3]
        if m in('btst','bchg','bclr','bset'):
            t=('btst','bchg','bclr','bset').index(m)<<6
            if args[0][0]=='#':
                s.off=4;e=E(args[1]);return w(0x0800|t|em(e),s.expr(args[0][1:])&31)+e[3]
            e=E(args[1]);return w(0x0100|t|E(args[0])[2]<<9|em(e))+e[3]
        if m in('asl','asr','lsl','lsr','rol','ror','roxl','roxr'):
            k={'as':0,'ls':1,'rox':2,'ro':3}[m[:-1]];d=m[-1]=='l'
            if n==1:
                e=E(args[0])
                if e[0]!='d':return w(0xe0c0|k<<9|d<<8|em(e))+e[3]
                args=['#1',args[0]]
            r=E(args[1])[2]
            if args[0][0]=='#':
                v=s.expr(args[0][1:])
                if not 1<=v<=8:raise Error('desplaza %d'%v)
                return w(0xe000|(v&7)<<9|d<<8|sz<<6|k<<3|r)
            return w(0xe020|E(args[0])[2]<<9|d<<8|sz<<6|k<<3|r)
        if m in('mulu','muls','divu','divs'):
            e=E(args[0]);return w({'mulu':0xc0c0,'muls':0xc1c0,'divu':0x80c0,'divs':0x81c0}[m]|E(args[1])[2]<<9|em(e))+e[3]
        if m in('addq','subq'):
            v=s.expr(args[0][1:]);e=E(args[1])
            if not 1<=v<=8:raise Error('addq %d'%v)
            return w(0x5000|(v&7)<<9|(m=='subq')<<8|sz<<6|em(e))+e[3]
        if m in('addx','subx','abcd','sbcd'):
            a,b=E(args[0]),E(args[1]);o={'addx':0xd100,'subx':0x9100,'abcd':0xc100,'sbcd':0x8100}[m]
            return w(o|b[2]<<9|(sz<<6 if m[-1]=='x' else 0)|(0 if a[0]=='d' else 8)|a[2])
        if m=='cmpm':a,b=E(args[0]),E(args[1]);return w(0xb108|b[2]<<9|sz<<6|a[2])
        base={'add':0xd000,'sub':0x9000,'and':0xc000,'or':0x8000,'cmp':0xb000,'eor':0xb000};imm={'or':0,'and':0x200,'sub':0x400,'add':0x600,'eor':0xa00,'cmp':0xc00}
        q=m.rstrip('ia') if m[:-1] in base else m
        if q in base:
            if args[0][0]=='#':
                im=E(args[0]);s.off=2+len(im[3]);b=E(args[1])
                if b[0]=='a':return w(base[q]|b[2]<<9|(0x1c0 if sz==2 else 0xc0)|0x3c)+im[3]
                v=im[4]
                if q in('add','sub') and m[-1]!='i' and 1<=v<=8:return w(0x5000|(v&7)<<9|(q=='sub')<<8|sz<<6|em(b))+b[3]
                if b[0] in('sr','ccr'):return w(imm[q]|(0x7c if b[0]=='sr' else 0x3c))+(im[3] if b[0]=='sr' else im[3])
                return w(imm[q]|sz<<6|em(b))+im[3]+b[3]
            b=E(args[1])
            if b[0]=='a':a=E(args[0]);return w(base[q]|b[2]<<9|(0x1c0 if sz==2 else 0xc0)|em(a))+a[3]
            a=E(args[0])
            if b[0]=='d' and q!='eor':return w(base[q]|b[2]<<9|sz<<6|em(a))+a[3]
            if a[0]!='d':raise Error('operandos '+mn)
            return w(base[q]|a[2]<<9|0x100|sz<<6|em(b))+b[3]
        raise Error('instruccion? '+mn)
    def nd_si(s,t):return False
    # ---- pasadas
    def expande(s,txt,f='?'):
        """macros, rept, include -> lista de (origen, linea)"""
        L=[];src=[(f+':%d'%(i+1),l) for i,l in enumerate(txt.split('\n'))]
        def corre(src,L,prof=0):
            i=0
            while i<len(src):
                o,l=src[i];i+=1;l=sincom(l).rstrip()
                if not l.strip() or l[0]=='*':continue
                m=R.match(l);et,op,ar=m[1],(m[2] or ''),m[3]
                p=op.lower()
                if p=='macro':
                    c=[]
                    while sincom(src[i][1]).strip().lower()!='endm':c.append(src[i]);i+=1
                    i+=1;s.mac[et.lower()]=c;continue
                if p=='rept':
                    c=[];n=1
                    while 1:
                        q=sincom(src[i][1]).strip().lower()
                        if q.startswith('rept'):n+=1
                        if q=='endr':
                            n-=1
                            if not n:break
                        c.append(src[i]);i+=1
                    i+=1
                    if et:L.append((o,et+':'))
                    s.glob='';s.ult=True;s.sym=dict(s.pre);s.ant={};k=eval(re.sub(r'\$([0-9a-fA-F]+)',r'0x\1',ar),{},dict(s.pre))
                    for _ in range(k):corre(c,L,prof)
                    continue
                if p=='include':
                    n=ar.strip().strip('"')
                    for d in s.dirs:
                        if os.path.exists(os.path.join(d,n)):corre([(n+':%d'%(k+1),x) for k,x in enumerate(open(os.path.join(d,n),encoding='latin1').read().split('\n'))],L,prof);break
                    else:raise Error('no esta '+n)
                    continue
                b=p.split('.')[0]
                if b in s.mac:
                    s.nm+=1;a=corta(ar);z=p[len(b)+1:]
                    if et:L.append((o,et+':'))
                    c=[]
                    for oo,x in s.mac[b]:
                        x=x.replace('\\@','_%d'%s.nm).replace('\\0',z)
                        for k in range(9,0,-1):x=x.replace('\\%d'%k,a[k-1] if k<=len(a) else '')
                        c.append((o,x))
                    corre(c,L,prof+1);continue
                L.append((o,l))
        corre(src,L);return L
    def ensambla(s,txt,org=0,f='fuente'):
        s.mac={};s.nm=0;s.regs={};s.cache={};s.sym={};s.ant={};s.glob='';s.pc=org;s.ult=False;s.nd=False
        L=s.expande(txt,f);P=[]
        for o,l in L:
            m=R.match(l);P.append((o,m[1],m[2],corta(m[3]) if m[2] else [],m[3]))
        s.largo=set();s.ant={};s.equ=set(s.pre);s.binc={}
        for ps in range(40):
            s.cambio=False;s.ult=False;a=s.pasa(P,org)
            if not s.cambio and s.sym==s.ant:break
            s.ant=s.sym
        s.ult=True;o=s.pasa(P,org);return o,s.sym
    def pasa(s,P,org):
        s.sym=dict(s.pre);s.pc=org;s.base=org;s.glob='';O=[];s.rs=0;con=[]
        for k,(o,et,op,ar,crudo) in enumerate(P):
            s.nl=k;s.sub=0;p=(op or '').lower()
            try:
                if p=='if':con.append(bool(s.expr(crudo)) if all(con) else False);continue
                if p=='else':con[-1]=not con[-1] and all(con[:-1]);continue
                if p=='endif':con.pop();continue
                if con and not all(con):continue
                if p in('equ','='):s.sym[et]=s.expr(crudo);s.equ.add(et);continue
                if p=='equr':s.regs[et.lower()]=crudo.strip().lower();continue
                if p=='rsreset':s.rs=s.expr(crudo) if crudo.strip() else 0;continue
                if p[:3]=='rs.':
                    s.equ.add(et)
                    if p[3]!='b' and s.rs&1:s.rs+=1
                    s.sym[et]=s.rs;s.rs+=s.expr(crudo)<<SZ[p[3]];continue
                if et:
                    if et[0]=='.':n=s.glob+et
                    else:s.glob=n=et
                    if s.ult and n in s.sym and n not in s.pre:raise Error('repetido '+n)
                    s.sym[n]=s.pc
                if not op:continue
                if p=='org':
                    v=s.expr(crudo)
                    if v<s.pc and O:raise Error('org atras')
                    if O:O.append(b'\xff'*(v-s.pc))
                    s.pc=v;continue
                if p=='even':b=b'\0' if s.pc&1 else b''
                elif p=='align':n=s.expr(crudo);b=b'\0'*(-s.pc%n)
                elif p[:3]=='ds.':b=b'\0'*(s.expr(crudo)<<SZ[p[3]])
                elif p[:3]=='dc.':
                    b=b''
                    for x in ar:
                        if p[3]=='b' and x[0]=='"':b+=x[1:-1].encode('latin1')
                        else:v=s.expr(x);b+=struct.pack('>BHI'[0]+'BHI'[SZ[p[3]]],v&(0xff,0xffff,0xffffffff)[SZ[p[3]]])
                elif p=='incbin':
                    n=ar[0].strip('"')
                    if n not in s.binc:
                        for d in s.dirs:
                            if os.path.exists(os.path.join(d,n)):s.binc[n]=open(os.path.join(d,n),'rb').read();break
                        else:raise Error('no esta '+n)
                    b=s.binc[n]
                else:
                    if s.pc&1:raise Error('direccion impar')
                    b=s.instr(op,ar)
                O.append(b);s.pc+=len(b)
            except Error as e:raise Error('%s: %s   [%s %s]'%(o,e,op,crudo)) from None
            except Exception as e:raise Error('%s: %r   [%s %s]'%(o,e,op,crudo)) from None
        return b''.join(O)
def ensambla(txt,org=0,sym=None,dirs=('.',),f='fuente'):return Asm(sym,dirs).ensambla(txt,org,f)
