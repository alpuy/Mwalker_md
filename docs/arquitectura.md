# Cómo está hecho

## Mapa de la ROM

| Direcciones | Contenido |
|---|---|
| `$000000-$07FFFF` | programa original descifrado y parcheado (cabecera nueva en `$0-$3FF`) |
| `$080000-$085FFF` | motor (`src/motor.s`, `src/sprites.s`, `src/sonido.s`, `src/megacd.s`) |
| `$086000-` | datos convertidos: tiles, tablas, pantallas, sprites, muestras y programa del sub-CPU |

El programa usa la RAM `$FFC000-$FFFFFF`, igual que en la placa. El motor usa `$FF0000-$FFBFFF`. Los operandos que
apuntaban al hardware (texto `$410000`, paleta `$840000`, puertos `$E400xx`...) se llevan a copias en RAM
(`construye.py`, `programa`), y las rutinas que dibujaban se sustituyen por ganchos `g_*` del motor (`parchea`).

## Fondos

La placa tiene 16 pantallas de 64x32 en RAM. Aquí cada una es un puntero: a una pantalla de la ROM, en bloques de 4x4
casillas, o a una de las cuatro que caben en RAM, que se crean al escribir en ellas. Hay diez *escenas* (`tools/convierte.py`):
las cinco rondas, título, retratos, dos pantallas sueltas y el paisaje del final. Cada una tiene sus tiles y sus tablas de
código original a tile. El motor sube a la VRAM solo los tiles visibles y los suelta con un contador de usos.

El texto del final ocupa ocho pantallas; cada una se escribe cuando va a entrar (`g_texpag`).

Cuando la cámara cruza un borde del mapa el juego recoloca las pantallas; si la imagen es la misma, `rebasa` evita
redibujar los dos planos, que costaba cinco cuadros.

Con Mega CD, los tiles que se sueltan no se reutilizan hasta que sube la tabla de nombres nueva (`R_DIF`, `suelta`, `junta`),
y la pantalla solo se enciende dentro del retrazado. En el ascensor de la fase 12 los dos planos van por separado (`R_ASC`) y
las paredes del plano B pierden la prioridad. Detalles en `trucos.md`.

## Ritmo

El 68000 da para unos 128.000 ciclos por refresco. Jugando, cada refresco es un paso del juego, se dibuje o no:

- Si la interrupción llega con el paso a medias, lo apunta (`v_pend`, hasta 3) y sale. `espera` (`$3086`) hace ese
  trabajo pendiente en cuanto el juego termina su paso, y no espera al refresco siguiente. Con más de 3 debidos sí va lento.
- `e_prep` decide si el paso se dibuja. Si se deben pasos se lo salta, pero nunca más de tres seguidos (`v_sal`).
- Si eso se repite (`R_APR`), entra el modo de escena cargada (`R_MODO`): se dibuja un paso de cada dos, 30 por segundo.
  Se sale cuando sobra tiempo un rato; el tiempo libre lo mide `espera` (`R_OCI`, umbral `NOCI`).
- Si un paso se va a dibujar o no se decide al empezarlo (`R_SIN`, en `espera`): `g_dib`, `g_vuelca` y `g_listas` no
  montan la lista del que no se dibuja. Los destellos y las
  sombras no se alternan: a 30 dibujos por segundo parpadearían demasiado.
- Un paso de más de 8 refrescos es la carga de un trozo de mapa: contadores y fondo siguen desde la interrupción.
- Algunas rutinas del juego esperan por su cuenta (`tst.w $E02C` / `beq`): `vint` las reconoce por la instrucción
  interrumpida.

La VRAM solo se escribe si la interrupción entra a tiempo (`.tarde`): fuera del retrazado es muy lenta. Los últimos huecos
de la cola de envíos se reservan para filas, columnas y tablas de fondo.

Al moverse el fondo en vertical solo se mandan las filas que entran. Si la misma pantalla da la vuelta, las que salen se
conservan (`R_GUA`) por si vuelven, y un salto de 256 líneas solo cambia el origen (`v_fila`). La fase 12 vive de esto.

Las direcciones de RAM por debajo de `$FFFF8000` (`R_SIN`, `R_ULT`, `R_GUA`...) no admiten `.w`: caerían en la ROM.

Para medir fluidez hay que contar imágenes repetidas en pantalla. `v_cuad` cuenta cuadros preparados y no sirve: un
cuadro preparado con la lista vieja también suma. La velocidad del juego se mide aparte: pasos por segundo (veces que pasa por
`$b38`).

Rutinas del juego rehechas por velocidad, con el mismo resultado: `g_dib` (`$26DA`), `g_choque` (`$3B06`), `g_esc1` y `g_esc2`
(golpes), `g_zona` (`$1B1C2`), `g_den` (`$1B4AC`), `g_objetos` y `g_listas`.

## Sprites y colores

