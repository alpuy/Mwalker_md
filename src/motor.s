; motor.s: hace de placa System 18 para el programa original de Moonwalker en la Mega Drive.
; El juego corre en su sitio (ROM $400-$7FFFF, RAM $FFC000-$FFFFFF); aqui van fondos, sprites, textos, paletas, mandos y sonido.
VDPD    equ $c00000
VDPC    equ $c00004
; --- VRAM
NRAN    equ 800                 ; ranuras de tiles de fondo (la 0 queda vacia)
TSPR    equ 800                 ; primer tile de la zona de sprites
NTRO    equ 92                  ; trozos de 8 tiles para sprites
VPLA    equ $c000
VPLB    equ $e000
VSAT    equ $f000
VHSC    equ $f400
; --- RAM $FF0000-$FFBFFF
R_PAG   equ $ffff0000           ; 4 pantallas modificables de 4 K
R_TXT   equ $ffff4000           ; texto y registros de desplazamiento ($410000)
R_PAL   equ $ffff5000           ; paleta original ($840000)
R_NOM   equ $ffff6000           ; tablas de nombres A y B
R_RAN   equ $ffff8000           ; tile de escena -> ranura*2
R_FUN   equ $ffffa0e0           ; tabla de fundidos del juego ($40C000); solo la usan escenas con pocos tiles
R_REF   equ $ffffa380           ; usos de cada ranura
R_TIL   equ $ffffa9c0           ; ranura -> tile de escena*2, o siguiente libre
R_SAT   equ $ffffb000
R_V     equ $ffffb280
R_COLA  equ $ffffb380           ; 42 envios de 16 octetos
NCOLA   equ 42
R_PIS   equ $ffffb620           ; pista: en que entrada de R_CKEY puede estar un dibujo (128 octetos)
R_TUS   equ $ffffb6a0           ; ranuras de texto ocupadas (48)
R_DIS   equ $ffffb6d0           ; fundido entre fases: 2 mitades de (origen, destino) x2 y sus marcas
R_HTX   equ $ffffb700           ; huella de cada grupo de 4 letras
R_GTX   equ $ffffb930           ; ranura de cada grupo
R_BTX   equ $ffffba48           ; letras coloreadas a la espera (4 grupos)
R_CKEY  equ $ffffbc48           ; sprites en VRAM: direccion de los datos
R_CINF  equ $ffffbce8           ; primer trozo, trozos
R_CSEL  equ $ffffbd38           ; cuadro en que se uso
R_CTRO  equ $ffffbd60           ; dueno de cada trozo
R_APR   equ $ffffbdbc           ; octeto: refrescos que se le han ido al juego hace poco
R_MODO  equ $ffffbdbd           ; octeto: >0 se dibuja uno de cada dos; baja cuando sobra tiempo
R_SIN   equ $ffff5f67           ; octeto: este paso no se va a dibujar (se decide al empezarlo, en espera; no se preparan sus listas)
R_OCI   equ $ffffbdbe           ; vueltas de espera desde el ultimo dibujo (58 ciclos cada una)
R_BCOL  equ $ffffbdc0           ; columnas para la VRAM (4)
R_SUC   equ $ffffbec0           ; filas cambiadas: 16 pantallas x 2 planos
R_PTR   equ $ffffbf40           ; 16 punteros de pantalla
R_IO    equ $ffffbf80           ; puertos $E400xx
R_BUF   equ $ffffbfa0           ; linea o columna de codigos (hasta 48)
NENT    equ 40
NOCI    equ 600
R_GUA   equ $ffff5ff8           ; filas ya fuera de la ventana que se conservan porque la misma pantalla da la vuelta (un bit por fila, A y B)
R_ULT   equ $ffff5f68           ; ultimo cuadro que se vio en cada ficha
NULT    equ 69
R_ZCL   equ $ffff5ff2           ; ultima clave de zonas ($E118) y su tabla
R_ZTA   equ $ffff5ff4
        rsreset
v_cola  rs.w 1                  ; direccion del siguiente envio
v_ncol  rs.w 1
v_libre rs.w 1
v_falta rs.w 1
v_esc   rs.w 1                  ; escena montada (-1 ninguna)
v_forz  rs.b 1                  ; hay que redibujar todo
v_sal   rs.b 1                  ; pasos del juego sin dibujar desde el ultimo dibujado
v_camb  rs.w 2                  ; plano que hay que redibujar entero (A, B)
v_inm   rs.w 1                  ; envios inmediatos
v_ver   rs.w 1                  ; pantalla encendida
v_tab   rs.l 1                  ; ficha de la escena
v_til   rs.l 1
v_colu  rs.w 2                  ; ventana dibujada de cada plano
v_fila  rs.w 2
v_reg   rs.w 2                  ; pantallas de cada plano
v_wx    rs.w 2
v_wy    rs.w 2
v_flag  rs.w 1                  ; bit n: la pantalla n va entera con prioridad
v_rama  rs.l 1                  ; dueno de cada pantalla modificable
v_barr  rs.w 2
v_ntx   rs.w 1                  ; sprites de texto
v_ftx   rs.b 1
v_desp  rs.b 1                  ; hay una tabla de nombres nueva: el desplazamiento va con ella aunque no haya lista de sprites
v_btx   rs.b 1
v_escr  rs.b 1                  ; el juego esta a medias de escribir una pantalla: sus filas siguen pendientes
v_cuad  rs.w 1
v_pres  rs.w 1
v_pista rs.w 1
v_nsp   rs.w 1
v_cram  rs.w 1                  ; hay colores nuevos
v_hecho rs.w 1
v_plano rs.w 1
v_map   rs.l 1
v_mpri  rs.w 1
v_pad   rs.w 2
v_mon   rs.w 1
v_t1    rs.w 1
v_t2    rs.w 1
v_paso  rs.b 1
v_mom   rs.b 1                  ; que se ve: 0 juego, 1 vinetas, 2 mapa y rotulo, 3 paso de las vinetas al juego (bit 7: por montar)
v_sattx rs.b 1                  ; cambio algun texto
v_esp   rs.b 1                  ; el juego ha acabado su cuadro y espera
;                 ; cambio algun texto
v_orig  rs.l 4                  ; pantalla de ROM de la que salio cada copia
v_haysu rs.w 2                  ; hay filas marcadas en cada plano
v_colo  rs.w 64                 ; colores montados
v_nue   rs.w 1                  ; tiles nuevos en el redibujado en marcha
v_final rs.b 1                  ; primera parte del final
v_pend  rs.b 1                  ; el cuadro no estaba acabado: se dibuja en cuanto lo este
;                 ; primera parte del final
v_cdro  rs.w 1                  ; cuadro del sprite en marcha
v_llen  rs.b 1                  ; trozos que ya no cupieron en este cuadro
v_apur  rs.b 1                  ; la lista de sprites se lleno hace poco: >40 se alternan casi todos, >0 solo los destellos
v_cd    rs.b 1                  ; hay un Mega CD y su procesador trabaja para nosotros
v_cdj   rs.b 1                  ; tiene (o ha acabado) una lista de sprites que aun no se ha enviado
v_total rs.w 0
; con Mega CD la RAM del secuenciador queda libre (sin .w: esta por debajo de $FFFF8000)
R_CDT   equ $ffff5800           ; escrituras de la FM ya recogidas
R_CDM   equ $ffff5802           ; mensajes del compas ya recogidos
R_CDO   equ $ffff5804           ; cuenta y orden de sonido
; con Mega CD: dos listas de fichas de 14 octetos (la que se escribe y la acabada; formato en ordena, sub.s) y sus cuentas, donde sin el van los dibujos en VRAM
R_CDA   equ $ffff5810
CDTAM   equ 66*14
R_CDB   equ R_CDA+CDTAM
R_CDPT  equ R_CKEY              ; siguiente ficha
R_CDW   equ R_CKEY+4            ; principio de la que se escribe
R_CDL   equ R_CKEY+8            ; y final
R_CDR   equ R_CKEY+12           ; la acabada
R_CDN   equ R_CKEY+16           ; octetos que tiene
R_CDFI  equ R_CKEY+18           ; filas del plano A cambiadas desde el ultimo encargo
R_CDCO  equ R_CKEY+22           ; y columnas (64 bits)
; con Mega CD: ranuras sueltas que aun se ven; no se vuelven a usar hasta que suba la tabla de nombres nueva
R_DIF   equ $ffff5f4a           ; primera (0 = ninguna)
R_DIU   equ $ffff5f4c           ; ultima
R_ASC   equ $ffff5f58           ; los dos planos van cada uno por su lado (ascensor): el fondo pierde sus paredes delanteras. Cuadros que quedan
R_ENC   equ $ffff5f5a           ; octeto: la pantalla esta encendida
JEF_SI  equ 10
R_JEF   equ $ffff5f5d           ; octeto: jefe en el plano A (solo con Mega CD): 0 no, JEF_SI si, en medio vaciando el plano
R_JES   equ $ffff5f5e           ; huella de las casillas que hay en la VRAM
R_JEX   equ $ffff5f62           ; donde esta
R_JEY   equ $ffff5f64
R_JUG   equ $ffff5f5c           ; octeto: cuadros seguidos en que el juego ha movido todos sus objetos (hasta 12)
R_DES   equ $ffff5f50           ; desplazamientos que se estan viendo (4 palabras: x A, x B, y A, y B)
v_clav  equ v_map                   ; clave del dibujo que busca sitio (v_map solo se usa al dibujar fondos)
; colores de las lineas 0 y 1 al principio; las otras dos son fijas y se cargan con la escena

V       macro                   ; direccion corta de una variable
        endm

        include "mcd.i"
        org $80000
; ------------------------------------------------------------------ arranque
arranca:
        move.w  #$2700,sr
        lea     VDPC,a5
        tst.w   (a5)
        move.b  $a10001,d0
        andi.b  #15,d0
        beq.s   .sintmss
        move.l  #'SEGA',$a14000
.sintmss:
        lea     regs(pc),a0
        moveq   #(regsf-regs)/2-1,d0
.r:     move.w  (a0)+,(a5)
        dbra    d0,.r
        ; VRAM, CRAM y VSRAM a cero
        move.w  #$8f02,(a5)
        move.l  #$40000000,(a5)
        moveq   #0,d0
        move.w  #$3fff,d1
.v:     move.l  d0,-4(a5)
        dbra    d1,.v
        move.l  #$c0000000,(a5)
        moveq   #31,d1
.c:     move.l  d0,-4(a5)
        dbra    d1,.c
        move.l  #$40000010,(a5)
        moveq   #19,d1
.s:     move.l  d0,-4(a5)
        dbra    d1,.s
        ; RAM
        lea     $ff0000,a0
        move.w  #$3fff,d1
.m:     move.l  d0,(a0)+
        dbra    d1,.m
        ; Z80 y mandos
        move.w  #$100,$a11100
        move.w  #$100,$a11200
        moveq   #$40,d0
        move.b  d0,$a10009
        move.b  d0,$a1000b
        move.b  d0,$a10003
        move.b  d0,$a10005
        jsr     snd_ini
        jsr     cd_ini
        ; motor
        lea     R_COLA.w,a0
        moveq   #NCOLA-1,d0
.q:     move.l  #$8f029400,(a0)+
        move.l  #$93009700,(a0)+
        move.l  #$96009500,(a0)+
        clr.l   (a0)+
        dbra    d0,.q
        move.w  #R_COLA,R_V+v_cola.w
        move.w  #-1,R_V+v_esc.w
        bsr     p_limpia
        lea     R_CTRO.w,a0
        moveq   #NTRO/4-1,d0
.t:     move.l  #-1,(a0)+
        dbra    d0,.t
        lea     R_IO.w,a0
        moveq   #-1,d0
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.b  #$ff,R_IO+$b.w          ; interruptores
        move.b  #$fd,R_IO+$d.w
        ; lo que el programa de arranque de la placa deja escrito
        moveq   #-1,d0
        move.l  d0,$ffffe0d0.w
        move.l  d0,$ffffe0a0.w
        move.b  d0,$ffffe0cc.w
        move.b  d0,$ffffe09c.w
        move.w  #$e200,$ffffe130.w
        move.w  #$f400,$ffffe132.w
        lea     $ffffff00.w,sp
        if PRU
        jsr     pr_menu
        endif
        move.w  #$8174,(a5)             ; interrupcion y DMA
        jmp     $4c0
regs:   dc.w    $8004,$8134,$8200+(VPLA>>10),$8300,$8400+(VPLB>>13),$8500+(VSAT>>9),$8600,$8700,$8aff,$8b00,$8c81,$8d00+(VHSC>>10),$8f02,$9001,$9100,$9200
regsf:
fallo:  move.w  #$2700,sr
        move.w  #$8174,VDPC
        move.l  #$c0000000,VDPC
        move.w  #$000e,VDPD
.x:     stop    #$2700
        bra.s   .x
nada:   rte

; ------------------------------------------------------------------ interrupcion vertical
vint:   movem.l d0-d7/a0-a6,-(sp)
        lea     VDPC,a5
        tst.w   R_V+v_ver.w
        beq.s   .atiempo
        move.b  4(a5),d0                ; si el dibujo del cuadro anterior ha retrasado la interrupcion ya no hay tiempo de enviar nada:
        cmpi.b  #$e0,d0                 ; fuera del retrazado la VRAM va a paso de tortuga
        bcs.s   .tarde
        cmpi.b  #$e5,d0
        bcs.s   .atiempo
.tarde: jsr     sonar
        bsr     mandos
        bsr     sonido
        addq.w  #1,$ffffe128.w
        bset    #2,$ffffe02e.w
        cmpi.b  #1,$ffffe037.w
        bne.s   .tq
        tst.w   $ffffe02c.w
        bpl.s   .td
        tst.b   R_V+v_esp.w
        beq.s   .tq
.td:    cmpi.b  #8,R_V+v_pend.w
        bcs     .deb1
.tq:    movem.l (sp)+,d0-d7/a0-a6
        rte
.atiempo:
        tst.b   R_V+v_cdj.w             ; el otro procesador ha acabado con la lista? Se le espera un poco; si no, este refresco no envia nada
        beq.s   .cd1
        moveq   #90,d1
.cd0:   btst    #0,$a12003
        bne.s   .cd1
        dbra    d1,.cd0
        bra.s   .tarde
.cd1:   tst.l   R_JES
        beq.s   .cd7
        cmpi.b  #JEF_SI,R_JEF
        beq.s   .cd7
        bsr     jef_borra
.cd7:
        tst.b   R_V+v_desp.w            ; con tablas enteras en la cola el retrazado no da para todo: el desplazamiento, lo primero
        beq.s   .cd5
        bsr     despl
.cd5:   ; envios preparados
        lea     R_COLA.w,a0
        move.w  R_V+v_cola.w,d0
        sub.w   a0,d0
        lsr.w   #4,d0
        bra.s   .c1
.c0:    move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
.c1:    dbra    d0,.c0
        move.w  #$8f02,(a5)
        move.w  #R_COLA,R_V+v_cola.w
        clr.w   R_V+v_ncol.w
        clr.b   R_V+v_btx.w
        tst.b   R_V+v_cdj.w
        beq.s   .cd2
        bsr     cd_envios
.cd2:   tst.w   R_V+v_hecho.w
        bne.s   .sih
        bra.s   .nosp
.sih:
        tst.b   R_V+v_cd.w
        beq.s   .cd6
        cmpi.b  #$e0,4(a5)              ; los envios se han comido el retrazado: la lista de sprites, en el siguiente, que si no salen cortados
        bcs     .nosp
.cd6:   clr.w   R_V+v_hecho.w
        tst.b   R_V+v_cd.w
        beq.s   .cd4
        bsr     cd_sat
        bra.s   .cd3
.cd4:   ; tabla de sprites
        move.l  #$94019340,(a5)
        move.l  #$97000000|(((R_SAT>>17)&$7f)<<16)|$9600|((R_SAT>>9)&$ff),(a5)
        move.w  #$9500|((R_SAT>>1)&$ff),(a5)
        move.l  #$40000080|((VSAT&$3fff)<<16)|(VSAT>>14),R_V+v_t1.w
        move.w  R_V+v_t1.w,(a5)
        move.w  R_V+v_t2.w,(a5)
.cd3:   bsr     despl
.nosp:  tst.w   R_V+v_cram.w
        beq     .nocr
        clr.w   R_V+v_cram.w
        lea     R_V+v_colo.w,a0
        move.l  #$c0000000,(a5)
        rept    32
        move.l  (a0)+,-4(a5)
        endr
.nocr:  move.w  #$8134,d0
        tst.w   R_V+v_ver.w
        beq.s   .ap
        moveq   #$74,d0
        ori.w   #$8100,d0
        tst.b   R_V+v_cd.w              ; con Mega CD se enciende solo dentro del retrazado: nada de cuadros a medias
        beq.s   .ap
        tst.b   R_ENC
        bne.s   .ap
        st      R_ENC
