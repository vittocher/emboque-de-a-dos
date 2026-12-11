"""Cambia el título de la portada ("EMBOQUE / DE A DOS") por uno pintado con pincel.

Borra el título de la capa de adelante (la que extraer.py saca de la portada original) y lo
vuelve a escribir con la fuente Knewave (tools/portada/fuentes/, licencia OFL), con veta de
pincel y un poco inclinado, en los colores de la original (crema y amarillo). La sombra la pone
después componer.py, como al resto de lo de adelante.

Uso:  python titulo.py <adelante.png> <salida.png>"""
import os
import sys
import numpy as np
import cv2
from PIL import Image, ImageDraw, ImageFont

FUENTE = os.path.join(os.path.dirname(__file__), "fuentes", "Knewave-Regular.ttf")
CAJA_VIEJA = (380, 20, 1540, 365)     # donde está el título en la original (no hay nada más ahí)
# (texto, color, centro, ancho, giro en grados)
LINEAS = [("EMBOQUE", (246, 239, 222), (960, 140), 1000, -2.5),
          ("DE A DOS", (253, 212, 64), (970, 302), 540, -2.0)]
CONTORNO = (52, 28, 14)               # café oscuro, como los contornos de la interfaz
GROSOR = 6


def linea(texto, color, centro, ancho, giro, W, H, seed):
    f = ImageFont.truetype(FUENTE, 400)
    x0, y0, x1, y1 = f.getbbox(texto)
    capa = Image.new("L", (x1 - x0 + 80, y1 - y0 + 80), 0)
    ImageDraw.Draw(capa).text((40 - x0, 40 - y0), texto, font=f, fill=255)
    k = ancho / (x1 - x0)
    capa = capa.resize((int(capa.width * k), int(capa.height * k)), Image.LANCZOS)
    capa = capa.rotate(giro, resample=Image.BICUBIC, expand=True)
    lienzo = Image.new("L", (W, H), 0)
    lienzo.paste(capa, (centro[0] - capa.width // 2, centro[1] - capa.height // 2))
    a = np.asarray(lienzo, np.float32) / 255
    # Veta del pincel: rayas a lo largo del trazo (casi horizontales), más claras y oscuras.
    rng = np.random.default_rng(seed)
    n = rng.standard_normal((H, W)).astype(np.float32)
    n = cv2.GaussianBlur(n, (0, 0), sigmaX=45, sigmaY=1.6)
    n /= n.std() + 1e-6
    M = cv2.getRotationMatrix2D((W / 2, H / 2), giro, 1)
    n = cv2.warpAffine(n, M, (W, H), borderMode=cv2.BORDER_REFLECT)
    rgb = np.array(color, np.float32)[None, None, :] / 255 * (1 + 0.04 * n)[..., None]
    # Borde un poco más oscuro (pintura que se acumula en el borde del trazo).
    dentro = cv2.erode((a > .5).astype(np.uint8), np.ones((5, 5), np.uint8)).astype(np.float32)
    borde = cv2.GaussianBlur(dentro, (0, 0), 2)
    rgb *= (0.9 + 0.1 * borde)[..., None]
    return np.clip(rgb, 0, 1), a


def main(src, dst):
    im = np.asarray(Image.open(src).convert("RGBA"), np.float32) / 255
    H, W = im.shape[:2]
    x0, y0, x1, y1 = CAJA_VIEJA
    im[y0:y1, x0:x1] = 0
    capas = []
    for i, (texto, color, centro, ancho, giro) in enumerate(LINEAS):
        rgb, a = linea(texto, color, centro, ancho, giro, W, H, 11 + i)
        # Contorno café (pintura más oscura alrededor), para leerse sobre el cielo claro.
        k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * GROSOR + 1, 2 * GROSOR + 1))
        borde = cv2.GaussianBlur(cv2.dilate(a, k), (0, 0), 1.2)
        capas.append((np.broadcast_to(np.array(CONTORNO, np.float32) / 255, rgb.shape), borde))
        capas.append((rgb, a))
    for rgb, a in capas:
        base_a = im[..., 3]
        out_a = a + base_a * (1 - a)
        im[..., :3] = (rgb * a[..., None] + im[..., :3] * (base_a * (1 - a))[..., None]) / \
            np.maximum(out_a, 1e-4)[..., None]
        im[..., 3] = out_a
    Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)).save(dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
