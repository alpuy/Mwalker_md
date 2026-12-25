# Guía para portar otra recreativa de 68000 a Mega Drive

Lo aprendido con *Moonwalker* (Sega System 18), ordenado como lo haríamos hoy. Sirve sobre todo para placas con 68000 y
fondos y sprites de tiles: System 16 y 18 son las más cercanas. Los trucos concretos, con sus cifras, están en
[trucos.md](trucos.md); el uso del Mega CD, en [megacd.md](megacd.md).

## ¿Es buen candidato?

| Pregunta | Por qué importa | En Moonwalker |
|---|---|---|
| ¿A cuánto va su 68000? | La consola va a 7,67 MHz. Lo que falte sale de reescribir rutinas | 10 MHz |
| ¿Cuánta RAM de trabajo usa? | Hay 64 KB para el juego **y** para el motor | 16 KB, sobra sitio |
| ¿Dónde está esa RAM? | Si cae en `$FF0000-$FFFFFF` no hay que tocar ni un operando | `$FFC000-$FFFFFF`, perfecto |
| ¿Cuánto ocupa el programa? | Se queda en su sitio, desde `$0` | 512 KB |
| ¿Cuánto ocupan los gráficos? | 4 MB sin mapeador; hay que convertir solo lo que se usa | sí, con lo justo |
| ¿Qué resolución? | La consola da 320x224 | 320x224 |
| ¿Colores a la vez? | 64 de 512. Es donde más se pierde | 2.048 entradas de paleta |
| ¿Escala sprites? | La consola no | casi nada, se sacrifica |
| ¿Está cifrado? | Sin descifrar no hay nada que hacer | FD1094, clave conocida |

## La idea

El programa original se ejecuta tal cual en su dirección. Se copia al principio de la ROM, se cambian los operandos que
apuntan a chips que no existen y se desvían (`jmp`/`jsr`) las rutinas que dibujaban. Así la lógica, los niveles, los
enemigos y los récords son los de verdad, sin reescribirlos.

    ROM = programa parcheado | motor propio | datos convertidos

## Pasos

1. **Una referencia que funcione.** Antes de convertir nada, ten el juego original corriendo en un modelo de la placa que
   puedas manejar desde un guion: leer RAM, dar mandos, sacar imágenes. Se compara contra eso todo el tiempo.
2. **Extraer y descifrar** (`tools/extrae.py`). Con FD1094 solo se descifra lo que se *ejecuta*: los datos se leen tal cual
   están en la ROM. Hay que separar unos de otros.
3. **Separar código y datos** (`tools/traza.py`). Se recorre el código desde los vectores siguiendo saltos y tablas.
   No basta: a algunas rutinas se llega por caminos raros. Un trozo sin descifrar no falla al construir, **cuelga el
   juego al llegar allí**. Busca marcas entre código y datos (aquí dos `$FEDC9801`) y juega cada fase entera.
4. **Mapa del hardware.** Apunta cada operando que toca un chip (`hw` en `datos/codigo.txt`) y llévalo a una copia en RAM:
   texto, paleta, mandos, registros de desplazamiento. Lo que solo se escribe puede ir a una palabra que nadie mira.
5. **Arrancar sin dibujar.** Interrupción de refresco propia que llame a la del juego, mandos a sus puertos en RAM y nada
   más. Cuando las variables avanzan igual que en la referencia, la base está bien.
6. **Fondos**, **sprites**, **colores** y **sonido**, en ese orden, comparando imágenes en cada paso.
7. **Saber qué se usa.** Juega con un piloto automático y apunta qué tiles, cuadros y paletas pide el juego
   (`datos/usos.txt`). Convertir solo eso es lo que hace que quepa. Repite hasta que no salga nada nuevo.
8. **Medir y acelerar** (ver más abajo).
9. **Jugarlo entero**, con piloto automático y vídeo de cada fase. Casi todos los fallos graves salieron aquí.

## El motor: qué hay que escribir

- **Interrupción de refresco**: envíos a la VRAM, tabla de sprites, colores, desplazamientos, mandos, sonido.
- **Fondos**: tiles visibles a la VRAM bajo demanda, con contador de usos.
- **Sprites**: lista de la placa a lista de la consola, con caché de dibujos en VRAM.
- **Colores**: de la paleta original a las cuatro líneas, por ronda y momento.
- **Texto** y marcador.
- **Sonido**: lo más barato es conservar las secuencias originales y rehacer el secuenciador en 68000.
- **Ritmo**: qué hacer cuando un paso no cabe en un refresco. Decídelo pronto: afecta a todo.

## Medir bien

- **Cuenta imágenes repetidas en pantalla.** Un contador interno de "cuadros preparados" nos hizo dar 59 fps cuando se
  veían 44. Compara cada imagen con la anterior en la zona de juego.
- **Mide aparte la velocidad del juego**: pasos por segundo. Un juego a 60 fps puede ir a cámara lenta, y al revés.
- Da siempre la media **y el peor segundo**. La media esconde los tirones.
- Quita de la cuenta viñetas, cargas y arranque, y dilo.
- Perfila por rutina (`test/perfil.py`) en la escena mala, no en una cualquiera. Guarda estados de los tramos pesados y repítelos.

## Errores que nos costaron caros

- Dar por buena una fase habiendo probado 30 segundos.
- Medir la mejora de color con un número: mirar láminas al lado del original dice mucho más.
- Cambiar los colores comunes para arreglar un fondo y estropear los personajes de todas las rondas.
- Confiar en que un salto de versión "no puede afectar" a otra fase: pasa siempre las comprobaciones de todas.
- Dar por roto el código cuando fallaba el banco de pruebas (y al revés). Comprueba el banco con un caso conocido.

## Lo que se puede reutilizar tal cual

| Pieza | Sirve para |
|---|---|
| `tools/asm68.py` | cualquier proyecto de 68000: ensamblador en un solo archivo de Python |
| `descifra` en `tools/extrae.py` | otros juegos con FD1094 (con su clave) |
| `tools/traza.py`, `tools/desensambla.py` | separar código y datos; hay direcciones de este juego que cambiar |
| `tools/colores.py` | repartir muchas paletas en líneas de 15 colores |
| `trocea` en `tools/cuadros.py` | partir un dibujo grande en sprites de 1x1 a 4x4 tiles |
| programa del Z80 en `src/sonido.s` | FM más voces en el DAC sin que el 68000 lleve el ritmo |
| `src/megacd.s`, `src/sub.s`, `src/pcmcd.s` | usar un Mega CD como coprocesador |
| `test/md.py`, `test/espia/` | manejar la consola emulada desde Python |

## Derechos

Los juegos son de sus dueños. Aquí se publican herramientas y listas de números; nunca la ROM, sus gráficos, su código
desensamblado, la BIOS de un Mega CD ni la ROM convertida.
