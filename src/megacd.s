; megacd.s: si hay un Mega CD conectado, su 68000 (12,5 MHz) lleva el sonido y la lista de sprites, y su chip de muestras las 8 voces.
; Con el cartucho puesto, la BIOS se ve en $400000, la PRG-RAM en $420000 (en bancos de 128 K) y la Word RAM en $600000
CD_PRG  equ $420000
CD_WR   equ $600000
sonar:  tst.b   R_V+v_cd.w
        bne.s   cd_sonido
        jmp     snd_sigue

; una vez por refresco: recoge lo que el sub-CPU ha dejado para la FM, lo pasa al Z80 y le pide el cuadro siguiente
cd_sonido:
        movem.l a2-a3,-(sp)
        bsr     cd_para
        bne     .nada
        move.w  CD_PRG+FM_N,d3
        move.w  R_CDT,d2
        sub.w   d2,d3                   ; pendientes
        lea     CD_PRG+FM_ANI,a0
        bus
        move.b  CD_PRG+FM_MODO,Z_MODO
        moveq   #0,d0
        move.b  Z_ESC,d0
        move.b  Z_LEE,d1
        sub.b   d0,d1
        subq.b  #1,d1                   ; sitio en el anillo del Z80
        andi.w  #$ff,d1
        cmp.w   d1,d3
        bls.s   .c
        move.w  d1,d3
.c:     add.w   d3,R_CDT
        lea     Z_PUE,a1
        lea     Z_REG,a2
        lea     Z_VAL,a3
        bra.s   .s
.l:     move.w  d2,d1
        andi.w  #FM_TAM-1,d1
        add.w   d1,d1
        add.w   d1,d1
        move.b  (a0,d1.w),(a1,d0.w)
        move.b  1(a0,d1.w),(a2,d0.w)
        move.b  2(a0,d1.w),(a3,d0.w)
        addq.w  #1,d2
        addq.b  #1,d0
.s:     dbra    d3,.l
        move.b  d0,Z_ESC
        suelta
        ; mensajes del compas
        lea     CD_PRG+MSJ,a0
        move.w  CD_PRG+MSJ_N,d3
.m:     move.w  R_CDM,d2
        cmp.w   d3,d2
        beq.s   .f
        addq.w  #1,R_CDM
        andi.w  #15,d2
        move.b  (a0,d2.w),d1
        bsr     msj
        bra.s   .m
.f:     bsr     cd_sigue
.nada:  move.b  #1,$a12000              ; interrupcion de nivel 2
        movem.l (sp)+,a2-a3
        lea     VDPC,a5
        rts
; pide el bus del sub-CPU; nz si no lo da
cd_para:move.b  #3,$a12001
        move.w  #400,d0
.a:     btst    #1,$a12001
        bne.s   .si
        dbra    d0,.a
        move.b  #1,$a12001
        moveq   #1,d0
        rts
.si:    moveq   #0,d0
        rts
cd_sigue:
        move.b  #1,$a12001
.a:     btst    #1,$a12001              ; que lo haya soltado de verdad antes de volver a pedirlo
        bne.s   .a
        rts
cd_orden:
        addq.b  #1,R_CDO
        move.b  d0,R_CDO+1
        move.w  R_CDO,$a12010
        rts

; la lista del sub-CPU: dibujos nuevos a la VRAM y tabla de sprites. a5 = VDP
cd_envios:
        clr.b   R_V+v_cdj.w
        lea     CD_WR,a1
        lea     wCOLA(a1),a0
        move.w  wQN(a1),d0
        bra.s   .c1
.c0:    move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
.c1:    dbra    d0,.c0
        clr.w   wQN(a1)
        rts
