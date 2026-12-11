"""Arte de la interfaz con la temática del juego.

- assets/ui/panel_cuerda.png: tabla de madera (foto CC0 de tablas gastadas) con un borde de cuerda
  trenzada como la del emboque y su sombra. Es una textura de 9 partes (StyleBoxTexture en
  scenes/ui/panel_cuerda.tres): margen MARGEN por lado, sombra de SOMBRA px fuera de la tabla
  (expand_margin). Bordes y centro se repiten sin costura (cuerda y madera con período CENTRO).
- assets/ui/banderines.png: guirnalda de banderines de fonda (rojo, blanco y azul) para la victoria.

Uso (desde la raíz del proyecto):  py -3.12 tools/ui/hacer_ui.py
Necesita Pillow, numpy y OpenCV. Lee la foto de assets/entorno/fotos/patio/."""
import math
import numpy as np
import cv2
from PIL import Image, ImageDraw

TAM = 384          # lado de la textura del panel
SOMBRA = 14        # px de sombra alrededor de la tabla (= expand_margin del StyleBox)
MARGEN = 42        # margen de las 9 partes (= texture_margin)
CENTRO = TAM - 2 * MARGEN   # 300: período de la madera y de los bordes
R_ESQ = MARGEN - SOMBRA - 15   # 13: radio de la cuerda en las esquinas
GROSOR = 5.5       # medio grosor de la cuerda
PASO = 12          # largo de una vuelta de la trenza (CENTRO / PASO entero)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def madera_tile():
    """Tablas gastadas, cafés y oscuras, repetibles con período CENTRO."""
    src = np.asarray(Image.open("assets/entorno/fotos/patio/textura_weathered_planks.jpg").convert("RGB"),
                     np.float32) / 255
    src = cv2.resize(src, (900, 900), interpolation=cv2.INTER_AREA)
    src = np.rot90(src)                                   # tablas acostadas, como un letrero
    ov = 50
    t = src[100:100 + CENTRO + ov, 100:100 + CENTRO + ov].copy()
    w = np.linspace(0, 1, ov, dtype=np.float32)
    t[:, :ov] = t[:, :ov] * w[None, :, None] + t[:, CENTRO:CENTRO + ov] * (1 - w[None, :, None])
    t = t[:, :CENTRO]
    t[:ov] = t[:ov] * w[:, None, None] + t[CENTRO:CENTRO + ov] * (1 - w[:, None, None])
    t = t[:CENTRO]
    l = t.mean(2, keepdims=True)
    l = (l - l.mean()) / (l.std() + 1e-6)
    base = np.array([0.30, 0.17, 0.09], np.float32)      # el café de los paneles de siempre
    return np.clip(base * (1 + 0.16 * l), 0, 1)


def camino(x, y):
    """Para cada pixel: distancia firmada a la línea de la cuerda (rectángulo redondeado) y
    largo de arco s, con cada tramo recto = CENTRO y cada esquina = 2 vueltas de trenza."""
    a, b = MARGEN, TAM - MARGEN
    qx, qy = np.clip(x, a, b), np.clip(y, a, b)
    dB = np.hypot(x - qx, y - qy)
    d = dB - R_ESQ
    s = np.zeros_like(x)
    esq = 2 * PASO
    tramo = CENTRO + esq
    top, rgt, bot, lft = y < a, x > b, y > b, x < a
    mid_x, mid_y = (x >= a) & (x <= b), (y >= a) & (y <= b)
    s = np.where(top & mid_x, x - a, s)
    s = np.where(rgt & mid_y, tramo + (y - a), s)
    s = np.where(bot & mid_x, 2 * tramo + (b - x), s)
    s = np.where(lft & mid_y, 3 * tramo + (b - y), s)
    # esquinas: ángulo de 0 a 1 en el sentido de avance
    ang = lambda cx, cy, a0: ((np.arctan2(y - cy, x - cx) - a0) % (2 * np.pi)) / (np.pi / 2)
    s = np.where(top & rgt, CENTRO + esq * ang(b, a, -np.pi / 2), s)
    s = np.where(bot & rgt, tramo + CENTRO + esq * ang(b, b, 0), s)
    s = np.where(bot & lft, 2 * tramo + CENTRO + esq * ang(a, b, np.pi / 2), s)
    s = np.where(top & lft, 3 * tramo + CENTRO + esq * ang(a, a, np.pi), s)
    return d, s


