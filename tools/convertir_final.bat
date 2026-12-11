@echo off
rem Convierte el video del FINAL del juego a video\final.ogv (arrastrar el video encima).
set "VIDEO_NAME=final"
call "%~dp0convertir_video.bat" %*