; la lista de sprites, que puede salir en el mismo refresco o en el siguiente (si los colores aun no estaban)
cd_sat: lea     CD_WR,a1
        ; la DMA lee la Word RAM con una palabra de retraso: la primera se escribe a mano
        move.w  #$8f02,(a5)
        move.l  #$94019340,(a5)
        move.l  #$97000000|((((CD_WR+wSAT+2)>>17)&$7f)<<16)|$9600|(((CD_WR+wSAT+2)>>9)&$ff),(a5)
        move.w  #$9500|(((CD_WR+wSAT+2)>>1)&$ff),(a5)
        move.l  #$40000080|((VSAT&$3fff)<<16)|(VSAT>>14),R_V+v_t1.w
        move.w  R_V+v_t1.w,(a5)
        move.w  R_V+v_t2.w,(a5)
        move.l  #$40000000|((VSAT&$3fff)<<16)|(VSAT>>14),(a5)
        move.w  wSAT(a1),-4(a5)
        ; el jefe en el plano A
        cmpi.b  #JEF_SI,R_JEF
        bne.s   .q
        move.w  #336,R_JEX              ; si no sale, fuera de la pantalla
        move.l  wJES(a1),d0
        beq.s   .q
        move.l  wJEX(a1),R_JEX
        cmp.l   R_JES,d0
        beq.s   .q
        move.l  d0,R_JES
        lea     wJEC(a1),a0
        move.l  #$40000003,d0           ; $C000
        moveq   #10,d1
.f:     move.l  d0,(a5)
        rept    8
        move.l  (a0)+,-4(a5)
        endr
        addi.l  #$800000,d0
        dbra    d1,.f
.q:     rts
; se acabo: sus casillas, vacias (antes que los envios, que pueden traer lo que toque ahi)
jef_borra:
        clr.l   R_JES
        move.w  #$8f02,(a5)
        move.l  #$40000003,d0
        moveq   #0,d2
        moveq   #10,d1
.f:     move.l  d0,(a5)
        rept    8
        move.l  d2,-4(a5)
        endr
        addi.l  #$800000,d0
        dbra    d1,.f
        rts

; el jefe final (fase 13) se dibuja con el plano A, que alli solo lleva la plataforma y las luces del canon: se funden con el B y el plano se
; mueve con el jefe. Todo lo demas va siempre por delante de los dos fondos. Se llama antes de mirar los registros de los fondos
jefe:   cmpi.b  #13,$ffffe126.w
        bne     .no
        lea     R_TXT+$e80,a0
        cmpi.l  #$7ffd6c5b,(a0)
        bne     .no
        tst.b   R_V+v_forz.w
        bne     .no
        lea     R_PTR.w,a0
        tst.b   R_JEF
        bne.s   .en
        cmpi.l  #pag_jo6,24(a0)
        bne.s   .q
        cmpi.l  #pag_job,44(a0)
        bne.s   .q
        cmpi.l  #pag_jod,52(a0)
        bne.s   .q
        move.l  #pag_jn6,d1
        moveq   #6,d0
        bsr     p_pon
        move.l  #pag_jnb,d1
        moveq   #11,d0
        bsr     p_pon
        move.b  #1,R_JEF
.dos:   move.w  #1,R_V+v_camb.w         ; los dos planos, enteros
        move.w  #1,R_V+v_camb+2.w
.q:     rts
.en:    cmpi.l  #pag_jn6,24(a0)
        bne.s   .no
        cmpi.l  #pag_jnb,44(a0)
        bne.s   .no
        cmpi.b  #JEF_SI,R_JEF
        beq.s   .q
        cmpi.b  #JEF_SI-1,R_JEF         ; hasta que el plano A este vacio del todo
        bcs.s   .en1
        tst.w   R_V+v_camb.w
        bne.s   .q
.en1:   addq.b  #1,R_JEF
        rts
.no:    tst.b   R_JEF
        beq.s   .q
        clr.b   R_JEF
        lea     R_PTR.w,a0
        cmpi.l  #pag_jn6,24(a0)
        bne.s   .n1
        move.l  #pag_jo6,d1
        moveq   #6,d0
        bsr     p_pon
.n1:    cmpi.l  #pag_jnb,44(a0)
        bne.s   .dos
        move.l  #pag_job,d1
        moveq   #11,d0
        bsr     p_pon
        bra     .dos

; prepara el encargo: copia a la Word RAM las fichas del juego y lo que haya cambiado del plano A
cd_sprites:
        addq.w  #1,R_V+v_cuad.w
        tst.b   R_APR.w
        beq.s   .w
        subq.b  #1,R_APR.w
