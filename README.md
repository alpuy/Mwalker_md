# Moonwalker de recreativa para Mega Drive

Convierte la ROM de *Michael Jackson's Moonwalker* de recreativa (Sega System 18, juego `mwalk` de MAME) en una ROM de
Mega Drive de 4 MB. No es una imitación: el programa 68000 original se ejecuta tal cual, y solo se cambian las partes que
hablaban con los chips de la placa (fondos, sprites, colores, sonido y mandos).

**Aquí no hay nada del juego.** El repositorio lleva las herramientas, el motor y listas de números. La ROM la pones tú.

## Uso

Hace falta Python 3 con numpy (`pip install numpy`).

    python3 construye.py mwalk.zip moonwalker.md

Tarda menos de un minuto. Los intermedios quedan en `build/`.

## Mandos

| Mega Drive | Placa |
|---|---|
| Cruceta | palanca |
| A o B | ataque (mantenido: disparo cargado) |
| C | baile |
| START | echa la moneda y empieza o continúa |

El segundo mando entra con su START. La placa admite tres jugadores; aquí hay dos.

## Diferencias con la placa

- La Mega Drive enseña 64 colores de 512 a la vez: los de cada ronda se eligen en la conversión. El blanco y algunos
  tonos (camisa de Michael, retrato del marcador, focos) no son idénticos.
- Los fundidos de colores de los sprites no existen (por ejemplo, el GAME OVER no cambia de color).
- Los sprites que la placa amplía o reduce salen a su tamaño normal.
- El sonido usa 5 canales FM y 3 voces de muestras a 8,9 kHz; la placa tiene 12 FM y 8 voces.
- El juego va un 4,7 % más rápido (59,92 cuadros por segundo en lugar de 57,2); la música lleva su compás original.
- Con mucho movimiento pierde algún cuadro; se nota sobre todo en los fundidos entre fases de una misma ronda.
- Al cambiar de viñeta puede verse un cuadro suelto con algún tile a medias.

Probado en Genesis Plus GX. **No se ha probado en una consola real.**

Más detalle en [docs/arquitectura.md](docs/arquitectura.md).
