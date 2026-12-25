; sprites.s: la lista de sprites de la placa pasa a sprites de Mega Drive y sus dibujos a la VRAM.
; Se ensambla dos veces: en motor.s (SUB=0) y en sub.s (SUB=1), para que con un Mega CD lo haga el otro 68000.
sprites:
        if 1-SUB
        addq.w  #1,R_V+v_cuad.w
        move.w  R_V+v_cola.w,d0         ; presupuesto de tiles del cuadro
        subi.w  #R_COLA,d0
        move.w  #5400,d1
        sub.w   d0,d1
        sub.w   d0,d1
        sub.w   d0,d1
        move.w  d1,R_V+v_pres.w
        endif
        clr.b   R_V+v_llen.w
        tst.b   R_V+v_apur.w
        beq.s   .cal
        subq.b  #1,R_V+v_apur.w
.cal:
        if 1-SUB
        tst.b   R_APR.w
        beq.s   .cal2
        subq.b  #1,R_APR.w
        endif
.cal2:  move.w  R_V+v_ntx.w,d0
        move.w  d0,R_V+v_nsp.w
        lsl.w   #3,d0
        if SUB
        lea     W_SAT,a6
        lea     W_LIS,a5
        else
        lea     R_SAT.w,a6
        movea.w $ffffe130.w,a5
        endif
        adda.w  d0,a6
        lea     $630(a5),a4             ; en la placa el ultimo tapa a los demas; aqui, el primero: se recorre al reves
.cola:  tst.b   (a4)+
        bpl.s   .cola
        subq.l  #1,a4
        cmpi.w  #5,R_V+v_esc.w          ; el rotulo del titulo pasa del limite de puntos por linea: en su orden no se nota
        bne.s   .otro
        lea     $630(a5),a4
.otro:  moveq   #0,d0
        cmpi.w  #5,R_V+v_esc.w
        bne.s   .rev
        move.b  (a4)+,d0
        bmi     .fin
        bra.s   .una
.rev:   lea     $630(a5),a0
        cmpa.l  a0,a4
        bls     .fin
        move.b  -(a4),d0
.una:
        lsl.w   #4,d0
        lea     (a5,d0.w),a3
        tst.l   (a3)
        beq     .otro
        ; si la lista no da para todos, se dibujan en cuadros alternos: primero los destellos del baile, luego casi todos
        move.b  R_V+v_apur.w,d1
        beq.s   .dib
        move.b  15(a3),d2
        cmpi.b  #28,d2
        beq.s   .alt
        cmpi.b  #41,d1
        bcs.s   .dib
        cmpi.b  #8,d2                   ; Michael y el marcador, siempre
        bcs.s   .dib
        cmpi.b  #194,d2
        beq.s   .dib
        cmpi.b  #75,d2
        beq.s   .dib
        cmpi.b  #76,d2
        beq.s   .dib
.alt:   lsr.w   #4,d0
        move.w  R_V+v_cuad.w,d1
        eor.w   d1,d0
        btst    #0,d0
        beq     .otro
.dib:   bsr     un_sprite
        moveq   #80,d0                  ; sitio para los cautivos, que van detras de todos
        cmpi.b  #0,$6df(a5)
        beq.s   .top
        moveq   #72,d0
.top:   cmp.w   R_V+v_nsp.w,d0
        bhi     .otro
        cmpi.b  #1,R_V+v_apur.w
        bcs.s   .ap1
        move.b  #120,R_V+v_apur.w
        bra.s   .fin
.ap1:   move.b  #40,R_V+v_apur.w
.fin:   bsr     sat_vdp
        ; cierra la lista
        move.w  R_V+v_nsp.w,d0
        bne.s   .hay
        clr.l   (a6)+
        clr.l   (a6)+
        rts
.hay:   clr.b   -5(a6)
        rts

; los sprites del VDP de la placa (ninos cautivos, anillos, HELP): detras de los demas y por orden de su codigo
sat_vdp:
        moveq   #0,d6
        move.b  $6df(a5),d6
        beq.s   .no
        cmpi.w  #32,d6
        bhi.s   .no
        lea     -16(sp),sp
        move.l  sp,a3
        clr.w   4(a3)
        move.w  #$80,8(a3)
        moveq   #3,d5
