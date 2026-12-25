; sonido.s: secuenciador de la recreativa rehecho en 68000. Lee las secuencias, voces y envolventes originales (s_sec, sin tocar) con los mismos
; pasos de tiempo (129,5 por segundo) y las lleva a 5 canales FM y 3 voces de muestras mezcladas en el DAC (canal FM 6).
; El Z80 no toca nunca el bus de la ROM: saca una muestra por cada desborde del temporizador A y escribe en la FM lo que se le deja en cola.
; Registros en todo el secuenciador: a2 cola FM, a3 secuencia, a4 datos originales, a5 variables, a6 pista
; Con SUB=1 (Mega CD) lo ejecuta el otro 68000: 6 canales FM y las 8 voces de la placa en el chip RF5C164. Lo que cambia esta en pcmcd.s
        if SUB
S_RAM   equ $400
NCAN    equ 6
NVOZ    equ 8
        else
S_RAM   equ $ffff5800
NCAN    equ 5
NVOZ    equ 3
        endif
NPIS    equ 26                  ; pistas $E1-$FA de la placa
TPIS    equ 40
; pista
FL      equ 0                   ; 7 activa, 6 callada por un efecto, 5 ligada, 4 fin pendiente, 2 percusion, 1 deslizamiento
CA      equ 1                   ; 7 volumen que se desliza, 6 modo especial del canal 3
SEQ     equ 2
TR      equ 5
DU      equ 6
VO      equ 8
PE      equ 9
EN      equ 10
LP      equ 11
TH      equ 16
SL      equ 18
EP      equ 20
PP      equ 21
VS      equ 22
VF      equ 24
VZ      equ 25
DT      equ 26
RT      equ 30
PH      equ 32                  ; canal FM (0-4) o voz del DAC, -1 ninguno
PR      equ 33                  ; prioridad al repartir canales
VIVA    equ 34                  ; la pista tiene PH puesto alguna vez
UV      equ 35                  ; ultimo volumen llevado al canal (volumen + fundido), $80 = hay que mirarlo
UT      equ 36                  ; ultimo tono llevado al canal ($FFFF ninguno)
; canal FM
cPIS    equ 0                   ; pista que lo usa
cVOZ    equ 2
cVOL    equ 3
cON     equ 4
cREL    equ 5
cTMP    equ 6
cFRE    equ 8
TCAN    equ 10
; voz del DAC
vPTR    equ 0
vN      equ 4
vNIV    equ 6
vY      equ 8
vPIS    equ 10
vVOL    equ 12
vDES    equ 13
vSIG    equ 14                  ; siguiente ficha: si su nota es $FF la muestra sigue en otro sitio
TVOZ    equ 18
        rsreset
s_pis   rs.b NPIS*TPIS
s_can   rs.b NCAN*TCAN
s_voz   rs.b NVOZ*TVOZ
s_ac    rs.w 1
s_t     rs.w 1
s_or    rs.b 1                  ; orden en espera
s_fade  rs.b 1
s_pr1   rs.b 1
s_pr2   rs.b 1
s_modo  rs.b 1
s_hueco rs.b 1                  ; el DAC esta en marcha
s_ll    rs.w 1                  ; posicion de llenado del anillo
s_c1    rs.w 1                  ; compas: activo, mitad
s_c1n   rs.b 1
s_c1i   rs.b 1
s_c1t   rs.b 1
s_c1a   rs.b 1
s_c1p   rs.w 1
s_c2    rs.w 1
s_c2n   rs.b 1
s_c2i   rs.b 1
s_c2t   rs.b 1
s_c2a   rs.b 1
s_c2p   rs.w 1
s_pal   rs.w 1
s_z     rs.b 4                  ; bloques de silencio que faltan en el anillo de cada voz
s_cola  rs.b 716
s_modz  rs.b 1                  ; modo que ya tiene el Z80
s_libre rs.b 1
        if SUB
s_off   rs.b 1                  ; voces apagadas del RF5C164 (un bit por voz)
        endif
s_fin   rs.b 0
        if 1-SUB
; RAM del Z80
Z_PCM   equ $a01000             ; un anillo por voz: +0, +$500 y +$600. El Z80 los suma
Z_PUE   equ $a01100
Z_REG   equ $a01200
Z_VAL   equ $a01300
Z_POS   equ $a01400
Z_ESC   equ $a01401
Z_LEE   equ $a01402
Z_MODO  equ $a01403

bus     macro
        move.w  #$100,$a11100
.b\@:   btst    #0,$a11100
        bne.s   .b\@
        endm
suelta  macro
        move.w  #0,$a11100
        endm
lew     macro                   ; palabra al reves en \1(ax) -> \3
        move.b  \1+1(\2),\3
        lsl.w   #8,\3
        move.b  \1(\2),\3
        endm

z80:    dc.b    $f3,$31,$f0,$1f,$21,$00,$10,$11,$00,$40,$01,$00,$00     ; di / ld sp,1ff0 / ld hl,1000 / ld de,4000 / ld bc,0
z_l:    dc.b    $1a,$1f                 ; ld a,(de) / rra
        dc.b    $30,z_f-*-2             ; jr nc,z_f
z_1:    dc.b    $1a,$07
        dc.b    $38,z_1-*-2             ; ocupado
        dc.b    $3e,$2a,$12,$1c                 ; ld a,2a / ld (de),a / inc e
        dc.b    $7e,$26,$15,$86                 ; ld a,(hl) / ld h,15 / add a,(hl)
        dc.b    $ea
        dc.b    (z_c1-z80)&255,(z_c1-z80)>>8    ; jp pe: se pasa
z_r1:   dc.b    $26,$16,$86,$ea
        dc.b    (z_c2-z80)&255,(z_c2-z80)>>8
z_r2:   dc.b    $26,$10,$ee,$80,$12,$1d         ; ld h,10 / xor 80 / ld (de),a / dec e
        dc.b    $04,$78,$32,$00,$14,$07,$6f     ; inc b / (1400)=b / rlca / ld l,a: la muestra n esta en la direccion 2n (+1 desde la 128)
z_2:    dc.b    $1a,$07
        dc.b    $38,z_2-*-2
        dc.b    $3e,$27,$12,$1c,$3a,$03,$14,$12,$1d                     ; rearma el temporizador
z_f:    dc.b    $3a,$01,$14,$b9         ; ld a,(1401) / cp c
        dc.b    $28,z_l-*-2
