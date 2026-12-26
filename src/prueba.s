; prueba.s: solo en la version de prueba (construye.py --prueba). Menu para elegir la fase y energia infinita.
; A la fase se llega por el mismo camino que jugando: se empieza en la primera de su ronda y se pasa de una a otra con el codigo del juego ($1AE2A).
; Arrancar directamente en la 2a o la 3a deja al juego sobre las vinetas, con otras pantallas.
R_PRF   equ $ffff5f5b           ; octeto: fase elegida (1-13), bit 6 energia infinita, bit 7 hay que pulsar START por el jugador
R_PRC   equ $ffff5f66           ; octeto: cuadros de calma antes de pasar de fase

pr_menu:lea     VDPC,a5
        move.w  #$8f02,(a5)
        move.l  #$40000000,(a5)         ; letras: el tile es su codigo
        lea     d_letras,a0
        move.w  #128*8-1,d0
.l:     move.l  (a0)+,VDPD
        dbra    d0,.l
        move.l  #$c0000000,(a5)
        lea     .col(pc),a0
        moveq   #31,d0
.c:     move.w  (a0)+,VDPD
        dbra    d0,.c
        lea     .txt(pc),a1
.t:     move.w  (a1)+,d0                ; fila y columna
        bmi.s   .t2
        moveq   #0,d2
        bsr     .pone
        bra.s   .t
.t2:    move.w  #$8144,(a5)
        moveq   #1,d5                   ; fase
        moveq   #0,d6                   ; energia
        moveq   #0,d7                   ; mando anterior: lo que ya venga pulsado no cuenta hasta soltarlo
.pinta: moveq   #1,d4
        lea     .fas(pc),a1
.f:     move.w  d4,d0
        addq.w  #4,d0
        lsl.w   #8,d0
        addi.w  #11,d0
        moveq   #0,d2
        cmp.w   d4,d5
        bne.s   .f1
        move.w  #$2000,d2
.f1:    bsr     .pone
        addq.w  #1,d4
        cmpi.w  #14,d4
        bcs.s   .f
        lea     .no(pc),a1
        tst.w   d6
        beq.s   .e
        lea     .si(pc),a1
.e:     move.w  #20*256+27,d0
        move.w  #$2000,d2
        bsr     .pone
.esp:   btst    #3,5(a5)                ; un refresco
        bne.s   .esp
.esp2:  btst    #3,5(a5)
        beq.s   .esp2
        lea     $a10003,a0
        bsr     lee1
        btst    #5,d1                   ; START va en el bit 3
        bne.s   .s
        bclr    #3,d2
.s:     move.b  d7,d0
        move.b  d2,d7
        not.b   d2
        and.b   d0,d2                   ; recien pulsados
        beq.s   .esp
        btst    #3,d2
        bne.s   .ya
        btst    #5,d2
        beq.s   .1
        subq.w  #1,d5
        bne.s   .1
        moveq   #13,d5
.1:     btst    #4,d2
        beq.s   .2
        addq.w  #1,d5
        cmpi.w  #14,d5
        bcs.s   .2
        moveq   #1,d5
.2:     andi.b  #$c3,d2                 ; izquierda, derecha o cualquier boton
        beq     .pinta
        eori.w  #1,d6
        bra     .pinta
.ya:    lsl.w   #6,d6
        or.w    d6,d5
        ori.w   #$80,d5
        move.b  d5,R_PRF
        move.w  #$8134,(a5)             ; todo como estaba
        moveq   #0,d0
        move.l  #$40000000,(a5)
        move.w  #$3fff,d1
.v:     move.l  d0,VDPD
        dbra    d1,.v
        move.l  #$c0000000,(a5)
        moveq   #31,d1
.v2:    move.l  d0,VDPD
        dbra    d1,.v2
        rts
; texto a1 en fila y columna d0, con la linea de color d2
.pone:  move.w  d0,d1
        lsr.w   #8,d1
        lsl.w   #6,d1
        andi.w  #$ff,d0
        add.w   d1,d0
        add.w   d0,d0
        ori.w   #$4000,d0               ; plano A en $C000
        swap    d0
        move.w  #3,d0
        move.l  d0,(a5)
.p:     moveq   #0,d0
        move.b  (a1)+,d0
        beq.s   .pf
        or.w    d2,d0
        move.w  d0,VDPD
        bra.s   .p
.pf:    move.l  a1,d0
        addq.l  #1,d0
        andi.b  #$fe,d0
        movea.l d0,a1
        rts