Los 1.855 cuadros se parten en sprites de Mega Drive en la conversión, con una versión por cada combinación de colores.
Las líneas 0 y 1 son de la ronda. En la 2 y la 3 el reparto de casillas es común (así los dibujos sirven para todas las
rondas), pero cada ronda pone en ellas sus colores. Hay seis juegos de 60 colores por ronda: uno por cada fase
(solo cambian las líneas 0 y 1), viñetas, mapa y paso de las viñetas al juego; `momento` mira qué pantalla hay en el
centro y elige; si `$FFFFE12C` (índice del bucle de objetos) llega a 70 durante 12 cuadros seguidos (`R_JUG`), se está jugando
aunque el suelo sean viñetas, y de ahí solo se vuelve al paso con `$FFFFED42` bit 1. Los pesos salen de lo que se ve jugando: `datos/pesos.txt` para las líneas comunes y
`datos/pesos_fase.txt` para las de la ronda. Cada color de fondo sigue a una entrada de la paleta original,
así que los fundidos y ciclos de los fondos funcionan.

Una escena no puede pasar de 4.544 tiles (`R_RAN`): si pasa, `cabe` une los que casi no se distinguen.

En la placa el último sprite de la lista tapa a los demás; en la consola, el primero: el motor recorre la lista al revés.
Los de prioridad 0 (puertas y quien sale por ellas) van en huecos del fondo; en la cueva
las paredes del plano B (`datos/paredes.txt`) llevan prioridad y los tapan. En la ronda 3 lo hacen los marcos de las puertas
(`QUICIO`) y en la fase 10 los ataúdes del plano A.
A los de prioridad 0 y 1 los tapa además el plano A: `mascara` repite sus casillas como sprites de 1x1 por delante del objeto. Solo
usa los sprites que sobran (`v_masc`; sin Mega CD, hasta 48), para no quitar a nadie.

Si no caben los 80 sprites, sin Mega CD el motor alterna en cuadros pares e impares los destellos y, si no basta, lo demás
salvo Michael y el marcador (`v_apur`). Con Mega CD, `elige` cuenta las piezas que se verán y quita solo las que sobran:
primero sombras, el foco del baile y una de cada dos llamas en fila, siempre las mismas; después, por turno, lo pequeño.

La placa lleva además un VDP como el de la Mega Drive, que solo usa sprites: niños cautivos, sus anillos y el HELP! (14
cuadros, `$6BC7C`). `g_svdp` los apunta y `sat_vdp` los pone detrás de los demás y por delante de los
dos fondos: el juego escribe 6 en el registro de mezcla (`$E42001`).

Si los dibujos pasan de `MAXSPR`, primero las paletas que se ven casi igual que otra usan la suya en todos sus cuadros, y
luego se eligen troceados con más piezas y menos relleno (`CP` en `tools/cuadros.py`). Parte de los dibujos va en huecos: tramos
sin usar de las tablas de fondo y saltos de 128 KB (`Datos.hue`). El reparto de colores prueba `MWINT` comienzos (320).

El marcador son sprites. `sat_textos` quita las columnas vacías de cada grupo de letras y, con Mega CD, `marcador` (`sprites.s`)
esconde CREDIT, INSERT COIN y PUSH START mientras las líneas 200-207 pasen de 320 píxeles, y 60 cuadros más.

**El jefe final en el plano A** (solo con Mega CD). En el combate de la fase 13 (registros de los planos `$7FFD6C5B`), el plano A solo
lleva la plataforma y las luces del cañón, y todos los objetos van por delante de los dos planos. `convierte.py` funde lo del A con
el B en dos pantallas propias (`pag_jn6`, `pag_jnb`), con tiles compuestos donde los dos se mezclan. `jefe` (`megacd.s`) las pone,
vacía el A y espera a que lo esté (`R_JEF` = `JEF_SI`). Desde ahí, `al_plano` (`sprites.s`, en el sub-CPU) convierte el cuadro 638
en 16×11 casillas (`wJEC`) con su posición y una huella, y `cd_sat` las sube con la lista de sprites solo si la huella cambia. El
bit 3 de `wMAR` avisa al sub-CPU, que se ahorra `tapa`. Las patas y la cabina (cuadro 639) siguen siendo sprites.

## Código y datos del programa

Los datos del programa van entre dos marcas `FEDC9801` y todo lo demás es código cifrado. De ahí sale `datos/codigo.txt`.

## Sonido

El secuenciador del Z80 original está rehecho en 68000 y lee las secuencias originales. El Z80 de la consola solo reparte
escrituras al YM2612 y suma tres voces en el DAC, al ritmo del temporizador A. Cada voz tiene su anillo en la RAM del Z80
(`$A01000`, `$A01500`, `$A01600`), con las muestras colocadas para que el 68000 las escriba con `movep.l`. Las muestras van en DPCM de 4 bits,
salvo las que más suenan (`CRUDAS` en `tools/sonido.py`), que van sin comprimir para ahorrar tiempo.

## Tablas de uso

`datos/usos.txt` apunta qué códigos de fondo y qué cuadros con qué paleta pide el juego: solo se convierte eso. Si
faltara algo, se vería un hueco en el fondo o un sprite con colores de otro. Se amplía jugando con las pruebas.
`datos/pesos.txt` y `datos/pesos_fase.txt` tienen los píxeles medidos de cada color en cada escena y momento.

## Más documentos

- [Guía para otros ports](guia_ports.md)
- [Trucos](trucos.md)
- [Mega CD como coprocesador](megacd.md)
- [Direcciones de la placa y del programa](placa.md)
- [Pruebas](pruebas.md)