z_3:    dc.b    $1a,$07
        dc.b    $38,z_3-*-2
        dc.b    $e5,$69,$26,$11,$5e,$24,$7e,$12,$1c,$24,$7e,$12,$1e,$00,$e1,$0c,$79,$32,$02,$14
        dc.b    $18,z_l-*-2
z_c1:   dc.b    $17,$3f,$3e,$7f,$ce,$00         ; rla / ccf / ld a,7f / adc a,0
        dc.b    $18,z_r1-*-2
z_c2:   dc.b    $17,$3f,$3e,$7f,$ce,$00
        dc.b    $18,z_r2-*-2
z_fin:  even

snd_ini:movem.l d0-d1/a0-a1/a5,-(sp)
        move.w  #$100,$a11100           ; el reinicio borra tambien la FM: va antes de tocarla
        move.w  #0,$a11200
        moveq   #40,d0
.g:     dbra    d0,.g
        move.w  #$100,$a11200
        bus
        lea     z80(pc),a0
        lea     $a00000,a1
        moveq   #z_fin-z80-1,d0
.c:     move.b  (a0)+,(a1)+
        dbra    d0,.c
        lea     Z_PCM,a1
        move.w  #$6ff,d0
.d:     clr.b   (a1)+
        dbra    d0,.d
        move.b  #$15,Z_MODO
        lea     ini_fm(pc),a0
.e:     move.b  (a0)+,d0
        beq.s   .f
        bsr.s   .esp
        move.b  d0,$a04000
        nop
        nop
        move.b  (a0)+,$a04001
        bra.s   .e
.esp:   tst.b   $a04000
        bmi.s   .esp
        rts
.f:     lea     S_RAM,a5
        btst    #6,$a10001
        sne     s_pal(a5)
        suelta
        bsr     libres
        movem.l (sp)+,d0-d1/a0-a1/a5
snd_para:rts
ini_fm: dc.b    $22,0,$24,254,$25,2,$27,$15,$2b,$80,$28,0,$28,1,$28,2,$28,4,$28,5,$28,6,$b4,$c0,0
        even
        endif
libres: movem.l d0/a0,-(sp)
        lea     s_can(a5),a0
        moveq   #NCAN-1,d0
.a:     move.w  #-1,cPIS(a0)
        st      cVOZ(a0)
        st      cVOL(a0)
        clr.w   cFRE(a0)
        clr.b   cON(a0)
        st      cREL(a0)
        lea     TCAN(a0),a0
        dbra    d0,.a
        movem.l (sp)+,d0/a0
        rts

; d0 = orden del juego
snd_orden:
        move.l  a5,-(sp)
        lea     S_RAM,a5
        move.b  d0,s_or(a5)
        move.l  (sp)+,a5
        rts

; una vez por cuadro
snd_sigue:
        lea     S_RAM,a5
        lea     s_sec,a4
        moveq   #2,d5
        move.w  #10559,d0
        tst.b   s_pal(a5)
        beq.s   .n
        move.w  #39688,d0
.n:     add.w   d0,s_ac(a5)
        bcc.s   .m
        addq.w  #1,d5
.m:     subq.w  #1,d5
.t:     move.w  d5,-(sp)
        bsr.s   tic
        bsr     vuelca_fm
        move.w  (sp)+,d5
        dbra    d5,.t
        bsr     mezcla
        if 1-SUB
        lea     VDPC,a5
        endif
        rts

tic:    lea     s_cola(a5),a2
        addq.w  #1,s_t(a5)
        bsr     ordenes
        ; los efectos callan a su pista de musica
        lea     s_pis+12*TPIS(a5),a0            ; $ED
        lea     s_pis+6*TPIS(a5),a1             ; $E7
        bclr    #6,0(a1)
        tst.b   0(a0)
        bpl.s   .m0
        bset    #6,0(a1)
.m0:
        bclr    #6,40(a1)
        tst.b   40(a0)
        bpl.s   .m1
        bset    #6,40(a1)
.m1:
        bclr    #6,80(a1)
        tst.b   80(a0)
        bpl.s   .m2
        bset    #6,80(a1)
.m2:
        bclr    #6,120(a1)
        tst.b   120(a0)
        bpl.s   .m3
        bset    #6,120(a1)
.m3:
        bclr    #6,160(a1)
        tst.b   160(a0)
        bpl.s   .m4
        bset    #6,160(a1)
.m4:
        bclr    #6,200(a1)
        tst.b   200(a0)
        bpl.s   .m5
        bset    #6,200(a1)
.m5:
        lea     s_pis(a5),a6
        moveq   #17,d7
.f:     tst.b   (a6)
        bmi.s   .viva
.f1:    lea     TPIS(a6),a6
        dbra    d7,.f
        bra.s   .fp
        ; casi siempre la nota sigue igual: ni envolvente, ni deslizamientos, ni volumen nuevo
.viva:  moveq   #2,d0
        cmp.b   DU(a6),d0
        bcc.s   .ent
        tst.b   CA(a6)
        bmi.s   .ent
        tst.b   EN(a6)
        bne.s   .ent
        btst    #1,(a6)
        bne.s   .ent
        moveq   #$7f,d3
        and.b   VO(a6),d3
        cmpi.b  #10,PR(a6)
        bcc.s   .vo
        add.b   s_fade(a5),d3
.vo:    cmp.b   UV(a6),d3
        bne.s   .ent
        subq.b  #1,DU(a6)
        lea     TPIS(a6),a6
        dbra    d7,.f
        bra.s   .fp
.ent:   lea     s_cola+716-140(a5),a0
        cmpa.l  a0,a2
        bcs.s   .cab
        bsr     vuelca_fm
        lea     s_cola(a5),a2
.cab:   bsr     fm
        bra.s   .f1
.fp:
        moveq   #7,d7
.p:     tst.b   (a6)
        bmi.s   .p2
.p1:    lea     TPIS(a6),a6
        dbra    d7,.p
        bra.s   .com
.p2:    bsr     pcm
        bra.s   .p1
.com:
        ; compas
        tst.b   s_c1(a5)
        beq.s   .c2
        lea     s_c1(a5),a0
        bsr.s   compas
        bmi.s   .c2
        beq.s   .v
        move.b  #0,1(a0)
        tst.b   d2
        beq.s   .v
        moveq   #-$40,d1                        ; $C0
        tst.b   d3
        bne.s   .v
        st      1(a0)
        moveq   #-$80,d1                        ; $80
.v:     move.b  d1,5(a0)
        move.b  #1,4(a0)
        tst.b   s_c2(a5)
        bne.s   .c2
        bsr.s   mensaje
