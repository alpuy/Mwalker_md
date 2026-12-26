#!/usr/bin/env python3
"""construye.py: python3 construye.py mwalk.zip [salida.md] [--prueba]
Convierte la ROM de la recreativa Michael Jackson's Moonwalker (Sega System 18, juego 'mwalk' de MAME) en una ROM de Mega Drive.
Hace falta Python 3 con numpy (pip install numpy). La ROM original la pone quien lo usa: aqui no va nada del juego.
Con --prueba sale una version con menu para elegir la fase."""
import sys,os,struct,pickle,hashlib,time
H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H+'/tools')
W=lambda *v:struct.pack('>%dH'%len(v),*[x&0xffff for x in v]);L=lambda *v:struct.pack('>%dI'%len(v),*[x&0xffffffff for x in v])
MOTOR=0x80000;DATOS=0x86000
def programa(d):
    """codigo descifrado y datos en crudo en una sola imagen, con los operandos de hardware llevados a la RAM"""
    v={e:open(d+'/d%s.bin'%e,'rb').read() for e in('00','cc','aa','51','39')};raw=open(d+'/cruda.bin','rb').read();im=bytearray(raw);hw=[]
    for l in open(H+'/datos/codigo.txt'):
        t=l.split()
        if t[0]=='#':continue
        if t[0]=='hw':hw=[int(x,16) for x in t[1:]];continue
        a,b=int(t[1],16),int(t[2],16);im[a:b]=v[t[0]][a:b]
    MAPA=[(0x410000,0x411000,0xffff4000),(0x840000,0x841000,0xffff5000),(0x40c000,0x40d000,0xffffa0e0),(0xe40000,0xe40020,0xffffbf80),(0xe42000,0xe42010,0xffffbf9c-0),(0xe43000,0xe43100,None),(0xfe0000,0xfe0100,None)]
    for p in hw:
        a=struct.unpack('>I',im[p:p+4])[0]&0xffffff
        for lo,hi,n in MAPA:
            if lo<=a<hi:im[p:p+4]=L(n+a-lo if n else 0xffffbf9e)
    return im
def parchea(im,s):
    def pon(a,*x):
        o=b''.join(x);im[a:a+len(o)]=o
    J=lambda n:b'\x4e\xb9'+L(s[n]);JM=lambda n:b'\x4e\xf9'+L(s[n]);NOP=W(0x4e71);RTS=W(0x4e75)
    pon(0x1db6,W(0x6012));pon(0x1dca,b'\x20\x3c'+L(0xffffbf90),NOP);pon(0x1e1c,JM('e_prep'));pon(0x3086,JM('espera'));pon(0x26da,JM('g_dib'));pon(0x3b06,JM('g_choque'));pon(0x1b1c2,JM('g_zona'));pon(0x1b4ac,JM('g_den'));pon(0x3c3a,JM('g_esc1'));pon(0x3cde,JM('g_esc2'))
    pon(0x2bf8,NOP*3);pon(0x2c0c,NOP*2)
    pon(0x1f98,W(0x46fc,0x2300,0x4ef9),L(0x8a8));pon(0x20fc,W(0x46fc,0x2300,0x4ef9),L(0x9c8))
    pon(0xbd2,W(0x11fc,0,0xe02f),RTS);pon(0x2812,NOP*3);pon(0x21ae,NOP*3)
    pon(0x24c4,RTS);pon(0x2b88,W(0x6016));pon(0x2bac,NOP)
    for a in(0x381e,0x383c,0x3858,0x387c,0x389a,0x1774a):pon(a,RTS)
    pon(0x20586,W(0x601e));pon(0x205f8,W(0x6020));pon(0x205ca,J('g_cero0'));pon(0x205dc,NOP)
    pon(0x2b6e,JM('g_borra'));pon(0x7aec,JM('g_llena'));pon(0x20122,JM('g_descomp'));pon(0x7b40,JM('g_rect'));pon(0x10b08,J('g_rect'),W(0x602a))
    pon(0x7bb4,JM('g_hueco'));pon(0x20232,J('g_dis0'),NOP);pon(0x202e2,J('g_paso'));pon(0x203b2,JM('g_casilla'));pon(0x202fc,JM('g_copias'));pon(0x15bde,JM('g_pri2'));pon(0x15bf4,JM('g_pri1'))
    pon(0x15c06,JM('g_mez1'));pon(0x15c26,JM('g_mez2'));pon(0x15944,J('g_plana'),NOP*2);pon(0x1595a,J('g_plana'),NOP*2);pon(0x1aaec,JM('g_27'))
    pon(0x99d6,J('g_final'));pon(0x9abc,J('g_finsal'));pon(0xa142,J('g_texini'),NOP*3);pon(0xa1e4,J('g_texpag'),NOP*3)
    pon(0x155ca,JM('g_sube0'))
    pon(0x27c6,JM('g_ficha0'));pon(0x3676,JM('g_ficha'));pon(0x1bb06,JM('g_estado'));pon(0x1b65e,JM('g_svdp'))
    pon(0x30c0,JM('g_objetos'));pon(0x33d0,JM('g_vuelca'));pon(0x3420,JM('g_orden'));pon(0x38c0,JM('g_cero'));pon(0x2c18,JM('g_listas'))
    pon(0x214a,W(0x4238,0xf006),RTS);pon(0x3398,W(0x4238,0xf006),RTS)        # cola de paletas de sprites: aqui no hay
    pon(0xa7ec,L(0xffff0800));pon(0x2548,J('g_color'),NOP)
    pon(0x22aa,W(0x6028))      # suma de control de los records: nadie la mira en un cartucho