.ap3:   cmpi.b  #$e0,4(a5)              ; (apagada, el bit de retrazado esta siempre puesto: hay que mirar la linea)
        bcs.s   .ap3
.ap:    move.w  d0,(a5)
        jsr     sonar
        bsr     mandos
        bsr     sonido
        addq.w  #1,$ffffe128.w
        bset    #2,$ffffe02e.w
        ; cada refresco es un paso del juego. Si aun no ha acabado el anterior, se le apunta y lo hara en cuanto pueda (espera)
        cmpi.b  #1,$ffffe037.w
        bne.s   .lis
        tst.w   R_V+v_ver.w
        beq.s   .lis
        tst.b   R_V+v_esp.w
        beq.s   .oc
        tst.b   R_V+v_pend.w
        bne.s   .debe
        tst.w   $ffffe02c.w
        bmi.s   .debe
        bra.s   .lis2
.oc:    tst.w   $ffffe02c.w
        bmi.s   .lis
        movea.l 62(sp),a0               ; hay sitios del juego que esperan por su cuenta: tst.w $E02C / beq o bpl
        cmpi.l  #$4a78e02c,(a0)
        beq.s   .lis
        cmpi.w  #$67fa,(a0)
        beq.s   .lis
        cmpi.w  #$6afa,(a0)
        beq.s   .lis
.debe:  cmpi.b  #8,R_V+v_pend.w         ; un paso larguisimo (carga de un trozo de mapa): contadores, fundidos y fondo siguen desde aqui.
                                        ; antes no, que un paso servido desde aqui no pasa por espera y se queda sin dibujar
        bcs.s   .deb1
        tst.b   R_V+v_esp.w
        bne.s   .tope
        move.b  #1,R_V+v_paso.w
        bra.s   .lis2
.deb1:  addq.b  #1,R_V+v_pend.w
.tope:  clr.b   R_V+v_paso.w
        movem.l (sp)+,d0-d7/a0-a6
        rte
.lis:   tst.b   R_V+v_pend.w
        beq.s   .lis2
        clr.b   R_V+v_pend.w
        move.b  #1,R_V+v_paso.w
.lis2:
        ; si en el cuadro anterior el juego no paso por el volcado de sprites, los fondos se ponen al dia igual
        tst.b   R_V+v_paso.w
        beq.s   .pr
        clr.b   R_V+v_paso.w
        bra.s   .fin
.pr:    bsr     prep_sin
.fin:   movem.l (sp)+,d0-d7/a0-a6
        jmp     $1d0a

; desplazamientos de los planos (a5 = VDPC)
despl:
        clr.b   R_V+v_desp.w
        tst.b   R_V+v_cd.w
        beq.s   .nds
        move.l  R_V+v_wx.w,R_DES
        move.l  R_V+v_wy.w,R_DES+4
.nds:
        move.l  #$40000000|((VHSC&$3fff)<<16)|(VHSC>>14),(a5)
        move.w  R_V+v_wx.w,d0
        neg.w   d0
        move.w  R_V+v_wy.w,d1
        cmpi.b  #JEF_SI,R_JEF
        bne.s   .nje
        move.w  R_JEX,d0
        move.w  R_JEY,d1
        neg.w   d1
.nje:   move.w  d0,-4(a5)
        move.w  R_V+v_wx+2.w,d0
        neg.w   d0
        move.w  d0,-4(a5)
        move.l  #$40000010,(a5)
        move.w  d1,-4(a5)
        move.w  R_V+v_wy+2.w,-4(a5)
        rts

; $3086: el juego espera al siguiente cuadro
espera: move.b  #1,R_V+v_esp.w
        cmpi.b  #3,R_V+v_pend.w         ; mas de tres no se deben: entonces si va a camara lenta
        bls.s   .l
        move.b  #3,R_V+v_pend.w
.l:     addq.w  #1,R_OCI.w
        tst.w   $ffffe02c.w
        bmi.s   .ir
        tst.b   R_V+v_pend.w
        beq.s   .l
        ; la interrupcion ya paso: su trabajo se hace ahora, como si acabase de llegar
        subq.b  #1,R_V+v_pend.w
        pea     espera(pc)
        move.w  sr,-(sp)
        move.w  #$2700,sr
        jmp     $1d0a
.ir:    clr.b   R_V+v_esp.w
        clr.w   $ffffe02c.w
        ; el paso que empieza, se dibujara? En las escenas cargadas uno de cada dos, o de cada tres si se debe mucho
        tst.b   R_MODO.w
        beq.s   .todo
        cmpi.b  #1,$ffffe037.w
        bne.s   .todo
        tst.b   R_V+v_sal.w
        beq.s   .no
        cmpi.b  #3,R_V+v_sal.w
        bcc.s   .todo
        cmpi.b  #2,R_V+v_pend.w         ; aqui ya va descontado este paso: con 2 mas esta a punto de frenarse
        bcs.s   .todo
.no:    st      R_SIN
        rts
.todo:  clr.b   R_SIN
        rts

; el juego llega aqui ($1E1C) con los registros de desplazamiento y la lista de sprites del cuadro ya puestos
e_prep: move.b  #1,R_V+v_paso.w
        tst.b   R_V+v_esp.w
        bne.s   .e0
        tst.b   R_SIN                   ; en mitad de un paso: se repite la lista de antes, si es que esta completa
        bne     .e5
        tst.b   R_MODO.w
        beq     .e5
        bsr     prep_sin
        jmp     $1e50
.e0:    tst.b   R_SIN
        beq.s   .e1
        cmpi.b  #1,$ffffe037.w
        beq.s   .salta
        clr.b   R_MODO.w
        bra.s   .salta
.e1:    cmpi.b  #1,$ffffe037.w
        bne.s   .dib
        tst.w   R_V+v_ver.w
        beq.s   .dib
        tst.w   R_V+v_hecho.w           ; lo ultimo preparado aun no ha subido
        bne.s   .salta
        cmpi.b  #3,R_V+v_sal.w
        bcc.s   .dib
        tst.b   R_V+v_pend.w
        beq.s   .dib
        tst.b   R_MODO.w
        bne.s   .dib
        ; se debe mas de un paso: primero se pone al dia, y si pasa a menudo se dibuja la mitad
.e4:    addq.b  #8,R_APR.w
        cmpi.b  #40,R_APR.w
        bcs.s   .salta
        clr.b   R_APR.w
        move.b  #30,R_MODO.w
.salta: addq.b  #1,R_V+v_sal.w
        jmp     $1e50
.dib:   clr.b   R_V+v_sal.w
        tst.b   R_MODO.w
        beq.s   .e3
        cmpi.w  #NOCI,R_OCI.w           ; sobra tiempo para dibujarlos todos?
        bcs.s   .e2
        subq.b  #1,R_MODO.w
        bra.s   .e3
.e2:    cmpi.b  #28,R_MODO.w
        bcc.s   .e3
        addq.b  #2,R_MODO.w
.e3:    clr.w   R_OCI.w
.e5:    bsr     fondo
        tst.w   R_V+v_ver.w
        beq.s   .n
        bsr     leyenda
        bsr     textos
        tst.b   R_V+v_cd.w
        bne.s   .cd
        bsr     sprites
        bra.s   .n
.cd:    bsr     cd_sprites
.n:     bsr     colores
        move.w  #1,R_V+v_hecho.w
        jmp     $1e50
; en la pantalla del titulo, donde se pulsa START, un letrero dice si se ha encontrado un Mega CD
FILEY   equ R_TXT+26*128+48+2
leyenda:tst.b   R_V+v_cd.w
        beq.s   .q
        cmpi.w  #5,R_V+v_esc.w
        bne.s   .q
        lea     FILEY,a0
        move.l  R_TXT+16*128+48+20,d0   ; "GA" de GAME CONCEPT & DESIGN
        andi.l  #$1ff01ff,d0
        cmpi.l  #$470041,d0
        bne.s   .no
        cmpi.w  #'S',(a0)
        beq.s   .q
        lea     .txt(pc),a1
        moveq   #0,d0
.p:     move.b  (a1)+,d0
        beq.s   .q
        move.w  d0,(a0)+
        bra.s   .p
.no:    cmpi.w  #'S',(a0)               ; el juego ha pasado a otra cosa
        bne.s   .q
        cmpi.w  #'e',2(a0)
        bne.s   .q
        moveq   #25,d0
.b:     clr.w   (a0)+
        dbra    d0,.b
.q:     rts
.txt:   dc.b    $53,$65,$67,$61,$2f,$4d,$65,$67,$61,$20,$43,$44,$20,$62,$6f,$6f,$73,$74,$20,$65,$6e,$61,$62,$6c,$65,$64,0     ; Sega/Mega CD boost enabled
        even
prep_sin:
        bsr     fondo
        tst.w   R_V+v_ver.w
        beq.s   .n
        bsr     textos
.n:     bra     colores

; ------------------------------------------------------------------ mandos
; d0 = botones de la placa (activos a 0), d1.b = START
lee1:   move.b  #$40,(a0)
        nop
        nop
        nop
        move.b  (a0),d0                 ; . . C B R L D U
        move.b  #0,(a0)
        nop
        nop
        nop
        move.b  (a0),d1                 ; . . S A 0 0 D U
        move.b  #$40,(a0)
        moveq   #-1,d2
        btst    #0,d0
        bne.s   .1
        bclr    #5,d2                   ; arriba
.1:     btst    #1,d0
        bne.s   .2
        bclr    #4,d2                   ; abajo
.2:     btst    #2,d0
        bne.s   .3
        bclr    #7,d2                   ; izquierda
.3:     btst    #3,d0
        bne.s   .4
        bclr    #6,d2                   ; derecha
.4:     btst    #4,d0
        bne.s   .5
        bclr    #0,d2                   ; B: ataque
.5:     btst    #5,d0
        bne.s   .6
        bclr    #1,d2                   ; C: baile
.6:     btst    #4,d1
        bne.s   .7
        bclr    #0,d2                   ; A: ataque
.7:     rts
mandos: lea     $a10003,a0
        bsr.s   lee1
        move.b  d2,R_IO+1.w
        moveq   #-1,d3
        btst    #5,d1
        bne.s   .n1
        bclr    #4,d3
.n1:    addq.l  #2,a0
        bsr     lee1
        move.b  d2,R_IO+3.w
        btst    #5,d1
        bne.s   .n2
        bclr    #5,d3
.n2:    ; START: si no hay credito echa la moneda y despues pulsa el boton de la placa
        not.b   d3                      ; botones START pulsados ahora ($10 y $20)
        move.b  R_V+v_pad.w,d0
        not.b   d0
        and.b   d3,d0                   ; recien pulsados
        move.b  d3,R_V+v_pad.w
        moveq   #-1,d3
        move.w  R_V+v_mon.w,d1
        bne.s   .en
        tst.b   d0
        beq.s   .listo
        move.b  d0,R_V+v_pad+1.w
        moveq   #1,d1
.en:    cmpi.w  #8,d1
        bcc.s   .m1
        tst.b   $ffffe000.w
        beq.s   .mon
        moveq   #20,d1
        bra.s   .listo
.mon:   bclr    #1,d3
        addq.w  #1,d1
        bra.s   .listo
.m1:    addq.w  #1,d1
        cmpi.w  #21,d1
        bcs.s   .listo
        cmpi.w  #28,d1
        bcc.s   .fin
        move.b  R_V+v_pad+1.w,d0
        not.b   d0
        and.b   d0,d3
        bra.s   .listo
.fin:   moveq   #0,d1
.listo: move.w  d1,R_V+v_mon.w
        move.b  d3,R_IO+9.w
        if PRU
        jmp     pr_vint
        endif
        rts

sonido: move.b  $ffffedfe.w,d0
        cmpi.b  #-1,d0
        beq.s   .n
        move.b  #-1,$ffffedfe.w
        tst.b   R_V+v_cd.w
        bne     cd_orden
        jmp     snd_orden
.n:     rts

; ------------------------------------------------------------------ cola de envios a la VRAM
; d0.l origen, d1.w destino, d2.w palabras (<256). Usa a5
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
        move.w  R_V+v_cola.w,a5
        cmpa.w  #R_COLA+(NCOLA-8)*16,a5
        bcs.s   .cabe
        btst    #22,d0                  ; los ultimos huecos son para filas, columnas y tablas (vienen de la RAM): esas no pueden ir sueltas
        beq.s   .ya
        cmpa.w  #R_COLA+NCOLA*16,a5
        bcc.s   .ya
.cabe:  tst.w   R_V+v_inm.w
        bne.s   .ya
        move.b  #2,1(a5)
        move.b  #0,3(a5)
        movep.l d0,5(a5)
        move.l  d1,12(a5)
        lea     16(a5),a5
        move.w  a5,R_V+v_cola.w
        rts
.ya:    ; envio inmediato con la cuenta hecha en la pila
        lea     -16(sp),sp
        move.l  #$8f029400,(sp)
        move.l  #$93009700,4(sp)
        move.l  #$96009500,8(sp)
        movep.l d0,5(sp)
        move.l  d1,12(sp)
        lea     VDPC,a5
        move.l  (sp)+,(a5)
        move.l  (sp)+,(a5)
        move.l  (sp)+,(a5)
        move.w  (sp)+,(a5)
        move.w  (sp)+,(a5)
        rts

; ------------------------------------------------------------------ pantallas de tiles
; vacia todas
p_limpia:
        movem.l d0-d1/a0,-(sp)
        lea     R_PTR.w,a0
        moveq   #15,d1
.a:     move.l  #pag_cero,(a0)+
        dbra    d1,.a
        moveq   #-1,d0
        move.l  d0,R_V+v_rama.w
        lea     R_SUC.w,a0
        moveq   #31,d1
.b:     move.l  d0,(a0)+
        dbra    d1,.b
        move.l  d0,R_V+v_haysu.w
        clr.w   R_V+v_flag.w
        movem.l (sp)+,d0-d1/a0
        rts
; pantalla d0 -> puntero d1 (de ROM); se marca cambiada
p_pon:  movem.l d0/d2/a0,-(sp)
        andi.w  #15,d0
        ; suelta la copia en RAM si la habia
        lea     R_V+v_rama.w,a0
        moveq   #3,d2
.a:     cmp.b   (a0)+,d0
        bne.s   .b
        move.b  #-1,-1(a0)
.b:     dbra    d2,.a
        move.w  R_V+v_flag.w,d2
        bclr    d0,d2
        move.w  d2,R_V+v_flag.w
        lsl.w   #2,d0
        lea     R_PTR.w,a0
        move.l  d1,(a0,d0.w)
        lea     R_SUC.w,a0
        moveq   #-1,d2
        move.l  d2,(a0,d0.w)
        move.l  d2,64(a0,d0.w)
        move.l  d2,R_V+v_haysu.w
        movem.l (sp)+,d0/d2/a0
        rts
; pantalla d0 -> a0 = copia en RAM, creandola si hace falta. Conserva el resto
p_ram:  andi.w  #15,d0
        lsl.w   #2,d0
        lea     R_PTR.w,a0
        move.l  (a0,d0.w),a0
        lsr.w   #2,d0
        cmpa.l  #$ff0000,a0
        bcc     .ya
        movem.l d0-d4/a1-a3,-(sp)
        lea     R_V+v_rama.w,a1
        moveq   #0,d1
.a:     tst.b   (a1,d1.w)
        bmi.s   .hay
        addq.w  #1,d1
        cmpi.w  #4,d1
        bcs.s   .a
        ; no queda ninguna: se quita la primera que no este a la vista
        moveq   #0,d1
.q:     move.b  (a1,d1.w),d2
        bsr     p_visible
        beq.s   .roba
        addq.w  #1,d1
        cmpi.w  #3,d1
        bcs.s   .q
        moveq   #3,d1
.roba:  moveq   #0,d2
        move.b  (a1,d1.w),d2
        lsl.w   #2,d2
        lea     R_PTR.w,a2
        move.w  d1,d3
        lsl.w   #2,d3
        lea     R_V+v_orig.w,a3
        move.l  (a3,d3.w),(a2,d2.w)     ; vuelve a la de ROM que habia
.hay:   move.b  d0,(a1,d1.w)
        move.w  d1,d3
        lsl.w   #2,d3
        lea     R_V+v_orig.w,a3
        move.l  a0,(a3,d3.w)
        lea     $ff0000,a2
        moveq   #0,d2
        move.w  d1,d2
        lsl.w   #8,d2
        lsl.w   #4,d2
        adda.l  d2,a2                   ; destino
        move.l  a2,a3
        cmpa.l  #$80000,a0
        bcs.s   .lineal
        ; por bloques de 4x4
        moveq   #7,d4