.c2:    tst.b   s_c2(a5)
        beq.s   .z
        lea     s_c2(a5),a0
        bsr.s   compas
        bmi.s   .z
        beq.s   .w
        move.b  #1,s_c1+1(a5)                   ; como el original: a partir de la segunda vuelta no avisa del principio
        move.b  #$80,s_c1a(a5)
        move.b  #1,s_c1t(a5)
        rts
.w:     move.b  d1,5(a0)
        move.b  #1,4(a0)
        bra.s   mensaje
.z:     rts
; a0 compas: n<0 nada; z avanza con d1 = mensaje; nz vuelta (d3 = mitad en curso)
compas: moveq   #0,d0
        move.w  6(a0),d0
        moveq   #0,d1
        move.b  3(a0),d1
        add.w   d1,d0
        move.b  (a4,d0.l),d0
        subq.b  #1,d0
        cmp.b   4(a0),d0
        bcs.s   .a
        addq.b  #1,4(a0)
        moveq   #-1,d0
        rts
.a:     addq.b  #1,d1
        move.b  1(a0),d3
        moveq   #1,d2
        cmp.b   2(a0),d1
        bhi.s   .b
        move.b  d1,3(a0)
        move.b  5(a0),d1
        not.b   d1
        andi.w  #1,d1
        moveq   #0,d0
        rts
.b:     clr.b   3(a0)
        moveq   #1,d0
        rts
; d1.b = lo que el Z80 de la placa contaba al otro procesador, y lo que este dejaba al juego
mensaje:
        if SUB
        bra     avisa                   ; los cuenta el procesador principal (cd_sonido)
        endif
        if 1-SUB
msj:    move.b  d1,$ffffedfc.w
        clr.b   $ffffedfd.w
        tst.b   d1
        bmi.s   .a
        move.w  $ffffe122.w,d0
        addq.w  #1,d0
        cmpi.w  #48,d0
        bcs.s   .c
        moveq   #0,d0
.c:     move.w  d0,$ffffe122.w
        rts
.a:     moveq   #0,d0
        cmpi.b  #$80,d1
        bne.s   .b
        moveq   #24,d0
.b:     move.w  d0,$ffffe122.w
        rts
        endif

; ---------------------------------------------------------------- ordenes
ordenes:moveq   #0,d0
        move.b  s_or(a5),d0
        move.b  #$80,s_or(a5)
        cmpi.b  #$80,d0
        beq.s   .r
        tst.b   d0
        beq     calla
        bmi.s   .m
        subi.b  #$10,d0
        bcs.s   .r
        cmpi.b  #$40,d0
        bcc.s   .r
        move.b  d0,s_fade(a5)
.r:     rts
.m:     andi.w  #$7f,d0
        lea     $8db(a4),a0
        move.b  (a0,d0.w),d1                    ; prioridad
        bclr    #7,d1
        beq.s   .g2
        tst.b   d1
        beq.s   .ok
        cmp.b   s_pr1(a5),d1
        bcs.s   .r
        move.b  d1,s_pr1(a5)
        bra.s   .ok
.g2:    tst.b   d1
        beq.s   .ok
        cmp.b   s_pr2(a5),d1
        bcs.s   .r
        move.b  d1,s_pr2(a5)
.ok:    add.w   d0,d0
        lea     $95b(a4),a0
        adda.w  d0,a0
        lew     0,a0,d1
        lea     $100(a0),a0
        lew     0,a0,d2
        andi.l  #$ffff,d1
        cmpi.w  #$b91,d2
        beq.s   .r
        cmpi.w  #$b5b,d2
        bne.s   .c
        bsr     calla
        clr.b   s_fade(a5)
.c:     lea     (a4,d1.l),a0
; a0 = cabecera: pistas que toca
carga:  movem.l d3-d4/a1,-(sp)
        moveq   #0,d3
        move.b  (a0)+,d3
        bra.s   .s
.l:     addq.l  #1,a0
        moveq   #0,d4
        move.b  (a0)+,d4
        subi.b  #$e1,d4
        move.b  t_prio(pc,d4.w),d0
        mulu    #TPIS,d4
        lea     s_pis(a5),a1
        adda.w  d4,a1
        move.b  d0,PR(a1)
        move.b  (a0)+,(a1)
        move.b  (a0)+,CA(a1)
        andi.b  #$bf,CA(a1)
        move.b  (a0)+,SEQ+1(a1)
        move.b  (a0)+,SEQ(a1)
        move.b  (a0)+,4(a1)
        move.b  (a0)+,TR(a1)
        move.b  #2,DU(a1)
        clr.b   7(a1)
        clr.l   VO(a1)
        clr.l   VO+4(a1)
        tst.b   VIVA(a1)
        bne.s   .s
        st      VIVA(a1)
        st      PH(a1)
.s:     dbra    d3,.l
        movem.l (sp)+,d3-d4/a1
        rts
t_prio: dc.b    5,4,4,3,3,6,2,2,7,2,2,8,12,10,9,12,10,9, 1,1,1,2,2,3,3,3
        even
calla:  movem.l d0-d2/a0/a6,-(sp)
        lea     s_pis(a5),a0
        move.w  #NPIS*TPIS/4-1,d0
.a:     clr.l   (a0)+
        dbra    d0,.a
        lea     s_voz(a5),a0
        moveq   #NVOZ-1,d0
.v:     clr.w   vN(a0)
        if SUB
        clr.b   vFIN(a0)
        endif
        lea     TVOZ(a0),a0
        dbra    d0,.v
        if SUB
        bsr     todas_off
        endif
        clr.w   s_pr1(a5)
        clr.b   s_c1(a5)
        clr.b   s_c2(a5)
        moveq   #NCAN-1,d0
.c:     move.w  d0,d2
        bsr     tecla0
        bsr     corta1
        dbra    d0,.c
        bsr     libres
        movem.l (sp)+,d0-d2/a0/a6
        rts

; ---------------------------------------------------------------- escritura de la FM
; d2 = canal (0-4), d1 = registro del canal 1, d0 = valor
wfm:    cmpi.w  #3,d2
        bcc.s   .b
        clr.b   (a2)+
        add.b   d2,d1
        move.b  d1,(a2)+
        move.b  d0,(a2)+
        sub.b   d2,d1
        rts
.b:     move.b  #2,(a2)+
        add.b   d2,d1
        subq.b  #3,d1
        move.b  d1,(a2)+
        move.b  d0,(a2)+
        addq.b  #3,d1
        sub.b   d2,d1
        rts
