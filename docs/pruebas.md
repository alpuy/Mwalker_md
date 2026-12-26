# Pruebas

Hacen falta Python con numpy, un compilador de C y `git`. Todo se maneja desde Python con Genesis Plus GX como biblioteca.

    python3 construye.py mwalk.zip moonwalker.md
    test/espia/compila.sh /ruta/gpgx
    export MWNUC=/ruta/gpgx/genesis_plus_gx_libretro.so
    python3 test/cobertura.py 11 1800

| Variable | Qué es | Si falta |
|---|---|---|
| `MWNUC` | núcleo del emulador compilado con el espía | `genesis_plus_gx_libretro.so` |
| `MWROM` | ROM que se prueba | `moonwalker.md` del repositorio |
| `MWTRAB` | carpeta de trabajo, con los símbolos | `build/` |
| `MWCD` | `1`: con Mega CD | sin él |

## Probar a mano cada fase

    python3 construye.py mwalk.zip moonwalker_prueba.md --prueba

Al encender sale un menú: arriba y abajo eligen la fase, A cambia la energía infinita y START empieza. Jugando, A+B+C+START vuelve al
menú. Está en `src/prueba.s`; sin `--prueba` no se incluye y la ROM no cambia.

A la segunda y la tercera de cada ronda se llega pasando de fase con el código del juego (`$1AE2A`), así que se ve un momento la primera.
La 13 necesita que el ascensor de la 12 llegue abajo: tarda casi un minuto. En ese salto puede verse un instante de tiles equivocados.

## Medir

**Mide siempre con `MWREAL=1`.** `test/partida.py` sabe arrancar directamente en cualquier fase, pero en la segunda y la tercera de cada
ronda el juego se queda entonces sobre las viñetas de presentación, con otras pantallas y otros colores. Sirve para buscar cuelgues,
no para medir. Con `MWREAL=1` se llega jugando la fase anterior (en la 13, hasta tener delante al jefe) y el estado se guarda en `MWEST`.

**Compara medianas, no medias.** El baile especial oscurece el decorado unos segundos y dispara la diferencia de color en esos cuadros.

Con `MWCD=1`, `test/md.py` crea una BIOS de mentira que solo lleva la firma. Le basta al emulador, porque el juego no la usa.

| Guion | Qué hace |
|---|---|
| `test/partida.py` | juega una fase con un piloto al azar |
| `test/piloto.py` | piloto que busca enemigos, niños y al mono |
| `test/casillas.py` | compara cada casilla visible con la que toca, hasta el último píxel del tile en VRAM |
| `test/cobertura.py 11 1800` | juega las 13 fases y añade a `usos.txt` lo que falte |
| `test/final.py` | lo mismo con el final del juego y la derrota |
| `test/perfil.py 1 12 3 1500` | ciclos por rutina y dibujos por segundo: con Mega CD, fase 13, semilla 3 |
| `test/prueba_asm.py` | ensamblador |
| `tools/desensambla.py build 3086-30c0` | lista un tramo del programa original |

## El espía

`test/espia/espia.c` añade al emulador `retro_esp(n)`, que da punteros a su estado: VRAM, colores, registros, RAM, PRG-RAM
y Word RAM, los últimos 4.096 saltos del contador de programa, ciclos por instrucción y accesos a direcciones donde no hay
nada. Esto último (`malos()`) encuentra enseguida los operandos de hardware que se escaparon.

## Comparar píxel a píxel con la placa

La consola no tiene los mismos colores, así que restar las dos imágenes no sirve. Lo que ha funcionado:

1. Con la RAM que tiene la consola en ese cuadro, dibuja lo que enseñaría la placa. Es el mismo programa, así que sus tablas
   de fondos y sprites están ahí.
2. Aprende, a lo largo de la partida, qué color de la consola le toca a cada color de la placa.
3. Señala los trozos de 8x8 donde muchos píxeles no llevan el color que suele tocarles.
4. Para el parpadeo, busca lo que cambia en un cuadro y vuelve en el siguiente, y mira si la placa también lo hace. El foco
   del baile, por ejemplo, parpadea en la recreativa.

Falsos positivos habituales: retratos que la placa amplía, cargas y suelos tramados cuando la cámara se mueve un píxel.
Mira siempre la imagen, y a tamaño real: al reducirla, las tramas inventan colores.

Empezar una prueba en la segunda o tercera fase de una ronda deja restos de la anterior que en una partida seguida no salen.

## Lo mínimo antes de dar por buena una versión

1. Las 13 fases sin cuelgues, con y sin Mega CD, al menos 1.800 cuadros cada una y mirando que siga habiendo dibujos nuevos
   (`v_cuad`): un cuelgue al entrar en juego se escapa de una prueba corta.
2. Las casillas de fondo, en todas las fases.
3. Una partida completa hasta los créditos.
4. Mirar los vídeos. Los números no ven un color feo.