.col:   dc.w    $400,$eee,$888,$444,0,0,0,0,0,0,0,0,0,0,0,0
        dc.w    $400,$0ee,$08a,$044,0,0,0,0,0,0,0,0,0,0,0,0
.txt:   dc.w    2*256+7
        dc.b    "MOONWALKER ARCADE - PRUEBA",0
        even
        dc.w    20*256+9
        dc.b    "ENERGIA INFINITA:",0
        even
        dc.w    22*256+6
        dc.b    "ARRIBA/ABAJO: FASE   A: ENERGIA",0
        even
        dc.w    23*256+6
        dc.b    "START: JUGAR",0
        even
        dc.w    25*256+6
        dc.b    "JUGANDO, A+B+C+START: ESTE MENU",0
        even
        dc.w    -1
.fas:   dc.b    " 1  ROUND 1       ",0
        even
        dc.b    " 2  ROUND 2-1     ",0
        even
        dc.b    " 3  ROUND 2-2     ",0
        even
        dc.b    " 4  ROUND 2-3     ",0
        even
        dc.b    " 5  ROUND 3-1     ",0
        even
        dc.b    " 6  ROUND 3-2     ",0
        even
        dc.b    " 7  ROUND 3-3     ",0
        even
        dc.b    " 8  ROUND 4-1     ",0
        even
        dc.b    " 9  ROUND 4-2     ",0
        even
        dc.b    "10  ROUND 4-3     ",0
        even
        dc.b    "11  ROUND 5-1     ",0
        even
        dc.b    "12  ROUND 5-2     ",0
        even
        dc.b    "13  ROUND 5-3 JEFE",0
        even
.no:    dc.b    "NO",0
        even
.si:    dc.b    "SI",0
        even

; en cada refresco, despues de leer los mandos
pr_vint:lea     $a10003,a0
        bsr     lee1
        andi.b  #$30,d0
        andi.b  #$30,d1
        or.b    d1,d0
        bne.s   .1
        move.w  #$2700,sr               ; los cuatro botones: al menu
        jmp     arranca
.1:     move.b  R_PRF,d2
        bpl.s   .2
        tst.w   R_V+v_mon.w
        bne.s   .2
        move.b  #$10,R_V+v_pad+1.w
        move.w  #1,R_V+v_mon.w
.2:     btst    #6,d2
        beq.s   .4
        btst    #0,$ffffe037.w
        beq.s   .3
        move.b  #$40,$ffffda58.w
.3:     btst    #0,$ffffe038.w
        beq.s   .4
        move.b  #$40,$ffffda98.w
.4:     rts

; en $1AC46, donde el juego mira si se ha acabado la fase
pr_fase:andi.b  #$e7,$ffffe036.w
        btst    #0,$ffffe036.w          ; la demostracion no
        bne     .q
        moveq   #0,d0
        move.b  R_PRF,d0
        andi.w  #15,d0
        tst.b   $ffffe126.w
        bne.s   .en
        andi.b  #$7f,R_PRF                   ; empieza la partida: primera fase de la ronda
        subq.w  #2,d0
        bmi.s   .ini
        divu    #3,d0
        mulu    #3,d0
        addq.w  #1,d0
        move.b  d0,$ffffe126.w
.ini:   clr.b   R_PRC
        bra.s   .pasa
.en:    cmp.b   $ffffe126.w,d0
        bls.s   .no
        tst.b   $ffffed42.w
        bne.s   .no
        tst.b   $ffffe082.w
        bne.s   .no
        tst.b   $ffffeb0b.w
        bne.s   .no
        move.b  #$40,$ffffda58.w        ; mientras llega, que no lo maten
        cmpi.b  #12,$ffffe126.w         ; la 13 esta al fondo del ascensor de la 12: que baje sin paradas
        bne.s   .asc
        clr.w   $ffffe1f2.w
        btst    #6,$ffffe1e0.w
        beq.s   .no
        cmpi.b  #8,$ffffe1e1.w          ; el hueco se repite cada $400: del primer piso ($FA08) al ultimo igual ($DA08)
        bne.s   .baj
        cmpi.b  #$fa,$ffffe1ee.w
        bne.s   .baj
        move.b  #$20,$ffffe1e1.w
        subi.b  #$20,$ffffe1ee.w
.baj:   cmpi.b  #$2d,$ffffe1e1.w
        bcs.s   .no
.asc:   addq.b  #1,R_PRC
        cmpi.b  #30,R_PRC
        bcs.s   .q
        clr.b   R_PRC
.pasa:  addq.l  #4,sp
        jmp     $1ae2a
.no:    clr.b   R_PRC
.q:     rts