.by:    moveq   #15,d3
.bx:    moveq   #0,d0
        move.w  (a0)+,d0
        lsl.l   #5,d0
        lea     d_bloques,a1
        adda.l  d0,a1
        move.l  (a1)+,(a2)+
        move.l  (a1)+,(a2)+
        move.l  (a1)+,120(a2)
        move.l  (a1)+,124(a2)
        move.l  (a1)+,248(a2)
        move.l  (a1)+,252(a2)
        move.l  (a1)+,376(a2)
        move.l  (a1)+,380(a2)
        dbra    d3,.bx
        lea     384(a2),a2
        dbra    d4,.by
        bra.s   .fin
.lineal: move.w #1023,d0
.l:     move.l  (a0)+,(a2)+
        dbra    d0,.l
.fin:   move.l  a3,a0
        movem.l (sp)+,d0-d4/a1-a3
        ; el puntero se cambia al final: la interrupcion no debe ver una copia a medias
        movem.l d1/a1,-(sp)
        move.w  R_V+v_flag.w,d1
        btst    d0,d1
        beq.s   .np
        bsr     p_alta
.np:    move.w  d0,d1
        lsl.w   #2,d1
        lea     R_PTR.w,a1
        move.l  a0,(a1,d1.w)
        move.w  R_V+v_flag.w,d1
        bclr    d0,d1
        move.w  d1,R_V+v_flag.w
        movem.l (sp)+,d1/a1
.ya:    rts
; las 2048 casillas de a0 con prioridad
p_alta: movem.l d0-d1/a0,-(sp)
        move.l  #$80008000,d0
        move.w  #1023,d1
.a:     or.l    d0,(a0)+
        dbra    d1,.a
        movem.l (sp)+,d0-d1/a0
        rts
; d2 = pantalla: Z=0 si esta en los registros de algun plano
p_visible:
        movem.l d0-d1/d3,-(sp)
        move.l  R_TXT+$e80,d1
        moveq   #7,d3
.a:     move.w  d1,d0
        andi.w  #15,d0
        cmp.b   d2,d0
        beq.s   .si
        lsr.l   #4,d1
        dbra    d3,.a
        btst    #1,$ffffed42.w          ; fundido en marcha: su destino tampoco se toca
        beq.s   .no
        move.w  $ffffed48.w,d1
        moveq   #3,d3
.b:     move.w  d1,d0
        andi.w  #15,d0
        cmp.b   d2,d0
        beq.s   .si
        lsr.w   #4,d1
        dbra    d3,.b
.no:    movem.l (sp)+,d0-d1/d3
        cmp.w   d2,d2
        rts
.si:    movem.l (sp)+,d0-d1/d3
        andi.w  #$fffb,ccr
        rts

; --- ganchos del juego
; $2B6E: borra las 16 pantallas
g_borra: bra    p_limpia
; $7AEC: las pantallas 1-3 al relleno $4C0
g_llena: movem.l d0-d1,-(sp)
        move.l  #pag_4c0,d1
        moveq   #1,d0
        bsr     p_pon
        moveq   #2,d0
        bsr     p_pon
        moveq   #3,d0
        bsr     p_pon
        movem.l (sp)+,d0-d1
        lea     $401000,a2
        jmp     $7b00
; $20122: descomprime la pantalla d3 desde a3
g_descomp:
        movem.l d0-d1/a0,-(sp)
        lea     d_paginas,a0
.a:     move.l  (a0)+,d1
        beq.s   .no
        cmp.l   a3,d1
        beq.s   .si
        addq.l  #4,a0
        bra.s   .a
.si:    move.l  (a0),d1
        move.w  d3,d0
        bsr     p_pon
.no:    movem.l (sp)+,d0-d1/a0
        jmp     $200ce
; $7B40: d1+1 rectangulos de la lista a0 sobre a2
g_rect: movem.l d0/d2-d7/a3-a6,-(sp)
        st      R_V+v_escr.w
        move.l  a2,d0                   ; una lista conocida sobre una pagina lisa ya esta compuesta en la ROM
        rol.w   #4,d0
        andi.w  #15,d0
        move.w  d0,d2
        lsl.w   #2,d2
        lea     R_PTR.w,a3
        move.l  (a3,d2.w),d3
        lea     d_listas,a4
.l:     move.l  (a4)+,d4
        beq.s   .no
        cmp.l   a0,d4
        bne.s   .o
        cmp.l   (a4),d3
        beq.s   .si
.o:     lea     12(a4),a4
        bra.s   .l
.si:    move.l  8(a4),d1
        bsr     p_pon
        move.l  4(a4),a0
        moveq   #-1,d1
        clr.b   R_V+v_escr.w
        movem.l (sp)+,d0/d2-d7/a3-a6
        rts
.no:    moveq   #0,d7
.r:     move.l  a2,a1
        adda.w  (a0)+,a1
        move.w  (a0)+,d2                ; ancho-1
        move.w  (a0)+,d3                ; alto-1
        move.w  (a0)+,d5                ; codigo base
.f:     bsr     dir_ram
        move.w  d2,d4
.c:     move.b  (a0)+,d7
        move.w  d5,d6
        add.w   d7,d6
        move.w  d6,(a4)+
        dbra    d4,.c
        lea     $80(a1),a1
        dbra    d3,.f
        move.l  a0,d4
        btst    #0,d4
        beq.s   .p
        addq.l  #1,a0
.p:     dbra    d1,.r
        clr.b   R_V+v_escr.w
        movem.l (sp)+,d0/d2-d7/a3-a6
        rts
; a1 = direccion de la placa ($40xxxx) -> a4 en RAM; marca la fila
dir_ram: movem.l d0-d2/a0/a2,-(sp)
        move.l  a1,d1
        move.w  d1,d0
        rol.w   #4,d0
        bsr     p_ram
        andi.w  #$fff,d1
        lea     (a0,d1.w),a4
        lsr.w   #7,d1                   ; fila
        andi.w  #15,d0
        lsl.w   #2,d0
        lea     R_SUC.w,a2
        adda.w  d0,a2
        move.l  (a2),d2
        bset    d1,d2
        move.l  d2,(a2)
        move.l  64(a2),d2
        bset    d1,d2
        move.l  d2,64(a2)
        move.l  #-1,R_V+v_haysu.w
        movem.l (sp)+,d0-d2/a0/a2
        rts
; $7BB4: borra d4+1 x d5+1 desde a1
g_hueco: move.l a4,-(sp)
        st      R_V+v_escr.w
.f:     bsr     dir_ram
        move.w  d4,d6
.c:     clr.w   (a4)+
        dbra    d6,.c
        lea     $80(a1),a1
        dbra    d5,.f
        clr.b   R_V+v_escr.w
        move.l  (sp)+,a4
        rts
; $20232: empieza un fundido entre fases: se preparan las cuatro pantallas de origen (ED46) y de destino (ED48)
g_dis0: movem.l d1-d6/a0-a2,-(sp)
        lea     R_DIS.w,a2
        moveq   #12,d6                  ; nibble: 3,2 (mitad de arriba), 1,0
.a:     move.w  $ffffed46.w,d4
        lsr.w   d6,d4
        andi.w  #15,d4
        move.w  d4,d2
        lsl.w   #2,d2
        lea     R_PTR.w,a0
        move.l  (a0,d2.w),d3
        andi.l  #$ffffff,d3
        move.w  R_V+v_flag.w,d1
        btst    d4,d1
        beq.s   .np
        bset    #31,d3
.np:    move.l  d3,(a2)+
        move.w  $ffffed48.w,d0
        lsr.w   d6,d0
        andi.w  #15,d0
        bsr     p_ram
        move.l  a0,(a2)+
        lsl.w   #2,d0
        addi.w  #R_SUC,d0
        move.w  d6,d1
        andi.w  #4,d1
        beq.s   .seg
        move.w  d0,8(a2)                ; primera pareja: su marca va tras la segunda
        bra.s   .s
.seg:   move.w  d0,2(a2)
        addq.l  #4,a2
.s:     subq.w  #4,d6
        bpl.s   .a
        movem.l (sp)+,d1-d6/a0-a2
        move.b  $ffffed4a.w,d0
        andi.w  #$3f,d0
        rts
; $202E2: siguiente angulo del circulo de radio d5. El original da 65 por octavo a todos los radios: a los pequenos les sobran
g_paso: moveq   #4,d0
        btst    #1,$ffffe088.w          ; pantalla apagada: no hay nada que ver, directo a la copia final
        beq.s   .fin
        cmpi.w  #26,d5              ; con 27 o mas ya se saltaria casillas
        bcc.s   .a
        moveq   #8,d0
        cmpi.w  #16,d5
        bcc.s   .a
        moveq   #16,d0
        cmpi.w  #8,d5
        bcc.s   .a
        moveq   #32,d0
.a:     adda.w  d0,a1
        adda.w  d0,a2
        lsr.w   #1,d0
        sub.w   d0,d4
        rts
.fin:   moveq   #49,d5
        moveq   #-1,d4
        rts
; $203B2: una casilla del fundido (d0 columna, d1 fila) en las dos parejas de pantallas
g_casilla:
        cmpi.w  #64,d0
        bcc     .fuera
        cmpi.w  #64,d1
        bcc     .fuera
        movem.l d2-d3/a1-a2,-(sp)
        lea     R_DIS.w,a2
        bclr    #5,d1
        beq.s   .a
        lea     20(a2),a2
.a:     move.w  d1,d4
        lsl.w   #7,d4
        move.w  d0,d5
        lsr.w   #1,d5
        andi.w  #$1e,d5
        move.w  d1,d6
        andi.w  #$1c,d6
        lsl.w   #3,d6
        or.w    d6,d5                   ; bloque*2
        add.w   d0,d0
        add.w   d0,d4                   ; casilla*2
        andi.w  #6,d0
        move.w  d1,d6
        andi.w  #3,d6
        lsl.w   #3,d6
        or.w    d0,d6                   ; dentro del bloque
        moveq   #1,d0
        lsl.l   d1,d0                   ; bit de la fila
        bsr.s   .una
        addq.l  #8,a2
        bsr.s   .una
        movem.l (sp)+,d2-d3/a1-a2
.fuera: rts
.una:   move.l  (a2),d1
        move.l  d1,a0
        andi.l  #$ffffff,d1
        cmpi.l  #$ff0000,d1
        bcc.s   .lin
        cmpi.l  #$80000,d1
        bcs.s   .lin
        moveq   #0,d2
        move.w  (a0,d5.w),d2
        lsl.l   #5,d2
        lea     d_bloques,a1
        adda.l  d2,a1
        move.w  (a1,d6.w),d2
        bra.s   .b
.lin:   move.w  (a0,d4.w),d2
.b:     tst.b   (a2)
        bpl.s   .c
        ori.w   #$8000,d2
.c:     move.l  4(a2),a1
        cmp.w   (a1,d4.w),d2
        beq.s   .ya
        move.w  d2,(a1,d4.w)
        ; marca: 16(ficha) y 18(ficha)
        move.w  a2,d1
        subi.w  #R_DIS,d1
        cmpi.w  #20,d1
        bcs.s   .d
        subi.w  #20,d1
        movea.w R_DIS+36.w,a1
        tst.w   d1
        beq.s   .e
        movea.w R_DIS+38.w,a1
        bra.s   .e
.d:     movea.w R_DIS+16.w,a1
        tst.w   d1
        beq.s   .e
        movea.w R_DIS+18.w,a1
.e:     or.l    d0,(a1)
        or.l    d0,64(a1)
        move.l  #-1,R_V+v_haysu.w
.ya:    rts
; codigo de la casilla d0,d1 de la pantalla d2>>12 -> d2
palabra: movem.l d0-d1/d3-d4/a0,-(sp)
        rol.w   #4,d2
        andi.w  #15,d2
        move.w  d2,d4
        lsl.w   #2,d2
        lea     R_PTR.w,a0
        move.l  (a0,d2.w),a0
        cmpa.l  #$80000,a0
        bcs.s   .lin
        cmpa.l  #$ff0000,a0
        bcc.s   .lin
        move.w  d1,d3
        andi.w  #$1c,d3
        lsl.w   #3,d3
        move.w  d0,d2
        lsr.w   #1,d2
        andi.w  #$1e,d2
        add.w   d2,d3
        moveq   #0,d2
        move.w  (a0,d3.w),d2
        lsl.l   #5,d2
        lea     d_bloques,a0
        adda.l  d2,a0
        andi.w  #3,d1
        lsl.w   #3,d1
        andi.w  #3,d0
        add.w   d0,d0
        add.w   d0,d1
        move.w  (a0,d1.w),d2
        bra.s   .f
.lin:   lsl.w   #7,d1
        add.w   d0,d0
        add.w   d0,d1
        move.w  (a0,d1.w),d2
.f:     move.w  R_V+v_flag.w,d3
        btst    d4,d3
        beq.s   .n
        ori.w   #$8000,d2
.n:     movem.l (sp)+,d0-d1/d3-d4/a0
        rts
; $202FC: fin del fundido: las cuatro pantallas pasan de ED46 a ED48 (el puntero basta si son de ROM)
g_copias: movem.l d0-d4/a0-a1,-(sp)
        moveq   #3,d4
        move.w  $ffffed46.w,d2
        move.w  $ffffed48.w,d3
.a:     bsr     copia
        lsr.w   #4,d2
        lsr.w   #4,d3
        dbra    d4,.a
        movem.l (sp)+,d0-d4/a0-a1
        jmp     $203a6
; pantalla d2 -> pantalla d3
copia:  movem.l d0-d3/a0-a1,-(sp)
        move.w  d2,d0
        andi.w  #15,d0
        andi.w  #15,d3
        cmp.w   d0,d3
        beq.s   .fin
        move.w  d0,d2
        lsl.w   #2,d0
        lea     R_PTR.w,a0
        move.l  (a0,d0.w),d1
        cmpi.l  #$ff0000,d1
        bcc.s   .ram
        move.w  d3,d0
        bsr     p_pon
        bra.s   .fl
.ram:   move.w  d3,d0
        bsr     p_ram
        move.l  a0,a1
        move.l  d1,a0
        move.w  #1023,d1
.c:     move.l  (a0)+,(a1)+
        dbra    d1,.c
        lea     R_SUC.w,a0
        lsl.w   #2,d0
        moveq   #-1,d1
        move.l  d1,(a0,d0.w)
        move.l  d1,64(a0,d0.w)
        move.l  d1,R_V+v_haysu.w
.fl:    move.w  R_V+v_flag.w,d0
        bclr    d3,d0
        btst    d2,d0
        beq.s   .f2
        bset    d3,d0
.f2:    move.w  d0,R_V+v_flag.w
.fin:   movem.l (sp)+,d0-d3/a0-a1
        rts
; $15BDE: pantalla a0 -> a1 con prioridad; $15BF4: prioridad a la pantalla a0
g_pri2: movem.l d2-d3,-(sp)
        move.l  a0,d2
        rol.w   #4,d2
        move.l  a1,d3
        rol.w   #4,d3
        bsr     copia
        movem.l (sp)+,d2-d3
        move.l  a1,a0
g_pri1: movem.l d0-d2/a0,-(sp)
        move.l  a0,d0
        rol.w   #4,d0
        andi.w  #15,d0
        move.w  d0,d2
        lsl.w   #2,d2
        lea     R_PTR.w,a0
        move.l  (a0,d2.w),a0
        cmpa.l  #$ff0000,a0
        bcs.s   .rom
        bsr     p_alta
        bra.s   .m
.rom:   move.w  R_V+v_flag.w,d1
        bset    d0,d1
        move.w  d1,R_V+v_flag.w
.m:     lea     R_SUC.w,a0
        moveq   #-1,d1
        move.l  d1,(a0,d2.w)
        move.l  d1,64(a0,d2.w)
        move.l  d1,R_V+v_haysu.w
        movem.l (sp)+,d0-d2/a0
        rts
; $15C06/$15C26: rellena las casillas vacias de a1 con las de a0 y prioridad
g_mez1: moveq   #0,d5
        bra.s   g_mez
g_mez2: moveq   #1,d5
g_mez:  movem.l d0-d7/a0-a4,-(sp)
        st      R_V+v_escr.w
        move.l  a0,d6
        moveq   #0,d1                   ; fila
.y:     bsr     dir_ram
        moveq   #0,d0
.x:     move.w  (a4),d3
        tst.w   d5
        bne.s   .t2
        andi.w  #$3f,d3
        beq.s   .si
        bra.s   .no
.t2:    cmpi.b  #$4d,d3
        bne.s   .no
.si:    move.w  d6,d2
        bsr     palabra
        ori.w   #$8000,d2
        move.w  d2,(a4)
.no:    addq.l  #2,a4
        addq.w  #1,d0
        cmpi.w  #64,d0
        bcs.s   .x
        lea     $80(a1),a1
        addq.w  #1,d1
        cmpi.w  #32,d1
        bcs.s   .y
        clr.b   R_V+v_escr.w
        movem.l (sp)+,d0-d7/a0-a4
        rts