tecla0: move.l  d0,-(sp)                ; suelta la tecla del canal d2
        moveq   #0,d0
        bra.s   tec
tecla1: move.l  d0,-(sp)
        moveq   #-$10,d0
tec:    or.b    d2,d0
        cmpi.b  #3,d2
        bcs.s   .a
        addq.b  #1,d0
.a:     clr.b   (a2)+
        move.b  #$28,(a2)+
        move.b  d0,(a2)+
        move.l  (sp)+,d0
        rts
corta1: movem.l d0/d1,-(sp)
        moveq   #-5,d0
        moveq   #-$80,d1
        bsr     wfm
        moveq   #-$7c,d1
        bsr     wfm
        moveq   #-$78,d1
        bsr     wfm
        moveq   #-$74,d1
        bsr     wfm
        movem.l (sp)+,d0/d1
        rts
        if 1-SUB
; a la RAM del Z80 de 8 en 8 para no parar el DAC
vuelca_fm:
        lea     s_cola(a5),a0
        moveq   #0,d0
        move.b  s_modo(a5),d2
        ori.b   #$15,d2
        cmpa.l  a0,a2
        bne.s   .hay
        cmp.b   s_modz(a5),d2
        beq     .nada
.hay:   move.b  d2,s_modz(a5)
        movem.l a3/a6,-(sp)
        bus
        move.b  Z_ESC,d0
        move.b  d2,Z_MODO
.l:     cmpa.l  a0,a2
        beq.s   .fin
        move.b  Z_LEE,d2                ; sitio: 255-(esc-lee)
        sub.b   d0,d2
        subq.b  #1,d2
        cmpi.b  #8,d2
        bcs.s   .esp
        lea     Z_PUE,a1
        adda.w  d0,a1
        lea     Z_REG-Z_PUE(a1),a3
        lea     Z_VAL-Z_PUE(a1),a6
        moveq   #7,d2
        cmpi.w  #248,d0
        bls.s   .w
        move.w  #255,d2                 ; el anillo da la vuelta: hasta el borde
        sub.w   d0,d2
.w:     move.b  (a0)+,(a1)+
        move.b  (a0)+,(a3)+
        move.b  (a0)+,(a6)+
        addq.b  #1,d0
        cmpa.l  a0,a2
        dbeq    d2,.w
        move.b  d0,Z_ESC
        cmpa.l  a0,a2
        beq.s   .fin
.esp:   suelta
        moveq   #12,d2
.d:     dbra    d2,.d
        bus
        bra.s   .l
.fin:   suelta
        movem.l (sp)+,a3/a6
.nada:  lea     s_cola(a5),a2
        rts

        endif
; ---------------------------------------------------------------- pista FM
fm:     subq.b  #1,DU(a6)
        beq.s   .ev
        cmpi.b  #1,DU(a6)
        beq     manda
        move.b  VO(a6),d3
        andi.b  #$7f,d3
        cmpi.b  #10,PR(a6)
        bcc.s   .v1
        add.b   s_fade(a5),d3
.v1:    cmp.b   UV(a6),d3
        beq     cola
        bsr     p_vol
        bra     cola
.ev:    btst    #4,(a6)
        beq.s   .n
        bsr     manda
        tst.b   (a6)
        bpl     .r
        bclr    #4,(a6)
.n:     bsr     dseq
        moveq   #0,d0
        move.b  (a3)+,d0
        btst    #1,(a6)
        beq.s   .d
        move.b  (a3)+,SL+1(a6)
        move.b  (a3)+,SL(a6)
.d:     move.b  (a3)+,d1
        cmpi.b  #1,d1
        bne.s   .e
        bset    #4,(a6)
.e:     move.b  d1,DU(a6)
        bsr     gseq
        btst    #2,(a6)
        bne.s   .per
        tst.b   d0
        beq     cola
        subq.b  #1,d0
        add.b   TR(a6),d0
        move.b  d0,TH(a6)
        clr.b   TH+1(a6)
        bsr     reparte
        move.w  TH(a6),d0
        bsr     p_tono
        bclr    #3,(a6)
        bsr     p_voz
        tst.b   d6                      ; canal recien quitado a otro: hay que pulsar aunque vaya ligada
        bne.s   .k
        btst    #5,(a6)
        bne     cola
.k:     bsr     micanal
        bmi.s   .k1
        bsr     tecla1
        st      cON(a0)
.k1:    clr.w   EP(a6)
        bra     cola
.per:   andi.w  #$1f,d0
        beq.s   .r
        add.w   d0,d0
        lea     $3ab(a4),a0
        adda.w  d0,a0
        lew     0,a0,d1
        andi.l  #$ffff,d1
        lea     (a4,d1.l),a0
        bra     carga
.r:     rts
; secuencia
dseq:   moveq   #0,d0
        move.w  SEQ(a6),d0
        lea     (a4,d0.l),a3
        rts
gseq:   move.l  a3,d1
        sub.l   a4,d1
        move.w  d1,SEQ(a6)
        rts
; d2 = canal, a0 = su ficha; negativo si la pista no tiene o esta callada
micanal:btst    #6,(a6)
        bne.s   .no
        moveq   #0,d2
        move.b  PH(a6),d2
        bmi.s   .no
        move.w  d2,d1
        add.w   d1,d1
        add.w   d1,d1
        add.w   d2,d1
        add.w   d1,d1
        lea     s_can(a5),a0
        adda.w  d1,a0
        tst.b   PH(a6)
        rts
.no:    moveq   #-1,d2
        rts

; busca canal para una nota; d6 = 1 si lo acaba de conseguir
reparte:moveq   #0,d6
        btst    #6,(a6)
        bne     .r
        move.w  a6,d4                   ; la pista se reconoce por su direccion
        btst    #6,CA(a6)
        beq.s   .a
        cmpi.b  #2,PH(a6)
        beq     .ya
        moveq   #2,d2
        lea     s_can+2*TCAN(a5),a0
        bsr     .puede
        bcs     .nada
        bra     .toma
.a:     tst.b   PH(a6)
        bpl     .ya
        moveq   #-1,d3                  ; mejor nota
        moveq   #-1,d5
        moveq   #0,d2
        lea     s_can(a5),a0
.l:     moveq   #0,d0
        tst.b   cON(a0)
        beq.s   .lib
        bsr     .puede
        bcs.s   .s
        move.b  d1,d0
        ori.w   #$40,d0
        lsl.w   #8,d0
        bra.s   .t
