"""md.py: la ROM convertida corriendo en Genesis Plus GX (nucleo libretro) desde Python.
   MWNUC = ruta del nucleo compilado con el espia de depuracion (docs/pruebas.md)."""
import ctypes as C,numpy as np,os,pickle
B=dict(b=0,a=1,x=1,start=3,arriba=4,abajo=5,izq=6,der=7,y=1,c=8)
class GI(C.Structure):_fields_=[('path',C.c_char_p),('data',C.c_void_p),('size',C.c_size_t),('meta',C.c_char_p)]
class Var(C.Structure):_fields_=[('k',C.c_char_p),('v',C.c_char_p)]
class MD:
    """k: conjunto de botones: a b c start arriba abajo izq der (y con 2 delante, segundo mando)"""
    MAPA={'arriba':4,'abajo':5,'izq':6,'der':7,'start':3,'a':1,'b':0,'c':8}
    def __init__(s,rom,nuc=os.environ.get('MWNUC','genesis_plus_gx_libretro.so'),sim=None,cd=os.environ.get('MWCD')=='1'):
        import shutil,tempfile
        t=tempfile.NamedTemporaryFile(suffix='.so',delete=False).name;shutil.copy(nuc,t);l=s.l=C.CDLL(t);os.unlink(t)       # una copia por instancia
        s.im=None;s.k=set();s.au=[];s.guarda=False
        s.dirb=tempfile.gettempdir().encode();s.cd=cd
        if cd:                                              # BIOS de mentira: solo la firma. El juego no la usa, pero el emulador no enchufa el Mega CD sin una
            b=bytearray(131072);b[0:8]=bytes((0,255,253,0,0,0,2,0));b[0x100:0x110]=b'SEGA MEGA DRIVE ';s.dirb=tempfile.mkdtemp().encode()
            for r in 'UEJ':open(s.dirb.decode()+'/bios_CD_%s.bin'%r,'wb').write(b)
        E=C.CFUNCTYPE(C.c_bool,C.c_uint,C.c_void_p);V=C.CFUNCTYPE(None,C.c_void_p,C.c_uint,C.c_uint,C.c_size_t);A=C.CFUNCTYPE(None,C.c_int16,C.c_int16);AB=C.CFUNCTYPE(C.c_size_t,C.c_void_p,C.c_size_t);P=C.CFUNCTYPE(None);I=C.CFUNCTYPE(C.c_int16,C.c_uint,C.c_uint,C.c_uint,C.c_uint)
        def env(c,d):
            if c in(9,31):C.cast(d,C.POINTER(C.c_char_p))[0]=s.dirb;return True
            if c==15:
                v=C.cast(d,C.POINTER(Var))[0]
                if cd and v.k==b'genesis_plus_gx_add_on':C.cast(d,C.POINTER(Var))[0].v=b'sega/mega cd';return True
                if v.k:C.cast(d,C.POINTER(Var))[0].v=None          # el nucleo no la borra entre preguntas
                return False
            if c==10:s.fmt=C.cast(d,C.POINTER(C.c_int))[0];return True
            if c==17:C.cast(d,C.POINTER(C.c_bool))[0]=False;return True
            return False
        def vid(p,w,h,pi):
            if p:s.im=(np.ctypeslib.as_array((C.c_uint8*(pi*h)).from_address(p)).copy().reshape(h,pi)[:,:w*2].view('<u2'))
        def ab(p,n):
            if s.guarda:s.au.append(np.ctypeslib.as_array((C.c_int16*(n*2)).from_address(p)).copy())
            return n
        def inp(p,d,i,b):
            for n,x in s.MAPA.items():
                if x==b:return int((n if p==0 else '2'+n) in s.k) if p<2 else 0
            return 0
        s.cb=[E(env),V(vid),A(lambda a,b:None),AB(ab),P(lambda:None),I(inp)]
        for n,c in zip(('environment','video_refresh','audio_sample','audio_sample_batch','input_poll','input_state'),s.cb):getattr(l,'retro_set_'+n)(c)
        l.retro_init();s.d=open(rom,'rb').read() if isinstance(rom,str) else bytes(rom);s.bf=C.create_string_buffer(s.d,len(s.d));tr=tempfile.NamedTemporaryFile(suffix='.md',delete=False);tr.write(s.d);tr.close();g=GI(tr.name.encode(),C.cast(s.bf,C.c_void_p),len(s.d),None)
        ok=l.retro_load_game(C.byref(g));os.unlink(tr.name);assert ok;l.retro_esp.restype=C.c_void_p;l.retro_esp_ini();a=lambda i,n,t='u1':np.ctypeslib.as_array((getattr(C,{'u1':'c_uint8','u4':'c_uint32','i4':'c_int32'}[t])*n).from_address(l.retro_esp(i)))
        s.vram=a(0,65536);s.cram=a(1,128);s.vsram=a(2,128);s.reg=a(3,32);s.dar=a(4,16,'u4');s.pc=a(5,1,'u4');s.anillo=a(6,4096,'u4');s.na=a(7,1,'u4');s.cic=a(8,0x100000,'u4');s.on=a(9,1,'i4');s.mal=a(10,192,'u4');s.nmal=a(11,1,'u4');s.cov=a(12,0x8000,'u4');s.vl=a(13,1024,'u4');s.nv=a(14,1,'u4');s.zram=a(15,8192);s.ram=a(16,65536);s.f=0
        if cd:a(23,1,'i4')[0]=1;s.prg=a(18,0x80000);s.wram=a(19,0x40000);s.spc=a(20,1,'u4')
        s.sim=pickle.load(open(sim,'rb')) if sim else {}
    def run(s,*k):s.k=set(k);s.l.retro_run();s.f+=1
    def b(s,a):return int(s.ram[(a&0xffff)^1])
    def w(s,a):return s.b(a)<<8|s.b(a+1)
    def L(s,a):return s.w(a)<<16|s.w(a+2)
    def pb(s,a,v):s.ram[(a&0xffff)^1]=v
    def pw(s,a,v):s.pb(a,v>>8);s.pb(a+1,v&255)
    def var(s,n):return s.w(0xffffb280+s.sim[n])
    def sub(s,x):return int(s.prg[x^1])<<8|int(s.prg[x+1^1])                # palabra de la PRG-RAM
    def rgb(s):
        x=s.im.astype('u4');return np.stack([(x>>11&31)*255//31,(x>>5&63)*255//63,(x&31)*255//31],-1).astype('u1')
    def png(s,p):
        from PIL import Image
        Image.fromarray(s.rgb()).save(p)
    def donde(s,n=12):
        q=int(s.na[0]);return [hex(int(s.anillo[(q-1-i)&4095])) for i in range(n)]
    def malos(s):return [tuple(hex(int(x)) for x in s.mal[i*3:i*3+3]) for i in range(int(s.nmal[0]))]