; $15948: pantalla entera sin comprimir de a1 (ROM) a a0; deja a1 detras
g_plana: movem.l d0-d1,-(sp)
        move.l  a0,d0
        rol.w   #4,d0
        move.l  a1,d1
        bsr     p_pon
        lea     $1000(a1),a1
        lea     $1000(a0),a0
        movem.l (sp)+,d0-d1
        rts
; $1AAEC: 16 filas de 27 desde a0 a a1, con prioridad
g_27:   movem.l d4-d5/a4,-(sp)
        st      R_V+v_escr.w
        moveq   #15,d5
.y:     bsr     dir_ram
        moveq   #26,d4
.x:     move.w  (a0)+,d0
        ori.w   #$8000,d0
        move.w  d0,(a4)+
        dbra    d4,.x
        lea     $80(a1),a1
        dbra    d5,.y
        clr.b   R_V+v_escr.w
        movem.l (sp)+,d4-d5/a4
        rts

; ------------------------------------------------------------------ fondos
; escena que corresponde al estado del juego -> d0
que_escena:
        move.b  $ffffe070.w,d1
        lea     .t(pc),a0
        moveq   #0,d0
.a:     cmp.b   (a0)+,d1
        beq.s   .si
        addq.w  #1,d0
        cmpi.w  #10,d0
        bcs.s   .a
        moveq   #-1,d0
        rts
.si:    tst.w   d0
        bne.s   .f
        cmpi.b  #4,$ffffe118.w
        bne.s   .g
        moveq   #4,d0
        rts
.f:     cmpi.w  #5,d0                   ; principio del final: el paisaje, con colores propios (escena 9)
        bne.s   .g
        tst.b   R_V+v_final.w
        beq.s   .g
        moveq   #9,d0
.g:     rts
.t:     dc.b    $03,$01,$65,$02,$ff,$04,$46,$43,$62,$05
        even
fondo:  tst.b   R_V+v_cd.w
        beq.s   .nj
        cmpi.w  #R_COLA,R_V+v_cola.w    ; lo encargado ya esta en la VRAM
        bne.s   .nj
        bsr     junta
.nj:    btst    #1,$ffffe088.w
        bne.s   .enc
        clr.w   R_V+v_ver.w
        move.b  #1,R_V+v_forz.w
        rts
.enc:   bsr     que_escena
        tst.w   d0
        bmi     .nada
        cmp.w   R_V+v_esc.w,d0
        beq.s   .misma
        move.w  d0,R_V+v_esc.w
        bset    #7,R_V+v_mom.w
        move.b  #1,R_V+v_forz.w
        lsl.w   #5,d0
        lea     d_escenas,a0
        adda.w  d0,a0
        move.l  a0,R_V+v_tab.w
        move.l  (a0),R_V+v_til.w
.misma: tst.b   R_V+v_cd.w
        beq.s   .nje
        bsr     jefe
.nje:   ; registros nuevos
        lea     R_TXT+$e80,a0
        lea     R_V.w,a1
        moveq   #0,d7                   ; plano*2
.pl:    move.w  $1a(a0),d0              ; desplazamiento horizontal
        tst.w   d7
        bne.s   .h
        move.w  $18(a0),d0
.h:     move.w  #$c0,d1
        sub.w   d0,d1
        andi.w  #$3ff,d1
        move.w  $12(a0),d2
        tst.w   d7
        bne.s   .v
        move.w  $10(a0),d2
.v:     andi.w  #$1ff,d2
        move.w  d1,v_wx(a1,d7.w)
        move.w  d2,v_wy(a1,d7.w)
        move.w  (a0,d7.w),d3
        tst.w   d7
        bne.s   .nj1
        tst.b   R_JEF
        beq.s   .nj1
        moveq   #-1,d3                  ; el plano A es del jefe: pantallas vacias
.nj1:   cmp.w   v_reg(a1,d7.w),d3
        beq.s   .mr
        bsr     rebasa
        beq.s   .mr
        ; otro reparto de pantallas: vale seguir si en el centro se ve la misma
        move.w  d1,d4
        addi.w  #160,d4
        move.w  d2,d5
        addi.w  #112,d5
        moveq   #0,d6
        btst    #9,d4
        beq.s   .q1
        addq.w  #4,d6
.q1:    btst    #8,d5
        beq.s   .q2
        addq.w  #8,d6
.q2:    bsr     suelta_gua
        move.w  v_reg(a1,d7.w),d4
        move.w  d3,v_reg(a1,d7.w)
        lsr.w   d6,d4
        lsr.w   d6,d3
        eor.w   d4,d3
        andi.w  #15,d3
        beq.s   .mr
        move.w  #1,v_camb(a1,d7.w)
.mr:    lsr.w   #3,d1
        lsr.w   #3,d2
        ; salto de camara
        move.w  d1,d3
        sub.w   v_colu(a1,d7.w),d3
        addi.w  #64,d3
        andi.w  #127,d3
        subi.w  #61,d3
        cmpi.w  #8,d3
        bcs.s   .s1
        move.w  #1,v_camb(a1,d7.w)
.s1:    move.w  d2,d3
        sub.w   v_fila(a1,d7.w),d3
        addi.w  #32,d3
        andi.w  #63,d3
        subi.w  #20,d3                  ; hasta 12 filas sale mejor por filas (mueve)
        cmpi.w  #25,d3
        bcs.s   .s2
        bsr     iguales                 ; el desplazamiento da la vuelta a los 256 puntos: es la misma pantalla
        bne.s   .s3
        move.w  d2,d3
        sub.w   v_fila(a1,d7.w),d3
        andi.w  #63,d3
        subi.w  #20,d3
        cmpi.w  #25,d3
        bcc.s   .s3
        eori.w  #32,v_fila(a1,d7.w)
        bra.s   .s2
.s3:
        move.w  #1,v_camb(a1,d7.w)
.s2:    addq.w  #2,d7
        cmpi.w  #4,d7
        bcs     .pl
        tst.b   R_V+v_cd.w
        beq.s   .nas
        moveq   #0,d0
        cmpi.b  #12,$ffffe126.w         ; ascensor? solo en la fase 12: en las vinetas tambien van por separado
        bne.s   .igu
        move.w  R_V+v_wx.w,d0
        sub.w   R_V+v_wx+2.w,d0
        move.w  R_V+v_wy.w,d1
        sub.w   R_V+v_wy+2.w,d1
        andi.w  #$ff,d1
        or.w    d1,d0
        beq.s   .igu
        tst.w   R_ASC
        bne.s   .asi
        move.w  #1,R_V+v_camb+2.w
.asi:   move.w  #8,R_ASC
        bra.s   .nas
.igu:   tst.w   R_ASC
        beq.s   .nas
        subq.w  #1,R_ASC
        bne.s   .nas
        move.w  #1,R_V+v_camb+2.w
.nas:   tst.b   R_V+v_forz.w
        bne     redibuja
        moveq   #0,d7
.mv:    move.w  d7,-(sp)
        bne.s   .mvs
        cmpi.b  #JEF_SI,R_JEF           ; ese plano ahora es del jefe
        beq     .mt
.mvs:
        lea     R_V.w,a1
        tst.w   v_camb(a1,d7.w)
        beq.s   .mn
        bsr     cambia
        tst.w   d0
        beq.s   .mt
        addq.l  #2,sp                   ; no caben los tiles viejos y los nuevos a la vez
        bra     redibuja
.mn:    move.w  v_wy(a1,d7.w),d0
        lsr.w   #3,d0
        sub.w   v_fila(a1,d7.w),d0
        addq.w  #4,d0
        andi.w  #63,d0
        cmpi.w  #9,d0
        bcs.s   .poco
        move.w  #1,R_V+v_inm.w          ; muchas filas de golpe (ascensor): tiles sueltos y la tabla entera al final
        clr.w   R_V+v_nue.w
        clr.w   R_V+v_t2.w
        bsr     mueve
        clr.w   R_V+v_inm.w
        tst.w   R_V+v_t2.w
        beq.s   .muc
        bsr     tabla
        bra.s   .muc
.poco:  bsr     mueve
.muc:   bsr     sucias
.mt:    move.w  (sp)+,d7
        addq.w  #2,d7
        cmpi.w  #4,d7
        bcs.s   .mv
        move.w  #1,R_V+v_ver.w
.nada:  rts

; la camara cruza un borde del mapa y el juego recoloca las pantallas: lo dibujado vale si es la misma pantalla en otro cuadrante
; (la tabla de nombres mide 64x32, asi que saltar 64 columnas o 32 filas no mueve nada). a1 variables, d7 plano, d1,d2 camara, d3 reparto nuevo -> Z
rebasa: movem.l d0-d6/a0/a2,-(sp)
        move.w  v_colu(a1,d7.w),d4
        lsr.w   #3,d1
        sub.w   d4,d1
        addi.w  #8,d1
        andi.w  #127,d1
        cmpi.w  #17,d1
        bcs.s   .c
        eori.w  #64,d4
        addi.w  #64,d1
        andi.w  #127,d1
        cmpi.w  #17,d1
        bcc     .no
.c:     move.w  v_fila(a1,d7.w),d5
        lsr.w   #3,d2
        sub.w   d5,d2
        addi.w  #8,d2
        andi.w  #63,d2
        cmpi.w  #17,d2
        bcs.s   .f
        eori.w  #32,d5
        addi.w  #32,d2
        andi.w  #63,d2
        cmpi.w  #17,d2
        bcc     .no
        ; el centro tiene que ser la misma pantalla
.f:     moveq   #20,d0
        moveq   #14,d1
        bsr.s   .mira
        bne     .no
        ; y si en alguna esquina no lo es, esa pantalla se repasa por filas
        moveq   #0,d0
        moveq   #0,d1
        bsr.s   .esq
        moveq   #41,d0
        bsr.s   .esq
        moveq   #29,d1
        bsr.s   .esq
        moveq   #0,d0
        bsr.s   .esq
        bsr     suelta_gua
        move.w  d4,v_colu(a1,d7.w)
        move.w  d5,v_fila(a1,d7.w)
        move.w  d3,v_reg(a1,d7.w)
        moveq   #0,d0
.no:    movem.l (sp)+,d0-d6/a0/a2
        rts
.esq:   bsr.s   .mira
        beq.s   .eb
        lsl.w   #2,d2                   ; d2 = pantalla nueva
        lea     R_SUC.w,a0
        tst.w   d7
        beq.s   .ea
        lea     64(a0),a0
.ea:    move.l  #-1,(a0,d2.w)
        move.w  #-1,v_haysu(a1,d7.w)
.eb:    rts
; casilla d0,d1 de la ventana: d2 = pantalla nueva; Z si es la misma que antes
.mira:  move.w  v_colu(a1,d7.w),d2
        move.w  v_fila(a1,d7.w),d6
        move.w  v_reg(a1,d7.w),a2
        bsr.s   .nib
        move.w  d6,-(sp)
        move.w  d4,d2
        move.w  d5,d6
        move.w  d3,a2
        bsr.s   .nib
        move.w  d6,d2
        cmp.w   (sp)+,d6
        rts
.nib:   add.w   d0,d2
        add.w   d1,d6
        lsr.w   #3,d6                   ; bit 5 -> bit 2 (dos nibbles, 8 bits)
        andi.w  #4,d6
        add.w   d6,d6
        btst    #6,d2
        beq.s   .na
        addq.w  #4,d6
.na:    move.w  a2,d2
        lsr.w   d6,d2
        move.w  d2,d6
        andi.w  #15,d6
        rts

; el plano d7 pasa a ensenar otra cosa: se redibuja sin apagar la pantalla, aprovechando los tiles comunes
; -> d0 distinto de 0 si falto sitio
cambia: bsr     suelta_gua
        clr.w   v_camb(a1,d7.w)
        move.w  R_V+v_falta.w,-(sp)
        clr.w   R_V+v_nue.w
        move.w  #1,R_V+v_inm.w
        move.w  v_wx(a1,d7.w),d0
        lsr.w   #3,d0
        move.w  d0,v_colu(a1,d7.w)
        move.w  v_wy(a1,d7.w),d0
        lsr.w   #3,d0
        move.w  d0,v_fila(a1,d7.w)
        bsr     plano
        moveq   #29,d6
.f:     movem.w d6-d7,-(sp)
        lea     R_V.w,a1
        move.w  v_fila(a1,d7.w),d1
        add.w   d6,d1
        andi.w  #63,d1
        bsr     dib_fila
        movem.w (sp)+,d6-d7
        dbra    d6,.f
        ; lo que queda fuera de la ventana nueva se suelta
        lea     R_V.w,a1
        move.w  v_colu(a1,d7.w),d3
        addi.w  #42,d3
        moveq   #21,d5
.bc:    move.w  d3,d0
        movem.w d3/d5,-(sp)
        bsr     borra_col
        movem.w (sp)+,d3/d5
        addq.w  #1,d3
        dbra    d5,.bc
        lea     R_V.w,a1
        move.w  v_fila(a1,d7.w),d3
        addi.w  #30,d3
        moveq   #1,d5
.bf:    move.w  d3,d0
        movem.w d3/d5,-(sp)
        bsr     borra_fil
        movem.w (sp)+,d3/d5
        addq.w  #1,d3
        dbra    d5,.bf
        clr.w   R_V+v_inm.w
        bsr.s   tabla
        move.w  (sp)+,d1
        move.w  R_V+v_falta.w,d0
        sub.w   d1,d0
        rts

; la tabla de nombres del plano d7 entera, a la vez que el desplazamiento nuevo
tabla:  st      R_V+v_desp.w
        cmpi.b  #JEF_SI,R_JEF
        bne.s   .nje
        move.l  #1,R_JES                ; habra que volver a poner las casillas del jefe
.nje:
        move.l  #R_NOM&$ffffff,d0
        move.w  #VPLA,d1
        tst.w   d7
        bne.s   .b
        tst.b   R_V+v_cd.w
        beq.s   .a
        move.l  #-1,R_CDFI.w
        bra.s   .a
.b:     addi.l  #$1000,d0
        move.w  #VPLB,d1
.a:     moveq   #0,d2
        move.w  R_V+v_cola.w,a0
        bsr     envia
        cmpa.w  R_V+v_cola.w,a0
        beq.s   .q
        move.b  #8,3(a0)                ; $800 palabras
.q:     rts

; prepara punteros del plano d7 (0 = A = FG, 2 = B = BG)
plano:  move.w  d7,R_V+v_plano.w
        move.l  R_V+v_tab.w,a0
        move.l  4(a0,d7.w),R_V+v_map.w
        move.w  #$e000,R_V+v_mpri.w
        tst.w   d7
        beq.s   .a
        move.l  8(a0),R_V+v_map.w
        tst.b   R_V+v_cd.w
        beq.s   .a
        tst.b   R_JEF                   ; el jefe lleva prioridad: el fondo no puede
        bne.s   .b
        tst.w   R_ASC
        beq.s   .a
.b:     move.w  #$6000,R_V+v_mpri.w
.a:     rts

redibuja:
        tst.b   R_V+v_cd.w
        beq.s   .ap
        bsr     apaga
        clr.b   R_ENC
        clr.w   R_DIF
.ap:    move.w  #$8134,VDPC
        clr.w   R_V+v_ver.w
        bsr     vacia
        move.w  #1,R_V+v_inm.w
        moveq   #0,d0
        move.l  d0,R_GUA
        move.l  d0,R_GUA+4
        lea     R_RAN.w,a0
        move.w  #(R_FUN-R_RAN)/4-1,d1
        cmpi.w  #5,R_V+v_esc.w
        bcc.s   .a
        move.w  #(R_REF-R_RAN)/4-1,d1
.a:     move.l  d0,(a0)+
        dbra    d1,.a
        lea     R_REF.w,a0
        move.w  #(R_SAT-R_REF)/4-1,d1
.a2:    move.l  d0,(a0)+
        dbra    d1,.a2
        lea     R_NOM,a0
        move.w  #$7ff,d1
.b:     move.l  d0,(a0)+
        dbra    d1,.b
        lea     R_TIL+2.w,a0            ; cadena de ranuras libres
        moveq   #2,d0
        move.w  #NRAN-3,d1
.c:     addq.w  #2,d0
        move.w  d0,(a0)+
        dbra    d1,.c
        clr.w   (a0)
        move.w  #2,R_V+v_libre.w
        moveq   #0,d7
.p:     lea     R_V.w,a1
        move.w  v_wx(a1,d7.w),d0
        lsr.w   #3,d0
        move.w  d0,v_colu(a1,d7.w)
        move.w  v_wy(a1,d7.w),d0
        lsr.w   #3,d0
        move.w  d0,v_fila(a1,d7.w)
        bsr     plano
        moveq   #29,d6
.f:     movem.w d6-d7,-(sp)
        lea     R_V.w,a1
        move.w  v_fila(a1,d7.w),d1
        add.w   d6,d1
        andi.w  #63,d1
        bsr     dib_fila
        movem.w (sp)+,d6-d7
        dbra    d6,.f
        addq.w  #2,d7
        cmpi.w  #4,d7
        bcs.s   .p
        clr.w   R_V+v_inm.w
        tst.b   R_V+v_escr.w
        bne.s   .s2
        lea     R_SUC.w,a0
        moveq   #31,d1
        moveq   #0,d0
