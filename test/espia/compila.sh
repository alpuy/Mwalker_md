#!/bin/sh
# compila.sh CARPETA: baja Genesis Plus GX, le pone el espia y deja CARPETA/genesis_plus_gx_libretro.so (apunta MWNUC a el)
set -e
A=$(cd "$(dirname "$0")" && pwd); D=${1:?carpeta de destino}
[ -d "$D" ] || git clone https://github.com/ekeeke/Genesis-Plus-GX "$D"
cd "$D"; git checkout -q 6f6d34f43e4bb691588361f99f0733b78424c698
git apply "$A/nucleo.patch"; cp "$A/espia.c" core/debug/
make -f Makefile.libretro HOOK_CPU=1 -j4