.cod:   moveq   #0,d4
.uno:   lea     $6e0(a5),a4
        cmp.b   (a4,d4.w),d5
        bne.s   .sig
        cmpi.w  #80,R_V+v_nsp.w
        bcc.s   .fin
        move.w  d4,d0
        lsl.w   #3,d0
        lea     $700(a5),a4
        adda.w  d0,a4
        move.w  (a4)+,d0
        addi.w  #$b8,d0
        move.w  d0,2(a3)
        move.w  (a4)+,(a3)
        move.w  (a4)+,12(a3)
        move.w  (a4)+,14(a3)
        movem.w d4-d6,-(sp)
        bsr     un_sprite
        movem.w (sp)+,d4-d6
.sig:   addq.w  #1,d4
        cmp.w   d6,d4
        bcs.s   .uno
        dbra    d5,.cod
.fin:   lea     16(sp),sp
.no:    rts
; un sprite a la lista si se ve: d0 y, d1 x (ya con los 128), d2 forma y tile, d3 atributos, d4 cuenta
EMITE   macro
        cmpi.w  #352,d0
        bcc.s   .\@s
        cmpi.w  #97,d0
        bcs.s   .\@s
        cmpi.w  #448,d1
        bcc.s   .\@s
        cmpi.w  #97,d1
        bcs.s   .\@s
        cmpi.w  #80,d4
        bcc.s   .\@s
        addq.w  #1,d4
        move.w  d0,(a6)+
        swap    d2
        move.b  d4,d2
        move.w  d2,(a6)+
        swap    d2
        add.w   d3,d2
        move.w  d2,(a6)+
        move.w  d1,(a6)+
.\@s:
        endm
; a3 = ficha del juego: 0 abajo|arriba, 2 x, 4 volteos, 8 prioridad/color, 12 cuadro, 14 color, 15 paleta; a5 = lista
un_sprite:
        movem.l a3-a5,-(sp)
        move.w  12(a3),d0
.otra:  cmpi.w  #1855+14,d0
        bcc     .sale
        move.w  d0,R_V+v_cdro.w
        lsl.w   #2,d0
        if SUB
        lea     W_CUA,a0
        move.l  (a0,d0.w),a0
        suba.l  #CUA_INI-W_PIE,a0
        else
        lea     d_cuadros,a0
        move.l  (a0,d0.w),a0
        endif
        ; clave de color
        cmpi.b  #$3f,14(a3)
        bne.s   .nos
        moveq   #-1,d1
        bra.s   .cl
.nos:   moveq   #0,d1
        move.b  15(a3),d1
        move.w  R_V+v_esc.w,d2
        cmpi.w  #5,d2
        bcc.s   .prop
        if SUB
        lea     W_COM,a1
        else
        lea     d_comun,a1
        endif
        tst.b   (a1,d1.w)
        bne.s   .cl
.prop:
        addq.w  #1,d2
        lsl.w   #8,d2
        or.w    d2,d1
.cl:    move.w  (a0)+,d2                ; versiones
        move.w  (a0)+,d7                ; piezas
        beq     .sale
        move.w  (a0)+,d6                ; tiles
        move.w  (a0)+,d4                ; ancho
        move.w  (a0)+,d5                ; alto
        lea     (a0),a1                 ; por defecto, la primera
        move.w  d2,d0
        lsl.w   #3,d0
        lea     (a0,d0.w),a2            ; a2 = piezas; a1 = version
        subq.w  #1,d2
.bv:    cmp.w   (a0),d1
        beq.s   .es
        addq.l  #8,a0
        dbra    d2,.bv
        bra.s   .ve
.es:    move.l  a0,a1
.ve:    move.l  a2,a0
        move.w  2(a1),d3                ; linea
        move.l  4(a1),d0                ; datos
        ; posicion
        moveq   #0,d1
        move.b  1(a3),d1                ; arriba
        bne.s   .y1
        move.b  (a3),d1
        sub.w   d5,d1
.y1:    move.w  d1,R_V+v_t1.w
        move.w  2(a3),d1
        andi.w  #$1ff,d1
        subi.w  #$b8,d1
        move.w  d1,R_V+v_t2.w
        if SUB
        move.w  6(a3),d1                ; lo que tapa el fondo lo mira el procesador principal (cd_sprites): bit 15 delante, bit 14 no se ve
        btst    #14,d1
        bne     .sale
        andi.w  #$8000,d1
        or.w    d1,d3
        else
        ; prioridad: 3 delante de todo; 2 detras de lo que el plano A marca; 0 y 1 detras de mas cosas
        move.b  9(a3),d1
        andi.w  #$c0,d1
        beq.s   .cero
        cmpi.w  #$80,d1
        beq.s   .dos
        bhi.s   .alto
        bra     .uno