.s:     move.l  d0,(a0)+
        dbra    d1,.s
.s2:    tst.b   R_V+v_cd.w
        beq.s   .ncd
        move.l  #-1,R_CDFI.w
.ncd:   ; las dos tablas de nombres de una vez
        lea     VDPC,a5
        move.l  #$8f029410,(a5)
        move.l  #$93009700|((R_NOM>>17)&$7f),(a5)
        move.l  #$96009500|(((R_NOM>>9)&$ff)<<16)|((R_NOM>>1)&$ff),(a5)
        ; van separadas en la VRAM: $C000 y $E000
        move.w  #$9408,(a5)
        move.l  #$40000083,-(sp)
        move.w  (sp)+,(a5)
        move.w  (sp)+,(a5)
        move.w  #$9408,(a5)
        move.w  #$9300,(a5)
        move.w  #$9600|(((R_NOM+$1000)>>9)&$ff),(a5)
        move.w  #$9500,(a5)
        move.l  #$60000083,-(sp)
        move.w  (sp)+,(a5)
        move.w  (sp)+,(a5)
        clr.b   R_V+v_forz.w
        clr.l   R_V+v_camb.w
        move.w  #1,R_V+v_ver.w
        rts

; mueve la ventana dibujada del plano d7 hasta cubrir la camara
mueve:  bsr     plano
.otra:  lea     R_V.w,a1
        move.w  v_wx(a1,d7.w),d0
        lsr.w   #3,d0
        move.w  v_colu(a1,d7.w),d1
        sub.w   d1,d0
        addi.w  #64,d0
        andi.w  #127,d0
        subi.w  #64,d0
        beq.s   .y
        cmpi.w  #1,d0
        beq.s   .y
        bmi.s   .izq
        bsr     suelta_gua
        ; una columna mas a la derecha, y se suelta la de la izquierda
        move.w  d1,d0
        addq.w  #1,d1
        andi.w  #127,d1
        move.w  d1,v_colu(a1,d7.w)
        move.w  d1,d2
        addi.w  #41,d2
        bra.s   .col
.izq:   bsr     suelta_gua
        move.w  d1,d0
        addi.w  #41,d0
        subq.w  #1,d1
        andi.w  #127,d1
        move.w  d1,v_colu(a1,d7.w)
        move.w  d1,d2
.col:   andi.w  #127,d2
        move.w  d7,-(sp)
        move.w  d2,-(sp)
        bsr     borra_col
        move.w  (sp)+,d2
        move.w  (sp),d7
        bsr     dib_col
        move.w  (sp)+,d7
        bra.s   .otra
.y:     lea     R_V.w,a1
        move.w  v_wy(a1,d7.w),d0
        lsr.w   #3,d0
        move.w  v_fila(a1,d7.w),d1
        sub.w   d1,d0
        addi.w  #32,d0
        andi.w  #63,d0
        subi.w  #32,d0
        beq     .fin
        cmpi.w  #1,d0
        beq     .fin
        bmi.s   .arr
        move.w  d1,d0
        addq.w  #1,d1
        andi.w  #63,d1
        move.w  d1,v_fila(a1,d7.w)
        addi.w  #29,d1
        bra.s   .fil
.arr:   move.w  d1,d0
        addi.w  #29,d0
        subq.w  #1,d1
        andi.w  #63,d1
        move.w  d1,v_fila(a1,d7.w)
.fil:   andi.w  #63,d1
        ; si arriba y abajo hay la misma pantalla, la fila que sale volvera a entrar tal cual: no se borra
        lea     R_GUA,a0
        lea     (a0,d7.w),a0
        adda.w  d7,a0
        bsr     iguales
        sne     d4
        andi.w  #31,d0
        tst.b   d4
        bne.s   .g5
        move.l  (a0),d3
        bset    d0,d3
        move.w  d1,d2
        andi.w  #31,d2
        bclr    d2,d3
        sne     d4                      ; ya estaba dibujada
        move.l  d3,(a0)
        tst.b   d4
        bne     .y
        bra.s   .g6
.g5:    bsr     suelta_gua
        move.w  d7,-(sp)
        move.w  d1,-(sp)
        bsr     borra_fil
        move.w  (sp)+,d1
        move.w  (sp)+,d7
.g6:    move.w  d7,-(sp)
        move.w  #1,R_V+v_t2.w           ; hay filas nuevas
        bsr     dib_fila
        tst.w   R_V+v_inm.w
        bne.s   .nt
        bsr     sube_fila
.nt:    move.w  (sp)+,d7
        bra     .y
.fin:   rts

; Z si en la ventana del plano d7 se ve lo mismo arriba que abajo (usa d3 y d4)
iguales:
        move.w  v_reg(a1,d7.w),d3
        move.w  d3,d4
        lsr.w   #8,d4
        eor.w   d3,d4                   ; cuadrantes que cambian de arriba a abajo
        move.w  v_colu(a1,d7.w),d3
        cmpi.w  #64-42,d3
        bls.s   .g1                     ; solo la mitad izquierda
        cmpi.w  #64,d3
        bcs.s   .g3
        cmpi.w  #128-42,d3
        bhi.s   .g3
        andi.w  #$f0,d4
        rts
.g1:    andi.w  #$0f,d4
        rts
.g3:    andi.w  #$ff,d4
        rts

; borra las filas guardadas del plano d7 (conserva los registros)
suelta_gua:
        movem.l d0-d7/a0-a6,-(sp)
        lea     R_GUA,a0
        adda.w  d7,a0
        adda.w  d7,a0
        move.l  (a0),d3
        beq.s   .fin
        clr.l   (a0)
        moveq   #31,d5
.f:     btst    d5,d3
        beq.s   .n
        move.w  d5,d0
        bsr.s   borra_fil
.n:     dbra    d5,.f
.fin:   movem.l (sp)+,d0-d7/a0-a6
        rts

; suelta la columna d0 / la fila d0 del plano d7
borra_col:
        andi.w  #63,d0
        add.w   d0,d0
        lea     R_NOM,a1
        adda.w  d0,a1
        move.w  #128,a5
        moveq   #31,d6
        bra.s   borra
borra_fil:
        andi.w  #31,d0
        lsl.w   #7,d0
        lea     R_NOM,a1
        adda.w  d0,a1
        move.w  #2,a5
        moveq   #63,d6
borra:  tst.w   d7
        beq.s   .a
        lea     $1000(a1),a1
.a:     lea     R_RAN.w,a3
        lea     R_REF.w,a4
        lea     R_TIL.w,a6
.l:     move.w  (a1),d2
        beq.s   .s
        clr.w   (a1)
        andi.w  #$7ff,d2
        beq.s   .s
        add.w   d2,d2
        subq.w  #1,(a4,d2.w)
        bne.s   .s
        move.w  (a6,d2.w),d1
        clr.w   (a3,d1.w)
        bsr     suelta
.s:     adda.w  a5,a1
        dbra    d6,.l
        rts
; la ranura d2 (*2) queda libre; a6 = R_TIL. Con Mega CD, cuando deje de verse
suelta: tst.b   R_V+v_cd.w
        beq.s   .ya
        tst.w   R_DIF
        bne.s   .o
        move.w  d2,R_DIU
.o:     move.w  R_DIF,(a6,d2.w)
        move.w  d2,R_DIF
        rts
.ya:    move.w  R_V+v_libre.w,(a6,d2.w)
        move.w  d2,R_V+v_libre.w
        rts
; las sueltas pasan a libres
junta:  movem.l d2/a6,-(sp)
        move.w  R_DIF,d2
        beq.s   .n
        lea     R_TIL.w,a6
        move.w  R_DIU,d2
        move.w  R_V+v_libre.w,(a6,d2.w)
        move.w  R_DIF,R_V+v_libre.w
        clr.w   R_DIF
.n:     movem.l (sp)+,d2/a6
        rts
; la cola, ahora mismo: si un tile encargado antes sube despues de reutilizarse su ranura con un envio inmediato, lo machaca
vacia:  movem.l d0/a0/a5,-(sp)
        lea     VDPC,a5
        lea     R_COLA.w,a0
        move.w  R_V+v_cola.w,d0
        sub.w   a0,d0
        lsr.w   #4,d0
        beq.s   .q
        tst.w   R_V+v_ver.w
        beq.s   .c1
.a:     cmpi.b  #$e0,4(a5)              ; por el contador de lineas: con la pantalla apagada el bit de retrazado no baja nunca
        bcc.s   .a
.b:     cmpi.b  #$e0,4(a5)
        bcs.s   .b
        bra.s   .c1
.c0:    move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
        move.l  (a0)+,(a5)
.c1:    dbra    d0,.c0
        move.w  #$8f02,(a5)
        move.w  #R_COLA,R_V+v_cola.w
        clr.w   R_V+v_ncol.w
        clr.b   R_V+v_btx.w
.q:     movem.l (sp)+,d0/a0/a5
        rts
; las dos tablas de nombres a la VRAM tal como estan, cada una en un retrazado: las casillas aun sin redibujar siguen ensenando lo de antes
tablas: tst.w   R_V+v_ver.w
        beq.s   .q
        movem.l d0-d1/a5,-(sp)
        moveq   #6,d1                   ; si la camara ha saltado, lo viejo y lo nuevo no casan: mejor a oscuras
.s:     lea     R_DES,a5
        move.w  (a5,d1.w),d0
        lea     R_V+v_wx.w,a5
        sub.w   (a5,d1.w),d0
        addq.w  #8,d0
        cmpi.w  #16,d0
        bhi.s   .salto
        subq.w  #2,d1
        bpl.s   .s
        lea     VDPC,a5
        moveq   #0,d0
        bsr.s   .una
        moveq   #1,d0
        bsr.s   .una
.fin:   movem.l (sp)+,d0-d1/a5
.q:     rts
.salto: bsr     apaga
        bra.s   .fin
.una:   cmpi.b  #$e0,4(a5)
        bcc.s   .una
.b:     cmpi.b  #$e0,4(a5)
        bcs.s   .b
        move.l  #$8f029408,(a5)
        move.l  #$93009700|((R_NOM>>17)&$7f),(a5)
        move.w  #$9500,(a5)
        move.l  #$40000083,d1
        tst.w   d0
        bne.s   .pb
        move.w  #$9600|((R_NOM>>9)&$ff),(a5)
        bra.s   .d
.pb:    move.w  #$9600|(((R_NOM+$1000)>>9)&$ff),(a5)
        move.l  #$60000083,d1
.d:     move.l  d1,-(sp)
        move.w  (sp)+,(a5)
        move.w  (sp)+,(a5)
        rts
; apaga la pantalla sin cortar el cuadro que se esta viendo
apaga:  tst.w   R_V+v_ver.w
        beq.s   .q
.w:     cmpi.b  #$e0,VDPC+4
        bcs.s   .w
        move.w  #$8134,VDPC
        clr.w   R_V+v_ver.w
        clr.b   R_ENC
.q:     rts

; pantalla que toca en (d2 columna, d1 fila) del plano: -> a0 puntero, d6 = $8000 si va con prioridad
que_pag: move.w R_V+v_plano.w,d0
        lea     R_V+v_reg.w,a0
        move.w  (a0,d0.w),d0
        btst    #6,d2
        beq.s   .a
        lsr.w   #4,d0
.a:     btst    #5,d1
        beq.s   .b
        lsr.w   #8,d0
.b:     andi.w  #15,d0
        move.w  R_V+v_flag.w,d3
        moveq   #0,d6
        btst    d0,d3
        beq.s   .c
        move.w  #$8000,d6
.c:     lsl.w   #2,d0
        lea     R_PTR.w,a0
        move.l  (a0,d0.w),a0
        rts

; fila d1 (0-63) del plano: 42 casillas desde v_colu
dib_fila:
        lea     R_V.w,a1
        move.w  R_V+v_plano.w,d0
        move.w  v_colu(a1,d0.w),d2
        moveq   #42,d7
.tramo: ; hasta el borde de la pantalla
        moveq   #64,d0
        move.w  d2,d3
        andi.w  #63,d3
        sub.w   d3,d0
        cmp.w   d7,d0
        bls.s   .t
        move.w  d7,d0
.t:     sub.w   d0,d7
        movem.w d0-d2/d7,-(sp)
        move.w  d0,d7
        bsr     que_pag
        ; destino
        lea     R_NOM,a1
        move.w  d1,d0
        andi.w  #31,d0
        lsl.w   #7,d0
        adda.w  d0,a1
        move.w  d2,d3
        andi.w  #63,d3
        add.w   d3,d3
        adda.w  d3,a1
        tst.w   R_V+v_plano.w
        beq.s   .pa
        lea     $1000(a1),a1
.pa:    ; origen
        cmpa.l  #$80000,a0
        bcs.s   .lin
        cmpa.l  #$ff0000,a0
        bcc.s   .lin
        ; bloques: se copian los que tocan a R_BUF
        move.w  d1,d0
        andi.w  #$1c,d0
        lsl.w   #3,d0
        adda.w  d0,a0
        move.w  d3,d0
        lsr.w   #2,d0
        andi.w  #$1e,d0
        adda.w  d0,a0
        andi.w  #6,d3                   ; casilla dentro del bloque *2
        move.w  d3,d0
        lsr.w   #1,d0
        add.w   d7,d0
        subq.w  #1,d0
        lsr.w   #2,d0                   ; bloques-1
        andi.w  #3,d1
        lsl.w   #3,d1
        lea     d_bloques,a2
        adda.w  d1,a2
        lea     bufer(pc),a3
        move.l  (a3),a3
        move.l  a3,a4
.bl:    moveq   #0,d5
        move.w  (a0)+,d5
        lsl.l   #5,d5
        move.l  (a2,d5.l),(a3)+
        move.l  4(a2,d5.l),(a3)+
        dbra    d0,.bl
        move.l  a4,a0
        adda.w  d3,a0
        bra.s   .ce
.lin:   adda.w  d0,a0
        adda.w  d3,a0
.ce:    move.w  #2,a5
        bsr     celdas
        movem.w (sp)+,d0-d2/d7
        add.w   d0,d2
        andi.w  #127,d2
        tst.w   d7
        bne     .tramo
        rts
bufer:  dc.l    R_BUF

; columna d2 (0-127) del plano: 30 casillas desde v_fila, y a la VRAM
dib_col:
        lea     R_V.w,a1
        move.w  R_V+v_plano.w,d0
        move.w  v_fila(a1,d0.w),d1
        moveq   #30,d7
.tramo: moveq   #32,d0
        move.w  d1,d3
        andi.w  #31,d3
        sub.w   d3,d0
        cmp.w   d7,d0
        bls.s   .t
        move.w  d7,d0
.t:     sub.w   d0,d7
        movem.w d0-d2/d7,-(sp)
        move.w  d0,d7
        bsr     que_pag
        lea     R_NOM,a1
        move.w  d1,d0
        andi.w  #31,d0
        lsl.w   #7,d0
        adda.w  d0,a1
        move.w  d2,d3
        andi.w  #63,d3
        add.w   d3,d3
        adda.w  d3,a1
        tst.w   R_V+v_plano.w
        beq.s   .pa
        lea     $1000(a1),a1
.pa:    move.l  bufer(pc),a3
        cmpa.l  #$80000,a0
        bcs.s   .lin
        cmpa.l  #$ff0000,a0
        bcc.s   .lin
        move.w  d1,d0
        andi.w  #$1c,d0
        lsl.w   #3,d0
        adda.w  d0,a0
        move.w  d3,d0
        lsr.w   #2,d0
        andi.w  #$1e,d0
        adda.w  d0,a0
        andi.w  #6,d3
        lea     d_bloques,a2
        adda.w  d3,a2
        andi.w  #3,d1
        move.w  d1,d3
        add.w   d7,d3
        subq.w  #1,d3
        lsr.w   #2,d3
.bl:    moveq   #0,d5
        move.w  (a0),d5
        lea     32(a0),a0
        lsl.l   #5,d5
        lea     (a2,d5.l),a4
        move.w  (a4),(a3)+
        move.w  8(a4),(a3)+
        move.w  16(a4),(a3)+
        move.w  24(a4),(a3)+
        dbra    d3,.bl
        move.l  bufer(pc),a0
        add.w   d1,d1
        adda.w  d1,a0
        bra.s   .ce
.lin:   adda.w  d0,a0
        adda.w  d3,a0
        move.w  d7,d0
        subq.w  #1,d0
.ll:    move.w  (a0),(a3)+
        lea     128(a0),a0
        dbra    d0,.ll
        move.l  bufer(pc),a0