.w:     btst    #0,$a12003              ; el encargo anterior
        beq.s   .w
        clr.b   R_V+v_cdj.w
        lea     CD_WR,a4
        move.w  R_V+v_cola.w,d0         ; presupuesto de tiles del cuadro
        subi.w  #R_COLA,d0
        move.w  #5400,d1
        sub.w   d0,d1
        sub.w   d0,d1
        sub.w   d0,d1
        lsr.w   #4,d0
        move.w  wQN(a4),d2              ; lo que quedo por enviar de la lista anterior tambien cuenta
        add.w   d2,d0
        move.w  d0,wNCO(a4)
        mulu    #480,d2
        sub.w   d2,d1
        bcc.s   .p
        moveq   #0,d1
.p:     move.w  d1,wPRE(a4)
        move.w  R_V+v_esc.w,wESC(a4)
        move.w  R_V+v_cuad.w,wCUA(a4)
        move.w  R_V+v_ntx.w,d0
        move.w  d0,wNTX(a4)
        lea     R_SAT.w,a0
        lea     wSAT(a4),a1
        bra.s   .t1
.t0:    move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
.t1:    dbra    d0,.t0
        ; camara y lo que solo se sabe aqui: bit 0, el rotulo de ronda se ve (fondo vacio); bit 1, la puerta tambien (no hay vinetas)
        move.l  R_V+v_wx.w,wWX(a4)
        move.l  R_V+v_wy.w,wWY(a4)
        moveq   #0,d4
        moveq   #15,d1
        and.w   R_V+v_reg+2.w,d1
        lsl.w   #2,d1
        lea     R_PTR.w,a1
        move.l  (a1,d1.w),d1
        cmpi.l  #pag_cero,d1
        bne.s   .m0
        moveq   #1,d4
.m0:    moveq   #3,d1
        and.b   R_V+v_mom.w,d1
        beq.s   .m1
        subq.w  #3,d1
        bne.s   .m2
        moveq   #0,d3
        bsr     clase
        tst.w   d0
        bmi.s   .m2
.m1:    addq.w  #2,d4
.m2:    cmpi.b  #10,$ffffe126.w
        bne.s   .m3
        addq.w  #4,d4                   ; bit 2, fase 10
.m3:    cmpi.b  #JEF_SI,R_JEF
        bne.s   .m4
        addq.w  #8,d4                   ; bit 3, el jefe va en el plano A
.m4:    move.w  d4,wMAR(a4)
        ; lo que ha cambiado del plano A
        move.l  R_CDFI.w,d4
        beq.s   .c
        clr.l   R_CDFI.w
        lea     R_NOM,a0
        lea     wNOM(a4),a1
        moveq   #3,d5
.f0:    tst.b   d4                      ; de 8 en 8 filas
        beq.s   .f8
        moveq   #7,d3
.f1:    lsr.b   #1,d4
        bcc.s   .f2
        moveq   #3,d2
.f3:    movem.l (a0)+,d0-d1/d6-d7/a2-a3/a5-a6
        movem.l d0-d1/d6-d7/a2-a3/a5-a6,(a1)
        lea     32(a1),a1
        dbra    d2,.f3
        bra.s   .f4
.f2:    lea     128(a0),a0
        lea     128(a1),a1
.f4:    dbra    d3,.f1
        bra.s   .f9
.f8:    lea     1024(a0),a0
        lea     1024(a1),a1
.f9:    lsr.l   #8,d4
        dbra    d5,.f0
.c:     lea     R_CDCO.w,a2
        lea     R_NOM,a3
        lea     wNOM(a4),a5
        moveq   #1,d5
.k0:    move.l  (a2)+,d4
        beq.s   .k9
        clr.l   -4(a2)
        moveq   #31,d3
        move.l  a3,a0
        move.l  a5,a1
.k1:    lsr.l   #1,d4
        bcc.s   .k2
        moveq   #7,d2