.lib:   move.w  s_t(a5),d0
        sub.w   cTMP(a0),d0
        cmpi.w  #$fff,d0
        bls.s   .l1
        move.w  #$fff,d0
.l1:    neg.w   d0
        addi.w  #$1000,d0
        cmpi.w  #2,d2                   ; el canal 3 se deja para la percusion si hay otro
        bne.s   .t
        addi.w  #$1000,d0
.t:     cmp.w   d3,d0
        bcc.s   .s
        move.w  d0,d3
        move.w  d2,d5
.s:     lea     TCAN(a0),a0
        addq.w  #1,d2
        cmpi.w  #NCAN,d2
        bne.s   .l
        move.w  d5,d2
        bmi.s   .nada
.toma:  bsr     micanal2
        move.w  cPIS(a0),d0
        cmpi.w  #-1,d0
        beq.s   .t1
        bsr     pista
        st      PH(a1)
.t1:    move.w  d4,cPIS(a0)
        move.b  d2,PH(a6)
        tst.b   cON(a0)
        beq.s   .t2
        bsr     tecla0
        bsr     corta1
        st      cREL(a0)
        clr.b   cON(a0)
.t2:    clr.w   cFRE(a0)
        move.w  #-1,UT(a6)
        moveq   #1,d6
.r:     rts
.ya:    move.b  PH(a6),d2
        ext.w   d2
        bsr     micanal2
        tst.b   cON(a0)
        bne.s   .r
        moveq   #1,d6
        rts
.nada:  st      PH(a6)
        rts
.puede: moveq   #0,d1                   ; c si el dueno del canal a0 manda mas; d1 = su prioridad
        tst.b   cON(a0)
        beq.s   .p1
        move.w  cPIS(a0),d0
        bsr.s   pista
        moveq   #0,d1
        move.b  PR(a1),d1
        cmp.b   PR(a6),d1
        bhi.s   .p2
.p1:    andi    #$fe,ccr
        rts
.p2:    ori     #1,ccr
        rts
pista:  move.l  a5,d1                   ; d0 = parte baja de la direccion de una pista -> a1
        move.w  d0,d1
        movea.l d1,a1
        rts
micanal2:move.w d2,d1
        mulu    #TCAN,d1
        lea     s_can(a5),a0
        adda.w  d1,a0
        rts

; d0.w = tono (nota.fraccion)
p_tono: cmp.w   UT(a6),d0
        bne.s   .cam
        rts
.cam:   movem.l d0-d4/a0,-(sp)
        move.w  d0,d3
        bsr     micanal
        bmi.s   .r
        move.w  d3,UT(a6)
        btst    #6,CA(a6)
        bne.s   .esp
        cmpi.w  #2,d2
        bne.s   .no3
        clr.b   s_modo(a5)
.no3:   bsr.s   .fre
        cmp.w   cFRE(a0),d3
        beq.s   .r
        move.w  d3,cFRE(a0)
        moveq   #-$5c,d1                ; $A4
        bsr.s   .par
.r:     movem.l (sp)+,d0-d4/a0
        rts
.par:   move.w  d3,d0
        lsr.w   #8,d0
        bsr     wfm
        subq.b  #4,d1
        move.b  d3,d0
        bra     wfm
.esp:   move.w  #-1,UT(a6)
        move.b  #$40,s_modo(a5)
        clr.w   cFRE(a0)
        move.w  d3,d4
        moveq   #-$53,d1                ; $AD con canal 0
        moveq   #0,d2
        move.b  DT(a6),d0
        bsr.s   .det
        moveq   #-$54,d1
        move.b  DT+2(a6),d0
        bsr.s   .det
        moveq   #-$52,d1
        move.b  DT+1(a6),d0
        bsr.s   .det
        moveq   #-$5a,d1
        move.b  DT+3(a6),d0
        bsr.s   .det
        bra.s   .r
.det:   andi.w  #3,d0
        add.w   d0,d0
        move.w  t_det(pc,d0.w),d3
        add.w   d4,d3
        bsr.s   .fre
        bra.s   .par
.fre:   cmpi.w  #$5fff,d3
        bls.s   .f1
        move.w  #$5fff,d3
.f1:    lsr.w   #3,d3
        add.w   d3,d3
        move.l  a0,-(sp)
        lea     d_tonos,a0
        move.w  (a0,d3.w),d3
        move.l  (sp)+,a0
        rts
t_det:  dc.w    0,$600,$7cf,$980

; volumen: d3 = el de la pista mas el fundido si es musica
volumen:moveq   #0,d3
        move.b  VO(a6),d3
        andi.b  #$7f,d3
        cmpi.b  #10,PR(a6)
        bcc.s   .r
        add.b   s_fade(a5),d3
.r:     rts
p_vol:  bsr.s   volumen
        cmp.b   UV(a6),d3
        beq.s   .q
        bsr     micanal
        bmi.s   .q
        bsr.s   volumen
        move.b  d3,UV(a6)
        cmp.b   cVOL(a0),d3
        bne.s   .p
.q:     rts
.p:
        move.b  d3,cVOL(a0)
        bsr.s   dvoz
        addq.l  #4,a1
niveles:moveq   #$40,d1
        moveq   #3,d4
.l:     moveq   #0,d0
        move.b  (a1)+,d0
        bmi.s   .d
        add.w   d3,d0
        cmpi.w  #$7f,d0
        bls.s   .d
        moveq   #$7f,d0
.d:     andi.b  #$7f,d0
        bsr     wfm
        addq.b  #4,d1
        dbra    d4,.l
        rts
.r:     rts
dvoz:   moveq   #0,d0
        move.b  VZ(a6),d0
        add.w   d0,d0
        lea     $1a4b(a4),a1
        adda.w  d0,a1
        lew     0,a1,d0
        andi.l  #$ffff,d0
        lea     (a4,d0.l),a1
        rts
; deja la voz de la pista en su canal
p_voz:  move.b  #$ff,UV(a6)
        bsr     micanal
        bmi.s   niveles.r
        move.b  VZ(a6),d0
        cmp.b   cVOZ(a0),d0
        beq.s   .ya
        move.b  d0,cVOZ(a0)
        clr.b   cREL(a0)
        bsr     volumen
        move.b  d3,cVOL(a0)
        bsr.s   dvoz
        moveq   #$30,d1
        moveq   #3,d4
        bsr.s   .ser
        bsr.s   niveles
        moveq   #$50,d1
        moveq   #19,d4
        bsr.s   .ser
        moveq   #-$50,d1
        moveq   #1,d4
