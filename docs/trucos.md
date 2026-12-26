# Trucos

Cada uno con el problema que resolvió. Las cifras son de este juego, medidas en Genesis Plus GX.

## Presupuesto

A 60 imágenes por segundo hay unos **128.000 ciclos** de 68000 por refresco. Un paso del juego en la pelea final gasta unos
56.000 de lógica y 85.000 de motor: no cabe. De ahí sale casi todo lo que sigue.

## Tiempo

- **Dibujar en cuanto está listo.** Si el paso se pasa un poco del refresco, no esperes al siguiente para prepararlo: esa
  espera convertía un retraso de un 5 % en una imagen perdida entera.
- **Saltar dibujos, no pasos.** Cuando no llega, el juego sigue a su velocidad y se pierde una imagen. Con más de tres
  seguidas ya se frena.
- **30 fijos mejor que 40 irregulares.** Si los saltos se repiten, se dibuja uno de cada dos pasos hasta que sobre tiempo.
  Decide al *empezar* el paso si se va a dibujar, y no montes las listas del que no.
- **Nada de VRAM fuera del retrazado.** Si la interrupción entra tarde, no envía nada: se deja para la siguiente.
- **Sprites en cuadros alternos** solo funciona a 60. A 30 parpadea demasiado.

## Memoria

- `$FFxxxx.w` ahorra 4 ciclos y 2 octetos, pero **solo vale desde `$FFFF8000`**. Por debajo, `.w` apunta a la ROM y no
  avisa nadie.
- Las pantallas de fondo no se copian a RAM: son punteros a la ROM hasta que alguien escribe en ellas (entonces, copia en
  una de cuatro páginas libres).
- Los datos originales que ya no lee nadie (pantallas comprimidas) dejan huecos: ahí van muestras de sonido.

## Fondos

- Sube solo los tiles visibles y suéltalos con un contador de usos.
- Mover la cámara en vertical solo manda las filas que entran. Si la pantalla da la vuelta, conserva las que salen.
- Cuando el juego recoloca el mapa entero, compara antes de redibujar: casi siempre la imagen es la misma (ahorró 5 cuadros).
- Si una escena no cabe en VRAM, une tiles que casi no se distinguen.

### Cambiar de escena sin que se vea

- **No reutilices un tile que aún está en pantalla.** Al soltarlo va a una lista aparte y solo pasa a libre cuando la tabla
  de nombres nueva ya ha subido (`suelta` y `junta`). Si te quedas sin sitio, sube antes las tablas tal como estén (`tablas`).
- **Vacía la cola antes de un envío inmediato** (`vacia`). Si no, un tile encargado antes sube después y machaca al nuevo:
  una casilla suelta equivocada que no se corrige nunca.
- **El desplazamiento, lo primero del retrazado** cuando sube una tabla entera. Si se queda sin tiempo, medio cuadro sale con
  la posición vieja.
- **No dibujes una fila a medio escribir.** El juego la marca antes de escribirla; `v_escr` avisa de que sigue en ello.
- **Con la pantalla apagada, el bit de retrazado del VDP está siempre a 1.** Esperar a que baje cuelga la consola: usa el
  contador de líneas (`$C00008`, `$E0` o más es retrazado).
- **Un atajo en un efecto del juego puede dejar huecos.** El fundido circular dibuja puntos repetidos; saltarse la mitad
  perdía dos casillas. Compara el conjunto de casillas del atajo con el del original antes de darlo por bueno.

## Sprites

- Parte cada cuadro en la conversión, no en la consola, contando que cada sprite de más también cuesta: hay 80.
- Una versión del dibujo por combinación de colores. Si falta sitio, **comparte la paleta entera, nunca cuadro a cuadro**: si cada
  cuadro de animación toma prestados colores distintos, el personaje cambia de color al moverse.
- Antes de compartir colores, recorta relleno: cada dibujo se puede partir en más piezas con menos tiles vacíos. Empieza por
  los que menos salen, que son los que menos gastan de los 80 sprites. Aquí, un 4 % más de piezas ahorró unos 180 KB.
- Las tablas código -> tile tienen tramos que el juego nunca pide: ahí caben dibujos. Comprueba jugando que ninguna casilla los lee.
- Caché en VRAM por trozos de 8 tiles con el último cuadro en que se usó; una pista por dibujo evita buscar.
- La placa pinta encima el último sprite y la consola el primero: recorre la lista al revés.
- **Si sobran sprites, quita los justos y siempre los mismos.** Alternar toda la lista hace parpadear la pantalla entera por
  cinco piezas de más. Cuenta primero las que se verán (con las que asoman por un borde, de una en una: si se estima, lo
  quitado va y viene) y empieza por lo que menos se echa en falta: sombras, partículas repetidas.
