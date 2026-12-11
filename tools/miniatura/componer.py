"""Miniatura para Newgrounds: fondo + frente (render.gd) con sombra + el título a pincel de la
portada (la misma letra y colores que tools/portada/titulo.py).

Uso:  python componer.py <carpeta con fondo.png y frente.png> <ancho|cuadrada> <salida.png>
ancho = 1920×1080; cuadrada = el centro, 1080×1080."""
import os
import sys
sys.dont_write_bytecode = True   # no dejar __pycache__ en tools/portada al importar titulo
import numpy as np
import cv2
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "portada"))
import titulo  # noqa: E402  (linea(), CONTORNO, GROSOR)

# (texto, color, centro, ancho, giro) en px de la imagen final, por formato
TITULO = {
    "ancho": [("EMBOQUE", (246, 239, 222), (960, 135), 1020, -2.5),
              ("DE A DOS", (253, 212, 64), (975, 300), 560, -2.0)],
    "cuadrada": [("EMBOQUE", (246, 239, 222), (540, 125), 940, -2.5),
                 ("DE A DOS", (253, 212, 64), (552, 280), 520, -2.0)],
}


def sombra(capa, offset=(7, 10), blur=7, fuerza=0.5):
    a = capa.split()[3]
    sh = Image.new("L", capa.size, 0)
    sh.paste(a, offset)
    sh = sh.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * fuerza))
    out = Image.new("RGBA", capa.size, (8, 10, 20, 0))
    out.putalpha(sh)
    return out


def capa_titulo(lineas, W, H):
    im = np.zeros((H, W, 4), np.float32)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * titulo.GROSOR + 1,) * 2)
    for i, (texto, color, centro, ancho, giro) in enumerate(lineas):
        rgb, a = titulo.linea(texto, color, centro, ancho, giro, W, H, 11 + i)
        borde = cv2.GaussianBlur(cv2.dilate(a, k), (0, 0), 1.2)
        cafe = np.broadcast_to(np.array(titulo.CONTORNO, np.float32) / 255, rgb.shape)
        for c, al in ((cafe, borde), (rgb, a)):
            base = im[..., 3]
            out_a = al + base * (1 - al)
            im[..., :3] = (c * al[..., None] + im[..., :3] * (base * (1 - al))[..., None]) / \
                np.maximum(out_a, 1e-4)[..., None]
            im[..., 3] = out_a
    return Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), "RGBA")


def main(carpeta, formato, salida):
    img = Image.open(os.path.join(carpeta, "fondo.png")).convert("RGBA")
    frente = Image.open(os.path.join(carpeta, "frente.png")).convert("RGBA")
    if formato == "cuadrada":
        x0 = (img.width - img.height) // 2
        caja = (x0, 0, x0 + img.height, img.height)
        img, frente = img.crop(caja), frente.crop(caja)
    img.alpha_composite(sombra(frente))
    img.alpha_composite(frente)
    t = capa_titulo(TITULO[formato], img.width, img.height)
    img.alpha_composite(sombra(t, (8, 12), 9, 0.6))
    img.alpha_composite(t)
    img.convert("RGB").save(salida, optimize=True)


if __name__ == "__main__":
    main(*sys.argv[1:4])
