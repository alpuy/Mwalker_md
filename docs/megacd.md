# Un Mega CD como coprocesador

Si al encender hay un Mega CD conectado, el mismo cartucho lo usa. No hace falta disco. Sin él, el juego funciona como siempre.

| | Solo Mega Drive | Con Mega CD |
|---|---|---|
| Sonido (secuencias, mezcla) | 68000 principal | sub-CPU, 68000 a 12,5 MHz |
| Lista de sprites: orden, prioridades, reparto y dibujos | 68000 principal | sub-CPU |
| Canales FM | 5 y el DAC | 6 |
| Voces de muestras | 3, sumadas en el Z80 | 8, en el chip RF5C164 |

La placa original también tiene 8 voces de muestras, así que ninguna se recorta.

**Todo esto está probado en emulador (Genesis Plus GX), con una BIOS de mentira. No se ha probado en un Mega CD real.**

## Lo que ve cada procesador

Con un cartucho puesto (*modo 1*) el principal conserva sus 4 MB:

| Principal | Qué es | Sub-CPU |
|---|---|---|
| `$000000-$3FFFFF` | cartucho | no lo ve |
| `$400000-$41FFFF` | BIOS | no |
| `$420000-$43FFFF` | PRG-RAM, 512 KB en bancos de 128 (bits 6-7 de `$A12003`) | `$000000-$07FFFF` |
| `$600000-$63FFFF` | Word RAM, 256 KB, de uno **o** de otro | `$080000-$0BFFFF` |
| `$A12000-$A1202F` | puertas: control y comunicación | `$FF8000-$FF802F` |
| no | chip de muestras y su RAM | `$FF0000`, `$FF2001` |

El sub-CPU no puede leer el cartucho: todo lo que necesite hay que copiárselo.

## Arranque (`cd_ini`, en `src/megacd.s`)

1. ¿Pone `SEGA` en `$400100`? Si no, no hay Mega CD.
2. `$FF00` en `$A12002`; en `$A12001`: 3, 2, 0, una espera corta y 2 (pedir el bus). El bit 1 leído de vuelta confirma, con tiempo límite.
3. Quitar la protección de escritura (`$A12002`=0), elegir banco, escribir en la PRG-RAM y leerlo.
4. Copiar vectores, programa, tablas y muestras. Son unos 420 KB, alrededor de segundo y medio.
5. Soltar (`$A12001`=1) y esperar a que el programa conteste en `$A1200F`.
6. Copiar a la Word RAM las tablas de los cuadros.

Si un paso falla se sigue sin Mega CD. **La BIOS no se usa**: solo se mira su firma. El programa del sub-CPU lleva sus propios vectores.

## Reparto del trabajo

**Sonido.** En cada refresco el principal da al sub-CPU una interrupción de nivel 2 (`$A12000`, bit 0). Este toca la
partitura y deja las escrituras del YM2612 en un anillo de la PRG-RAM. En el refresco siguiente el principal pide el bus
un momento, copia lo nuevo a la cola del Z80 y lo suelta. Las órdenes van por `$A12010` con una cuenta delante, para
distinguir dos iguales seguidas.

**Sprites.** La Word RAM hace de buzón:

1. Durante el paso del juego, `g_dib` y `g_orden` apuntan cada ficha seguida de la anterior (14 octetos: profundidad,
   número y datos) sin ordenar nada. Hay dos listas, la que se escribe y la acabada.
2. `cd_sprites` copia esa lista de golpe con `movem`, la cámara y las filas y columnas del plano A que hayan cambiado, y
   entrega la Word RAM (`DMNA`).
3. El sub-CPU ordena por profundidad (`ordena`), decide quién sale (`elige`), mira en su copia del plano A qué paredes
   tapan a quién (`tapa`), escribe la tabla de sprites y los envíos de dibujos ya montados, y la devuelve (`RET`).