.k3:    move.w  (a0),(a1)
        move.w  128(a0),128(a1)
        move.w  256(a0),256(a1)
        move.w  384(a0),384(a1)
        lea     512(a0),a0
        lea     512(a1),a1
        dbra    d2,.k3
        lea     -4096(a0),a0
        lea     -4096(a1),a1
.k2:    addq.l  #2,a0
        addq.l  #2,a1
        dbra    d3,.k1
.k9:    lea     64(a3),a3
        lea     64(a5),a5
        dbra    d5,.k0
        ; las fichas, de 48 en 48 octetos
        move.w  R_CDN.w,d0
        move.w  d0,wNCR(a4)
        beq.s   .v
        movea.l R_CDR.w,a0
        lea     wCRU(a4),a1
        move.l  a4,-(sp)
.l:     move.w  d0,-(sp)
        movem.l (a0)+,d1-d7/a2-a6
        movem.l d1-d7/a2-a6,(a1)
        move.w  (sp)+,d0
        lea     48(a1),a1
        subi.w  #48,d0
        bhi.s   .l
        movea.l (sp)+,a4
.v:     movea.w $ffffe130.w,a5          ; y los del VDP de la placa
        lea     $6df(a5),a2
        lea     wLIS+$6df(a4),a3
        moveq   #0,d0
        move.b  (a2)+,d0
        move.b  d0,(a3)+
        beq.s   .ya
        cmpi.w  #32,d0
        bhi.s   .ya
        moveq   #7,d1
.kk:    move.l  (a2)+,(a3)+
        dbra    d1,.kk
        bra.s   .j1
.j0:    move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
.j1:    dbra    d0,.j0
.ya:    move.b  #1,R_V+v_cdj.w
        move.b  #2,$a12003              ; suya
        lea     VDPC,a5
        rts

; ------------------------------------------------------------------ busqueda y carga
cd_ini: movem.l d0-d7/a0-a6,-(sp)
        clr.b   R_V+v_cd.w
        lea     $400100,a0              ; la BIOS se presenta como SEGA
        move.l  (a0),d0
        cmpi.l  #'SEGA',d0
        bne     .no
        move.w  #$ff00,$a12002          ; reinicio del sub-CPU y bus para nosotros
        move.b  #3,$a12001
        move.b  #2,$a12001
        move.b  #0,$a12001
        moveq   #100,d0
.a:     dbra    d0,.a
        move.b  #2,$a12001
        move.w  #20000,d0
.b:     btst    #1,$a12001
        bne.s   .c
        dbra    d0,.b
        bra     .no
.c:     move.b  #0,$a12002              ; sin proteccion de escritura
        move.b  #0,$a12003
        move.l  #$4d57434d,CD_PRG+$1f00 ; hay memoria?
        nop
        cmpi.l  #$4d57434d,CD_PRG+$1f00
        bne     .no
        ; programa y tablas
        lea     t_carga(pc),a3
.d:     move.l  (a3)+,d1                ; largo
        beq.s   .mue
        movea.l (a3)+,a0
        move.l  (a3)+,d0
        bsr     cd_copia
        bra.s   .d
.mue:   move.b  #0,$a12003              ; vectores: pila, principio, nivel 2 y los demas
        lea     CD_PRG,a1
        moveq   #63,d0
.v:     move.l  #$3004,(a1)+
        dbra    d0,.v
        move.l  #$1e00,CD_PRG
        move.l  #$3000,CD_PRG+4
        move.l  #$3008,CD_PRG+26*4
        ; muestras: cada trozo seguido del anterior, y su tabla con las direcciones nuevas
        lea     d_mues+256,a4
        move.l  #P_MUES+256,d6          ; tabla
        move.l  #P_DAT,d7               ; datos
.m:     cmpa.l  #d_mues_f,a4
        bcc.s   .fin
        lea     -8(sp),sp
        move.l  (a4),(sp)
        moveq   #2,d5
        tst.w   (sp)
        beq.s   .p
        moveq   #8,d5
        move.l  d7,4(sp)
        movea.l 4(a4),a0
        moveq   #0,d1
        move.w  2(a4),d1
        mulu    #17,d1
        tst.b   (a0)
        bpl.s   .q
        add.l   d1,d1