.ser:   move.b  (a1)+,d0
        bsr     wfm
        addq.b  #4,d1
        dbra    d4,.ser
        rts
.ya:    tst.b   cREL(a0)
        beq     p_vol
        clr.b   cREL(a0)
        bsr.s   dvoz
        lea     24(a1),a1               ; 4 + 4 + 16: los registros $80
        moveq   #-$80,d1
        moveq   #3,d4
        bsr.s   .ser
        bra     p_vol

suelta_t:                               ; la pista suelta su nota
        bsr     micanal
        bmi.s   .r
        bsr     tecla0
        clr.b   cON(a0)
        move.w  s_t(a5),cTMP(a0)
.r:     rts
corta:  bsr     micanal
        bmi.s   .r
        st      cREL(a0)
        bra     corta1
.r:     rts

; lo que corre en todos los pasos
cola:   btst    #7,CA(a6)
        beq.s   .a
        move.b  VO(a6),d0
        lsl.w   #8,d0
        move.b  VF(a6),d0
        add.w   VS(a6),d0
        bmi.s   .a
        move.b  d0,VF(a6)
        lsr.w   #8,d0
        move.b  d0,VO(a6)
        bsr     p_vol
.a:     moveq   #0,d0
        move.b  EN(a6),d0
        bne.s   .env
        btst    #1,(a6)
        beq.s   .r
        move.w  TH(a6),d0
        add.w   SL(a6),d0
        move.w  d0,TH(a6)
        bra     p_tono
.r:     rts
.env:   add.w   d0,d0
        lea     $1da3(a4),a0
        adda.w  d0,a0
        lew     0,a0,d2
        moveq   #EP,d1
        bsr.s   envol
        addq.b  #1,EP(a6)
        ext.w   d0
        lsl.w   #3,d0
        btst    #1,(a6)
        beq.s   .n
        move.w  SL(a6),d1
        add.w   d1,TH(a6)
.n:     add.w   TH(a6),d0
        bra     p_tono
; d2 = envolvente, d1 = indice de su contador en la pista -> d0
envol:  andi.l  #$ffff,d2
        lea     (a4,d2.l),a0
.l:     moveq   #0,d3
        move.b  (a6,d1.w),d3
        move.b  (a0,d3.w),d0
        cmpi.b  #$7f,d0
        bcs.s   .r
        beq.s   .cero
        cmpi.b  #$81,d0
        beq.s   .salta
        bhi.s   .r
        subq.b  #1,(a6,d1.w)
        bra.s   .l
.cero:  clr.b   (a6,d1.w)
        bra.s   .l
.salta: lea     1(a0,d3.w),a1
        lew     0,a1,d0
        sub.w   d2,d0
        move.b  d0,(a6,d1.w)
        bra.s   .l
.r:     rts

; ---------------------------------------------------------------- mandatos
manda:  bsr     dseq
.l:     moveq   #0,d0
        move.b  (a3)+,d0
        subi.b  #$e0,d0
        bcs.s   .nota
        add.w   d0,d0
        lea     t_fm(pc),a0
        move.w  (a0,d0.w),d0
        jsr     (a0,d0.w)
        bra.s   .l
.nota:  subq.l  #1,a3
        bsr     gseq
        btst    #5,(a6)
        bne.s   .r
        bsr     suelta_t
        tst.b   (a3)
        beq     corta
.r:     rts
t_fm:   dc.w    m_0-t_fm,m_lfo-t_fm,m_vol-t_fm,m_sig-t_fm,m_fin4-t_fm,m_lfo0-t_fm,m_pe-t_fm,m_en-t_fm
        dc.w    m_lla-t_fm,m_vue-t_fm,m_ir-t_fm,m_tr-t_fm,m_buc-t_fm,m_des-t_fm,m_des0-t_fm,m_pe-t_fm
        dc.w    m_pe-t_fm,m_voz-t_fm,m_per-t_fm,m_per0-t_fm,m_lig-t_fm,m_vsl-t_fm,m_esp-t_fm,m_esp0-t_fm
        dc.w    m_com-t_fm,m_fin-t_fm,m_finA-t_fm,m_ord-t_fm,m_pe-t_fm,m_finD-t_fm,m_pe-t_fm,m_pe-t_fm
m_lfo:  move.b  (a3)+,d0
        ori.b   #8,d0
        bra.s   m_lf
m_lfo0: moveq   #0,d0
m_lf:   btst    #6,(a6)
        bne.s   m_0
        clr.b   (a2)+
        move.b  #$22,(a2)+
        move.b  d0,(a2)+
m_0:    rts
m_vol:  move.b  (a3)+,VO(a6)
        bclr    #7,CA(a6)
        rts
m_sig:  move.b  (a3)+,d0                ; prolonga la nota
        addq.b  #1,d0
        move.b  d0,DU(a6)
        bsr     gseq
        addq.l  #4,sp
        btst    #4,(a6)
        beq     cola
        rts
m_pe:   move.b  (a3)+,PE(a6)
        rts
m_en:   move.b  (a3)+,EN(a6)
        rts
m_lla:  lew     0,a3,d0
        addq.l  #2,a3
        bsr     gseq
        move.w  d1,RT(a6)
        andi.l  #$ffff,d0
        lea     (a4,d0.l),a3
        rts
m_vue:  moveq   #0,d0
        move.w  RT(a6),d0
        lea     (a4,d0.l),a3
        rts
m_ir:   lew     0,a3,d0
        andi.l  #$ffff,d0
        lea     (a4,d0.l),a3
        rts
m_tr:   move.b  (a3)+,d0
        add.b   d0,TR(a6)
        rts
m_buc:  moveq   #0,d0
        move.b  (a3)+,d0
        lea     LP(a6,d0.w),a0
        tst.b   (a0)
        bne.s   .a
        move.b  (a3),(a0)
.a:     addq.l  #1,a3
        subq.b  #1,(a0)
        bne.s   m_ir
        addq.l  #2,a3
        rts
m_des:  bset    #1,(a6)
        rts
m_des0: andi.b  #$dd,(a6)
        rts
m_voz:  move.b  (a3)+,VZ(a6)
        bset    #3,(a6)
        rts
m_per:  bset    #2,(a6)
        rts
m_per0: bclr    #2,(a6)                 ; y calla la pista de percusion que cuelga de esta
        move.l  a6,-(sp)
        lea     6*TPIS(a6),a6
        bsr     suelta_t
        bclr    #7,(a6)
        bclr    #6,CA(a6)
        move.l  (sp)+,a6
        rts
