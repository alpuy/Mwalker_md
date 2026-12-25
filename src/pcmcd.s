; pcmcd.s: las 8 pistas de muestras de la placa en el RF5C164 del Mega CD, cada una en su voz. Solo se ensambla en sub.s
; Cada voz tiene 8 K de la RAM de ondas: un anillo de 4 K y detras una marca $FF, con la que el chip vuelve al principio solo.
PCM     equ $ff0000             ; registro r en PCM+1+2r
PRAM    equ $ff2001
vPOS    equ vPIS                ; por donde va el relleno (0-4095, de 256 en 256)
vFIN    equ vVOL                ; cuadros de silencio que quedan antes de apagar la voz
FDPCM   equ 558                 ; 8878 Hz a 32552 Hz por muestra: 2048*8878/32552

avisa:  move.w  d0,-(sp)                ; mensaje del compas d1 para el procesador principal
        move.w  MSJ_N.w,d0
        andi.w  #15,d0
        move.l  a0,-(sp)
        lea     MSJ.w,a0
        move.b  d1,(a0,d0.w)
        move.l  (sp)+,a0
        addq.w  #1,MSJ_N.w
        move.w  (sp)+,d0
        rts

; lo escrito en s_cola pasa al anillo que lee el procesador principal
vuelca_fm:
        lea     s_cola(a5),a0
        move.b  s_modo(a5),d0
        ori.b   #$15,d0
        move.b  d0,FM_MODO.w
        lea     FM_ANI.w,a1
        move.w  FM_N.w,d0
.l:     cmpa.l  a0,a2
        beq.s   .f
        move.w  d0,d1
        andi.w  #FM_TAM-1,d1
        add.w   d1,d1
        add.w   d1,d1
        move.b  (a0)+,(a1,d1.w)
        move.b  (a0)+,1(a1,d1.w)
        move.b  (a0)+,2(a1,d1.w)
        addq.w  #1,d0
        bra.s   .l
.f:     move.w  d0,FM_N.w
        lea     s_cola(a5),a2
        rts

pcm_ini:                                ; RAM de ondas en silencio, marcas y registros
        move.b  #$ff,PCM+$11
        bsr     pcm_esp
        st      s_off(a5)
        moveq   #15,d0
.b:     move.b  d0,d1
        ori.b   #$80,d1
        move.b  d1,PCM+$0f
        bsr     pcm_esp
        lea     PRAM,a0
        move.w  #4095,d1
        moveq   #0,d2
.c:     move.b  d2,(a0)
        addq.l  #2,a0
        dbra    d1,.c
        btst    #0,d0
        beq.s   .d
        move.b  #$ff,PRAM
.d:     dbra    d0,.b
        moveq   #7,d0
.v:     move.b  d0,d1
        ori.b   #$c0,d1
        move.b  d1,PCM+$0f
        bsr     pcm_esp
        move.b  #0,PCM+1
        bsr     pcm_esp
        move.b  #$ff,PCM+3
        bsr     pcm_esp
        move.b  #FDPCM&255,PCM+5
        bsr     pcm_esp
        move.b  #FDPCM>>8,PCM+7
        bsr     pcm_esp
        move.b  #0,PCM+9
        bsr     pcm_esp
        move.b  d0,d1
        lsl.b   #5,d1
        move.b  d1,PCM+$b
        bsr     pcm_esp
        move.b  d1,PCM+$d
        bsr     pcm_esp
        dbra    d0,.v
        ; muestra con signo -> signo y valor, sin llegar nunca a $FF
        lea     T_SIG.w,a0
        moveq   #0,d0
.t:     move.b  d0,d1
        bmi.s   .n
        cmpi.b  #126,d1
        bls.s   .p
        moveq   #126,d1
.p:     ori.b   #$80,d1
        bra.s   .q
.n:     neg.b   d1
        bpl.s   .q
        moveq   #127,d1
.q:     move.b  d1,(a0)+
        addq.b  #1,d0
        bne.s   .t
        rts
todas_off:
        st      s_off(a5)
        move.b  #$ff,PCM+$11
        bsr     pcm_esp
        rts

; el chip pide un respiro despues de cada escritura en sus registros (en la RAM de ondas no)
pcm_esp:move.w  d0,-(sp)
        moveq   #5,d0
.a:     dbra    d0,.a
        move.w  (sp)+,d0
        rts

; a0 = voz de la pista a6, d1 = su numero; negativo si no suena
mivoz:  bsr.s   suvoz
        tst.w   vN(a0)
        bne.s   .si
        tst.b   vFIN(a0)
        bne.s   .si
        moveq   #-1,d1
.si:    tst.w   d1
        rts
suvoz:  moveq   #0,d1
        move.w  a6,d1
        subi.w  #S_RAM+s_pis+18*TPIS,d1
        divu    #TPIS,d1
        move.w  d1,-(sp)
        mulu    #TVOZ,d1
        lea     s_voz(a5),a0
        adda.w  d1,a0
        move.w  (sp)+,d1
        rts
vozoff: bsr.s   mivoz
        bmi.s   .r
        clr.w   vN(a0)
        clr.b   vFIN(a0)
        bset    d1,s_off(a5)
        move.b  s_off(a5),PCM+$11
        bsr     pcm_esp