.q:     move.l  d7,d0
        add.l   d1,d7
        addq.l  #1,d7
        andi.w  #$fffe,d7
        bsr     cd_copia
.p:     movea.l sp,a0
        move.l  d6,d0
        move.l  d5,d1
        bsr     cd_copia
        lea     8(sp),sp
        add.l   d5,d6
        adda.l  d5,a4
        bra.s   .m
.fin:   move.b  #0,$a12003
        move.b  #0,$a1200e
        move.w  #0,$a12010
        move.w  #0,$a12012
        btst    #6,$a10001
        beq.s   .ntsc
        move.b  #$ff,$a12012
.ntsc:  move.b  #1,$a12001              ; a correr
        move.w  #20,d1
.e:     move.w  #$ffff,d0
.f:     cmpi.b  #$a5,$a1200f
        beq.s   .marcha
        dbra    d0,.f
        dbra    d1,.e
        move.b  #2,$a12001
        bra     .no
.marcha:btst    #0,$a12003              ; Word RAM: tablas de los cuadros
        beq.s   .marcha
        lea     d_comun,a0
        lea     CD_WR+wCOM,a1
        move.w  #63,d0
.g:     move.l  (a0)+,(a1)+
        dbra    d0,.g
        lea     d_cuadros,a0
        lea     CD_WR+wTCU,a1
        move.w  #1869-1,d0
.h:     move.l  (a0)+,(a1)+
        dbra    d0,.h
        lea     CUA_INI,a0
        lea     CD_WR+wPIE,a1
        move.l  #(CUA_FIN-CUA_INI+3)/4,d0
.i:     move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .i
        clr.w   CD_WR+wQN
        clr.l   R_CDT
        clr.w   R_CDO
        move.l  #R_CDA,d0
        move.l  d0,R_CDW.w
        move.l  d0,R_CDPT.w
        addi.l  #CDTAM,d0
        move.l  d0,R_CDL.w
        move.l  #R_CDB,R_CDR.w
        clr.w   R_CDN.w
        clr.w   R_ASC
        clr.b   R_ENC
        clr.b   R_JEF
        clr.l   R_JES
        clr.l   R_DIF
        clr.l   R_CDCO.w
        clr.l   R_CDCO+4.w
        move.l  #-1,R_CDFI.w
        move.b  #1,R_V+v_cd.w
.no:    lea     VDPC,a5
        movem.l (sp)+,d0-d7/a0-a6
        rts
; a0 -> direccion d0 de la PRG-RAM, d1 octetos
cd_copia:
        movem.l d2-d3/a1,-(sp)
.a:     tst.l   d1
        beq.s   .f
        move.l  d0,d2                   ; banco de 128 K
        swap    d2
        lsr.w   #1,d2
        ror.b   #2,d2
        andi.b  #$c0,d2
        move.b  d2,$a12003
        move.l  d0,d2
        andi.l  #$1ffff,d2
        movea.l d2,a1
        adda.l  #CD_PRG,a1
        move.l  #$20000,d3              ; hasta el final del banco
        sub.l   d2,d3
        cmp.l   d3,d1
        bcc.s   .b
        move.l  d1,d3
.b:     add.l   d3,d0
        sub.l   d3,d1
        move.w  a0,d2
        btst    #0,d2
        bne.s   .o
        addq.l  #1,d3
        lsr.l   #1,d3
.w:     move.w  (a0)+,(a1)+
        subq.l  #1,d3
        bne.s   .w
        bra.s   .a
.o:     move.b  (a0)+,(a1)+             ; origen impar: de uno en uno
        subq.l  #1,d3
        bne.s   .o
        bra.s   .a
.f:     movem.l (sp)+,d2-d3/a1
        rts
        even
t_carga:dc.l    SUB_LAR,d_sub,$3000
        dc.l    $9600,s_sec,P_SEC
        dc.l    $3000,d_tonos,P_TON
        dc.l    $3000,d_dif,P_DIF
        dc.l    256,d_db,P_DB
        dc.l    256,d_mues,P_MUES
        dc.l    0