m_lig:  bset    #5,(a6)
        rts
m_vsl:  move.b  (a3)+,VO(a6)
        move.b  (a3)+,VS+1(a6)
        move.b  (a3)+,VS(a6)
        clr.b   VF(a6)
        bset    #7,CA(a6)
        rts
m_esp:  bset    #6,CA(a6)
        move.w  #-1,UT(a6)
        move.b  (a3)+,DT(a6)
        move.b  (a3)+,DT+1(a6)
        move.b  (a3)+,DT+2(a6)
        move.b  (a3)+,DT+3(a6)
        rts
m_esp0: bclr    #6,CA(a6)
        rts
m_ord:  move.b  (a3)+,s_or(a5)
        rts
; compas: n, n duraciones
m_com:  lea     s_c1(a5),a0
        moveq   #-$40,d1
        bra.s   m_cc
m_com2: lea     s_c2(a5),a0
        moveq   #-$30,d1
m_cc:   moveq   #0,d0
        move.b  (a3)+,d0
        st      (a0)
        clr.b   1(a0)
        subq.b  #1,d0
        move.b  d0,2(a0)
        clr.b   3(a0)
        move.b  #1,4(a0)
        move.b  d1,5(a0)
        movem.l d0-d1,-(sp)
        bsr     gseq
        move.w  d1,6(a0)
        movem.l (sp)+,d0-d1
        lea     1(a3,d0.w),a3
        bra     mensaje
m_fin4: clr.b   s_c1(a5)
m_finD: clr.b   s_c2(a5)
m_finA: clr.b   s_pr2(a5)
m_fin:  addq.l  #4,sp
        bclr    #7,(a6)
        bclr    #6,CA(a6)
        bsr     corta
        bra     suelta_t

; ---------------------------------------------------------------- pista de muestras
pcm:    subq.b  #1,DU(a6)
        bne.s   .sig
        bsr     dseq
.l:     moveq   #0,d0
        move.b  (a3)+,d0
        cmpi.b  #$e0,d0
        bcs.s   .nota
        subi.b  #$e0,d0
        add.w   d0,d0
        lea     t_pcm(pc),a0
        move.w  (a0,d0.w),d0
        jsr     (a0,d0.w)
        bra.s   .l
.nota:  move.b  d0,TH(a6)
        move.b  (a3)+,DU(a6)
        bsr     gseq
        clr.w   EP(a6)
        bsr     vozoff
        tst.b   TH(a6)
        beq.s   .r
        bra     toca
.sig:   tst.b   TH(a6)
        beq.s   .r
        moveq   #0,d0
        move.b  PE(a6),d0
        beq.s   .r
        add.w   d0,d0
        lea     $2064(a4),a0
        adda.w  d0,a0
        lew     0,a0,d2
        moveq   #PP,d1
        bsr     envol
        addq.b  #1,PP(a6)
        andi.w  #$1f,d0
        lsl.w   #3,d0
        addq.w  #7,d0
        moveq   #0,d1
        move.b  VO(a6),d1
        not.b   d1
        sub.w   d1,d0
        bcc.s   .p
        moveq   #0,d0
.p:     bsr     mivoz
        bmi.s   .r
        bra     nivel
.r:     rts
t_pcm:  dc.w    m_1-t_pcm,m_1-t_pcm,q_vol-t_pcm,q_sig-t_pcm,q_fin4-t_pcm,m_1-t_pcm,m_pe-t_pcm,m_1-t_pcm
        dc.w    m_lla-t_pcm,m_vue-t_pcm,m_ir-t_pcm,m_1-t_pcm,m_buc-t_pcm,m_1-t_pcm,m_1-t_pcm,m_1-t_pcm
        dc.w    m_1-t_pcm,m_voz-t_pcm,m_1-t_pcm,m_1-t_pcm,m_lig-t_pcm,m_1-t_pcm,m_1-t_pcm,m_1-t_pcm
        dc.w    m_1-t_pcm,q_fin-t_pcm,q_finA-t_pcm,m_ord-t_pcm,m_com2-t_pcm,q_finD-t_pcm,q_avi-t_pcm,m_1-t_pcm
m_1:    addq.l  #1,a3
        rts
q_vol:  move.b  (a3)+,VO(a6)
        rts
q_sig:  move.b  (a3)+,DU(a6)
        bsr     gseq
        addq.l  #4,sp
        bra     pcm.sig
q_avi:  moveq   #-$30,d1
        bra     mensaje
q_finD: clr.b   s_fade(a5)
        bra.s   q_f2
q_fin4: clr.b   s_c1(a5)
q_f2:   clr.b   s_c2(a5)
q_finA: clr.b   s_pr1(a5)
q_fin:  addq.l  #4,sp
        clr.b   (a6)
        if 1-SUB
vozoff: bsr.s   mivoz
        bmi.s   .r
        clr.w   vN(a0)
.r:     rts
; a0 = voz del DAC que suena para la pista a6
mivoz:  lea     s_voz(a5),a0
        moveq   #2,d1
.a:     tst.w   vN(a0)
        beq.s   .b
        move.w  a6,d2
        cmp.w   vPIS(a0),d2
        beq.s   .si
.b:     lea     TVOZ(a0),a0
        dbra    d1,.a
.si:    tst.w   d1
        rts
toca:moveq   #0,d0
        move.b  VZ(a6),d0
        beq     n_r
        add.w   d0,d0
        lea     d_mues,a1
        move.w  (a1,d0.w),d0
        beq     n_r
        lea     (a1,d0.w),a1
        move.b  TH(a6),d1               ; nota
        movea.l a1,a0
.b:     tst.b   (a0)
        beq.s   .c
        cmp.b   (a0),d1
        beq.s   .d
        addq.l  #8,a0
        bra.s   .b
.d:     movea.l a0,a1
.c:     lea     s_voz(a5),a0            ; voz libre, o la mas floja si no lo es mas que la nueva
        moveq   #2,d1
        moveq   #0,d3
        move.b  VO(a6),d3
.e:     tst.w   vN(a0)
        beq.s   .v
        moveq   #0,d0
        move.b  vVOL(a0),d0
        cmp.w   d3,d0
        bhi.s   .f
        move.w  d0,d3
        movea.l a0,a3
        bset    #15,d1
.f:     lea     TVOZ(a0),a0
        subq.b  #1,d1
        bpl.s   .e
        tst.w   d1
        bpl     n_r
        movea.l a3,a0