.ce:    move.w  #128,a5
        bsr     celdas
        movem.w (sp)+,d0-d2/d7
        add.w   d0,d1
        andi.w  #63,d1
        tst.w   d7
        bne     .tramo
        tst.b   R_V+v_cd.w
        beq.s   .ncd
        tst.w   R_V+v_plano.w
        bne.s   .ncd
        moveq   #63,d1
        and.w   d2,d1
        moveq   #31,d0
        and.w   d1,d0
        lsr.w   #5,d1
        lsl.w   #2,d1
        lea     R_CDCO.w,a0
        move.l  (a0,d1.w),d3
        bset    d0,d3
        move.l  d3,(a0,d1.w)
.ncd:   ; la columna entera, a la cola con salto de 128
        move.w  R_V+v_ncol.w,d0
        cmpi.w  #4,d0
        bcc     .mano
        addq.w  #1,R_V+v_ncol.w
        lsl.w   #6,d0
        lea     R_BCOL.w,a1
        adda.w  d0,a1
        move.l  a1,d0
        andi.w  #63,d2
        add.w   d2,d2
        lea     R_NOM,a0
        move.w  #VPLA,d1
        tst.w   R_V+v_plano.w
        beq.s   .p0
        lea     $1000(a0),a0
        move.w  #VPLB,d1
.p0:    adda.w  d2,a0
        add.w   d2,d1
        moveq   #31,d2
.g:     move.w  (a0),(a1)+
        lea     128(a0),a0
        dbra    d2,.g
        andi.l  #$ffffff,d0
        moveq   #32,d2
        move.w  R_V+v_cola.w,a0
        bsr     envia
        cmpa.w  R_V+v_cola.w,a0
        beq.s   .fin
        move.b  #$80,1(a0)
.fin:   rts
.mano:  ; mas de 4 columnas en un cuadro: escritura directa
        lea     VDPC,a5
        move.w  #$8f80,(a5)
        andi.w  #63,d2
        add.w   d2,d2
        lea     R_NOM,a0
        move.l  #$40000003,d1
        tst.w   R_V+v_plano.w
        beq.s   .m0
        lea     $1000(a0),a0
        move.l  #$60000003,d1
.m0:    adda.w  d2,a0
        swap    d1
        add.w   d2,d1
        swap    d1
        move.l  d1,(a5)
        moveq   #31,d2
.m1:    move.w  (a0),-4(a5)
        lea     128(a0),a0
        dbra    d2,.m1
        move.w  #$8f02,(a5)
        rts

; fila d1 del plano a la VRAM
sube_fila:
        movem.l d0-d2/a0,-(sp)
        andi.w  #31,d1
        lsl.w   #7,d1
        moveq   #0,d0
        move.w  d1,d0
        addi.l  #(R_NOM&$ffffff),d0
        move.w  #VPLA,d2
        tst.w   R_V+v_plano.w
        bne.s   .b
        tst.b   R_V+v_cd.w              ; el sub-CPU tiene copia del plano A
        beq.s   .a
        move.w  d1,d2
        lsr.w   #7,d2
        move.l  R_CDFI.w,a0
        exg     a0,d0
        bset    d2,d0
        move.l  d0,R_CDFI.w
        exg     a0,d0
        move.w  #VPLA,d2
        bra.s   .a
.b:     addi.l  #$1000,d0
        move.w  #VPLB,d2
.a:     add.w   d2,d1
        moveq   #64,d2
        bsr     envia
        movem.l (sp)+,d0-d2/a0
        rts

; --- d7 casillas: a0 codigos de la placa, a1 tabla de nombres, a5 paso, d6 prioridad forzada
celdas: move.l  R_V+v_map.w,a2
        lea     R_RAN.w,a3
        lea     R_REF.w,a4
        lea     R_TIL.w,a6
        move.w  #$8000,d5
        tst.w   R_V+v_plano.w
        beq.s   .pa
        moveq   #0,d5
.pa:    subq.w  #1,d7
.c:     move.w  (a0)+,d0
        or.w    d6,d0
        move.w  d0,d1
        add.w   d1,d1
        andi.w  #$3ffe,d1
        move.w  (a2,d1.w),d3
        beq.s   .pon
        move.w  d3,d1
        andi.w  #$1fff,d1
        add.w   d1,d1
        cmpi.w  #R_REF-R_RAN,d1         ; los codigos que no salian al jugar tienen dibujos en su sitio de la tabla: que no se salga de R_RAN
        bcc.s   .vacia
        move.w  (a3,d1.w),d4
        beq.s   .nueva
.hay:   and.w   R_V+v_mpri.w,d3               ; el bit 15 de la tabla: paredes que tapan a quien sale por una puerta
        and.w   d5,d0
        or.w    d0,d3
        addq.w  #1,(a4,d4.w)
        lsr.w   #1,d4
        or.w    d4,d3
.pon:   move.w  (a1),d2
        move.w  d3,(a1)
        adda.w  a5,a1
        andi.w  #$7ff,d2
        beq.s   .s
        add.w   d2,d2
        subq.w  #1,(a4,d2.w)
        beq.s   .libre
.s:     dbra    d7,.c
        rts
.libre: move.w  (a6,d2.w),d1
        clr.w   (a3,d1.w)
        bsr     suelta
        dbra    d7,.c
        rts
.vacia: moveq   #0,d3
        bra.s   .pon
.nueva: move.w  R_V+v_libre.w,d4
        beq     .sin
        tst.w   R_V+v_inm.w
        beq.s   .nn
        tst.b   R_V+v_cd.w
        bne.s   .nn
        addq.w  #1,R_V+v_nue.w
        cmpi.w  #160,R_V+v_nue.w        ; casi todo cambia: mejor a oscuras que con tiles mezclados
        bne.s   .nn
        move.w  #$8134,VDPC
.nn:
        move.w  (a6,d4.w),R_V+v_libre.w
        move.w  d1,(a6,d4.w)
        move.w  d4,(a3,d1.w)
        clr.w   (a4,d4.w)
        movem.l d0/a5,-(sp)
        moveq   #0,d0
        move.w  d1,d0
        lsl.l   #4,d0
        add.l   R_V+v_til.w,d0
        move.w  d4,d1
        lsl.w   #4,d1
        moveq   #16,d2
        bsr     envia
        movem.l (sp)+,d0/a5
        bra     .hay
.sin:   tst.b   R_V+v_cd.w
        beq.s   .sin2
        tst.w   R_DIF
        beq.s   .sin2
        tst.w   R_V+v_inm.w             ; ya no queda sitio sin pisar lo que se ve
        beq.s   .sin1
        bsr     vacia
        bsr     tablas
.sin1:  bsr     junta
        bra     .nueva
.sin2:  addq.w  #1,R_V+v_falta.w
        moveq   #0,d3
        bra     .pon

; filas cambiadas por el juego (hasta 5 por cuadro) y repaso continuo de una mas
sucias: lea     R_V.w,a1
        tst.w   v_haysu(a1,d7.w)
        beq.s   .q
        tst.b   R_V+v_escr.w            ; la fila se marca antes de escribirla: dibujada ahora se quedaria a medias
        beq.s   .hay
.q:     rts
.hay:   bsr     suelta_gua
        bsr     plano
        lea     R_V.w,a1
        clr.w   v_haysu(a1,d7.w)
        lea     R_SUC.w,a2
        tst.w   d7
        beq.s   .a
        lea     64(a2),a2
.a:     move.w  v_reg(a1,d7.w),d4
        move.w  #4,R_V+v_t1.w           ; filas por cuadro y plano
        tst.b   R_V+v_cd.w
        beq.s   .cua
        btst    #1,$ffffed42.w          ; con Mega CD, el doble en los fundidos entre fases
        beq.s   .cua
        move.w  #8,R_V+v_t1.w
.cua:
        move.w  v_barr(a1,d7.w),d1       ; se empieza donde se quedo
        moveq   #29,d6
.f:     cmpi.w  #30,d1
        bcs.s   .f1
        moveq   #0,d1
.f1:    move.w  d1,-(sp)
        add.w   v_fila(a1,d7.w),d1
        andi.w  #63,d1
        move.w  d4,d0
        btst    #5,d1
        beq.s   .b
        lsr.w   #8,d0
.b:     move.w  d0,d2
        andi.w  #15,d0
        lsl.w   #2,d0
        move.l  (a2,d0.w),d3
        lsr.w   #2,d2
        andi.w  #$3c,d2
        or.l    (a2,d2.w),d3
        beq.s   .no
        move.w  d1,d5
        andi.w  #31,d5
        btst    d5,d3
        beq.s   .no
        subq.w  #1,R_V+v_t1.w
        bpl.s   .cab
        tst.b   R_V+v_cd.w              ; con Mega CD, si son muchas entran todas a la vez (vinetas), salvo en los fundidos entre fases
        beq     .lleno
        btst    #1,$ffffed42.w
        bne     .lleno
        move.w  #1,R_V+v_inm.w
.cab:
        move.l  (a2,d0.w),d3
        bclr    d5,d3
        move.l  d3,(a2,d0.w)
        move.l  (a2,d2.w),d3
        bclr    d5,d3
        move.l  d3,(a2,d2.w)
        movem.l d4/d6-d7/a1-a2,-(sp)
        move.w  d1,-(sp)
        bsr     dib_fila
        move.w  (sp)+,d1
        tst.w   R_V+v_inm.w
        bne.s   .nsu
        bsr     sube_fila
.nsu:   movem.l (sp)+,d4/d6-d7/a1-a2
.no:    move.w  (sp)+,d1
        addq.w  #1,d1
        dbra    d6,.f
        tst.w   R_V+v_inm.w
        beq.s   .nm
        clr.w   R_V+v_inm.w
        movem.l d7/a1-a2,-(sp)
        bsr     tabla
        movem.l (sp)+,d7/a1-a2
.nm:    ; nada pendiente a la vista: lo de fuera se dibujara al entrar
        moveq   #0,d0
        moveq   #15,d2
.z:     move.l  d0,(a2)+
        dbra    d2,.z
        rts
.lleno: move.w  (sp)+,d1
        move.w  #-1,v_haysu(a1,d7.w)
        move.w  d1,v_barr(a1,d7.w)
        rts

; ------------------------------------------------------------------ colores
; que se ve en el centro -> d0 (cada pantalla de la ROM lleva delante su clase: 0 vacia, 1 primera vineta, 2 otra vineta, 3 mapa)
momento: moveq  #2,d3
        bsr.s   clase
        move.w  d0,d2                   ; plano B
        moveq   #0,d3
        bsr.s   clase                  ; plano A
        tst.w   d2
        beq.s   .cero
        bmi.s   .ram
        move.w  d2,d1
        moveq   #0,d0
        subq.w  #3,d1
        beq.s   .q
        moveq   #1,d0
        cmp.w   d0,d2
        beq.s   .q
        moveq   #3,d0
.q:     rts
.ram:   subq.w  #1,d0
        cmpi.w  #1,d0
        bhi.s   .ant
        moveq   #1,d0
        rts
.cero:  tst.w   d0
        bne.s   .ant
        moveq   #2,d0
        rts
.ant:   moveq   #3,d0
        and.b   R_V+v_mom.w,d0
        rts
clase:  lea     R_V.w,a1
        move.w  v_wx(a1,d3.w),d0
        addi.w  #160,d0
        moveq   #0,d1
        btst    #9,d0
        beq.s   .c1
        moveq   #4,d1
.c1:    move.w  v_wy(a1,d3.w),d0
        addi.w  #112,d0
        btst    #8,d0
        beq.s   .c2
        addq.w  #8,d1
.c2:    move.w  v_reg(a1,d3.w),d0
        lsr.w   d1,d0
        andi.w  #15,d0
        lsl.w   #2,d0
        lea     R_PTR.w,a1
        move.l  (a1,d0.w),d0
        bmi.s   .cr
        move.l  d0,a1
        move.w  -2(a1),d0
        rts
.cr:    moveq   #-1,d0
        rts

colores:
        tst.w   R_V+v_esc.w
        bmi     .fin
        move.l  R_V+v_tab.w,a0
        move.l  12(a0),a0
        lea     R_PAL,a2
        lea     t_gr(pc),a3
        lea     t_b(pc),a4
        moveq   #0,d4
 
        moveq   #2,d7
        cmpi.w  #5,R_V+v_esc.w
        bcc     .r
        bsr     momento
        lea     R_JUG,a1                ; hay fases que se juegan encima de las vinetas: la pantalla del centro no basta
        cmpi.b  #70,$ffffe12c.w         ; indice del bucle de objetos: llega a 70 si se esta jugando
        beq.s   .ju
        clr.b   (a1)
        bra.s   .nj
.ju:    cmpi.b  #12,(a1)
        bcc.s   .jue
        addq.b  #1,(a1)
.nj:    cmpi.w  #3,d0                   ; y de jugar no se vuelve a las vinetas, salvo que empiece otra escena suya
        bne.s   .nj2
        tst.b   R_V+v_mom.w
        bne.s   .nj2
        btst    #1,$ffffed42.w
        bne.s   .nj2
.jue:   moveq   #0,d0
.nj2:   moveq   #0,d2                   ; las vinetas solo salen al empezar una ronda: en la 2a y la 3a fase, lo que parece salir de ellas es el
        move.b  $ffffe126.w,d2          ; fundido desde la anterior
        subq.w  #2,d2
        bcs.s   .nj3
        divu    #3,d2
        swap    d2
        tst.w   d2
        beq.s   .nj3
        moveq   #0,d0
.nj3:   move.b  R_V+v_mom.w,d1
        tst.w   d0
        move.b  d0,R_V+v_mom.w
        bne.s   .mo
        moveq   #0,d2                   ; jugando, los de su fase dentro de la ronda (1 | 2-4 | 5-7 | 8-10 | 11-13)
        move.b  $ffffe126.w,d2
        subq.w  #2,d2
        bcs.s   .mo
        divu    #3,d2
        swap    d2
        tst.w   d2
        beq.s   .mo
        btst    #1,$ffffed42.w          ; mientras dura el fundido, los de la fase que se va
        beq.s   .nof
        subq.w  #1,d2
        beq.s   .mo
.nof:
        addq.w  #3,d2
        bra.s   .mo2
.mo:    move.w  d0,d2                   ; cada momento tiene sus 60 colores
.mo2:
        move.w  d2,-(sp)
        lsl.w   #7,d2
        adda.w  d2,a0
        move.w  (sp)+,d2
        lsl.w   #3,d2
        suba.w  d2,a0
        moveq   #1,d7
        cmp.b   R_V+v_mom.w,d1
        bne.s   .t
        tst.w   d0
        bne.s   .t
.r:     move.w  R_V+v_cuad.w,d0
        andi.w  #15,d0
        bne.s   .par
.t:     moveq   #3,d7
.l0:    lea     R_V+v_colo.w,a1
        bra.s   .l
.par:   cmpi.w  #1,d7
        bne.s   .l0
        moveq   #0,d7                   ; en el juego, una linea por cuadro: la 0 en los pares y la 1 en los impares
        lea     R_V+v_colo.w,a1
        btst    #0,d0
        beq.s   .l
        lea     30(a0),a0
        lea     32(a1),a1
.l:     tst.w   (a1)+                   ; el color 0 de cada linea queda en negro
        moveq   #14,d6
.c:     move.w  (a0)+,d0
        bmi.s   .fijo
        move.w  (a2,d0.w),d0
        move.w  d0,d1                   ; bits: xBGR BBBB GGGG RRRR (los sueltos son los de menos peso)
        lsr.w   #4,d1
        andi.w  #$300,d1
        move.b  d0,d1
        add.w   d1,d1
        move.w  (a3,d1.w),d1
        lsr.w   #8,d0
        andi.w  #$7f,d0
        add.w   d0,d0
        or.w    (a4,d0.w),d1
        cmp.w   (a1)+,d1
        beq.s   .s
        move.w  d1,-2(a1)
        moveq   #1,d4
.s:     dbra    d6,.c
        dbra    d7,.l
        bra.s   .f
.fijo:  andi.w  #$eee,d0
        cmp.w   (a1)+,d0
        beq.s   .s
        move.w  d0,-2(a1)
        moveq   #1,d4
        bra.s   .s
.f:     tst.w   d4
        beq.s   .fin
        move.w  #1,R_V+v_cram.w
.fin:   rts

; ------------------------------------------------------------------ textos: 4 filas por cuadro, grupos de 4 letras -> sprites de 4x1
textos: moveq   #0,d7
        move.b  R_V+v_ftx.w,d7          ; fila
        moveq   #1,d6
.fila:  move.w  d7,d0
        lsl.w   #7,d0
        lea     R_TXT+48,a0
        adda.w  d0,a0
        move.w  d7,d0
        mulu    #10,d0
        lea     R_HTX.w,a1
        lea     R_GTX.w,a2
        adda.w  d0,a2
        add.w   d0,d0
        adda.w  d0,a1
        moveq   #9,d5
