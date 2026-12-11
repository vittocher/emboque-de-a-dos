"""Genera los fondos y piezas de cada ambiente (assets/entorno/<ambiente>/) a partir de las fotos CC0
de assets/entorno/fotos/ (fuentes y licencias en su FUENTES.md).

Uso (desde la raíz del proyecto; Python con numpy, opencv-python y Pillow):
    python tools/ambientes/hacer_ambientes.py [ambientes...] [--capas]
Sin ambientes, los hace todos (estantes, patio, calle, bodega). Con --capas guarda también las capas
sueltas (fondo_lejano, medio_*, frente_*, soporte_*, decor_*), que el juego no usa: fondo.png ya las trae
compuestas. Sirven para armar fondos por capas o decorar un nivel a mano.
Colores y reglas: documento "Emboque de a Dos: diseño de ambientes" y assets/entorno/AMBIENTES.md.
Después de correrlo, abrir Godot (o --headless --import) para reimportar."""
import os, sys, math
import numpy as np, cv2
from PIL import Image, ImageDraw

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
FOT = os.path.join(RAIZ, "assets", "entorno", "fotos")
OUT = os.path.join(RAIZ, "assets", "entorno")
CAPAS = "--capas" in sys.argv
ONLY = [a for a in sys.argv[1:] if not a.startswith("--")]
CAPA = ("fondo_lejano", "medio_", "frente_", "soporte_", "decor_")
_guardadas = {}
RNG = np.random.default_rng(7)
W, H = 1920, 1080
LOG = []

# ---------------------------------------------------------------- utilidades
def load(rel):
    return np.asarray(Image.open(os.path.join(FOT, rel)).convert("RGB")).astype(np.float32) / 255

def save(amb, name, img, alpha=None):
    d = os.path.join(OUT, amb); os.makedirs(d, exist_ok=True)
    a = np.clip(img, 0, 1)
    if alpha is not None:
        a = np.dstack([a, np.clip(alpha, 0, 1)])
    a8 = (a * 255 + 0.5).astype(np.uint8)
    _guardadas[(amb, name)] = a8
    if name.startswith(CAPA) and not CAPAS:
        return
    Image.fromarray(a8).save(os.path.join(d, name + ".png"), optimize=True)

def hx(h):
    h = h.lstrip("#"); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255

def lab(img): return cv2.cvtColor(np.ascontiguousarray(img, np.float32), cv2.COLOR_RGB2Lab)
def rgb(l): return np.clip(cv2.cvtColor(np.ascontiguousarray(l, np.float32), cv2.COLOR_Lab2RGB), 0, 1)
def hexlab(h): return lab(hx(h)[None, None, :])[0, 0]

def grade(img, target, Lstd=None, k=0.3, mask=None, Lmax=None, Lmin=None):
    """Lleva el color medio (Lab) de img (o de la zona mask) al de target, escala la
    variación de L a Lstd y la de color a k. Lmax/Lmin comprimen suave los extremos."""
    L = lab(img)
    w = np.ones(img.shape[:2], np.float32) if mask is None else mask
    ws = w.sum() + 1e-6
    m = (L * w[..., None]).sum((0, 1)) / ws
    sL = math.sqrt(float(((L[..., 0] - m[0]) ** 2 * w).sum() / ws)) + 1e-6
    t = hexlab(target)
    o = L.copy()
    o[..., 0] = t[0] + (L[..., 0] - m[0]) * ((Lstd / sL) if Lstd else 1)
    o[..., 1:] = t[1:] + (L[..., 1:] - m[1:]) * k
    if Lmax is not None:
        x = o[..., 0]; s = Lmax - 6
        o[..., 0] = np.where(x > s, s + 6 * np.tanh((x - s) / 6), x)
    if Lmin is not None:
        x = o[..., 0]; s = Lmin + 6
        o[..., 0] = np.where(x < s, s - 6 * np.tanh((s - x) / 6), x)
    return rgb(o)

def flatten(img, sigma=180, keep=0.25):
    """Quita la iluminación de gran escala de una foto (deja keep de ella)."""
    L = lab(img); lo = blur(L[..., 0], sigma); L[..., 0] = L[..., 0] - lo * (1 - keep) + lo.mean() * (1 - keep)
    return rgb(L)

def blend_masks(parts):
    """parts: [(img, mask)] → mezcla normalizada."""
    num = sum(i * m[..., None] for i, m in parts); den = sum(m for _, m in parts)[..., None] + 1e-6
    return num / den

def blur(img, s):
    return img if s <= 0 else cv2.GaussianBlur(img, (0, 0), s)

def blur_rgba(rgbimg, a, s):
    if s <= 0: return rgbimg, a
    pa = blur(rgbimg * a[..., None], s); aa = blur(a, s)
    return np.where(aa[..., None] > 1e-4, pa / np.maximum(aa[..., None], 1e-4), rgbimg), aa

def resize(img, w, h):
    inter = cv2.INTER_AREA if w < img.shape[1] else cv2.INTER_CUBIC
    return np.clip(cv2.resize(img, (int(w), int(h)), interpolation=inter), 0, 1)

def seamless_h(img, ov):
    """Repetible a lo ancho: mezcla el final con el comienzo (el ancho baja en ov)."""
    w = img.shape[1]; t = np.linspace(0, 1, ov, dtype=np.float32)
    t = t.reshape((1, ov) + (1,) * (img.ndim - 2))
    o = img[:, : w - ov].copy()
    o[:, :ov] = img[:, :ov] * t + img[:, w - ov:] * (1 - t)
    return o

def seamless_v(img, ov):
    return np.swapaxes(seamless_h(np.swapaxes(img, 0, 1), ov), 0, 1)

def tile_to(tex, w, h, scale=1.0):
    t = resize(tex, tex.shape[1] * scale, tex.shape[0] * scale)
    reps = (int(math.ceil(h / t.shape[0])), int(math.ceil(w / t.shape[1]))) + (1,) * (t.ndim - 2)
    return np.tile(t, reps)[:h, :w]