4. En el retrazado el principal la manda a la VRAM. Si aún no ha vuelto, espera un instante, y si no, ese refresco no envía nada.

La primera versión dejaba en el principal lo que dependía del fondo y la copia ordenada de la lista: el jefe iba a 38
imágenes por segundo. **Darle al otro procesador una copia de la tabla de nombres** y pasarle la lista en bruto lo llevó
casi a 60. La copia cuesta poco porque solo se mandan las filas y columnas que cambian.

**La lista sale siempre que esté lista.** Los envíos de dibujos y la tabla de sprites van por separado (`cd_envios`,
`cd_sat`): si el retrazado llega cuando el sub-CPU ha acabado pero faltan los colores, la tabla sale en el siguiente.
Antes, esa lista se perdía.

En la pantalla del título, `leyenda` escribe *Sega/Mega CD boost enabled* si se ha encontrado.

`src/sprites.s` y `src/sonido.s` se ensamblan dos veces, con `SUB=0` y `SUB=1`: un solo código para las dos versiones.

## Chip de muestras

- Cada voz tiene un anillo de 4 KB y detrás un `$FF`, la marca de fin de bucle: el chip vuelve solo al principio.
- El sub-CPU lee por qué página va cada voz y rellena por delante, de 256 en 256 muestras.
- Las muestras van en signo y valor, y nunca pueden valer `$FF`.
- El paso para 8.878 Hz es 558 (`2048 x 8878 / 32552`).
- Tras escribir en un registro hay que dejar unos ciclos; en la RAM de ondas, no.
- El volumen de cada voz lo hace el chip: sobra la tabla de atenuación.

## Cuidado con

- **La DMA desde la Word RAM va una palabra tarde.** Suma 2 al origen y escribe a mano la primera palabra.
- No vuelvas a pedir el bus del sub-CPU hasta ver que lo ha soltado.
- Si el principal retiene el bus, el sub-CPU está parado: poco rato y una vez por refresco.
- El juego original puede escribir por encima de `$400000` (en la placa era RAM de vídeo). Comprueba que no caiga en
  la PRG-RAM ni en la Word RAM. Aquí solo toca la zona de la BIOS, que no se puede escribir.
- En Genesis Plus GX hay que elegir el añadido *sega/mega cd* y tener un archivo de BIOS. Al contestar opciones desde un
  programa propio, borra el valor anterior: si no, el emulador lo lee como volumen 0.

## Resultado

Partida automática completa en cada caso (misma semilla, pero no la misma partida). Imágenes **distintas** por segundo
jugando, sin viñetas, cargas ni *continues*; el máximo es 59,9. Cuando no se mueve nada también cuenta como repetida.

| Fase | Sin Mega CD | Con Mega CD | Tiempo bajo 28, sin | Tiempo bajo 28, con |
|---|---|---|---|---|
| 1 | 52 | 58 | 1 % | 0 % |
| 2 | 45 | 58 | 13 % | 0 % |
| 3 | 50 | 57 | 4 % | 2 % |
| 4 | 57 | 56 | 0 % | 4 % |
| 5 | 53 | 58 | 2 % | 1 % |
| 6 | 52 | 59 | 4 % | 0 % |
| 7 | 45 | 56 | 4 % | 0 % |
| 8 | 57 | 59 | 1 % | 0 % |
| 9 | 40 | 58 | 11 % | 1 % |
| 10 | 35 | 59 | 2 % | 0 % |
| 11 | 51 | 57 | 5 % | 2 % |
| 12 | 58 | 58 | 0 % | 1 % |
| 13 (jefe) | 23 | 56 | 77 % | 0 % |

La media pasa de 51 a 58 (en el jefe, de 23 a 56) y la velocidad del juego es del 98 al 100 % en todas las fases.
La columna sin Mega CD es de una versión anterior, que dibuja igual.

## Sin usar todavía

El chip de ampliar y girar (para los sprites que la placa amplía), la música en CD y 82 KB de PRG-RAM.