.g:     move.w  (a0)+,d0
        rol.w   #3,d0
        add.w   (a0)+,d0
        rol.w   #3,d0
        add.w   (a0)+,d0
        rol.w   #3,d0
        add.w   (a0)+,d0
        cmp.w   (a1)+,d0
        bne.s   .cambia
.gs:    addq.l  #1,a2
        dbra    d5,.g
        addq.w  #1,d7
        cmpi.w  #28,d7
        bcs.s   .nf
        moveq   #0,d7
.nf:    dbra    d6,.fila
        move.b  d7,R_V+v_ftx.w
        tst.b   R_V+v_sattx.w
        beq.s   .q
        clr.b   R_V+v_sattx.w
        bra     sat_textos
.q:     rts
.cambia:
        ; vacio?
        lea     -8(a0),a3
        lea     d_vacias,a4
        moveq   #3,d2
        moveq   #0,d3
.v:     move.w  (a3)+,d1
        andi.w  #$1ff,d1
        or.b    (a4,d1.w),d3
        dbra    d2,.v
        tst.b   d3
        bne.s   .lleno
        move.w  d0,-2(a1)
        moveq   #0,d1
        move.b  (a2),d1
        beq.s   .gs
        clr.b   (a2)
        bsr     suelta_txt
        move.b  #1,R_V+v_sattx.w
        bra.s   .gs
.lleno: cmpi.b  #4,R_V+v_btx.w
        bcc.s   .gs                     ; la proxima vuelta
        cmpi.w  #28,R_V+v_ntx.w         ; en pantallas con mucho texto los grupos iguales comparten ranura
        bcs.s   .solo
        lea     R_HTX.w,a3
        move.w  #279,d1
.igual: cmp.w   (a3)+,d0
        dbeq    d1,.igual
        bne.s   .solo
        move.l  a3,d2
        subi.l  #(R_HTX+2)&$ffffffff,d2         ; grupo * 2
        lsr.w   #1,d2
        lea     R_GTX.w,a4
        moveq   #0,d3
        move.b  (a4,d2.w),d3
        beq.s   .otra
        divu    #10,d2                  ; y se comprueba que son las mismas letras
        move.w  d2,d4
        lsl.w   #7,d4
        swap    d2
        lsl.w   #3,d2
        add.w   d2,d4
        lea     R_TXT+48,a4
        adda.w  d4,a4
        move.l  -8(a0),d4
        cmp.l   (a4)+,d4
        bne.s   .otra
        move.l  -4(a0),d4
        cmp.l   (a4),d4
        beq.s   .comp
.otra:  subq.w  #1,d1
        bpl.s   .igual
        bra.s   .solo
.comp:  move.w  d0,-2(a1)
        moveq   #0,d1
        move.b  (a2),d1
        beq.s   .cp1
        bsr     suelta_txt
.cp1:   move.b  d3,(a2)
        lea     R_TUS-1.w,a4
        addq.b  #1,(a4,d3.w)
        move.b  #1,R_V+v_sattx.w
        bra     .gs
.solo:  move.w  d0,-2(a1)
        moveq   #0,d1
        move.b  (a2),d1
        beq.s   .pide
        lea     R_TUS-1.w,a4
        cmpi.b  #1,(a4,d1.w)
        beq.s   .tiene
        bsr     suelta_txt
        clr.b   (a2)
.pide:  bsr     pide_txt
        beq.s   .sin
        move.b  d1,(a2)
        bra.s   .tiene
.sin:   not.w   -2(a1)                  ; sin sitio: se vuelve a intentar
        bra     .gs
.tiene: move.b  #1,R_V+v_sattx.w
        movem.l d5-d7/a0-a2,-(sp)
        subq.w  #1,d1
        lsl.w   #7,d1                   ; 4 tiles
        addi.w  #$d000,d1
        cmpi.w  #$e000,d1
        bcs.s   .d
        addi.w  #$1800,d1
.d:     move.w  d1,-(sp)
        moveq   #0,d0
        move.b  R_V+v_btx.w,d0
        addq.b  #1,R_V+v_btx.w
        lsl.w   #7,d0
        lea     R_BTX.w,a1
        adda.w  d0,a1
        move.l  a1,-(sp)
        lea     -8(a0),a0
        move.l  R_V+v_tab.w,a3
        move.l  16(a3),a4
        moveq   #3,d7
.t:     move.w  (a0)+,d0
        move.w  d0,d1
        andi.w  #$1ff,d0
        lsl.w   #5,d0
        lea     d_letras,a2
        adda.w  d0,a2
        lsr.w   #1,d1
        andi.w  #$700,d1                ; tabla del color
        lea     (a4,d1.w),a3
        moveq   #31,d6
        moveq   #0,d0
.b:     move.b  (a2)+,d0
        move.b  (a3,d0.w),(a1)+
        dbra    d6,.b
        dbra    d7,.t
        move.l  (sp)+,d0
        andi.l  #$ffffff,d0
        move.w  (sp)+,d1
        moveq   #64,d2
        bsr     envia
        movem.l (sp)+,d5-d7/a0-a2
        bra     .gs
; ranuras de texto 1-48 en un mapa de bits
pide_txt:
        lea     R_TUS.w,a4
        moveq   #0,d1
.a:     tst.b   (a4,d1.w)
        beq.s   .si
        addq.w  #1,d1
        cmpi.w  #48,d1
        bcs.s   .a
        moveq   #0,d1
        rts
; R_TUS lleva la cuenta de los grupos que usan cada ranura
.si:    move.b  #1,(a4,d1.w)
        addq.w  #1,d1
        rts
suelta_txt:
        lea     R_TUS-1.w,a4
        subq.b  #1,(a4,d1.w)
        rts
sat_textos:                             ; cada grupo, sin las columnas vacias de los lados: en cada linea solo caben 320 puntos de sprites
        lea     R_SAT.w,a0
        lea     R_GTX.w,a1
        lea     R_TXT+48,a2
        lea     d_vacias,a4
        moveq   #0,d5                   ; numero de sprite
        move.w  #128,d6                 ; y
.y:     move.w  #128,d7
.x:     moveq   #0,d0
        move.b  (a1)+,d0
        beq     .n
        subq.w  #1,d0
        lsl.w   #2,d0
        addi.w  #$680,d0
        cmpi.w  #$700,d0
        bcs.s   .d
        addi.w  #$c0,d0
.d:     ori.w   #$e000,d0               ; las letras usan siempre la linea 3
        moveq   #0,d1                   ; primera columna con algo (*2)
        moveq   #6,d3                   ; y ultima
.p1:    move.w  (a2,d1.w),d2
        andi.w  #$1ff,d2
        tst.b   (a4,d2.w)
        bne.s   .p3
        addq.w  #2,d1
        cmpi.w  #8,d1
        bcs.s   .p1
        moveq   #0,d1                   ; se acaba de borrar
        bra.s   .p4
.p3:    move.w  (a2,d3.w),d2
        andi.w  #$1ff,d2
        tst.b   (a4,d2.w)
        bne.s   .p4
        subq.w  #2,d3
        bra.s   .p3
.p4:    move.w  (a2,d1.w),d2
        sub.w   d1,d3
        add.w   d3,d3                   ; (columnas-1)*4
        cmpi.w  #128+200,d6             ; CREDIT, INSERT COIN y PUSH START: el sub-CPU los quita si no caben (bit 7, que el VDP no mira)
        bne.s   .p5
        andi.w  #$1ff,d2
        cmpi.w  #$60,d2
        bcc.s   .p5
        tst.b   R_V+v_cd.w
        beq.s   .p5
        ori.w   #$80,d3
.p5:    addq.w  #1,d5
        move.w  d6,(a0)+
        move.b  d3,(a0)+
        move.b  d5,(a0)+
        lsr.w   #1,d1
        add.w   d1,d0
        move.w  d0,(a0)+
        lsl.w   #3,d1
        add.w   d7,d1
        move.w  d1,(a0)+
.n:     addq.l  #8,a2
        addi.w  #32,d7
        cmpi.w  #128+320,d7
        bcs     .x
        lea     128-80(a2),a2
        addq.w  #8,d6
        cmpi.w  #128+224,d6
        bcs     .y
        move.w  d5,R_V+v_ntx.w
        rts

; ------------------------------------------------------------------ sprites
; $1B65E: apunta uno de esos sprites: d0,d1 = x,y en pantalla (arriba a la izquierda); a6 = objeto
g_svdp: movea.w $ffffe132.w,a2
        moveq   #0,d2
        move.b  $6df(a2),d2
        cmpi.w  #32,d2
        bcc     .lleno
        move.w  6(a6),d3
        cmpi.w  #14,d3
        bcc     .lleno
        lea     $6e0(a2),a1
        move.b  $31(a6),(a1,d2.w)
        addq.b  #1,$6df(a2)
        lsl.w   #3,d2
        lea     $700(a2),a1
        adda.w  d2,a1
        move.w  d0,(a1)+
        tst.w   d1                      ; ficha: abajo|arriba; arriba 0 quiere decir "abajo menos el alto"
        bgt.s   .y
        add.w   d3,d3
        add.w   d3,d3
        lea     $6bc7c,a0
        move.w  (a0,d3.w),d2
        andi.w  #$ff,d2
        add.w   d2,d1
        lsl.w   #8,d1
.y:     move.w  d1,(a1)+
        move.w  6(a6),d3
        addi.w  #1855,d3
        move.w  d3,(a1)+
        moveq   #3,d3
        and.b   9(a6),d3
        addi.w  #$f8,d3
        move.w  d3,(a1)+
        jmp     $1b6e0
.lleno: jmp     $1b6e6

        include "sprites.s"

; ------------------------------------------------------------------ ganchos de la lista de sprites
; $27C6: a0 apunta al zoom de la ficha; a6 = objeto
; $2548: cambio de un color; los de sprites (desde $800) no van a ningun sitio
g_color:move.w  (a0)+,d0
        cmpi.w  #$800,d0
        bcc.s   .s
        move.w  (a0)+,(a1,d0.w)
        rts
.s:     addq.l  #2,a0
        rts
g_ficha0:
        moveq   #0,d0
; $3676: d0 = zoom
g_ficha: move.w d0,(a0)+
        move.w  6(a6),(a0)+
        move.w  8(a6),(a0)+
        jmp     $3420
; $AAA2: textos sobre la pantalla 0: desplazamiento.l, n-1, letras (codigo $10xx)
g_letrero: movem.l d2-d3/a1/a4,-(sp)
        lea     $400000,a1
        adda.l  (a0)+,a1
        bsr     dir_ram
        clr.w   d0
        move.b  (a0)+,d0
.a:     move.b  #$10,(a4)+
        move.b  (a0)+,(a4)+
        dbra    d0,.a
        move.l  a0,d0
        addq.l  #1,d0
        bclr    #0,d0
        move.l  d0,a0
        movem.l (sp)+,d2-d3/a1/a4
        rts
; $99D6: empieza el final del juego. $9ABC: se lo saltan con un boton
g_final: move.b #1,R_V+v_final.w
        bclr    #1,$ffffe088.w
        rts
g_finsal: clr.b R_V+v_final.w
        bclr    #1,$ffffe088.w
        rts
; $A142: el texto del final ocupa ocho pantallas ($AAE4) y aqui solo caben cuatro en RAM: cada una se escribe cuando va a entrar
g_texini: clr.b R_V+v_final.w
        move.w  #4,d2
; $A1E4: d2 = pantalla que queda arriba -> d2 = pareja para el registro
g_texpag: movem.l d0-d1/d3/a0-a1/a4,-(sp)
        move.w  d2,d3
        addq.w  #1,d3
        andi.w  #15,d3
        moveq   #0,d0
        move.w  d3,d0
        move.l  #pag_cero,d1
        bsr     p_pon                   ; limpia por si es de una vuelta anterior
        lea     $aae4,a0
.a:     tst.w   (a0)
        bmi.s   .fin
        move.w  2(a0),d0
        rol.w   #4,d0
        andi.w  #15,d0
        cmp.w   d3,d0
        beq.s   .si
        moveq   #0,d0
        move.b  4(a0),d0
        lea     7(a0,d0.w),a0           ; desplazamiento, cuenta y n+1 letras, a par
        move.l  a0,d0
        bclr    #0,d0
        move.l  d0,a0
        bra.s   .a
.si:    bsr     g_letrero
        bra.s   .a
.fin:   lsl.w   #8,d3
        add.w   d3,d2
        movem.l (sp)+,d0-d1/d3/a0-a1/a4
        rts
; $155CA: la pantalla 7 = 8 filas vacias y la 0 desde la fila 23
g_sube0: move.l a2,-(sp)
        moveq   #7,d0
        bsr     p_ram
        move.l  a0,a1
        moveq   #0,d0
        bsr     p_ram
        lea     $b80(a0),a0
        move.w  #$ff,d1
.a:     move.l  d0,(a1)+
        dbra    d1,.a
        move.w  #$11f,d1                ; lo que queda de la pantalla 0; el resto venia de la 1 y no se ve
.b:     move.l  (a0)+,(a1)+
        dbra    d1,.b
        move.w  #$1df,d1
.c:     move.l  d0,(a1)+
        dbra    d1,.c
        lea     R_SUC.w,a0
        moveq   #-1,d0
        move.l  d0,28(a0)
        move.l  d0,92(a0)
        move.l  d0,R_V+v_haysu.w
        move.l  (sp)+,a2
        jmp     $15606
; $205CA: borra la pantalla 0
g_cero0: movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.l  #pag_cero,d1
        bsr     p_pon
        movem.l (sp)+,d0-d1
        lea     $400000,a0
        rts
; --- bucles del programa original que mas gastaban, con el mismo resultado
; $30C0: los 64 objetos activos
g_objetos:
        move.b  #6,$ffffe12c.w
        tst.b   (a6)
        bpl.s   .b
.c:     move.l  2(a6),a0
        jsr     (a0)
        addq.b  #1,$ffffe12c.w          ; lo normal: el siguiente tambien esta vivo
        lea     96(a6),a6
        cmpi.b  #70,$ffffe12c.w         ; mas alla no hay objetos
        bcc.s   .r
        tst.b   (a6)
        bmi.s   .c
.b:     move.l  d0,-(sp)                ; y si no, se busca de 3 en 3
        moveq   #0,d0
        move.b  $ffffe12c.w,d0
.a:     tst.b   96(a6)
        bmi.s   .n1
        tst.b   192(a6)
        bmi.s   .n2
        tst.b   288(a6)
        bmi.s   .n3
        lea     288(a6),a6
        addq.w  #3,d0
        cmpi.w  #70,d0
        bcs.s   .a
        bra.s   .f
.n1:    lea     96(a6),a6
        addq.w  #1,d0
        bra.s   .n
.n2:    lea     192(a6),a6
        addq.w  #2,d0
        bra.s   .n
.n3:    lea     288(a6),a6
        addq.w  #3,d0
.n:     cmpi.w  #70,d0
        bcc.s   .f
        move.b  d0,$ffffe12c.w
        move.l  (sp)+,d0
        bra.s   .c
.f:     move.b  #70,$ffffe12c.w
        move.l  (sp)+,d0
.r:     rts
; $26DA: ficha de un sprite de tamano normal. El original calcula ademas de donde leer el dibujo, que aqui no hace falta
g_dib:  tst.b   R_SIN                   ; paso que no se va a dibujar: si ya se veia, se da por visto
        beq.s   .0
        btst    #3,(a6)
        beq.s   .0
        rts
.0:     move.w  6(a6),d0
        add.w   d0,d0
        move.w  d0,d1
        add.w   d1,d1
        add.w   d1,d0
        lea     $5a974,a0
        moveq   #0,d1
        move.w  (a0,d0.w),d1
        adda.l  d1,a0
        moveq   #0,d6
        moveq   #0,d7
        move.b  (a0)+,d6                ; alto
        move.b  (a0)+,d7                ; ancho
        move.w  $e(a6),d0
        sub.w   $ffffe114.w,d0
        bmi     .no
        move.w  d0,d1
        sub.w   d6,d1
        cmpi.w  #$e0,d1
        bge     .no
        move.w  $c(a6),d2
        sub.w   $ffffe110.w,d2
        addi.w  #$b9,d2
        move.w  d2,d4
        sub.w   d7,d2
        cmpi.w  #$200,d2
        bcc     .no
        add.w   d7,d4
        cmpi.w  #$b9,d4
        bcs     .no
        tst.w   d1
        bpl.s   .1
        moveq   #0,d1
.1:     cmpi.w  #$e0,d0
        blt.s   .2
        move.w  #$e0,d0
.2:     moveq   #0,d3
        bset    #3,(a6)
        btst    #0,(a6)
        beq.s   .3
        move.w  #$100,d3
.3:     btst    #1,(a6)
        beq.s   .4
        neg.w   d7
.4:     asr.w   #1,d7
        move.b  d7,d3
        moveq   #0,d6
        move.b  1(a6),d6
        tst.b   R_SIN                   ; paso que no se va a dibujar: no hace falta su ficha
        bne     .q
        tst.b   R_V+v_cd.w
        bne     .mcd