- **Vigila los 320 píxeles por línea, no solo los 80 sprites.** Un marcador hecho con sprites puede llenar casi una línea entera
  y borrar a quien pase por ella. Recorta las letras vacías y esconde el rótulo prescindible mientras la línea no dé más de sí.
- **Antes de arreglar un parpadeo, mira la lista del juego original.** Parte es suyo: aquí, el personaje herido y los
  fantasmas salen un cuadro sí y otro no también en la placa.
- Lo que tiene que pasar por detrás de una pared: prioridad baja en el sprite, alta en esos tiles.
- **Más niveles de prioridad que los dos del VDP:** repite como sprites de 1x1, por delante del objeto, las casillas del fondo que lo
  tapan. Los tiles ya están en VRAM: basta copiar la palabra de la tabla de nombres. Ponle un tope para que no gasten la lista.
- **Para comprobar las capas, no compares colores.** Da a cada objeto una paleta propia en la placa de referencia y mira, píxel a
  píxel, si el dueño es el mismo en la consola. Vuelve a dibujar con todos delante para saber qué debería verse de cada uno.

- **Ancla la trama de las sombras al suelo.** Una sombra tramada sobre un suelo tramado cambia de tono con cada píxel que se
  mueve, y parece que parpadea. Desplázala un píxel cuando haga falta para que caiga siempre en los mismos puntos.
- **Un enemigo enorme puede ser un fondo.** Los fondos no gastan ni sprites ni puntos por línea. El cuerpo del jefe final
  (108×79 puntos) se dibuja en el plano A con los mismos tiles que ya usan sus sprites, y el plano se mueve con él. Hace falta:
  - **un plano libre**: aquí el A llevaba poco, y se funde con el B en la conversión;
  - **que las piezas del dibujo caigan en una misma cuadrícula de 8×8**, para que cada una sea un grupo de casillas;
  - **que en la pantalla solo haya uno**;
  - **las casillas con prioridad**: los sprites que van delante también la llevan, y los de detrás no;
  - **vaciar las filas que se salen**: el plano da la vuelta a los 256 puntos y asomarían por el otro lado;
  - **que casillas, desplazamiento y lista de sprites cambien en el mismo refresco**.

## Colores

- Agrupa por **momento** (juego, viñetas, mapa), no por juego entero: cada uno con sus cuatro líneas.
- **No adivines el momento por la pantalla que hay en el centro:** hay fases que se juegan encima de las viñetas. Busca una señal
  del propio juego (aquí, que el bucle de objetos llegue al final) y que tenga inercia para no ir y venir.
- Si el motor y las herramientas de medida comparten un criterio, comparten también su fallo: al corregirlo, vuelve a medir.
- Pesa cada color por los píxeles que se ven jugando, no por los que hay en la ROM.
- Fija las líneas de los personajes y deja a cada fase las de su fondo.
- Que cada color siga a una entrada de la paleta original: así los fundidos y los ciclos de color salen gratis.

## 68000

- `movep.l` escribe cuatro octetos alternos: ideal para la RAM del Z80 y para montar direcciones de DMA.
- Bucles desenrollados con `rept` en lo que se repite cientos de veces.
- La copia de un choque o de una lista rehecha a mano rinde más que cualquier microajuste, si da **el mismo resultado**:
  compáralo contra la original con miles de casos.
- Saca de los bucles calientes los casos raros.

## Sonido

- El 68000 lleva la partitura; el Z80 solo reparte escrituras al YM2612 y alimenta el DAC al ritmo del temporizador A
  (8.878 Hz). Así ningún tirón del 68000 se oye.
- Colas en RAM del Z80 con un índice por lado: basta parar el bus un momento por refresco.
- Tres voces a la vez en un solo DAC, sumadas en el Z80 con saturación.
- DPCM de 4 bits con tabla de pasos por bloque de 32 muestras: reduce casi a la mitad. Lo que más suena, sin comprimir.
- La música se lleva por tiempo real, no por cuadros: la placa va a 57,2 y la consola a 59,92.

## Construcción

- Un solo comando, sin compiladores: Python y un ensamblador propio.
- Comprueba al construir todo lo que tiene límite (tamaño del motor, RAM, tiles por escena) y párate con un mensaje.
- Guarda los símbolos: las pruebas leen variables por su nombre.

## Cuidado al aprovechar huecos de las tablas
Las tablas código -> casilla tienen tramos sin usar donde caben otros datos, pero hay que mirar los códigos de **los dos planos**: los fundidos entre
fases copian pantallas de un plano al otro. Hasta la v13 solo se miraba el propio, y al pasar de la fase 11 a la 12 el suelo salía a cuadritos rosas.

Además, durante el fundido siguen valiendo los colores de la fase que se va, y nunca los de las viñetas.
