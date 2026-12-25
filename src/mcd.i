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
wSAT    equ $0100
wCOLA   equ $0400
wLIS    equ $0800               ; copia de la lista del juego
wCOM    equ $1000               ; copias de d_comun, d_cuadros y las piezas
wTCU    equ $1100
wPIE    equ $3000
