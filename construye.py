#!/usr/bin/env python3
"""construye.py: python3 construye.py mwalk.zip [salida.md]
Convierte la ROM de la recreativa Michael Jackson's Moonwalker (Sega System 18, juego 'mwalk' de MAME) en una ROM de Mega Drive.
Hace falta Python 3 con numpy (pip install numpy). La ROM original la pone quien lo usa: aqui no va nada del juego."""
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
    pon(0x1db6,W(0x6012));pon(0x1dca,b'\x20\x3c'+L(0xffffbf90),NOP);pon(0x1e1c,JM('e_prep'))
    pon(0x2bf8,NOP*3);pon(0x2c0c,NOP*2)
    pon(0x1f98,W(0x46fc,0x2300,0x4ef9),L(0x8a8));pon(0x20fc,W(0x46fc,0x2300,0x4ef9),L(0x9c8))
    pon(0xbd2,W(0x11fc,0,0xe02f),RTS);pon(0x2812,NOP*3);pon(0x21ae,NOP*3)
    pon(0x24c4,RTS);pon(0x2b88,W(0x6016));pon(0x2bac,NOP)
    for a in(0x381e,0x383c,0x3858,0x387c,0x389a,0x1774a):pon(a,RTS)
    pon(0x20586,W(0x601e));pon(0x205f8,W(0x6020));pon(0x205ca,J('g_cero0'));pon(0x205dc,NOP)
    pon(0x2b6e,JM('g_borra'));pon(0x7aec,JM('g_llena'));pon(0x20122,JM('g_descomp'));pon(0x7b40,JM('g_rect'));pon(0x10b08,J('g_rect'),W(0x602a))
    pon(0x7bb4,JM('g_hueco'));pon(0x20232,J('g_dis0'),NOP);pon(0x203b2,JM('g_casilla'));pon(0x202fc,JM('g_copias'));pon(0x15bde,JM('g_pri2'));pon(0x15bf4,JM('g_pri1'))
    pon(0x15c06,JM('g_mez1'));pon(0x15c26,JM('g_mez2'));pon(0x15944,J('g_plana'),NOP*2);pon(0x1595a,J('g_plana'),NOP*2);pon(0x1aaec,JM('g_27'))
    pon(0xaaa2,JM('g_letrero'));pon(0x155ca,JM('g_sube0'))
    pon(0x27c6,JM('g_ficha0'));pon(0x3676,JM('g_ficha'));pon(0x1bb06,JM('g_estado'))
    pon(0x30c0,JM('g_objetos'));pon(0x33d0,JM('g_vuelca'));pon(0x38c0,JM('g_cero'));pon(0x2c18,JM('g_listas'))
    pon(0x22aa,W(0x6028))      # suma de control de los records: nadie la mira en un cartucho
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
def main(z,sal,trab,log=print):
    import extrae,convierte,asm68
    t0=time.time()
    if not os.path.exists(trab+'/cruda.bin'):extrae.main(z,trab);log('ROM leida y descifrada')
    h=hashlib.md5(b''.join(open(f,'rb').read() for f in(H+'/tools/convierte.py',H+'/tools/fondos.py',H+'/tools/cuadros.py',H+'/tools/colores.py',H+'/datos/usos.txt'))).hexdigest()+hex(DATOS);c=trab+'/graficos.pkl'
    q=pickle.load(open(c,'rb')) if os.path.exists(c) else [None]
    if q[0]!=h:
        S=convierte.convierte(trab,H+'/datos/usos.txt',DATOS,log);q=[h,bytes(S.b),S.sym];pickle.dump(q,open(c,'wb'))
    dat,sym=q[1],dict(q[2])
    open(trab+'/tablas.s','w').write(tablas())
    mot,s=asm68.ensambla(open(H+'/src/motor.s').read(),org=MOTOR,sym=sym,dirs=(H+'/src',trab),f='motor.s')
    if MOTOR+len(mot)>DATOS:raise SystemExit('el motor no cabe: %d'%len(mot))
    if s['v_total']>0x100:raise SystemExit('variables: %d'%s['v_total'])
    s={**sym,**s};im=programa(trab);parchea(im,s)
    rom=im+mot+bytes(DATOS-MOTOR-len(mot))+dat
    tam=0x400000
    if len(rom)>tam:raise SystemExit('no cabe en 4 MB: %d'%len(rom))
    log('motor %d octetos, total %d (quedan %d)'%(len(mot),len(rom),tam-len(rom)));rom+=b'\xff'*(tam-len(rom))
    cabecera(s,rom);open(sal,'wb').write(rom);pickle.dump(s,open(trab+'/simbolos.pkl','wb'));log('%s: %.0f s'%(sal,time.time()-t0))
if __name__=='__main__':
    if len(sys.argv)<2:raise SystemExit(__doc__)
    main(sys.argv[1],sys.argv[2] if len(sys.argv)>2 else 'moonwalker.md',os.environ.get('MWTRAB',H+'/build'))
