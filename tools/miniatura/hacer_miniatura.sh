#!/usr/bin/env bash
# Rehace la miniatura del juego para Newgrounds (tools/miniatura/miniatura_ancho.png, 1920×1080, y
# miniatura_cuadrada.png, 1080×1080): Godot dibuja la escena con el arte del juego (render.gd: el
# patio al atardecer, repisas, fuego, sopaipillas, los dos jugadores con sus cuerdas y el emboque
# en el aire) y componer.py le pone sombras y el título a pincel de la portada (tools/portada/titulo.py).
#
# Uso (desde la raíz del proyecto):  GODOT=/ruta/a/godot tools/miniatura/hacer_miniatura.sh
# Necesita Python con Pillow, numpy y opencv. Sin --headless (tiene que dibujar).
set -e
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
PY="${PY:-python3}"
TMP=$(mktemp -d)
for f in ancho cuadrada; do
	mkdir -p "$TMP/$f"
	"$GODOT" --path . --resolution 1920x1080 --rendering-driver opengl3 --audio-driver Dummy \
		-s tools/miniatura/render.gd -- "$TMP/$f" "$f"
	"$PY" tools/miniatura/componer.py "$TMP/$f" "$f" "tools/miniatura/miniatura_$f.png"
	echo "listo: tools/miniatura/miniatura_$f.png"
done
rm -rf "$TMP"
