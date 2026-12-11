#!/usr/bin/env bash
# Convierte el video del FINAL del juego a video/final.ogv. Uso: tools/convertir_final.sh mi_video.mp4 [calidad]
VIDEO_NAME=final exec "$(dirname "$0")/convertir_video.sh" "$@"