def noise(w, h, cell, amp=1.0, seed=None):
    r = np.random.default_rng(seed) if seed is not None else RNG
    n = r.standard_normal((max(2, h // cell + 2), max(2, w // cell + 2))).astype(np.float32)
    return cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC) * amp

def pmask(w, h, fn, ss=4):
    im = Image.new("L", (w * ss, h * ss), 0); fn(ImageDraw.Draw(im), ss)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255

def over(base, img, a, x=0, y=0):
    """Pega img (con alfa a) sobre base en (x, y); recorta lo que sale."""
    H0, W0 = base.shape[:2]; h, w = img.shape[:2]
    x0, y0 = max(0, x), max(0, y); x1, y1 = min(W0, x + w), min(H0, y + h)
    if x1 <= x0 or y1 <= y0: return base
    s = img[y0 - y:y1 - y, x0 - x:x1 - x]; sa = a[y0 - y:y1 - y, x0 - x:x1 - x, None]
    base[y0:y1, x0:x1] = base[y0:y1, x0:x1] * (1 - sa) + s * sa
    return base

def solid(h, size): return np.broadcast_to(hx(h), (size[1], size[0], 3)).copy()

def luma(c): return c[..., 0] * .299 + c[..., 1] * .587 + c[..., 2] * .114

# El fondo pasa por fondo.gdshader (background.tscn): contraste 0,6, saturación 0,75,
# brillo 1, viñeta 0,3 desde 0,45. Los colores del documento son DESPUÉS del shader.
SH = dict(contrast=0.6, sat=0.75, vig=0.3, start=0.45)

def shader_fwd(P):
    c = blur(P, .7); m = P.mean((0, 1))
    c = m + (c - m) * SH["contrast"]; l = luma(c)[..., None]; c = l + (c - l) * SH["sat"]
    yy, xx = np.mgrid[0:P.shape[0], 0:P.shape[1]]
    d = np.hypot((xx / P.shape[1] - .5), (yy / P.shape[0] - .5) * .75) * 2
    sm = np.clip((d - SH["start"]) / (1.2 - SH["start"]), 0, 1); sm = sm * sm * (3 - 2 * sm)
    return np.clip(c * (1 - SH["vig"] * sm)[..., None], 0, 1)

def shader_inv(F):
    l = luma(F)[..., None]; c = l + (F - l) / SH["sat"]
    m = c.mean((0, 1)); return np.clip(m + (c - m) / SH["contrast"], 0, 1)

def report(tag, F):
    """L en la zona de juego (sin el 8 % de los bordes) y saturación HSV media."""
    L = lab(F)[..., 0]; h, w = L.shape; z = L[int(h * .08):int(h * .92), int(w * .08):int(w * .92)]
    hsv = cv2.cvtColor(np.ascontiguousarray(F, np.float32), cv2.COLOR_RGB2HSV)[..., 1]
    p = np.percentile(z, [2, 50, 98])
    LOG.append(f"{tag:28s} L zona de juego p2={p[0]:5.1f} med={p[1]:5.1f} p98={p[2]:5.1f} | sat media {hsv.mean()*100:4.1f}% p95 {np.percentile(hsv,95)*100:4.1f}%")

def piece_stats(tag, img, a, rows):
    L = lab(img)[..., 0]; sel = L[rows[0]:rows[1]][a[rows[0]:rows[1]] > .9]
    LOG.append(f"{tag:28s} L filas {rows}: med={np.median(sel):5.1f}")

def cyl(w, light=0.35, dark=0.45):
    """Sombreado de cilindro a lo ancho: luz arriba a la izquierda."""
    x = np.linspace(-1, 1, w, dtype=np.float32)
    return 1 + light * np.clip(np.cos((x + .45) * 1.6), 0, 1) ** 2 - dark * np.clip(x, 0, 1) ** 1.6

def wrap_blades(w, y0, n, lmin, lmax, wid, seed):
    """Polígonos de briznas que cuelgan desde y0, repetibles a lo ancho (x módulo w)."""
    r = np.random.default_rng(seed); out = []
    for i in range(n):
        x = (i + r.uniform(-.3, .3)) * w / n; L = r.uniform(lmin, lmax); ww = wid * r.uniform(.7, 1.3)
        tip = x + r.uniform(-ww, ww)
        for dx in (-w, 0, w): out.append(([(x - ww / 2 + dx, y0), (x + ww / 2 + dx, y0), (tip + dx, y0 + L)], r.uniform(0, 1)))
    return out

# ---------------------------------------------------------------- ESTANTES
def estantes():
    A = "estantes"
    # Capa lejana: pared pintada real (rodillo), fría, con luz de ventana arriba a la izquierda.
    wall = tile_to(load("estantes/textura_painted_plaster_wall.jpg"), W, H, 0.7)
    wall = grade(wall, "#5F7A80", Lstd=1.8, k=0.4)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # Luz de ventana: paralelogramo inclinado (la luz baja hacia la derecha), con la cruz del marco.
    def win(d, s):
        for (x0, y0) in ((150, -60), (420, 10)):
            d.polygon([((x0) * s, (y0) * s), ((x0 + 230) * s, (y0 + 70) * s), ((x0 + 300) * s, (y0 + 460) * s), ((x0 + 70) * s, (y0 + 390) * s)], fill=255)
    lw = blur(pmask(W, H, win, 2), 38)
    glow = np.exp(-(((xx - 380) / 900) ** 2 + ((yy - 150) / 620) ** 2))
    light = np.clip(lw * .85 + glow * .55, 0, 1)
    L = lab(wall); t1, t2 = hexlab("#5F7A80"), hexlab("#7D9496")
    L[..., 0] += light * (t2[0] - t1[0]) - (1 - glow) * 3
    L[..., 1:] += light[..., None] * (t2[1:] - t1[1:])
    lejana = rgb(L)
    save(A, "fondo_lejano", shader_inv(lejana)); report("estantes fondo_lejano", shader_fwd(shader_inv(lejana)))

    # Capa media: repisa con libros, aclarada hacia la pared (L ~36-44), sin canto claro.
    def books(rel, box, hh):
        src = load(rel); x0, y0, x1, y1 = box; c = src[y0:y1, x0:x1]
        return resize(c, c.shape[1] * hh / c.shape[0], hh)
    bA = books("estantes/media_libros_de_frente.jpg", (30, 330, 1240, 1080), 112)
    bB = books("estantes/media_libros_de_frente.jpg", (1240, 330, 2490, 1080), 112)
    bC = books("estantes/media_librero.jpg", (150, 420, 2400, 1185), 118)
    def shelf_strip(groups, gaps, seed):
        h = 160; wtot = sum(g.shape[1] for g in groups) + sum(gaps)
        img = np.zeros((h, wtot, 3), np.float32); a = np.zeros((h, wtot), np.float32); x = 0
        for g, gap in zip(groups, gaps):
            gh = g.shape[0]; img[146 - gh:146, x:x + g.shape[1]] = g; a[146 - gh:146, x:x + g.shape[1]] = 1; x += g.shape[1] + gap
        img = seamless_h(img, 40); a = seamless_h(a, 40)
        img = resize(img, 960, 160); a = resize(a, 960, 160)
        img = grade(img, "#51666B", Lstd=5, k=0.2, mask=a, Lmax=54)
        # Tabla de la repisa: oscura y apagada, sin canto claro (si no, parece plataforma).
        board = solid("#4A5E63", (960, 12)) * (1 + noise(960, 12, 30, .03, seed)[..., None])
        img[148:160] = board; a[146:160] = 1; img[146:148] = img[146:148] * .5 + hx("#4A5E63") * .5
        return blur_rgba(img, a, 1.2)
    m1 = shelf_strip([bA, bC[:, :300], bB, bC[:, 300:]], [70, 110, 60, 140], 1)
    m2 = shelf_strip([bC[:, ::-1][:, :420], bB[:, ::-1], bA[:, 200:]], [130, 90, 120], 2)
    save(A, "medio_repisa_libros_1", *m1); save(A, "medio_repisa_libros_2", *m2)

    # Soporte: escuadra de metal bajo la repisa.
    def esc(d, s):
        d.polygon([(4 * s, 4 * s), (116 * s, 4 * s), (116 * s, 20 * s), (24 * s, 20 * s), (24 * s, 116 * s), (4 * s, 116 * s)], fill=255)
        d.line([(24 * s, 100 * s), (100 * s, 20 * s)], fill=255, width=12 * s)
    ea = pmask(120, 120, esc); ei = solid("#465559", (120, 120)) * (1 + noise(120, 120, 8, .05)[..., None])
    ei[:, :10] *= 1.25; ei[:12] *= 1.2
    save(A, "soporte_escuadra", *blur_rgba(ei, ea, 1.0))

    # Decorado: un marco y la ventana (para La ventana), apagados hacia la pared.
    src = load("estantes/ref_pared_cuadros.jpg")
    fr = grade(src[269:655, 396:876], "#55696C", Lstd=9, k=.35, Lmax=62)
    fr = resize(fr, 360, 360 * fr.shape[0] / fr.shape[1])
    fa = pmask(fr.shape[1], fr.shape[0], lambda d, s: d.rectangle((2 * s, 2 * s, (fr.shape[1] - 2) * s, (fr.shape[0] - 2) * s), fill=255))
    save(A, "decor_marco", *blur_rgba(fr, fa, .6))
    src = load("estantes/ref_ventana_cortina.jpg")
    wi = grade(src[70:1080, 0:1620], "#6E878A", Lstd=10, k=.45, Lmax=72)
    wi = resize(wi, 600, 600 * wi.shape[0] / wi.shape[1])
    wa = np.ones(wi.shape[:2], np.float32); wa[:, :8] = np.linspace(0, 1, 8); wa[:, -8:] = np.linspace(1, 0, 8)
    save(A, "decor_ventana", *blur_rgba(wi, wa, .7))

    # Frente: borde de una cortina, casi silueta y desenfocada (va pegada al borde izquierdo).
    cu = src[70:1080, 1290:1590]
    cu = grade(cu, "#2F3433", Lstd=4, k=.25)
    cu = resize(cu, 300, 1080)
    ca = np.clip(1.25 - np.linspace(0, 1, 300) ** 1.5 * 1.3, 0, 1)[None, :] * np.ones((1080, 1))
    ca *= np.clip(1 + noise(300, 1080, 60, .12)[..., ], 0, 1)
    cu, ca = blur_rgba(cu, ca.astype(np.float32), 5)
    save(A, "frente_cortina", cu, ca)

    # Fondo completo: pared + dos repisas + marco + cortina.
    F = lejana.copy()
    es, esa = load_rgba(OUT, A, "soporte_escuadra")
    for (img, a), (x, y, w) in ((m1, (120, 330, 860)), (m2, (1060, 640, 900))):
        a2 = a[:, :w].copy(); a2[:, :4] *= np.linspace(0, 1, 4); a2[:, -4:] *= np.linspace(1, 0, 4)
        over(F, img[:, :w], a2, x, y)
        for ex in (x + 70, x + w - 190): over(F, es, esa, ex, y + 158)
    over(F, fr, fa, 1330, 150)
    over(F, cu, ca, -130, 0)
    save(A, "fondo", shader_inv(F)); report("estantes fondo", shader_fwd(shader_inv(F)))

def load_rgba(out, amb, name):
    im = np.asarray(Image.fromarray(_guardadas[(amb, name)]).convert("RGBA")).astype(np.float32) / 255
    return im[..., :3], im[..., 3]

# ---------------------------------------------------------------- PATIO
PAT = {
    "dia": dict(cielo="#B4BB98", follaje="#77886A", lejos="#5D7056", cerco="#7A6E61", frente="#26301F", ropa="#CFC8B6"),
    "atardecer": dict(cielo="#B98F8D", follaje="#94747C", lejos="#6F5A5C", cerco="#7A6462", frente="#2C2224", ropa="#C9A9A2"),
    "noche": dict(cielo="#3A4B55", follaje="#2E3F46", lejos="#223238", cerco="#3A3E3C", frente="#0C1416", ropa="#66767C"),
}

def patio():
    A = "patio"
    src = load("patio/lejana_seto_cielo_nublado.jpg")
    L0 = lab(src); yy, xx = np.mgrid[0:H, 0:W]
    # Quitar el techo del edificio que asoma sobre el seto (sin objetos reconocibles al centro).
    roof = ((L0[..., 1] > 4) & (L0[..., 0] < 60) & (yy > 400) & (yy < 535) & (xx > 680) & (xx < 1470)).astype(np.uint8)
    roof = cv2.dilate(roof, np.ones((15, 15), np.uint8))
    s8 = (src * 255).astype(np.uint8); s8 = cv2.inpaint(s8, roof, 12, cv2.INPAINT_TELEA)
    src = s8.astype(np.float32) / 255; L0 = lab(src)
    chroma = np.hypot(L0[..., 1], L0[..., 2])
    sky = blur(((L0[..., 0] > 60) & (chroma < 18) & (yy < 760)).astype(np.float32), 4)
    ground = np.clip((yy - 800) / 60, 0, 1).astype(np.float32)
    hedge = np.clip(1 - sky - ground, 0, 1)

    def lejana_for(p):
        parts = [(grade(src, p["cielo"], Lstd=3, k=.25, mask=sky), sky),
                 (grade(src, p["follaje"], Lstd=6, k=.3, mask=hedge * (1 - ground)), hedge),
                 (grade(src, p["lejos"], Lstd=4, k=.3, mask=ground), ground)]
        return blur(blend_masks(parts), 1.1)

    # Capa media: cerco de tablas, pandereta y ligustrina (tramos de 960 x 320, celdas de 160).
    pl = load("patio/textura_weathered_planks.jpg")
    def cerco(p, seed):
        t = resize(pl, 1100, 1100)[:320, :]                       # tablas verticales
        r = np.random.default_rng(seed)
        tops = []
        def m(d, s):
            x = 0
            while x < 1100:
                w = r.integers(54, 70); top = r.integers(10, 40)
                d.polygon([(x * s, (top + 16) * s), ((x + w / 2) * s, top * s), ((x + w - 4) * s, (top + 16) * s), ((x + w - 4) * s, 320 * s), (x * s, 320 * s)], fill=255)
                x += w
        a = pmask(1100, 320, m, 2)
        img = grade(t, p["cerco"], Lstd=5, k=.25, mask=a, Lmax=58)
        img = seamless_h(img, 140); a = seamless_h(a, 140)
        img = resize(img, 960, 320); a = resize(a, 960, 320)
        img *= (0.9 + 0.1 * np.linspace(1, 0, 320))[:, None, None]
        return blur_rgba(img, a, .8)
    bw = load("patio/textura_concrete_block_wall.jpg")
    def pandereta(p):
        t = resize(bw, 1100, 1100)[300:620]
        img = grade(t, p["cerco"], Lstd=4, k=.15, Lmax=58)
        img = seamless_h(img, 140); img = resize(img, 960, 320)
        img[:18] = grade(img[:18], p["cerco"], Lstd=3, k=.15) * 1.08        # remate
        img[18:24] *= .8
        a = np.ones((320, 960), np.float32)
        return blur_rgba(img, a, .8)
    def ligustrina(p):
        band = src[470:830, :]
        bl = lab(band); a = 1 - blur(((bl[..., 0] > 60) & (np.hypot(bl[..., 1], bl[..., 2]) < 18)).astype(np.float32), 3)
        img = grade(band, p["lejos"], Lstd=5, k=.3, mask=a)
        img = seamless_h(img, 200); a = seamless_h(a, 200)
        img = resize(img, 960 * 2, 360); a = resize(a, 960 * 2, 360)
        img = resize(img[:, :960 * 2], 960, 320); a = resize(a[:, :960 * 2], 960, 320)
        a[-30:] = 1
        a *= np.clip((np.arange(320, dtype=np.float32) - 20) / 90, 0, 1)[:, None] ** 1.5   # borde de arriba suave
        return blur_rgba(img, a, .9)

    # Frente: hojas grandes desenfocadas para las esquinas de abajo (silueta oscura).
    tr = load("patio/lejana_arbol_cielo_blanco.jpg")
    def hojas(p):
        c = tr[150:825, 0:900]; cl = lab(c)
        a = 1 - np.clip((cl[..., 0] - 70) / 12, 0, 1)
        c = grade(c, p["frente"], Lstd=4, k=.3, mask=a)
        c = resize(c, 800, 600); a = resize(a, 800, 600)
        y2, x2 = np.mgrid[0:600, 0:800]
        corner = np.clip(1.25 - np.hypot(x2 / 800, (600 - y2) / 600) * 1.05, 0, 1)
        c = c[::-1]; a = a[::-1] * corner                                   # que crezcan desde abajo
        return blur_rgba(c, a.astype(np.float32), 5)

    # Ropa tendida (decorado propio del ambiente): prendas con la textura de la pandereta como trama.
    ROPA_DER = ((40, 110, 150, "ropa"), (190, 80, 120, "#A49A8E"), (310, 150, 175, "ropa"), (490, 80, 130, "#98A096"))
    ROPA_IZQ = ((30, 190, 200, "ropa"), (250, 90, 110, "#9AA2A0"), (370, 70, 140, "#A9A094"), (460, 100, 120, "ropa"))
    def ropa(p, h=560, prendas=ROPA_DER, seed=13):
        w = 600; img = np.zeros((h, w, 3), np.float32); a = np.zeros((h, w), np.float32)
        cord = lambda x: 30 + 26 * (1 - ((x - w / 2) / (w / 2)) ** 2)
        # Postes del tendedero (el cordel se amarra arriba); bajan hasta detrás del cerco.
        def pst(d, s):
            for px in (10, w - 10):
                d.rectangle(((px - 5) * s, 14 * s, (px + 5) * s, h * s), fill=255)
                d.rectangle(((px - 16) * s, 14 * s, (px + 16) * s, 22 * s), fill=255)
        psm = pmask(w, h, pst)
        psi = solid("#6E655A", (w, h)) * (1 + noise(w, h, 9, .04, seed)[..., None])
        img = img * (1 - psm[..., None]) + psi * psm[..., None]; a = np.maximum(a, psm)
        def cm(d, s): d.line([(x * s, cord(x) * s) for x in range(0, w + 1, 10)], fill=255, width=3 * s)
        ca = pmask(w, h, cm); img += hx("#8E8A80") * ca[..., None]; a = np.maximum(a, ca)
        tex = resize(bw, 700, 700)[:h, :w]
        for (x0, wd, ht, col) in prendas:
            col = p[col] if col in p else col
            def pm(d, s):
                y = cord(x0 + wd / 2)
                d.polygon([(x0 * s, y * s), ((x0 + wd) * s, y * s), ((x0 + wd + 10) * s, (y + ht) * s), ((x0 + 8) * s, (y + ht + 6) * s)], fill=255)
            m = pmask(w, h, pm)
            cc = grade(tex, col, Lstd=3, k=.1) * (1 - .12 * np.linspace(0, 1, h))[:, None, None]
            xs = np.arange(w, dtype=np.float32); cc = cc * (1 - .07 * (np.sin((xs - x0) / wd * math.pi * 3) * .5 + .5))[None, :, None]
            def pz(d, s):
                y = cord(x0 + wd / 2)
                for px in (x0 + 10, x0 + wd - 16): d.rectangle((px * s, (y - 8) * s, (px + 6) * s, (y + 12) * s), fill=255)
            pzm = pmask(w, h, pz)
            img = img * (1 - m[..., None]) + cc * m[..., None]; a = np.maximum(a, m)
            img = img * (1 - pzm[..., None]) + hx("#6B5A48") * pzm[..., None]; a = np.maximum(a, pzm)
        return blur_rgba(img, a, .7)

    # Soportes: tronco y rama de los ganchos, más claros y apagados que un muro (L ~45).
    bk = load("patio/textura_bark_platanus.jpg")
    def soporte(kind):
        if kind == "tronco":
            w, h = 220, 600; t = np.rot90(resize(bk, 600, 600))[:h, :w].copy()
            def m(d, s): d.polygon([(40 * s, 0), (180 * s, 0), (196 * s, h * s), (24 * s, h * s)], fill=255)
            img = grade(t, "#6F6C64", Lstd=5, k=.15) * cyl(w)[None, :, None]
        else:
            w, h = 600, 300; t = resize(bk, 600, 600)[:h, :w].copy()
            def m(d, s):
                d.polygon([(0, 150 * s), (600 * s, 40 * s), (600 * s, 120 * s), (0, 260 * s)], fill=255)
                d.polygon([(300 * s, 120 * s), (380 * s, 0), (410 * s, 0), (350 * s, 130 * s)], fill=255)
            img = grade(t, "#6F6C64", Lstd=5, k=.15)
        a = pmask(w, h, m, 3)
        return blur_rgba(img, a, .8)

    for name, p in PAT.items():
        lej = lejana_for(p)
        mc, mp, ml, fh, rp = cerco(p, 3), pandereta(p), ligustrina(p), hojas(p), ropa(p)
        rp2 = ropa(p, 660, ROPA_IZQ, 21)                                     # otro tendedero, más alto
        if name == "noche":                                                  # de noche la ropa y los postes también se apagan
            apaga = lambda c: (luma(c)[..., None] * .6 + c * .4) * .6
            rp = (apaga(rp[0]), rp[1]); rp2 = (apaga(rp2[0]), rp2[1])
        F = lej.copy()
        for k in range(2): over(F, *ml, k * 960 - 200, 700)
        over(F, *rp, 1150, 300)                                              # antes del cerco: los postes bajan detrás
        over(F, *rp2, 170, 200)
        if name == "atardecer":                                              # varas de las guirnaldas
            vm = pmask(W, H, lambda d, s: [d.rectangle(((x - 6) * s, 130 * s, (x + 6) * s, 1000 * s), fill=255) for x in (70, W - 70)])
            F = F * (1 - vm[..., None]) + hx("#5E5150") * vm[..., None]
        for k in range(3): over(F, *mc, k * 960 - 480, 780)
        fh_img, fh_a = fh
        over(F, fh_img, fh_a, -60, H - 600); over(F, fh_img[:, ::-1], fh_a[:, ::-1], W - 740, H - 600)
        if name == "noche":
            def luna(d, s): d.ellipse((1500 * s, 90 * s, 1640 * s, 230 * s), fill=255)
            lm = pmask(W, H, luna, 2); F = F * (1 - lm[..., None]) + hx("#D6DCE2") * lm[..., None]
            F += blur(lm, 40)[..., None] * .16 * hx("#C8D4E0")
            for (x, y) in ():
                wm = blur(pmask(W, H, lambda d, s, x=x, y=y: d.rectangle((x * s, y * s, (x + 34) * s, (y + 26) * s), fill=255), 1), 3)
                F = F * (1 - wm[..., None] * .8) + hx("#B8A878") * wm[..., None] * .8
        if name == "atardecer":
            # Guirnaldas y banderines de fonda (apagados: saturación baja).
            def guir(d, s):
                for k in range(70, W - 69, 8):
                    y = 140 + 80 * (1 - ((k - W / 2) / (W / 2 - 70)) ** 2); d.ellipse(((k - 1) * s, (y - 1) * s, (k + 1) * s, (y + 1) * s), fill=255)
            gm = pmask(W, H, guir, 2); F = F * (1 - gm[..., None]) + hx("#5E4A4C") * gm[..., None]
            cols = ["#B07E7A", "#CFC0B6", "#7F8CA0"]
            for i, k in enumerate(range(110, W - 140, 70)):
                y = 140 + 80 * (1 - ((k - W / 2) / (W / 2 - 70)) ** 2)
                fm = pmask(W, H, lambda d, s, k=k, y=y: d.polygon([(k * s, y * s), ((k + 36) * s, (y + 2) * s), ((k + 17) * s, (y + 40) * s)], fill=255), 1)
                F = F * (1 - fm[..., None]) + hx(cols[i % 3]) * fm[..., None]
            F = blur(F, .4)
        suf = "" if name == "dia" else "_" + name
        P = shader_inv(F)
        save(A, "fondo" + suf, P); report(f"patio fondo{suf}", shader_fwd(P))
        if name == "dia":
            save(A, "fondo_lejano", shader_inv(lej))
            save(A, "medio_cerco", *mc); save(A, "medio_pandereta", *mp); save(A, "medio_ligustrina", *ml)
            save(A, "frente_hojas", *fh); save(A, "decor_ropa_tendida", *rp)
            save(A, "soporte_rama_tronco", *soporte("tronco")); save(A, "soporte_rama_horizontal", *soporte("rama"))
    patio_terreno(src, bk)

def patio_terreno(seto, bk):
    A = "patio"
    # Corteza gris (no café: la caca es café), L ~30.
    bark = grade(resize(bk, 1024, 1024), "#4D463F", Lstd=7, k=.18)
    bark = lab(bark); bark[..., 1:] *= .55; bark = rgb(bark)                 # aún más gris
    T = seamless_h(bark[300:380, :400], 80)                                  # 320 x 80, repetible
    grass_top, grass_dk = hx("#A3CC57"), hx("#7FA43C")

    def plank(ends, variant=0, seed=0):
        img = T.copy(); a = np.zeros((80, 320), np.float32)
        x0 = 8 if "l" in ends else 0; x1 = 312 if "r" in ends else 320
        # cuerpo: cilindro horizontal (luz arriba, sombra abajo)
        sh = (1.22 - .42 * np.linspace(0, 1, 80) ** 1.4)[:, None, None]
        img = img * sh
        def body(d, s):
            d.rounded_rectangle(((x0 - (0 if "l" in ends else 40)) * s, 14 * s, (x1 + (0 if "r" in ends else 40)) * s, 79 * s), 14 * s, fill=255)
        a = np.maximum(a, pmask(320, 80, body))
        # pasto arriba: banda + briznas que CUELGAN (nunca hacia arriba)
        gn = 1 + noise(320, 80, 6, .06, seed + 11)[..., None]
        def gband(d, s):
            d.rounded_rectangle(((x0 - (0 if "l" in ends else 40)) * s, 0, (x1 + (0 if "r" in ends else 40)) * s, 20 * s), 8 * s, fill=255)
        gb = pmask(320, 80, gband)
        bl = np.zeros((80, 320), np.float32); bd = np.zeros((80, 320), np.float32)
        for poly, v in wrap_blades(320, 17, 40, 5, 17 + 6 * (variant == 1), 7, 5):
            if not (x0 - 4 <= poly[0][0] <= x1 + 4): continue
            m = pmask(320, 80, lambda d, s, poly=poly: d.polygon([(x * s, y * s) for x, y in poly], fill=255))
            (bd if v < .4 else bl)[:] = np.maximum(bd if v < .4 else bl, m)
        img = img * (1 - gb[..., None]) + (grass_top * gn) * gb[..., None]
        img[:4] = img[:4] * (1 - gb[:4, :, None] * .4) + gb[:4, :, None] * .4 * hx("#C4E27A")   # luz del borde
        img = img * (1 - bl[..., None]) + grass_top * .92 * bl[..., None]
        img = img * (1 - bd[..., None]) + grass_dk * bd[..., None]
        a = np.maximum(a, np.maximum(gb, np.maximum(bl, bd)))
        # puntas cortadas con anillos
        for side in ("l", "r"):
            if side not in ends: continue
            cx = 22 if side == "l" else 298
            def cut(d, s, cx=cx): d.ellipse(((cx - 16) * s, 18 * s, (cx + 16) * s, 79 * s), fill=255)
            cm = pmask(320, 80, cut)
            yy, xx = np.mgrid[0:80, 0:320]
            rr = np.hypot((xx - cx) / 16, (yy - 48.5) / 30.5)
            rings = .5 + .5 * np.cos(rr * 22 + noise(320, 80, 10, .8, seed)); wood = hx("#C9B79A") * (.86 + .14 * rings)[..., None]
            wood = np.where((rr > .82)[..., None], hx("#5A5048"), wood)
            img = img * (1 - cm[..., None]) + wood * cm[..., None]
            a = np.maximum(a, cm)
            outer = np.clip(np.where(xx < cx, 1, 0) if side == "l" else np.where(xx > cx, 1, 0), 0, 1)
            a = np.where((outer == 1) & (cm < .5) & (yy > 14), np.minimum(a, cm), a)
        if variant == 1:     # brote en la cara (no hacia arriba)
            def br(d, s): d.ellipse((150 * s, 40 * s, 166 * s, 52 * s), fill=255); d.ellipse((160 * s, 46 * s, 178 * s, 56 * s), fill=255)
            m = pmask(320, 80, br); img = img * (1 - m[..., None]) + hx("#8DB54E") * m[..., None]
        if variant == 2:     # hongo de repisa
            def hg(d, s): d.pieslice((190 * s, 36 * s, 236 * s, 66 * s), 180, 360, fill=255)
            m = pmask(320, 80, hg); img = img * (1 - m[..., None]) + hx("#D8CDB0") * m[..., None]
        return img, a

    for n, (e, v) in {"piso_1": ("lr", 0), "piso_2": ("lr", 1), "piso_3": ("lr", 2), "piso_left": ("l", 0),
                      "piso_right": ("r", 0), "piso_neutral_1": ("", 0), "piso_neutral_2": ("", 1)}.items():
        img, a = plank(e, v, seed=3); save(A, n, img, a)
    piece_stats("patio piso cara", img, a, (30, 76)); piece_stats("patio piso pasto", img, a, (2, 14))
    # Muro: tronco vertical con corteza marcada (L ~30), luz desde la izquierda.
    tv = np.rot90(bark[:, :]).copy(); tv = seamless_v(tv[:400, 200:280], 80)
    tv = tv * cyl(80, .45, .5)[None, :, None]
    save(A, "pared", tv); piece_stats("patio pared", tv, np.ones(tv.shape[:2]), (0, 320))
    # Muro delgado: caña de coligüe con nudos (3 por pieza, así se repite).
    c = grade(resize(load("calle/textura_brushed_concrete.jpg"), 80, 320), "#5B5A3C", Lstd=3, k=.2) * cyl(80, .5, .55)[None, :, None]
    for y in (50, 157, 264):
        c[y - 3:y + 3] *= .7; c[y + 3:y + 6] *= 1.25
    save(A, "pared_delgada", c)
    # Relleno: ligustrina recortada, densa y oscura (L 30-35).
    lg = seto[540:800, 300:780]; lg = grade(lg, "#3A4A33", Lstd=5, k=.3)
    lg = resize(lg, 400, 400); lg = seamless_v(seamless_h(lg, 80), 80)
    save(A, "relleno", lg)

# ---------------------------------------------------------------- CALLE
def calle():
    A = "calle"
    src = load("calle/lejana_cerros_pueblo.jpg"); L0 = lab(src); yy, xx = np.mgrid[0:H, 0:W]
    sky = np.clip((560 - yy) / 40, 0, 1).astype(np.float32)
    sky = np.maximum(sky, ((L0[..., 0] > 60) & (np.hypot(L0[..., 1], L0[..., 2]) < 10) & (yy < 640)).astype(np.float32))
    sky = blur(sky, 3)
    rest = 1 - sky
    lej = blend_masks([(grade(src, "#BDBAB2", Lstd=2.5, k=.3, mask=sky), sky),
                       (grade(src, "#7F7C78", Lstd=6, k=.18, mask=rest, Lmax=60), rest)])
    lej = blur(lej, 1.5)
    save(A, "fondo_lejano", shader_inv(lej))

    # Capa media: UNA hilera de casas pareadas de frente (la misma calle, no un collage), cada casa
    # pintada de un color apagado con la misma L (52-60), sin ladrillo rojo. Tres casas entre muros
    # medianeros: se repiten sin costura. Lo que es cielo queda transparente (se ve la capa lejana).
    hil = load("calle/media_hilera_frontal.jpg")[:, 502:1995]               # 3 casas, 1493 x 1500
    hil = seamless_h(hil, 40)
    P0 = hil.shape[1]                                                         # período: 1453
    Lh = lab(hil); hh, hw = hil.shape[:2]; yy2, xx2 = np.mgrid[0:hh, 0:hw]
    chroma = np.hypot(Lh[..., 1], Lh[..., 2])
    skyc = ((Lh[..., 0] > 70) & (chroma < 9)).astype(np.uint8)
    skyc[400:] = 0
    sky_h = np.cumprod(skyc, 0).astype(np.float32)                           # cielo = lo claro conectado arriba
    sky_h = blur(cv2.erode(sky_h, np.ones((3, 3), np.uint8)), 1.2)
    veg = blur(((Lh[..., 1] < -4) & (yy2 > 800)).astype(np.float32), 3)
    edges = [0, 476, 978, P0]                                                 # muros medianeros (px de la foto)
    cols = ["#8E7E7A", "#7E887E", "#958A7A", "#7D8088", "#8A8478", "#88817D"]
    def pintar(order):
        wall_m = (1 - sky_h) * (1 - veg)
        parts = []
        for i in range(3):
            x0, x1 = edges[i], edges[i + 1]
            m = np.clip(np.minimum((xx2 - x0 + 14) / 28, (x1 - xx2 + 14) / 28), 0, 1).astype(np.float32)
            if i == 0: m = np.maximum(m, (xx2 < 14).astype(np.float32))
            if i == 2: m = np.maximum(m, (xx2 > x1 - 14).astype(np.float32))
            parts.append((grade(hil, cols[order[i]], Lstd=5, k=.1, mask=m * wall_m, Lmax=62, Lmin=34), m))
        casa = blend_masks(parts)
        # Marcos, cornisas y molduras: claro neutro (L <= 65), no del color de la casa.
        trim = blur(((Lh[..., 0] > 66) & (chroma < 14)).astype(np.float32), 1.5) * wall_m
        casa = casa * (1 - trim[..., None]) + grade(hil, "#9C988F", Lstd=3, k=.05, mask=trim, Lmax=64) * trim[..., None]
        casa = casa * (1 - veg[..., None]) + grade(hil, "#69705F", Lstd=6, k=.25, mask=veg, Lmax=58) * veg[..., None]
        for x in edges[1:3]:                                                  # bajada de agua en el medianero
            casa[230:1380, x - 5:x + 5] = casa[230:1380, x - 5:x + 5] * .3 + hx("#4E4C4A") * .7
        return casa
    S_C = 0.62
    tiles = [pintar(o) for o in ((0, 1, 2), (3, 4, 5), (2, 5, 0))]
    strip = np.concatenate(tiles, 1); sa = 1 - np.tile(sky_h, (1, 3))
    strip = resize(strip, strip.shape[1] * S_C, hh * S_C); sa = resize(sa, sa.shape[1] * S_C, hh * S_C)
    strip, sa = blur_rgba(strip, sa, 1.2)
    for i in range(2):
        save(A, f"medio_fachadas_{i+1}", strip[:, i * 960:(i + 1) * 960], sa[:, i * 960:(i + 1) * 960])

    # Postes de luz (los cables cuelgan de ellos): hormigón, con cruceta y aisladores.
    PX, PTOP = (330, 1580), 70
    def postes(d, s):
        for px in PX:
            d.polygon([((px - 13) * s, PTOP * s), ((px + 13) * s, PTOP * s), ((px + 17) * s, 1060 * s), ((px - 17) * s, 1060 * s)], fill=255)
            d.rectangle(((px - 70) * s, (PTOP + 34) * s, (px + 70) * s, (PTOP + 46) * s), fill=255)
            for ix in (-60, -22, 22, 60):
                d.rectangle(((px + ix - 4) * s, (PTOP + 22) * s, (px + ix + 4) * s, (PTOP + 34) * s), fill=255)
            d.rectangle(((px - 20) * s, (PTOP + 170) * s, (px + 20) * s, (PTOP + 232) * s), fill=255)   # caja de empalme
    pm = pmask(W, H, postes)
    pi = solid("#7C7972", (W, H)) * (1 + noise(W, H, 12, .03, 21)[..., None])
    xsh = np.zeros(W, np.float32)
    for px in PX: xsh += np.clip(1 - np.abs(np.arange(W) - px) / 20, 0, 1) * np.sign(np.arange(W) - px + .01)
    pi *= (1 - .18 * xsh)[None, :, None]                                     # luz desde la izquierda
    # Cables: catenarias de poste a poste (y hacia afuera de la pantalla, a los postes vecinos),
    # una maraña enrollada y la acometida a una casa.
    def cables(d, s):
        def cat(x0, y0, x1, y1, sag, wd):
            pts = [((x0 + (x1 - x0) * t) * s, (y0 + (y1 - y0) * t + sag * 4 * t * (1 - t)) * s) for t in np.linspace(0, 1, 90)]
            d.line(pts, fill=255, width=max(1, int(wd * s)))
        a0, b0 = PX
        for k, ix in enumerate((-60, -22, 22, 60)):
            y = PTOP + 22
            cat(a0 + ix, y, b0 + ix, y, 95 + 14 * k, 3 if k % 2 else 2)
            cat(-260 + ix, y + 12, a0 + ix, y, 70 + 10 * k, 2)
            cat(b0 + ix, y, W + 260 + ix, y + 12, 70 + 10 * k, 2)
        cat(a0, PTOP + 200, b0, PTOP + 200, 120, 6)                          # haz grueso
        cat(-260, PTOP + 215, a0, PTOP + 200, 80, 6); cat(b0, PTOP + 200, W + 260, PTOP + 215, 80, 6)
        cat(b0 - 20, PTOP + 205, 1300, 300, 40, 2)                           # acometida a una casa
        for k in range(5):                                                   # maraña enrollada en el poste
            d.ellipse(((a0 + 14) * s, (PTOP + 236 + k * 7) * s, (a0 + 54) * s, (PTOP + 262 + k * 7) * s), outline=255, width=2 * s)
    ca = pmask(W, H, cables); ci = solid("#2E2D2C", (W, H))
    pi, pm = blur_rgba(pi, pm, 1.2); ci, ca = blur_rgba(ci, ca, .8)
    cut = lambda img: img[:260, W - 800:]                                    # capa suelta: esquina de arriba
    save(A, "frente_cables", cut(ci), cut(ca))
    save(A, "decor_poste_luz", pi[:, PX[0] - 120:PX[0] + 120], pm[:, PX[0] - 120:PX[0] + 120])

    # Soporte: fierros de andamio (más oscuros y apagados que las plataformas).
    def anda(d, s):
        for x in (30, 250): d.rectangle((x * s, 0, (x + 20) * s, 600 * s), fill=255)
        for y in (80, 340): d.rectangle((0, y * s, 300 * s, (y + 16) * s), fill=255)
        d.line([(40 * s, 96 * s), (260 * s, 340 * s)], fill=255, width=14 * s)
    am = pmask(300, 600, anda); ai = solid("#55575A", (300, 600)) * (1 + noise(300, 600, 10, .04)[..., None])
    save(A, "soporte_andamio", *blur_rgba(ai, am, 1))

    # Fondo completo: cielo y cerros detrás de los techos, la hilera, la vereda y la calzada,
    # y adelante los postes con sus cables. Los cerros asoman justo sobre los techos.
    F = np.concatenate([lej[340:], lej[-340:]], 0)
    over(F, strip[:, :W], sa[:, :W], 0, 40)
    yb = 40 + int(hh * S_C)                                                  # pie de la hilera
    over(F, solid("#77736C", (W, H - yb)) * (1 + noise(W, H - yb, 8, .02, 5)[..., None]), np.ones((H - yb, W), np.float32), 0, yb)
    F[yb + 34:yb + 40] *= .7                                                  # solera del frente
    F[yb + 40:] = F[yb + 40:] * .3 + hx("#55534F") * .7                      # calzada
    over(F, pi, pm); over(F, ci, ca)
    P = shader_inv(F); save(A, "fondo", P); report("calle fondo", shader_fwd(P))

    # Terreno: solera de cemento claro (canto L92), pilar oscuro, adoquín, tubo.
    con = load("calle/textura_brushed_concrete.jpg")
    face = grade(resize(con, 700, 700)[:80, :400], "#BEB8AC", Lstd=3.2, k=.15)
    top = grade(resize(con, 700, 700)[200:280, :400], "#EEE9DE", Lstd=2, k=.1)
    T = seamless_h(np.concatenate([top[:24], face[24:]], 0), 80)
    T[24:28] *= .86                                                          # arista entre canto y cara
    T *= (1.02 - .2 * np.clip((np.arange(80) - 28) / 52, 0, 1) ** 1.3)[:, None, None]
    T[74:] *= .8
    def solera(ends, variant=0):
        img = T.copy()
        def m(d, s):
            d.rounded_rectangle(((6 if "l" in ends else -40) * s, 0, (314 if "r" in ends else 360) * s, 79 * s), 16 * s, fill=255)
        a = pmask(320, 80, m)
        if "l" not in ends:                     # junta cada 96 px del juego (una por pieza)
            img[24:76, 0:4] *= .55; img[0:24, 0:2] *= .85
        if variant == 1:
            def cr(d, s): d.line([(120 * s, 30 * s), (138 * s, 46 * s), (131 * s, 60 * s), (150 * s, 76 * s)], fill=255, width=3 * s)
            c = pmask(320, 80, cr); img *= (1 - .5 * c)[..., None]
        if variant == 2:
            for poly, v in wrap_blades(60, 76, 7, 4, 12, 5, 9):
                mm = pmask(320, 80, lambda d, s, poly=poly: d.polygon([((x + 250) * s, (y - 2) * s) for x, y in poly], fill=255))
                img = img * (1 - mm[..., None]) + hx("#7E9A52") * mm[..., None]; a = np.maximum(a, mm)
        return img, a
    for n, (e, v) in {"piso_1": ("lr", 0), "piso_2": ("lr", 1), "piso_3": ("lr", 2), "piso_left": ("l", 0),
                      "piso_right": ("r", 0), "piso_neutral_1": ("", 0), "piso_neutral_2": ("", 1)}.items():
        img, aa = solera(e, v); save(A, n, img, aa)
    piece_stats("calle piso canto", img, aa, (2, 22)); piece_stats("calle piso cara", img, aa, (30, 72))
    cw = load("bodega/textura_concrete_wall_006.jpg")
    pil = grade(resize(cw, 400, 400)[:, :80], "#54575C", Lstd=4, k=.1)
    pil = seamless_v(resize(pil, 80, 400), 80)
    pil[:, :6] = pil[:, :6] * .3 + hx("#9A9C9F") * .7; pil[:, 6:9] *= 1.15; pil[:, -6:] *= .7
    save(A, "pared", pil); piece_stats("calle pared", pil, np.ones(pil.shape[:2]), (0, 320))
    tubo = grade(resize(con, 80, 320), "#6A6D70", Lstd=2, k=.05) * cyl(80, .6, .6)[None, :, None]
    save(A, "pared_delgada", tubo)
    cob = grade(resize(load("calle/textura_cobblestone_floor_04.jpg"), 320, 320), "#54575C", Lstd=6, k=.12)
    save(A, "relleno", cob)

# ---------------------------------------------------------------- BODEGA
def bodega():
    A = "bodega"
    src = load("bodega/lejana_muro_humedad.jpg")
    s8 = (src * 255).astype(np.uint8); Ls = lab(src)[..., 0]; yy0, xx0 = np.mgrid[0:src.shape[0], 0:src.shape[1]]
    plug = ((Ls > 62) & (yy0 > 280) & (yy0 < 430) & (xx0 > 1140) & (xx0 < 1340)).astype(np.uint8)
    plug = cv2.dilate(plug, np.ones((11, 11), np.uint8))
    src = cv2.inpaint(s8, plug, 9, cv2.INPAINT_TELEA).astype(np.float32) / 255
    src = flatten(src[0:700, 480:1724], 160, .15)
    wall = resize(src, W, H)
    lej = grade(wall, "#5A554B", Lstd=4.5, k=.2)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    def cones(cxs):
        l = np.zeros((H, W), np.float32)
        for cx in cxs:
            wdt = 120 + yy * .45
            l += np.exp(-((xx - cx) / wdt) ** 2) * np.clip(1.15 - yy / 1400, 0, 1)
            l += np.exp(-(((xx - cx) / 160) ** 2 + ((yy - 60) / 120) ** 2)) * .6
        return np.clip(l, 0, 1.2)
    def light(img, cxs):
        L = lab(img); l = cones(cxs); t0, t1 = hexlab("#5A554B"), hexlab("#7F735C")
        L[..., 0] += l * (t1[0] - t0[0]); L[..., 1:] += l[..., None] * (t1[1:] - t0[1:])
        # esquinas oscuras (fuera de la acción): bajan hacia L 18
        d = np.hypot((xx / W - .5), (yy / H - .5) * .8) * 2
        L[..., 0] -= np.clip((d - .78) / .5, 0, 1) ** 1.4 * 18
        return rgb(L)
    lej_l = light(lej, (W * .28, W * .72))
    save(A, "fondo_lejano", shader_inv(lej_l))

    # Capa media: un muro de estantes de piso a casi el techo, de lado a lado, armado con un estante
    # visto de frente: la columna de cajas y botellas (apilada y espejada para variar) alterna con la
    # columna alta de cajoncitos; postes de rack entre columnas. Apagado (L <= 47), sin colores de canal.
    sh = load("bodega/media_estante_cajones.jpg")
    s_ = .79; RT = 150; wh = H - RT
    ca_ = resize(sh[327:990, 573:1178], 605 * s_, 663 * s_)
    cb_ = resize(sh[300:1567, 1196:1400], 204 * s_, 1267 * s_)
    def col_a(k):
        # Cada columna parte en otra repisa (tablas a 0, 280 y 478 px de la foto) y alterna el espejo.
        off = int((0, 478, 280)[k] * s_)
        a1, a2 = (ca_, ca_[:, ::-1]) if k % 2 == 0 else (ca_[:, ::-1], ca_)
        return np.concatenate([a1, a2, a1], 0)[off:off + wh]
    def col_b(k):
        return (cb_ if k % 2 == 0 else cb_[:, ::-1])[:wh]
    parts_, xs_ = [], [0]
    for k in range(3):
        for c in (col_a(k), col_b(k)):
            parts_.append(c); xs_.append(xs_[-1] + c.shape[1])
    wallr = resize(np.concatenate(parts_, 1), W, wh)
    xs_ = [int(x * W / xs_[-1]) for x in xs_]
    wallr = grade(flatten(wallr, 120, .3), "#5A554B", Lstd=6, k=.1, Lmax=48)
    metal = hx("#4C4E4B")
    for x in xs_:                                                            # postes del rack
        x0, x1 = max(0, x - 9), min(W, x + 9)
        wallr[:, x0:x1] = metal * cyl(x1 - x0, .3, .4)[None, :, None]
    wallr[:16] = metal * (1.1 - .25 * np.linspace(0, 1, 16))[:, None, None]  # travesaño de arriba
    wallr[16:40] *= np.linspace(.7, 1, 24)[:, None, None]                    # su sombra
    ra = np.ones(wallr.shape[:2], np.float32)
    wallr, ra = blur_rgba(wallr, ra, 1.0)
    r1 = (wallr[:, :960], ra[:, :960]); r2 = (wallr[:, 960:], ra[:, 960:])
    save(A, "medio_rack_1", *r1); save(A, "medio_rack_2", *r2)

    # Frente: silueta de un rack, casi negra.
    def fr(d, s):
        for x in (30, 300): d.rectangle((x * s, 0, (x + 26) * s, 1080 * s), fill=255)
        for y in (120, 420, 720, 1020):
            d.rectangle((0, y * s, 360 * s, (y + 18) * s), fill=255)
            xx_ = 60
            for bw_, bh_ in ((90, 110), (120, 160), (70, 90)):
                d.rectangle((xx_ * s, (y - bh_) * s, (xx_ + bw_) * s, y * s), fill=255); xx_ += bw_ + 12
    fm = pmask(360, 1080, fr, 2); fi = solid("#16130F", (360, 1080))
    fi, fm = blur_rgba(fi, fm, 3); save(A, "frente_rack", fi, fm)

    # Soporte: poste de rack perforado y cadena.
    def poste(d, s):
        d.rectangle((0, 0, 50 * s, 600 * s), fill=255)
    pm = pmask(50, 600, poste); pi = solid("#4C4E4B", (50, 600)) * cyl(50, .3, .4)[None, :, None]
    for y in range(12, 600, 28):
        pi[y:y + 12, 18:32] = hx("#24231F")
    save(A, "soporte_poste", *blur_rgba(pi, pm, .7))
    # Decorado: ampolleta colgante (la pieza propia del ambiente; oscila en el juego).
    def amp(d, s):
        d.line([(100 * s, 0), (100 * s, 420 * s)], fill=255, width=3 * s)
        d.rectangle((90 * s, 410 * s, 110 * s, 440 * s), fill=255)
        d.ellipse((76 * s, 436 * s, 124 * s, 492 * s), fill=255)
    am = pmask(200, 520, amp); ai = solid("#2C2925", (200, 520))
    y2, x2 = np.mgrid[0:520, 0:200]; bulb = np.clip(1 - np.hypot((x2 - 100) / 24, (y2 - 466) / 28), 0, 1)
    ai = ai * (1 - (bulb > 0)[..., None]) + hx("#F2E2B0") * (bulb > 0)[..., None]
    halo = np.exp(-(((x2 - 100) / 34) ** 2 + ((y2 - 466) / 34) ** 2)) * .55
    aa = np.maximum(am, halo); ai = np.where((am > .5)[..., None], ai, hx("#E8D49A"))
    save(A, "decor_ampolleta", ai, aa.astype(np.float32))

    # Fondo completo.
    F = lej_l.copy()
    over(F, wallr, ra, 0, RT)
    l = cones((W * .28, W * .72))
    F = F * (1 + .25 * l[..., None])                                         # la luz también cae sobre los racks
    over(F, fi, fm, -230, 0)
    for cx in (W * .28, W * .72): over(F, ai, aa.astype(np.float32), int(cx - 100), -40)
    P = shader_inv(F); save(A, "fondo", P); report("bodega fondo", shader_fwd(P))

    # Terreno: cartón (fijo). Madera solo para lo que se empuja.
    grain = resize(load("calle/textura_brushed_concrete.jpg"), 400, 400)
    g = luma(grain); g = (g - g.mean()) / (g.std() + 1e-6)
    def carton(w, h, col, seed):
        base = solid(col, (w, h)) * (1 + .035 * g[:h, :w, None])
        fib = noise(w, h, 3, .02, seed)[..., None]
        return base * (1 + fib)
    T = carton(320, 80, "#C49A68", 1)
    T[:14] = carton(320, 14, "#ECD3A6", 2)                                     # canto continuo
    T[14:17] *= .8
    T[34:50] = T[34:50] * .55 + hx("#D9BF93") * .45                           # cinta de embalaje
    T[34:35] *= 1.08; T[49:50] *= .9
    T *= (1.02 - .18 * np.clip((np.arange(80) - 17) / 63, 0, 1))[:, None, None]
    T[76:] *= .75
    def caja(ends, variant=0):
        img = T.copy()
        def m(d, s): d.rounded_rectangle(((3 if "l" in ends else -30) * s, 0, (317 if "r" in ends else 350) * s, 79 * s), 5 * s, fill=255)
        a = pmask(320, 80, m)
        if "l" not in ends: img[17:76, 0:3] *= .62                             # junta entre cajas (el canto sigue)
        if "l" in ends: img[14:78, 3:9] *= .82
        if "r" in ends: img[14:78, 311:317] *= .78
        if variant == 1:                                                        # esquina hundida
            yy, xx = np.mgrid[0:80, 0:320]; dent = np.clip(1 - np.hypot((xx - 300) / 60, (yy - 20) / 30), 0, 1)
            img *= (1 - .22 * dent)[..., None]
        if variant == 2:                                                        # fleje
            img[:, 200:212] = img[:, 200:212] * .25 + hx("#3B3A38") * .75
        return img, a
    for n, (e, v) in {"piso_1": ("lr", 0), "piso_2": ("lr", 1), "piso_3": ("lr", 2), "piso_left": ("l", 0),
                      "piso_right": ("r", 0), "piso_neutral_1": ("", 0), "piso_neutral_2": ("", 2)}.items():
        img, aa2 = caja(e, v); save(A, n, img, aa2)
    piece_stats("bodega piso canto", img, aa2, (2, 12)); piece_stats("bodega piso cara", img, aa2, (20, 72))
    bodega_muros()
    # Relleno: pila de cajas de distintos tamaños, más oscura (L 50-58), repetible.
    rl = np.zeros((320, 320, 3), np.float32); rr = np.random.default_rng(4); y = 0
    for hh in (100, 120, 100):
        x0 = int(rr.integers(0, 80)); x = x0
        while x < x0 + 320:
            w = int(rr.integers(90, 170)); col = ["#9E7C55", "#A88459", "#94744F"][int(rr.integers(0, 3))]
            c = carton(w, hh, col, int(rr.integers(0, 99)))
            c[:4] *= 1.25; c[-5:] *= .6; c[:, :3] *= .7
            for k in range(w):
                if x + k < x0 + 320: rl[y:y + hh, (x + k) % 320] = c[:, k]
            x += w
        y += hh
    save(A, "relleno", rl)

def perfil(w, h, ranuras, junta, seed):
    """Perfil de aluminio ranurado (tipo T) visto de lado, de pie: x = a lo ancho, y = a lo largo.
    ranuras = 1 (perfil 20x20) o 2 (cara de un 40x80). Cada cuadro es un tramo: junta arriba y
    abajo (al repetirse, la unión entre dos tramos) y un tornillo de botón en cada ranura junto a
    ella. Luz de arriba a la izquierda."""
    s = 4; W2, H2 = w * s, h * s
    u = (np.arange(W2, dtype=np.float32) + .5) / W2
    # Corte transversal: tramos (desde, hasta, tipo) de izquierda a derecha.
    if ranuras == 1:
        cortes = [0, .07, .30, .35, .65, .70, .93, 1]
    else:
        cortes = [0, .04, .17, .20, .36, .39, .61, .64, .80, .83, .96, 1]
    tipos = (["borde_l"] + ["cara", "bisel_l", "ranura", "bisel_r"] * ranuras + ["cara", "borde_r"])
    L = np.zeros(W2, np.float32); hueco = np.zeros(W2, np.float32)
    for (a, b), t in zip(zip(cortes[:-1], cortes[1:]), tipos):
        m = (u >= a) & (u < b); v = (u[m] - a) / (b - a)
        if t == "borde_l":   L[m] = .50 + .48 * np.sin(np.clip(v * 1.3, 0, 1) * np.pi / 2)    # canto redondo con brillo
        elif t == "borde_r": L[m] = .74 - .46 * v ** 1.4                                    # canto en sombra
        elif t == "cara":    L[m] = .80 + .06 * np.sin(v * np.pi)                           # cara plana, satinada
        elif t == "bisel_l": L[m] = .62 - .22 * v                                           # baja hacia la ranura: mira a la derecha
        elif t == "bisel_r": L[m] = .97 - .12 * v                                           # mira a la izquierda: brilla
        else:                                                                                # adentro de la ranura
            L[m] = .13 + .16 * np.clip((v - .25) / .75, 0, 1) ** .8 - .04 * np.sin(v * np.pi) ** 8
            hueco[m] = 1
    # El fondo de la T (la pared del perfil) se asoma al medio de la ranura.
    if ranuras == 2:
        for c in (.475, .525): L[np.abs(u - c) < .006] *= .55                               # surco central
    L *= 1.04 - .08 * u                                                                     # luz desde la izquierda
    img = np.repeat(L[None, :], H2, 0)
    # Cepillado: vetas finas a lo largo (repetibles: se envuelve en y).
    r = np.random.default_rng(seed)
    n = r.standard_normal((H2, W2)).astype(np.float32)
    pad = 160
    n = np.concatenate([n[-pad:], n, n[:pad]], 0)                                          # envuelve en y
    n = cv2.GaussianBlur(n, (0, 0), sigmaX=.6, sigmaY=40)[pad:-pad]
    n /= n.std() + 1e-6
    img = img * (1 + .035 * n * (1 - .6 * hueco[None, :]))
    # Grano de la foto del riel (CC0): solo su textura fina, puesta a lo largo.
    f = lab(load("bodega/perfil_aluminio.jpg"))[..., 0]
    f = np.rot90(f - cv2.GaussianBlur(f, (0, 0), 6), -1)
    f = cv2.resize(np.ascontiguousarray(f), (W2, H2), interpolation=cv2.INTER_CUBIC)
    f = seamless_v(np.concatenate([f, f[:H2 // 6]], 0), H2 // 6)[:H2]
    img = img * (1 + .012 * np.clip(f, -4, 4))
    # Juntas entre tramos (arriba y abajo de cada cuadro).
    j = junta * s
    img[:j] *= .30; img[j:j + s] *= 1.18
    img[-j:] *= .38; img[-j - s:-j] *= .85
    # Tornillos de botón con hexágono, en cada ranura, cerca de las dos juntas.
    yy, xx = np.mgrid[0:H2, 0:W2].astype(np.float32)
    centros = [((a + b) / 2) for (a, b), t in zip(zip(cortes[:-1], cortes[1:]), tipos) if t == "ranura"]
    R = (cortes[4] - cortes[3]) * W2 * .78                                                # radio del tornillo
    for cx in centros:
        for cy in (j + R * 1.9, H2 - j - R * 1.9):
            X = cx * W2
            d = np.hypot(xx - X, yy - cy) / R
            sombra = np.clip(1.25 - np.hypot(xx - X - R * .25, yy - cy - R * .3) / R, 0, 1) ** 1.5
            img *= 1 - .45 * sombra * (d > 1)
            cab = np.clip((1 - d) * R / 1.5, 0, 1)                                          # borde suave
            luz = .62 + .38 * np.clip(-((xx - X) * .6 + (yy - cy) * .8) / R, -1, 1)         # domo
            luz = luz * (1 - .35 * np.clip((d - .75) / .25, 0, 1))                           # canto
            hexa = np.maximum.reduce([np.abs((xx - X) * np.cos(a) + (yy - cy) * np.sin(a))
                                      for a in (0, np.pi / 3, 2 * np.pi / 3)]) / R
            luz = np.where(hexa < .32, .16 + .1 * np.clip((yy - cy) / R / .32, 0, 1), luz)   # llave allen
            img = img * (1 - cab) + luz * cab
    img = cv2.resize(img, (w, h), interpolation=cv2.INTER_AREA)
    tinte = np.array([.93, .97, 1.02], np.float32)                                          # aluminio, apenas frío
    return np.clip(img[..., None] * tinte * .9, 0, 1)

def bodega_muros():
    """Muros de la Bodega: perfiles de aluminio. `pared` (80x320: en un muro de 60 px, tramos de 240)
    muestra la cara de un perfil 40x80, con dos ranuras; `pared_delgada` (48x576: en uno de 16 px,
    tramos de 192) es un perfil 20x20 de una ranura. Antes eran la foto del riel estirada a lo largo
    y se leían como rayas: ahora el perfil se dibuja y la foto solo pone el grano."""
    tw = perfil(80, 320, 2, 3, 1)
    save("bodega", "pared", tw); piece_stats("bodega pared", tw, np.ones(tw.shape[:2]), (0, 320))
    save("bodega", "pared_delgada", perfil(48, 576, 1, 4, 2))

def lab_back(F, x): return F

# ---------------------------------------------------------------- main
for name, fn in (("estantes", estantes), ("patio", patio), ("calle", calle), ("bodega", bodega)):
    if not ONLY or name in ONLY:
        fn(); print("listo", name, flush=True)
print("\n".join(LOG))