def huecos(trab):
    """las pantallas comprimidas del programa ya no las lee nadie (estan en bloques): su sitio lo ocupan muestras"""
    import fondos
    B=fondos.Placa(trab);h={}
    for k,ss in fondos.RONDAS:
        for st in ss:
            for a,v in B.paginas(st).values():h[a]=B.fin(a)
    return sorted((a+1&~1,b) for a,b in h.items())
SEC=(0x6db20,0x9600)           # relleno $FF del programa: aqui van las secuencias originales
def sonido(trab,im,base,log):
    """secuencias, tablas y muestras; las muestras pequenas aprovechan los huecos"""
    import sonido as so
    r=open(trab+'/sonido.bin','rb').read();h=hashlib.md5(open(H+'/tools/sonido.py','rb').read()).hexdigest();c=trab+'/sonido.pkl'
    q=pickle.load(open(c,'rb')) if os.path.exists(c) else [None]
    if q[0]!=h:
        from multiprocessing import Pool
        with Pool() as p:q=[h,so.muestras(r,p),so.tonos(r)]
        pickle.dump(q,open(c,'wb'))
    a,n=SEC;assert set(im[a:a+n])=={255};im[a:a+n]=r[:n];sym={'s_sec':a};o=bytearray();fr=[list(x) for x in huecos(trab)]
    def pon(x,n):
        if len(o)&1:o.append(0)
        sym[n]=base+len(o);o.extend(x)
    pon(q[2],'d_tonos');pon(so.tabla_dif(),'d_dif');pon(so.tabla_vol(),'d_niv')
    pon(bytes(so.nivel(v)&255 for v in range(256)),'d_db')
    dirs={};den=0
    for s,n,b,p,e in sorted(q[1],key=lambda m:-len(m[2])):
        if (s,n) in so.CRUDAS:
            z=so.CRUDAS[(s,n)];o.extend(bytes(len(o)&1));dirs[(s,n)]=([(base+len(o),len(b)//17)],p,z);o.extend(so.cruda(b,z));continue
        g=min((x for x in fr if x[1]-x[0]>=len(b)),key=lambda x:x[1]-x[0],default=None);tr=[]
        if not g:                     # la que no cabe entera se reparte entre los huecos grandes mientras queden
            while len(b) and fr and max(x[1]-x[0] for x in fr)>=680:
                g=max(fr,key=lambda x:x[1]-x[0]);k=min(len(b),(g[1]-g[0])//17*17);tr.append((g,b[:k]));b=b[k:];im[g[0]:g[0]+k]=tr[-1][1];tr[-1]=(g[0],k//17);g[0]+=k;den+=k
            if len(b):tr.append((base+len(o),len(b)//17));o.extend(b)
        else:im[g[0]:g[0]+len(b)]=b;tr=[(g[0],len(b)//17)];g[0]+=len(b);den+=len(b)
        dirs[(s,n)]=(tr,p,0)
    ix=[0]*128;l=bytearray(256)
    for s in sorted({s for s,_ in dirs}):
        ix[s]=len(l)
        for n in sorted(n for z,n in dirs if z==s):
            tr,p,z=dirs[(s,n)]
            for i,(a,k) in enumerate(tr):l+=bytes((255 if i else n,so.desvio(p)-z&255))+W(k)+L(a)
        l+=W(0)
    l[:256]=W(*ix);pon(l,'d_mues');sym['d_mues_f']=base+len(o);log('sonido: %d muestras, %d octetos en huecos y %d al final'%(len(dirs),den,len(o)));return bytes(o),sym
def tablas():
    from fondos import rgb,md
    o='t_gr:\n';f=lambda n:' dc.w '+','.join('$%x'%x for x in n)+'\n'
    g=[(md(rgb(i&255|(i&0x300)<<4))&0xee) for i in range(1024)];b=[md(rgb(i<<8))&0xe00 for i in range(128)]
    for i in range(0,1024,16):o+=f(g[i:i+16])
    return o+'t_b:\n'+''.join(f(b[i:i+16]) for i in range(0,128,16))
def cabecera(s,rom):
    v=[0xffffff00,s['arranca']]+[s['fallo']]*62
    for i in range(24,32):v[i]=s['nada']
    v[30]=s['vint'];im=bytearray(L(*v))
    c=lambda t,n:t.encode('ascii').ljust(n)[:n]
    im+=c('SEGA MEGA DRIVE ',16)+c('(C)     2026',16)+c('MOONWALKER ARCADE',48)+c('MOONWALKER ARCADE',48)+c('GM 00000000-00',14)+W(0)+c('J',16)+L(0,len(rom)-1,0xff0000,0xffffff)+c('',12)+c('',12)+c('',40)+c('JUE',16)
    im+=bytes(0x400-len(im));rom[:0x400]=im
    rom[0x18e:0x190]=W(sum(struct.unpack('>%dH'%((len(rom)-0x200)//2),rom[0x200:])))
def main(z,sal,trab,log=print,prueba=0):
    import extrae,convierte,asm68
    t0=time.time()
    if not os.path.exists(trab+'/cruda.bin'):extrae.main(z,trab);log('ROM leida y descifrada')
    h=hashlib.md5(b''.join(open(f,'rb').read() for f in(H+'/tools/convierte.py',H+'/tools/fondos.py',H+'/tools/cuadros.py',H+'/tools/colores.py',H+'/datos/usos.txt',H+'/datos/pesos.txt',H+'/datos/pesos_fase.txt',H+'/datos/paredes.txt'))).hexdigest()+hex(DATOS);c=trab+'/graficos.pkl'
    q=pickle.load(open(c,'rb')) if os.path.exists(c) else [None]
    if q[0]!=h:
        S=convierte.convierte(trab,H+'/datos/usos.txt',DATOS,log);q=[h,bytes(S.b),S.sym];pickle.dump(q,open(c,'wb'))
    dat,sym=q[1],dict(q[2])
    im=programa(trab);dat+=bytes(-len(dat)%2);son,ss=sonido(trab,im,DATOS+len(dat),log);sym.update(ss);dat+=son
    open(trab+'/tablas.s','w').write(tablas())
    # programa del sub-CPU del Mega CD, y donde quedan las cosas en su RAM (512 K)
    P=dict(P_SEC=0x6000,P_TON=0xf600,P_DIF=0x12600,P_DB=0x15600,P_MUES=0x15700,P_DAT=0x16000)
    n=1869;t=struct.unpack('>%dI'%n,dat[sym['d_cuadros']-DATOS:][:4*n]);fin=lambda a:a+10+sum(k*8 for k in struct.unpack('>2H',dat[a-DATOS:a-DATOS+4]))
    P.update(CUA_INI=min(t),CUA_FIN=max(fin(a) for a in t));ck=0;a=sym['d_mues']+256
    while a<sym['d_mues_f']:
        v,k,q=struct.unpack('>2HI',(dat[a-DATOS:a-DATOS+8]+bytes(8))[:8])
        if v==0:a+=2;continue
        b=(im+bytes(DATOS-len(im)))[q] if q<DATOS else dat[q-DATOS];ck+=k*17*(2 if b==255 else 1)+1&~1;a+=8
    if P['P_DAT']+ck>0x80000 or 0x4400+P['CUA_FIN']-P['CUA_INI']>0x40000 or sym['d_mues_f']-sym['d_mues']>P['P_DAT']-P['P_MUES']:raise SystemExit('no cabe en la RAM del Mega CD')
    sub,_=asm68.ensambla(open(H+'/src/sub.s').read(),org=0x3000,sym=dict(SUB=1,s_sec=P['P_SEC'],d_tonos=P['P_TON'],d_dif=P['P_DIF'],d_db=P['P_DB'],d_mues=P['P_MUES'],CUA_INI=P['CUA_INI']),dirs=(H+'/src',),f='sub.s')
    if len(sub)>P['P_SEC']-0x3000:raise SystemExit('el programa del sub-CPU no cabe: %d'%len(sub))
    sub+=bytes(len(sub)%2);sym.update(P,SUB=0,d_sub=DATOS+len(dat),SUB_LAR=len(sub));dat+=sub
    log('sub-CPU: %d octetos, muestras %d; quedan %d en su RAM'%(len(sub),ck,0x80000-P['P_DAT']-ck));pickle.dump(_,open(trab+'/simsub.pkl','wb'))
    sym['PRU']=prueba
    mot,s=asm68.ensambla(open(H+'/src/motor.s').read(),org=MOTOR,sym=sym,dirs=(H+'/src',trab),f='motor.s')
    if MOTOR+len(mot)>DATOS:raise SystemExit('el motor no cabe: %d'%len(mot))
    if s['v_total']>0x100:raise SystemExit('variables: %d'%s['v_total'])
    if s['s_fin']>0x800:raise SystemExit('variables de sonido: %d'%s['s_fin'])
    s={**sym,**s};parchea(im,s)
    if prueba:im[0x1ac46:0x1ac4c]=b'\x4e\xb9'+L(s['pr_fase'])       # version de prueba: elegir fase
    rom=im+mot+bytes(DATOS-MOTOR-len(mot))+dat
    tam=0x400000
    if len(rom)>tam:raise SystemExit('no cabe en 4 MB: %d'%len(rom))
    log('motor %d octetos, total %d (quedan %d)'%(len(mot),len(rom),tam-len(rom)));rom+=b'\xff'*(tam-len(rom))
    cabecera(s,rom);open(sal,'wb').write(rom);pickle.dump(s,open(trab+'/simbolos.pkl','wb'));log('%s: %.0f s'%(sal,time.time()-t0))
if __name__=='__main__':
    A=[a for a in sys.argv[1:] if a!='--prueba'];pr=len(A)<len(sys.argv)-1
    if not A:raise SystemExit(__doc__)
    main(A[0],A[1] if len(A)>1 else 'moonwalker_prueba.md' if pr else 'moonwalker.md',os.environ.get('MWTRAB',H+'/build'),prueba=int(pr))
