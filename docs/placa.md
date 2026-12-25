# La placa y el programa: direcciones

## System 18 vista desde el 68000 en este juego

| Dirección | Qué es | Aquí |
|---|---|---|
| `$000000-$07FFFF` | programa (cifrado con FD1094) | igual, descifrado |
| `$400000-$40FFFF` | 16 pantallas de 64x32 casillas | punteros (`R_PTR`) y 4 páginas en `$FF0000` |
| `$410000-$410FFF` | texto y registros de fondo | `$FF4000` |
| `$440000-$4407FF` | sprites | lista propia |
| `$840000-$840FFF` | paleta, 2.048 colores | `$FF5000` |
| `$C00000` | VDP como el de la Mega Drive | `g_svdp` y `sat_vdp` |
| `$E40000-$E43FFF` | mandos, monedas, interruptores, control de vídeo | `R_IO` |
| `$FE0000` | mapeador de memoria | nada |
| `$FFC000-$FFFFFF` | RAM de trabajo | igual |

Sonido: Z80 con dos YM3438 (12 canales FM) y un RF5C68 de 8 voces.

## Rutinas del programa

| Dirección | Qué hace | Gancho |
|---|---|---|
| `$1E1C` | prepara lo que se envía en el refresco | `e_prep` |
| `$3086` | espera al refresco | `espera` |
| `$B38` | una vez por paso del juego: sirve para medir la velocidad | |
| `$26DA` | apunta un sprite en la lista | `g_dib` |
| `$30C0` | recorre los objetos | `g_objetos` |
| `$3B06` | choques | `g_choque` |
| `$1B1C2` | zonas del mapa | `g_zona` |
| `$1B65E` | sprites del segundo VDP | `g_svdp` |
| `$20122` | descomprime una pantalla | `g_descomp` |
| `$7B40` | escribe un rectángulo de casillas | `g_rect` |

La lista completa está en `parchea`, en `construye.py`.

## Tablas

| Dirección | Contenido |
|---|---|
| `$1B866` | orden de las 13 fases (las pruebas lo cambian para empezar en cualquiera) |
| `$30EF2` | paletas de fondo |
| `$32F1C` | mapas de cada fase |
| `$332B0` | listas de pantallas |
| `$5A974` | cuadros de animación |
| `$6BC7C` | cuadros del segundo VDP |

## Variables

| Dirección | Contenido |
|---|---|
| `$FFE037` | estado del programa: 1 jugando, 17 pregunta si se continúa |
| `$FFE02C` | marca del refresco |
| `$FFE070` | bancos de tiles de la escena |
| `$FFE110`, `$FFE114` | cámara |
| `$FFE118` | fase en curso; `$FFFF` si no hay |
| `$FFE126` | número de fase, desde 1 |
| `$FFE12C` | índice del bucle de objetos; se queda en 70 cuando lo acaba, señal de que se está jugando |
| `$FFE130` | dirección de la lista de sprites |
| `$FFC000` | objetos, de 96 octetos; el primero es Michael |

Ficha de sprite (16 octetos): 0 pie, 1 cabeza, 2 x, 4 giros, 8-9 prioridad, 12 cuadro, 14-15 paleta.