.dos:   move.w  R_V+v_esc.w,d1          ; en la cueva el fondo tiene paredes con prioridad: delante de ellas salvo que algo de A tape
        beq.s   .cue
        cmpi.w  #4,d1
        bne.s   .p2
.cue:   bsr     tapa
        tst.w   d1
        bmi.s   .p2
.alto:  ori.w   #$8000,d3
        bra.s   .p2
.cero:  cmpi.b  #178,15(a3)
        bne.s   .uno
        moveq   #15,d1                  ; el rotulo de ronda solo se ve si el fondo esta vacio
        and.w   R_V+v_reg+2.w,d1
        lsl.w   #2,d1
        lea     R_PTR.w,a1
        move.l  (a1,d1.w),d1
        cmpi.l  #pag_cero,d1
        bne     .sale
.uno:   cmpi.b  #178,15(a3)             ; el rotulo y la puerta no asoman por encima de las vinetas
        beq.s   .vin
        cmpi.b  #142,15(a3)
        bne.s   .p2
        moveq   #3,d1                   ; con vinetas en pantalla no hay puerta
        and.b   R_V+v_mom.w,d1
        beq.s   .vin
        subq.w  #3,d1
        bne     .sale
        movem.l d0/d3,-(sp)             ; y mientras se van, tampoco
        moveq   #0,d3
        bsr     clase
        tst.w   d0
        movem.l (sp)+,d0/d3
        bmi     .sale
.vin:   bsr     tapa
        andi.w  #$7ff,d2
        bne     .sale
        endif
.p2:    move.w  d0,d2                   ; casi siempre esta donde dice su pista
        lsr.w   #5,d2
        andi.w  #127,d2
        lea     R_PIS.w,a1
        move.b  (a1,d2.w),d2
        ext.w   d2
        lea     R_CSEL.w,a1
        lea     (a1,d2.w),a2
        add.w   d2,d2
        lea     R_CINF.w,a1
        lea     (a1,d2.w),a4
        add.w   d2,d2
        lea     R_CKEY.w,a1
        cmp.l   (a1,d2.w),d0
        bne.s   .lento
        move.b  R_V+v_cuad+1.w,(a2)
        moveq   #0,d0
        move.b  (a4),d0
        lsl.w   #3,d0
        addi.w  #TSPR,d0
        bra.s   .p3
.lento: movem.l d3-d7/a0,-(sp)
        bsr     en_vram                 ; d0 datos, d6 tiles -> d0 = tile o -1
        movem.l (sp)+,d3-d7/a0
        tst.w   d0
        bmi     .nov
.p3:
        or.w    d0,d3
        ; apunta el cuadro por si el siguiente no llega a tiempo
        move.l  a3,d0
        sub.l   8(sp),d0
        cmpi.l  #NULT*16,d0
        bcc.s   .nap
        lsr.w   #3,d0
        lea     R_ULT,a1
        move.w  R_V+v_cdro.w,(a1,d0.w)
.nap:   move.w  4(a3),d2                ; volteos: bit 8 horizontal, bit 7 (paso negativo) vertical
        move.w  R_V+v_t1.w,d0
        addi.w  #128,d0
        move.w  R_V+v_t2.w,d6
        addi.w  #128,d6
        subq.w  #1,d7
        btst    #7,d2
        bne     .volv
        ; entero en pantalla y con sitio: sin mirar pieza a pieza
        cmpi.w  #128,d0
        bcs     .rec
        cmpi.w  #128,d6
        bcs.s   .rec
        add.w   d0,d5
        cmpi.w  #128+224,d5
        bhi.s   .rec
        move.w  d6,d5
        add.w   d4,d5
        cmpi.w  #128+320,d5
        bhi.s   .rec
        move.w  R_V+v_nsp.w,d5
        add.w   d7,d5
        cmpi.w  #80,d5
        bcc.s   .rec
        move.w  d0,d5
        btst    #8,d2
        bne.s   .fh
        move.w  R_V+v_nsp.w,d4
.fz:    move.w  (a0)+,d0
        add.w   d5,d0
        move.w  d0,(a6)+
        move.w  (a0)+,d1
        add.w   d6,d1
        addq.w  #1,d4
        move.w  (a0)+,d2
        move.b  d4,d2
        move.w  d2,(a6)+
        move.w  (a0)+,d2
        add.w   d3,d2
        move.w  d2,(a6)+
        move.w  d1,(a6)+
        dbra    d7,.fz
        bra     .hecho