def panel():
    yy, xx = np.mgrid[0:TAM, 0:TAM].astype(np.float32) + 0.5
    # Tabla: rectángulo redondeado (esquina 14) entre SOMBRA y TAM - SOMBRA.
    def tabla(d, s):
        d.rounded_rectangle((SOMBRA * s, SOMBRA * s, (TAM - SOMBRA) * s - 1, (TAM - SOMBRA) * s - 1), 14 * s, fill=255)
    ss = 4
    im = Image.new("L", (TAM * ss, TAM * ss), 0)
    tabla(ImageDraw.Draw(im), ss)
    alfa = np.asarray(im.resize((TAM, TAM), Image.LANCZOS), np.float32) / 255

    m = madera_tile()
    idx = (np.arange(TAM) - MARGEN) % CENTRO
    img = m[idx][:, idx].copy()
    # Bisel: borde oscuro y luz arriba.
    borde = cv2.erode(alfa, np.ones((3, 3), np.uint8), iterations=2)
    img *= (0.55 + 0.45 * borde)[..., None]
    luz = np.clip(1 - np.abs(yy - (SOMBRA + 4)) / 3, 0, 1) * (borde > .5)
    img += luz[..., None] * 0.08

    d, s = camino(xx, yy)
    # Sombra de la cuerda sobre la madera (abajo a la derecha).
    ds, _ = camino(xx - 2, yy - 3)
    sombra_c = smooth((GROSOR + 3 - np.abs(ds)) / 4)
    img *= (1 - 0.45 * sombra_c)[..., None]
    # Cuerda: tubo con trenza en diagonal y contorno oscuro.
    t = np.clip(1 - (d / GROSOR) ** 2, 0, 1)
    tubo = np.sqrt(t)
    fase = 2 * np.pi * (s + d * 0.9) / PASO
    trenza = 0.5 + 0.5 * np.sin(fase)
    trenza = trenza ** 0.6
    cuerda = np.array([0.80, 0.72, 0.57], np.float32)
    c = cuerda * (0.45 + 0.55 * tubo)[..., None] * (0.7 + 0.3 * trenza)[..., None]
    c += (np.clip(-d / GROSOR, 0, 1) * tubo * 0.12)[..., None]       # brillo del lado de la luz
    cm = smooth((GROSOR + 0.6 - np.abs(d)) / 1.2)
    img = img * (1 - cm[..., None]) + c * cm[..., None]
    contorno = smooth((GROSOR + 1.4 - np.abs(d)) / 1.0) * (1 - cm)
    img *= (1 - 0.6 * contorno)[..., None]

    # Sombra de la tabla fuera de ella.
    sh = np.zeros((TAM, TAM), np.float32)
    M = np.float32([[1, 0, 0], [0, 1, 5]])
    sh = cv2.warpAffine(alfa, M, (TAM, TAM))
    sh = cv2.GaussianBlur(sh, (0, 0), 5) * 0.5
    a = np.maximum(alfa, sh * (1 - alfa))
    rgb = np.where(alfa[..., None] > 0, img, 0.04)
    rgb = rgb * alfa[..., None] / np.maximum(a, 1e-4)[..., None] + \
        np.array([0.04, 0.025, 0.015]) * (sh * (1 - alfa) / np.maximum(a, 1e-4))[..., None]
    out = np.dstack([np.clip(rgb, 0, 1), a])
    Image.fromarray((out * 255 + .5).astype(np.uint8)).save("assets/ui/panel_cuerda.png", optimize=True)


def banderines():
    W, H = 1920, 300
    ss = 2
    rng = np.random.default_rng(5)
    capa = Image.new("RGBA", (W * ss, H * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(capa)
    colores = [(196, 58, 48), (238, 231, 216), (44, 86, 160)]
    sombras = Image.new("L", (W * ss, H * ss), 0)
    ds = ImageDraw.Draw(sombras)
    for (y0, sag, paso, tam, fase) in ((-6, 80, 128, 64, 1), (18, 130, 118, 84, 0)):   # atrás, adelante
        cuerda = lambda x: y0 + sag * (1 - ((x - W / 2) / (W / 2 + 60)) ** 2)
        pts = [(x * ss, cuerda(x) * ss) for x in range(-20, W + 21, 8)]
        for i, x in enumerate(np.arange(paso / 2 - 20, W + 20, paso)):
            yb = cuerda(x)
            pend = (cuerda(x + 1) - cuerda(x - 1)) / 2
            ang = math.atan(pend) + rng.uniform(-.08, .08)
            ancho = tam * 0.82
            p1 = np.array([x - ancho / 2, yb + pend * (-ancho / 2)])
            p2 = np.array([x + ancho / 2, yb + pend * (ancho / 2)])
            tip = np.array([x + math.sin(ang) * tam * 0.2 + rng.uniform(-4, 4), yb + tam])
            col = colores[(i + fase) % 3]
            if fase == 1:                             # la de atrás, más chica y oscura
                col = tuple(int(c * .72) for c in col)
            poly = [tuple(p * ss) for p in (p1, p2, tip)]
            ds.polygon([(px + 4 * ss, py + 6 * ss) for px, py in poly], fill=110)
            d.polygon(poly, fill=col + (255,))
            # doblez de la tela: mitad derecha un poco más oscura
            mid = (p1 + p2) / 2
            d.polygon([tuple(mid * ss), tuple(p2 * ss), tuple(tip * ss)],
                      fill=tuple(int(c * .86) for c in col) + (255,))
            # pliegue arriba (donde se dobla sobre la cuerda)
            d.line([tuple(p1 * ss), tuple(p2 * ss)], fill=tuple(int(c * .7) for c in col) + (255,), width=4 * ss)
        d.line(pts, fill=(92, 72, 52, 255), width=3 * ss)
    capa = capa.resize((W, H), Image.LANCZOS)
    sombras = sombras.resize((W, H), Image.LANCZOS)
    arr = np.asarray(capa, np.float32) / 255
    sh = cv2.GaussianBlur(np.asarray(sombras, np.float32) / 255, (0, 0), 4)
    # textura de tela (ruido fino) solo en las banderitas
    tela = 1 + (rng.standard_normal((H, W)).astype(np.float32) * 0.035)
    tela = cv2.GaussianBlur(tela, (0, 0), .7)
    arr[..., :3] *= tela[..., None]
    a = arr[..., 3]
    a2 = np.maximum(a, sh * 0.5 * (1 - a))
    rgb = arr[..., :3] * (a / np.maximum(a2, 1e-4))[..., None]
    out = np.dstack([np.clip(rgb, 0, 1), a2])
    Image.fromarray((out * 255 + .5).astype(np.uint8)).save("assets/ui/banderines.png", optimize=True)


if __name__ == "__main__":
    panel()
    banderines()
    print("listo: assets/ui/panel_cuerda.png, assets/ui/banderines.png")