.5a:    lsl.w   #4,d6
        add.w   $ffffe132.w,d6
        movea.w d6,a0
        move.b  d0,(a0)+
        move.b  d1,(a0)+
        move.w  d2,(a0)+
        move.w  d3,(a0)+
        addq.l  #3,a0
        move.b  $a(a6),d0
        lsl.w   #6,d0
        or.b    8(a6),d0
        move.b  d0,(a0)+
        clr.w   (a0)+
        move.w  6(a6),(a0)+
        move.w  8(a6),(a0)+
        ; $3420: a la lista de su profundidad
        moveq   #3,d1
        and.b   $b(a6),d1
        beq.s   .q
        subq.w  #2,d1
        bmi.s   .cero
        bne.s   .tope
        move.w  $12(a6),d0
        sub.w   $ffffe114.w,d0
        cmpi.w  #$130,d0
        blt.s   .5
.tope:  move.w  #$120,d0
        bra.s   .6
.5:     addi.w  #$10,d0
        bpl.s   .6
.cero:  moveq   #0,d0
        bra.s   .7
.6:     add.w   d0,d0
        add.w   d0,d0
        andi.w  #$ff0,d0
.7:     lea     $ffffdb00.w,a0
        adda.w  d0,a0
.8:     move.w  (a0),d1
        movea.w d1,a1
        andi.w  #15,d1
        beq.s   .9
        move.b  1(a6),(a1)
        addq.w  #1,(a0)
.q:     rts
.9:     lea     16(a0),a0
        cmpa.w  #$e000,a0
        bcs.s   .8
        lea     $ffffdb00.w,a0
        bra.s   .8
.no:    jmp     $367c
; con Mega CD no se ordena ni se reparte nada aqui: las fichas van seguidas a una lista que copia cd_sprites
.mcd:   movea.l R_CDPT.w,a0
        cmpa.l  R_CDL.w,a0
        bcc.s   .q
        addq.l  #1,a0
        move.b  d6,(a0)+
        move.b  d0,(a0)+
        move.b  d1,(a0)+
        move.w  d2,(a0)+
        move.w  d3,(a0)+
        move.b  $a(a6),d0
        lsl.w   #6,d0
        or.b    8(a6),d0
        move.b  d0,(a0)+
        addq.l  #1,a0
        move.w  6(a6),(a0)+
        move.w  8(a6),(a0)+
        moveq   #3,d1                   ; profundidad
        and.b   $b(a6),d1
        beq     .q
        subq.w  #2,d1
        bmi.s   .m0
        bne.s   .mt
        move.w  $12(a6),d0
        sub.w   $ffffe114.w,d0
        cmpi.w  #$130,d0
        bge.s   .mt
        addi.w  #$10,d0
        bmi.s   .m0
        lsr.w   #2,d0
        bra.s   .mp
.mt:    moveq   #$48,d0
        bra.s   .mp
.m0:    moveq   #0,d0
.mp:    move.b  d0,-14(a0)
        move.l  a0,R_CDPT.w
        rts
; $3420: el resto de las fichas (con zoom), ya escritas en la lista del juego
g_orden:tst.b   R_V+v_cd.w
        beq.s   .n
        moveq   #0,d0
        move.b  1(a6),d0
        lsl.w   #4,d0
        add.w   $ffffe132.w,d0
        movea.w d0,a1
        movea.l R_CDPT.w,a0
        cmpa.l  R_CDL.w,a0
        bcc.s   .q
        addq.l  #1,a0
        move.b  1(a6),(a0)+
        move.l  (a1)+,(a0)+
        move.w  (a1),(a0)+
        move.b  5(a1),(a0)+
        addq.l  #1,a0
        move.l  8(a1),(a0)+
        moveq   #3,d1
        and.b   $b(a6),d1
        beq.s   .q
        subq.w  #2,d1
        bmi.s   .m0
        bne.s   .mt
        move.w  $12(a6),d0
        sub.w   $ffffe114.w,d0
        cmpi.w  #$130,d0
        bge.s   .mt
        addi.w  #$10,d0
        bmi.s   .m0
        lsr.w   #2,d0
        bra.s   .mp
.mt:    moveq   #$48,d0
        bra.s   .mp
.m0:    moveq   #0,d0
.mp:    move.b  d0,-14(a0)
        move.l  a0,R_CDPT.w
.q:     rts
.n:     lea     $ffffdb00.w,a0
        move.b  $b(a6),d1
        jmp     $3428
; $1B1C2: en que zona del mapa esta el objeto. Lo normal (sigue dentro de la suya y es de las sencillas) se resuelve aqui
g_zona: move.w  $ffffe118.w,d0
        movea.l R_ZTA,a0
        cmp.w   R_ZCL,d0
        beq.s   .tab
        lea     $6b004,a0
        cmpi.w  #$401,d0
        beq     .orig
        move.w  d0,R_ZCL
        move.w  d0,d1
        lsr.w   #8,d1
        add.b   d1,d0
        add.b   d1,d0
        add.b   d1,d0
        ext.w   d0
        add.w   d0,d0
        adda.w  (a0,d0.w),a0
        move.l  a0,R_ZTA
.tab:   moveq   #0,d6
        movea.l d6,a3
        move.b  $1b(a6),d6
        lsl.w   #4,d6
        movea.l a0,a1
        adda.w  d6,a0
        move.w  8(a0),d5
        move.w  d5,d4
        andi.w  #$1000,d4               ; los demas tipos de zona dan aqui igual: el original pregunta por ellos y no mira la respuesta
        bne.s   .orig
        move.w  $20(a6),d0
        move.w  $24(a6),d1
        move.w  (a0),d2
        cmp.w   d2,d0
        bcs.s   .orig
        add.w   4(a0),d2
        cmp.w   d2,d0
        bhi.s   .orig
        move.w  2(a0),d3
        cmp.w   d3,d1
        bcs.s   .orig
        add.w   6(a0),d3
        cmp.w   d3,d1
        bhi.s   .orig
        move.w  d0,d2
        move.w  d1,d3
        andi.b  #$ec,$a(a6)
        or.b    d5,$a(a6)
        moveq   #15,d5
        and.b   8(a0),d5
        moveq   #0,d4
        rts
.orig:  lea     $6b004,a0
        jmp     $1b1c8
; $1B4AC: esta el punto d0,d1 en la zona a0?
g_den:  move.b  8(a0),d5
        andi.w  #$17,d5
        beq.s   .si
        cmpi.w  #3,d5
        bhi.s   .orig
        subq.w  #1,d5
        beq.s   .ori1
        cmpa.w  #$ce40,a6               ; zonas 2 y 3: cerradas para los primeros objetos
        bcs.s   .no
        addq.w  #1,d5
        add.w   d5,d5
        add.w   d5,d5
.si:    move.w  (a0),d2
        cmp.w   d2,d0
        bcs.s   .no
        add.w   4(a0),d2
        cmp.w   d2,d0
        bhi.s   .no
        move.w  2(a0),d3
        cmp.w   d3,d1
        bcs.s   .no
        add.w   6(a0),d3
        cmp.w   d3,d1
        bhi.s   .no
        move.w  #0,ccr
        rts
.ori1:  moveq   #1,d5
        bra.s   .orig
.no:    move.w  #1,ccr
        rts
.orig:  move.w  d0,-(sp)
        move.w  d1,-(sp)
        jsr     $1b300
        jmp     $1b4b4
; recorridos por objetos casi siempre vacios, sin bucle
ACT     macro
        tst.b   \1
        bpl.s   .n\@
        lea     \1,a4
        bsr     \2
.n\@:
        endm
g_esc1:
        ACT     $ffffc840.w,esc1
        ACT     $ffffc8a0.w,esc1
        ACT     $ffffc900.w,esc1
        ACT     $ffffc960.w,esc1
        ACT     $ffffc9c0.w,esc1
        ACT     $ffffca20.w,esc1
        ACT     $ffffca80.w,esc1
        ACT     $ffffcae0.w,esc1
        ACT     $ffffcb40.w,esc1
        ACT     $ffffcba0.w,esc1
        ACT     $ffffcc00.w,esc1
        ACT     $ffffcc60.w,esc1
        ACT     $ffffccc0.w,esc1
        moveq   #-1,d7
        rts
esc1:   tst.b   $1c(a4)
        beq.s   .no
        tst.w   $34(a4)
        beq.s   .no
        jmp     $3c5c
.no:    rts
g_esc2:
        ACT     $ffffc240.w,esc2
        ACT     $ffffc2a0.w,esc2
        ACT     $ffffc300.w,esc2
        ACT     $ffffc360.w,esc2
        ACT     $ffffc3c0.w,esc2
        ACT     $ffffc420.w,esc2
        ACT     $ffffc480.w,esc2
        ACT     $ffffc4e0.w,esc2
        ACT     $ffffc540.w,esc2
        ACT     $ffffc5a0.w,esc2
        ACT     $ffffc600.w,esc2
        ACT     $ffffc660.w,esc2
        ACT     $ffffc6c0.w,esc2
        ACT     $ffffc720.w,esc2
        ACT     $ffffc780.w,esc2
        ACT     $ffffc7e0.w,esc2
        ACT     $ffffd1a0.w,esc3
        ACT     $ffffd200.w,esc3
        ACT     $ffffd260.w,esc3
        ACT     $ffffd2c0.w,esc3
        ACT     $ffffd320.w,esc3
        ACT     $ffffd380.w,esc3
        ACT     $ffffd3e0.w,esc3
        ACT     $ffffd440.w,esc3
        ACT     $ffffd4a0.w,esc3
        ACT     $ffffd500.w,esc3
        ACT     $ffffd560.w,esc3
        ACT     $ffffd5c0.w,esc3
        ACT     $ffffd620.w,esc3
        ACT     $ffffd680.w,esc3
        ACT     $ffffd6e0.w,esc3
        ACT     $ffffd740.w,esc3
        ACT     $ffffd7a0.w,esc3
        ACT     $ffffd800.w,esc3
        ACT     $ffffd860.w,esc3
        ACT     $ffffd8c0.w,esc3
        moveq   #-1,d7
        rts
esc2:   tst.w   $2c(a4)
        beq.s   .no
        jmp     $3d16
.no:    rts
esc3:   tst.b   $1d(a4)
        beq.s   .no
        jmp     $3d80
.no:    rts
        even
; $3B06: golpes entre los 13 objetos de $C840 y los 16 de $C240. Los que cuentan se apuntan una vez
g_choque:
        lea     -36(sp),sp
        lea     $ffffc240.w,a4
        move.l  sp,a0
        moveq   #15,d7
.a:     tst.b   (a4)
        bpl.s   .b
        tst.b   $1c(a4)
        beq.s   .b
        move.w  a4,(a0)+
.b:     lea     96(a4),a4
        dbra    d7,.a
        clr.w   (a0)
        lea     $ffffc840.w,a6
        moveq   #12,d6
.c:     tst.b   (a6)
        bpl.s   .d
        tst.b   $1c(a6)
        ble.s   .d
        jsr     $3a86
        move.l  sp,a0
.e:     move.w  (a0)+,d4
        beq.s   .d
        movea.w d4,a4
        move.b  $39(a4),d4
        ext.w   d4
        add.w   $20(a4),d4
        sub.w   d0,d4
        bcs.s   .e
        move.b  $38(a4),d4
        ext.w   d4
        add.w   $20(a4),d4
        sub.w   d1,d4
        bcc.s   .e
        move.b  $3b(a4),d4
        ext.w   d4
        add.w   $24(a4),d4
        sub.w   d2,d4
        bcs.s   .e
        move.b  $3a(a4),d4
        ext.w   d4
        add.w   $24(a4),d4
        sub.w   d3,d4
        bcc.s   .e
        move.w  a4,$3e(a6)
        move.w  a6,$3e(a4)
        bset    #4,(a6)
        bset    #4,(a4)
        bra.s   .e
.d:     lea     96(a6),a6
        dbra    d6,.c
        lea     36(sp),sp
        lea     $ffffc840.w,a4
        moveq   #-1,d7
        rts
; $33D0: las 80 listas de $DB00 (puntero al final y hasta 14 octetos), seguidas, al orden de sprites
g_vuelca:
        tst.b   R_V+v_cd.w
        bne     .mcd
        lea     $ffffdb00.w,a0
        movea.w $ffffe132.w,a2
        lea     $630(a2),a2
        tst.b   R_SIN                   ; paso que no se va a dibujar
        beq.s   .si
        st      (a2)
        rts
        bra.s   .si
.mcd:   move.l  R_CDW.w,d0              ; lista acabada: se cambian las dos
        move.l  d0,R_CDR.w
        move.l  R_CDPT.w,d1
        sub.l   d0,d1
        tst.b   R_SIN
        beq.s   .m1
        moveq   #0,d1
.m1:    move.w  d1,R_CDN.w
        move.l  #R_CDA+R_CDB,d1
        sub.l   d0,d1
        move.l  d1,R_CDW.w
        move.l  d1,R_CDPT.w
        addi.l  #CDTAM,d1
        move.l  d1,R_CDL.w
        rts
.si:    move.w  a0,d3
        addq.w  #2,d3
        moveq   #9,d1
.g:
        cmp.w   (a0),d3
        bne.s   .h0
.r0:    addi.w  #16,d3
        cmp.w   16(a0),d3
        bne.s   .h1
.r1:    addi.w  #16,d3
        cmp.w   32(a0),d3
        bne.s   .h2
.r2:    addi.w  #16,d3
        cmp.w   48(a0),d3
        bne.s   .h3
.r3:    addi.w  #16,d3
        cmp.w   64(a0),d3
        bne.s   .h4
.r4:    addi.w  #16,d3
        cmp.w   80(a0),d3
        bne.s   .h5
.r5:    addi.w  #16,d3
        cmp.w   96(a0),d3
        bne.s   .h6
.r6:    addi.w  #16,d3
        cmp.w   112(a0),d3
        bne.s   .h7
.r7:    addi.w  #16,d3
        lea     128(a0),a0
        dbra    d1,.g
        st      (a2)
        rts
.h0:    bsr.s   .co
        bra.s   .r0
.h1:    bsr.s   .co
        bra.s   .r1
.h2:    bsr.s   .co
        bra.s   .r2
.h3:    bsr.s   .co
        bra.s   .r3
.h4:    bsr.s   .co
        bra.s   .r4
.h5:    bsr.s   .co
        bra.s   .r5
.h6:    bsr.s   .co
        bra.s   .r6
.h7:    bsr.s   .co
        bra.s   .r7
.co:    movea.w d3,a1
        move.w  -2(a1),d2               ; final de la lista
        moveq   #13,d0
.c:     move.b  (a1)+,(a2)+
        cmp.w   a1,d2
        dbeq    d0,.c
        rts
; $38C0: 256 octetos a cero desde a1
g_cero: moveq   #0,d0
        moveq   #7,d1
.a:     rept    8
        move.l  d0,(a1)+
        endr
        dbra    d1,.a
        jmp     $38c8
; $2C18: listas vacias
g_listas:
        tst.b   R_SIN                   ; paso que no se va a dibujar
        bne     .no
        tst.b   R_V+v_cd.w
        beq.s   .si
        move.l  R_CDW.w,R_CDPT.w
        rts
.si:    lea     $ffffdb00.w,a0
        move.w  a0,d0
        addq.w  #2,d0
        moveq   #16,d2
        moveq   #9,d1
.a:     move.w  d0,(a0)
        add.w   d2,d0
        move.w  d0,16(a0)
        add.w   d2,d0
        move.w  d0,32(a0)
        add.w   d2,d0
        move.w  d0,48(a0)
        add.w   d2,d0
        move.w  d0,64(a0)
        add.w   d2,d0
        move.w  d0,80(a0)
        add.w   d2,d0
        move.w  d0,96(a0)
        add.w   d2,d0
        move.w  d0,112(a0)
        add.w   d2,d0
        lea     128(a0),a0
        dbra    d1,.a
.no:    rts
; $1BB06: el original salta a donde caiga si golpean a un enemigo antes de su primer paso
g_estado:
        move.w  $42(a6),d0
        movem.l d1/a1,-(sp)
        move.l  a0,a1
        moveq   #10,d1
.a:     cmp.w   (a1)+,d0
        dbeq    d1,.a
        beq.s   .b
        moveq   #0,d1
        move.b  $51(a6),d1
        cmpi.b  #11,d1
        bcs.s   .c
        moveq   #6,d1
.c:     add.w   d1,d1
        move.w  (a0,d1.w),d0
        move.w  d0,$42(a6)
.b:     movem.l (sp)+,d1/a1
        adda.w  d0,a0
        jmp     (a0)

        even
        include "sonido.s"
        include "megacd.s"
        include "tablas.s"
        if PRU
        include "prueba.s"
        endif