.fh:    ori.w   #$800,d3
        add.w   d4,d6
        move.w  R_V+v_nsp.w,d4
        moveq   #0,d0
.fhl:   move.w  (a0)+,d2
        add.w   d5,d2
        move.w  d2,(a6)+
        move.w  d6,d1
        sub.w   (a0)+,d1
        addq.w  #1,d4
        move.w  (a0)+,d2
        move.b  d2,d0
        sub.w   d0,d1
        move.b  d4,d2
        move.w  d2,(a6)+
        move.w  (a0)+,d2
        add.w   d3,d2
        move.w  d2,(a6)+
        move.w  d1,(a6)+
        dbra    d7,.fhl
        bra     .hecho
.rec:
        btst    #8,d2
        bne.s   .volh
        move.w  d0,d5
        move.w  R_V+v_nsp.w,d4
.pz:    move.w  (a0)+,d0                ; y
        add.w   d5,d0
        move.w  (a0)+,d1                ; x
        add.w   d6,d1
        move.l  (a0)+,d2                ; forma, tile
        EMITE
        dbra    d7,.pz
.hecho: move.w  d4,R_V+v_nsp.w
        bra     .sale
.volh:  ori.w   #$800,d3                ; x' = W - x - w
        add.w   d4,d6
        move.w  d0,d5
        move.w  R_V+v_nsp.w,d4
.ph:    move.w  (a0)+,d0
        add.w   d5,d0
        move.w  d6,d1
        sub.w   (a0)+,d1
        moveq   #0,d2
        move.b  1(a0),d2
        sub.w   d2,d1
        move.l  (a0)+,d2
        EMITE
        dbra    d7,.ph
        bra.s   .hecho
.volv:  ori.w   #$1000,d3               ; del reves de arriba abajo, y quiza tambien de lado
        add.w   d0,d5
        move.w  d2,a2
        btst    #8,d2
        beq.s   .v1
        ori.w   #$800,d3
        add.w   d4,d6
.v1:    move.w  R_V+v_nsp.w,d4
.pv:    move.w  d5,d0
        sub.w   (a0)+,d0
        moveq   #3,d2
        and.b   2(a0),d2
        addq.w  #1,d2
        lsl.w   #3,d2
        sub.w   d2,d0
        move.w  (a0)+,d1
        move.w  a2,d2
        btst    #8,d2
        beq.s   .v2
        neg.w   d1
        moveq   #0,d2
        move.b  1(a0),d2
        sub.w   d2,d1
.v2:    add.w   d6,d1
        move.l  (a0)+,d2
        EMITE
        dbra    d7,.pv
        bra     .hecho
; no ha entrado en la VRAM: se repite el dibujo de antes, que ya estaba
.nov:   move.l  a3,d0
        sub.l   8(sp),d0
        cmpi.l  #NULT*16,d0
        bcc.s   .sale
        lsr.w   #3,d0
        lea     R_ULT,a1
        adda.w  d0,a1
        move.w  (a1),d0
        beq.s   .sale
        clr.w   (a1)
        cmp.w   R_V+v_cdro.w,d0
        bne     .otra
.sale:  movem.l (sp)+,a3-a5
        rts
; datos d0.l de d6 tiles: los busca en la VRAM o los manda -> d0 = primer tile, o -1 si no caben
en_vram:
        lea     R_CKEY.w,a1
        moveq   #NENT-1,d1
.b:     cmp.l   (a1)+,d0
        dbeq    d1,.b
        bne.s   .falta
        moveq   #NENT-1,d2
        sub.w   d1,d2                   ; entrada
        move.w  d0,d1
        lsr.w   #5,d1
        andi.w  #127,d1
        lea     R_PIS.w,a1
        move.b  d2,(a1,d1.w)
        lea     R_CSEL.w,a1
        move.b  R_V+v_cuad+1.w,(a1,d2.w)
        add.w   d2,d2
        lea     R_CINF.w,a1
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        lsl.w   #3,d0
        addi.w  #TSPR,d0
        rts
.falta:
        if SUB
        cmpi.w  #NCOLA-8,W_NCO          ; envios que ya hay entre las dos colas
        bcs.s   .fa1
        moveq   #-1,d0
        rts
.fa1:
        endif
        move.w  d6,d2                   ; cabe en lo que queda de cuadro?
        lsl.w   #5,d2
        cmp.w   R_V+v_pres.w,d2
        bls.s   .cabe
        cmpi.w  #5000,R_V+v_pres.w      ; el primero pasa siempre
        bcc.s   .cabe
        moveq   #-1,d0
        rts
