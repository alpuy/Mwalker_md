; sub.s: programa del sub-CPU del Mega CD. Lo carga cd_ini (motor.s) en la PRG-RAM; no usa la BIOS para nada.
; Nivel 2 (lo da el procesador principal en cada refresco): sonido. Fuera de la interrupcion: lista de sprites (orden, prioridades, dibujos), cuando la Word RAM es suya
        include "mcd.i"
WR      equ $80000
W_NCO   equ WR+wNCO
W_SAT   equ WR+wSAT
W_LIS   equ WR+wLIS
W_COM   equ WR+wCOM
W_CUA   equ WR+wTCU
W_PIE   equ WR+wPIE
W_NOM   equ WR+wNOM
W_CRU   equ WR+wCRU
CUENTA  equ $1460               ; fichas de cada profundidad (74)
PILA    equ $1e00
T_SIG   equ $1000
R_V     equ $1100
R_CKEY  equ $1180
R_CINF  equ $1240
R_CSEL  equ $12a0
R_CTRO  equ $12e0
R_PIS   equ $1340
R_ULT   equ $13c0
TSPR    equ 800
NTRO    equ 92
NCOLA   equ 42
NENT    equ 40
NULT    equ 69
        rsreset
v_cuad  rs.w 1
v_pres  rs.w 1
v_pista rs.w 1
v_nsp   rs.w 1
v_ntx   rs.w 1
v_esc   rs.w 1
v_t1    rs.w 1
v_t2    rs.w 1
v_cdro  rs.w 1
v_clav  rs.l 1
v_llen  rs.b 1
v_apur  rs.b 1
v_ord   rs.w 1
v_rota  rs.w 1
v_foco  rs.w 1                  ; cuadros que lleva escondido el foco del baile, y sus piezas
v_fopz  rs.w 1
v_cred  rs.w 1                  ; cuadros que lleva escondido el rotulo de los creditos
v_marc  rs.w 1
v_jed   rs.w 1                  ; el jefe ya ha salido: los que vienen van detras
v_jex   rs.w 1                  ; esquina de sus piezas dentro del dibujo
v_jey   rs.w 1
v_jeh   rs.l 1                  ; huella de las casillas que hay hechas
v_masc  rs.w 1                  ; sprites que sobran para tapar con casillas
v_cua   rs.l 1                  ; datos del dibujo de esta ficha; los de la cupula del jefe que se vio, su linea, y si se esta repitiendo
v_cuk   rs.l 1
v_cul   rs.w 1
v_cuf   rs.w 1
v_wx    rs.w 2
v_wy    rs.w 2

        org $3000                       ; los vectores los pone cd_ini
        bra.w   inicio
        bra.w   malo
        bra.w   nivel2
malo:   move.b  #$ee,$ffff800f.w
        bra.s   malo
inicio: move.w  #$2700,sr
        lea     S_RAM.w,a0
        move.w  #(FM_ANI-S_RAM)/4-1,d0
.c:     clr.l   (a0)+
        dbra    d0,.c
        lea     PILA.w,sp
        lea     R_CTRO.w,a0
        moveq   #NTRO/4-1,d0
        moveq   #-1,d1
.t:     move.l  d1,(a0)+
        dbra    d0,.t
        move.b  #1,$ffff8003.w          ; Word RAM en un bloque de 256 K, para el principal
        lea     S_RAM.w,a5
        move.b  #$80,s_or(a5)
        bsr     pcm_ini
        bsr     libres
        lea     s_cola(a5),a2           ; el canal 6 de la FM deja de ser el DAC
        lea     ini_fm6(pc),a0
        moveq   #ini_f6f-ini_fm6-1,d0
.i:     move.b  (a0)+,(a2)+
        dbra    d0,.i
        bsr     vuelca_fm
        move.w  $ffff8010.w,R_V+v_ord.w
        move.b  $ffff8012.w,s_pal(a5)
        move.b  #4,$ffff8033.w
        move.b  #$a5,$ffff800f.w        ; en marcha
        move.w  #$2000,sr