.v:     move.w  a6,vPIS(a0)
        move.b  1(a1),vDES(a0)
        move.w  2(a1),vN(a0)
        move.l  4(a1),vPTR(a0)
        addq.l  #8,a1
        move.l  a1,vSIG(a0)
        clr.w   vY(a0)
        moveq   #0,d0
        move.b  VO(a6),d0
        move.b  d0,vVOL(a0)
; d0 = volumen 0-255 -> tabla de la voz a0
nivel:  cmpi.b  #1,PR(a6)
        bne.s   .a
        move.b  s_fade(a5),d1
        add.b   d1,d1
        sub.b   d1,d0
        bcc.s   .a
        moveq   #0,d0
.a:     andi.w  #$ff,d0
        lea     d_db,a1
        move.b  (a1,d0.w),d0
        add.b   vDES(a0),d0
        bpl.s   .b
        moveq   #0,d0
.b:     cmpi.b  #31,d0
        bls.s   .c
        moveq   #31,d0
.c:     ext.w   d0
        lsl.w   #8,d0
        move.w  d0,vNIV(a0)
n_r:    rts

; ---------------------------------------------------------------- mezcla: el anillo del Z80 se mantiene 192-224 muestras por delante
mezcla: move.w  s_voz+vN(a5),d1
        or.w    s_voz+TVOZ+vN(a5),d1
        or.w    s_voz+2*TVOZ+vN(a5),d1
        beq.s   .cal
        tst.b   s_hueco(a5)
        bne.s   .cal
        moveq   #0,d0                   ; estaba en silencio: se empieza justo detras de lo que suena
        bus
        move.b  Z_POS,d0
        suelta
        addi.b  #48,d0
        andi.b  #$e0,d0
        move.b  d0,s_ll(a5)
        st      s_hueco(a5)
.cal:   tst.b   s_hueco(a5)
        beq     .fin
        lea     -32(sp),sp
        bus
        move.b  Z_POS,d5
        suelta
.otro:  move.b  s_ll(a5),d1
        sub.b   d5,d1
        cmpi.b  #192,d1
        bhi     .sale
        lea     s_z(a5),a4
        lea     Z_PCM,a3
        moveq   #0,d0
        move.b  s_ll(a5),d0
        rol.b   #1,d0                   ; pares las 128 primeras, impares las demas: asi movep las escribe de 4 en 4
        adda.w  d0,a3
        lea     s_voz(a5),a6
        moveq   #0,d6                   ; algo que escribir?
        tst.w   vN(a6)
        bne.s   .t0
        tst.b   (a4)
        beq.s   .n0
.t0:    bsr.s   .voz
.n0:    addq.l  #1,a4
        lea     TVOZ(a6),a6
        lea     $500(a3),a3
        tst.w   vN(a6)
        bne.s   .t1
        tst.b   (a4)
        beq.s   .n1
.t1:    bsr.s   .voz
.n1:    addq.l  #1,a4
        lea     TVOZ(a6),a6
        lea     $100(a3),a3
        tst.w   vN(a6)
        bne.s   .t2
        tst.b   (a4)
        beq.s   .n2
.t2:    bsr.s   .voz
.n2:    addi.b  #32,s_ll(a5)
        tst.w   d6
        bne.s   .otro
        clr.b   s_hueco(a5)
.sale:  lea     32(sp),sp
        lea     s_sec,a4
.fin:   rts
.voz:   moveq   #1,d6
        tst.w   vN(a6)
        bne.s   .son
        subq.b  #1,(a4)                 ; se acabo: su anillo se va dejando a cero
        lea     ceros(pc),a0
        bra.s   .cop
.son:   move.b  #8,(a4)
        lea     4(sp),a1
        bsr.s   decodifica
.cop:   bus
        move.l  (a0)+,d0
        movep.l d0,0(a3)
        move.l  (a0)+,d0
        movep.l d0,8(a3)
        move.l  (a0)+,d0
        movep.l d0,16(a3)
        move.l  (a0)+,d0
        movep.l d0,24(a3)
        move.l  (a0)+,d0
        movep.l d0,32(a3)
        move.l  (a0)+,d0
        movep.l d0,40(a3)
        move.l  (a0)+,d0
        movep.l d0,48(a3)
        move.l  (a0)+,d0
        movep.l d0,56(a3)
        suelta
        rts
ceros:  dc.l    0,0,0,0,0,0,0,0
; el siguiente bloque de la voz a6 -> a0 (se deja en a1 si hay que calcularlo)
decodifica:
        movea.l vPTR(a6),a0
        moveq   #0,d0
        move.b  (a0)+,d0
        bmi     .cruda
        cmpi.w  #31*256,vNIV(a6)        ; ni se oye
        beq     .calla16
        add.w   d0,d0
        lsl.w   #8,d0
        lea     d_dif,a2
        adda.w  d0,a2
        lea     d_niv,a5
        adda.w  vNIV(a6),a5
        moveq   #0,d3
        move.w  vY(a6),d3
        move.l  a1,-(sp)
        rept    16
        moveq   #0,d0
        move.b  (a0)+,d0
        add.w   d0,d0
        add.b   (a2,d0.w),d3
        move.b  (a5,d3.w),(a1)+
        add.b   1(a2,d0.w),d3
        move.b  (a5,d3.w),(a1)+
        endr
        move.w  d3,vY(a6)
        move.l  a0,d2
.sig:   movea.l (sp)+,a0
        lea     S_RAM,a5
.muda:  move.l  d2,vPTR(a6)
        subq.w  #1,vN(a6)
        bne.s   .q
        movea.l vSIG(a6),a1
        cmpi.b  #-1,(a1)
        bne.s   .q
        move.w  2(a1),vN(a6)
        move.l  4(a1),vPTR(a6)
        addq.l  #8,vSIG(a6)
.q:     rts
; sin comprimir
.cruda: addq.l  #1,a0
        move.l  a0,d2
        addi.l  #32,d2
        move.w  vNIV(a6),d0
        beq.s   .muda                   ; a todo volumen: tal cual desde la ROM
        cmpi.w  #31*256,d0              ; ni se oye
        beq     .calla
        lea     d_niv,a5
        adda.w  d0,a5
        moveq   #0,d3
        move.l  a1,-(sp)
        rept    32
        move.b  (a0)+,d3
        move.b  (a5,d3.w),(a1)+
        endr
        bra     .sig
.calla16:
        clr.w   vY(a6)
        move.l  a0,d2
        addi.l  #16,d2
.calla: lea     ceros(pc),a0
        bra     .muda
        else
        include "pcmcd.s"
        endif