.cabe:  move.w  d6,d5
        addq.w  #7,d5
        lsr.w   #3,d5                   ; trozos
        move.b  R_V+v_llen.w,d1
        beq.s   .cab2
        cmp.b   d1,d5                   ; ya se busco un hueco asi en este cuadro y no lo habia
        bcs.s   .cab2
        moveq   #-1,d0
        rts
.cab2:  move.w  d2,-(sp)
        move.l  d0,R_V+v_clav.w
        bsr.s   .hueco
        move.w  (sp)+,d2
        tst.w   d0
        bmi.s   .nada
        sub.w   d2,R_V+v_pres.w
.nada:  rts
.hueco:
        ; hueco: trozos seguidos sin dueno vivo, a partir de la ultima posicion. Los trozos de cada dueno van siempre seguidos
        lea     R_CTRO.w,a1
        lea     R_CSEL.w,a2
        lea     R_CKEY.w,a4
        lea     R_CINF.w,a5
        move.b  R_V+v_cuad+1.w,d3
        move.w  R_V+v_pista.w,d1
        move.w  #NTRO,d7                ; una vuelta y el principio otra vez
        add.w   d5,d7
.ini:   moveq   #0,d4                   ; seguidos
.h:     tst.w   d7
        ble     .nohay
        cmpi.w  #NTRO,d1
        bcs.s   .h1
        moveq   #0,d1
        moveq   #0,d4
.h1:    moveq   #0,d2
        move.b  (a1,d1.w),d2
        bmi.s   .bien
        move.b  d3,d6
        sub.b   (a2,d2.w),d6
        add.w   d2,d2
        cmpi.b  #2,d6
        bcc.s   .cad
        ; en uso: se salta entero
        moveq   #0,d6
        move.b  (a5,d2.w),d6
        add.b   1(a5,d2.w),d6
        add.w   d1,d7
        sub.w   d6,d7
        move.w  d6,d1
        bra.s   .ini
.cad:   ; caduco: se da de baja con todos sus trozos
        moveq   #0,d6
        move.b  1(a5,d2.w),d6
        move.l  a4,-(sp)
        moveq   #0,d0
        move.b  (a5,d2.w),d0
        lea     (a1,d0.w),a4
        subq.w  #1,d6
.cad1:  st      (a4)+
        dbra    d6,.cad1
        move.l  (sp)+,a4
        add.w   d2,d2
        clr.l   (a4,d2.w)
.bien:  addq.w  #1,d1
        subq.w  #1,d7
        addq.w  #1,d4
        cmp.w   d5,d4
        bcs.s   .h
        move.l  R_V+v_clav.w,d0
        move.w  d1,R_V+v_pista.w
        sub.w   d5,d1                   ; primer trozo
        ; entrada libre
        moveq   #0,d2
        move.l  a4,a5
.e:     tst.l   (a5)+
        beq.s   .eh
        addq.w  #1,d2
        cmpi.w  #NENT,d2
        bcs.s   .e
.nohay:
        move.b  d5,R_V+v_llen.w
        moveq   #-1,d0
        rts
.eh:    move.l  d0,-(a5)
        move.w  d0,d4
        lsr.w   #5,d4
        andi.w  #127,d4
        lea     R_PIS.w,a4
        move.b  d2,(a4,d4.w)
        move.b  d3,(a2,d2.w)
        lea     R_CINF.w,a4
        add.w   d2,d2
        move.b  d1,(a4,d2.w)
        move.b  d5,1(a4,d2.w)
        lsr.w   #1,d2
        lea     (a1,d1.w),a4
        move.w  d5,d6
        subq.w  #1,d6
.m:     move.b  d2,(a4)+
        dbra    d6,.m
        ; envio en tramos de menos de 256 palabras
        lsl.w   #3,d1
        addi.w  #TSPR,d1
        move.w  d1,-(sp)
        lsl.w   #5,d1
        lsl.w   #7,d5                   ; palabras (16 por tile, 8 tiles por trozo)
.tr:    move.w  #240,d2
        cmp.w   d2,d5
        bcc.s   .t1
        move.w  d5,d2
.t1:    sub.w   d2,d5
        movem.l d0-d2/d5,-(sp)
        bsr     envia
        movem.l (sp)+,d0-d2/d5
        add.w   d2,d2
        add.w   d2,d1
        moveq   #0,d3
        move.w  d2,d3
        add.l   d3,d0
        tst.w   d5
        bne.s   .tr
        move.w  (sp)+,d0
        rts

