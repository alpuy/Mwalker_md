; mcd.i: lo que comparten los dos 68000 cuando hay un Mega CD. Direcciones de la PRG-RAM (el principal las ve en $420000+) y de la Word RAM
FM_TAM  equ 1024                ; escrituras de la FM a la espera, de 4 octetos: parte, registro, valor
FM_ANI  equ $2000
FM_N    equ $1f00               ; cuantas se han puesto desde el principio
MSJ_N   equ $1f02               ; lo mismo con los mensajes del compas
FM_MODO equ $1f04
MSJ     equ $1f10
; Word RAM
wNTX    equ $00                 ; sprites de texto, ya puestos al principio de la lista
wPRE    equ $02                 ; octetos que se pueden mandar
wESC    equ $04
wCUA    equ $06                 ; contador de cuadros
wNCO    equ $08                 ; envios que hay entre las dos colas
wQN     equ $0a                 ; envios de esta: los pone el sub-CPU y los quita el principal al hacerlos
wWX     equ $0c                 ; camara: x de A y B, y de A y B
wWY     equ $10
wMAR    equ $14                 ; marcas: 0 se ve el rotulo de ronda, 1 se ve la puerta
wNCR    equ $16                 ; octetos de fichas
wJEX    equ $18                 ; jefe final en el plano A: x e y en pantalla de su primera casilla
wJEY    equ $1a
wJES    equ $1c                 ; huella de sus casillas (atributos y filas que se ven); 0 si no sale (.l)
wSAT    equ $0100
wCOLA   equ $0400
wJEC    equ $06a0               ; sus casillas, 11 filas de 16
wLIS    equ $0800               ; lista del juego, ordenada por el sub-CPU
wCOM    equ $1000               ; copias de d_comun, d_cuadros y las piezas
wTCU    equ $1100
wNOM    equ $3000               ; copia de la tabla de nombres del plano A
wCRU    equ $4000               ; fichas segun las da el juego
wPIE    equ $4400