.r:     rts
toca:   moveq   #0,d0
        move.b  VZ(a6),d0
        beq     .no
        add.w   d0,d0
        lea     d_mues,a1
        move.w  (a1,d0.w),d0
        beq     .no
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
.c:     bsr.s   suvoz
        bset    d1,s_off(a5)            ; al pararla vuelve a su principio
        move.b  s_off(a5),PCM+$11
        bsr     pcm_esp
        move.b  1(a1),vDES(a0)
        move.w  2(a1),vN(a0)
        move.l  4(a1),vPTR(a0)
        addq.l  #8,a1
        move.l  a1,vSIG(a0)
        clr.w   vY(a0)
        clr.w   vPOS(a0)
        move.b  #12,vFIN(a0)
        move.w  d1,-(sp)
        moveq   #0,d0
        move.b  VO(a6),d0
        bsr.s   nivel
        movem.l d3-d7/a2/a6,-(sp)
        movea.l a0,a6
        move.w  d1,d7
        bsr     pagina
        bsr     pagina
        bsr     pagina
        movem.l (sp)+,d3-d7/a2/a6
        move.w  (sp)+,d1
        bclr    d1,s_off(a5)
        move.b  s_off(a5),PCM+$11
        bsr     pcm_esp
.no:    rts
; d0 = volumen 0-255 de la voz a0, numero d1. Conserva d1
nivel:  move.w  d1,-(sp)
        cmpi.b  #1,PR(a6)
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
        lea     t_env(pc),a1
        move.b  (a1,d0.w),d0
        move.w  (sp)+,d1
        ori.b   #$c0,d1
        move.b  d1,PCM+$0f
        bsr     pcm_esp
        move.b  d0,PCM+1
        bsr     pcm_esp
        andi.w  #7,d1
        rts
t_env:  dc.b    137,115,97,82,69,58,49,41,34,29,24,20,17,15,12,10,9,7,6,5,4,4,3,3,2,2,2,1,1,1,1,0

; una vez por cuadro: que ninguna voz se quede sin muestras
mezcla: moveq   #7,d7
        lea     s_voz(a5),a6
        lea     (7*TVOZ)(a6),a6
.v:     tst.w   vN(a6)
        bne.s   .llena
        tst.b   vFIN(a6)
        beq.s   .sig
        subq.b  #1,vFIN(a6)
        bne.s   .llena
        bset    d7,s_off(a5)
        move.b  s_off(a5),PCM+$11
        bsr     pcm_esp
        bra.s   .sig
.llena: move.w  d7,d0
        add.w   d0,d0
        add.w   d0,d0
        lea     PCM+$23,a0
        moveq   #15,d1
        and.b   (a0,d0.w),d1            ; pagina que suena
        move.b  vPOS(a6),d0             ; pagina que toca llenar
        sub.b   d1,d0
        andi.b  #15,d0
        cmpi.b  #4,d0
        bcc.s   .sig
        movem.w d7,-(sp)
        bsr.s   pagina
        movem.w (sp)+,d7
        bra.s   .llena
.sig:   lea     -TVOZ(a6),a6
        dbra    d7,.v
        rts

; 256 muestras de la voz a6, numero d7
pagina: move.b  d7,d0
        add.b   d0,d0
        ori.b   #$80,d0
        move.b  d0,PCM+$0f              ; su banco de la RAM de ondas
        bsr     pcm_esp
        moveq   #0,d0
        move.w  vPOS(a6),d0
        lea     PRAM,a1
        adda.w  d0,a1
        adda.w  d0,a1
        addi.w  #256,d0
        andi.w  #4095,d0
        move.w  d0,vPOS(a6)
        lea     T_SIG.w,a4
        moveq   #7,d6
.b:     tst.w   vN(a6)
        beq     .calla
        movea.l vPTR(a6),a0
        moveq   #0,d0
        move.b  (a0)+,d0
        bmi.s   .cruda
        add.w   d0,d0
        lsl.w   #8,d0
        lea     d_dif,a2
        adda.w  d0,a2
        moveq   #0,d3
        move.w  vY(a6),d3
        moveq   #15,d5
.m:     moveq   #0,d0
        move.b  (a0)+,d0
        add.w   d0,d0
        add.b   (a2,d0.w),d3
        move.b  (a4,d3.w),(a1)
        add.b   1(a2,d0.w),d3
        move.b  (a4,d3.w),2(a1)
        addq.l  #4,a1
        dbra    d5,.m
        move.w  d3,vY(a6)
        bra.s   .fin
.cruda: addq.l  #1,a0
        moveq   #0,d3
        moveq   #31,d5
.c:     move.b  (a0)+,d3
        move.b  (a4,d3.w),(a1)
        addq.l  #2,a1
        dbra    d5,.c
.fin:   move.l  a0,vPTR(a6)
        subq.w  #1,vN(a6)
        bne.s   .otro
        movea.l vSIG(a6),a0
        cmpi.b  #-1,(a0)
        bne.s   .otro
        move.w  2(a0),vN(a6)
        move.l  4(a0),vPTR(a6)
        addq.l  #8,vSIG(a6)
.otro:  dbra    d6,.b
        lea     s_sec,a4
        rts
.calla: moveq   #31,d5
        moveq   #0,d0
.z:     move.b  d0,(a1)
        addq.l  #2,a1
        dbra    d5,.z
        bra.s   .otro
