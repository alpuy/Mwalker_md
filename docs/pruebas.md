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

## Lo mínimo antes de dar por buena una versión

1. Las 13 fases sin cuelgues, con y sin Mega CD.
2. Las casillas de fondo, en todas las fases.
3. Una partida completa hasta los créditos.
4. Mirar los vídeos. Los números no ven un color feo.