bucle:  btst    #1,$ffff8003.w
        beq.s   bucle
        lea     WR,a0
        move.w  wNTX(a0),R_V+v_ntx.w
        move.w  wPRE(a0),R_V+v_pres.w
        move.w  wESC(a0),R_V+v_esc.w
        move.w  wCUA(a0),R_V+v_cuad.w
        move.w  wMAR(a0),R_V+v_marc.w
        move.l  wWX(a0),R_V+v_wx.w
        move.l  wWY(a0),R_V+v_wy.w
        bsr.s   ordena
        bsr     sprites
.s:     bset    #0,$ffff8003.w          ; se devuelve
        btst    #1,$ffff8003.w
        bne.s   .s
        bra.s   bucle
; fichas de 14 octetos: profundidad, numero, abajo, arriba, x.w, volteos.w, prioridad, -, cuadro.w, color, paleta.
; Pasan a las de 16 de la placa, y sus numeros a W_LIS+$630 por orden de profundidad
ordena: lea     W_CRU,a0
        move.w  wNCR+WR,d7
        lea     CUENTA.w,a2
        moveq   #18,d0
.a:     clr.l   (a2)+
        dbra    d0,.a
        lea     W_LIS,a3
        lea     CUENTA.w,a2
        movea.l a0,a1
        move.w  d7,d6
        beq.s   .o
.b:     moveq   #0,d0
        move.b  (a1)+,d0
        addq.b  #1,(a2,d0.w)
        moveq   #0,d0
        move.b  (a1)+,d0
        lsl.w   #4,d0
        lea     (a3,d0.w),a4
        move.l  (a1)+,(a4)+
        move.w  (a1)+,(a4)+
        addq.l  #3,a4
        move.b  (a1)+,(a4)+
        addq.l  #1,a1
        clr.w   (a4)+
        move.l  (a1)+,(a4)
        subi.w  #14,d6
        bhi.s   .b
.o:     moveq   #0,d1                   ; donde empieza cada profundidad
        moveq   #74,d0
.c:     move.b  (a2),d2
        move.b  d1,(a2)+
        add.b   d2,d1
        dbra    d0,.c
        lea     W_LIS+$630,a3
        st      (a3,d1.w)
        lea     CUENTA.w,a2
        move.w  d7,d6
        beq.s   .q
.d:     moveq   #0,d0
        move.b  (a0),d0
        moveq   #0,d1
        move.b  (a2,d0.w),d1
        addq.b  #1,(a2,d0.w)
        move.b  1(a0),(a3,d1.w)
        lea     14(a0),a0
        subi.w  #14,d6
        bhi.s   .d
.q:     rts
ini_fm6:dc.b    0,$2b,0, 0,$28,6, 2,$b6,$c0
ini_f6f:even

nivel2: movem.l d0-d7/a0-a6,-(sp)
        lea     S_RAM.w,a5
        move.w  $ffff8010.w,d0          ; orden nueva del juego: octeto alto, cuenta; bajo, la orden
        cmp.w   R_V+v_ord.w,d0
        beq.s   .n
        move.w  d0,R_V+v_ord.w
        move.b  d0,s_or(a5)
.n:     bsr     snd_sigue
        movem.l (sp)+,d0-d7/a0-a6
        rte

; d0.l origen, d1.w destino, d2.w palabras: a la cola de la Word RAM, que manda el principal en el retrazado
envia:  lsr.l   #1,d0
        swap    d2
        clr.w   d2
        lsl.l   #8,d2
        or.l    d2,d0
        swap    d1
        clr.w   d1
        swap    d1
        lsl.l   #2,d1
        lsr.w   #2,d1
        swap    d1
        ori.l   #$40000080,d1
        lea     WR,a5
        move.w  wQN(a5),d2
        addq.w  #1,wQN(a5)
        addq.w  #1,wNCO(a5)
        lsl.w   #4,d2
        adda.w  d2,a5
        lea     wCOLA(a5),a5
        move.l  #$8f029400,(a5)
        move.l  #$93009700,4(a5)
        move.l  #$96009500,8(a5)
        movep.l d0,5(a5)
        move.b  #2,1(a5)
        move.l  d1,12(a5)
        rts
        include "sprites.s"
        include "sonido.s"
        even
sub_fin:
