"""Fondo del mapa de niveles (assets/ui/mapa_fondo.png, 1920x1080) armado con los fondos de los
ambientes: una cuña por rama que sale del nivel 4 (donde se bifurca el árbol), separadas por
listones de madera. Calle arriba a la izquierda (peligros y móviles), Bodega abajo a la izquierda
(cajas y placas), Estantes abajo (el tronco), Patio a la derecha (lanzar y viento) y arriba el cielo
del final (atardecer, con banderines) que pasa a la noche del jefe (con luna).

Uso (desde la raíz del proyecto):  py -3.12 tools/mapa/hacer_mapa.py
Necesita Python con Pillow, numpy y OpenCV. Si se mueven los nodos del mapa (LevelCatalog.LEVELS,
"pos"), revisar HUB y los RAYOS: cada rayo tiene que pasar entre las ramas, no por encima de un nodo.
Si cambian los fondos de los ambientes (assets/entorno/), volver a correrlo."""
import os
import numpy as np
import cv2
from PIL import Image

ENT = "assets/entorno"
OUT = "assets/ui/mapa_fondo.png"
W, H = 1920, 1080
K = 1.5                                   # mapa (1280x720) -> imagen
HUB = np.array([640, 376]) * K           # nivel 4

# Rayos desde el nivel 4 hasta el borde (coordenadas del mapa), en orden de ángulo. Entre dos
# rayos seguidos queda una cuña: (rayo de partida, ambiente).
RAYOS = [(600, 0), (1150, 0), (1280, 600), (520, 720), (0, 340)]
CUNAS = ["cielo", "patio", "estantes", "bodega", "calle"]

# Qué parte de cada fondo se ve en su cuña: corrimiento (dx, dy) en px de la imagen.
CORRE = {"calle": (0, 0), "bodega": (-160, 190), "estantes": (0, 170), "patio": (0, 0),
         "atardecer": (0, 0), "noche": (-170, 0)}


def load(rel):
    return np.asarray(Image.open(os.path.join(ENT, rel)).convert("RGB")).astype(np.float32) / 255


def luma(c):
    return c[..., 0] * .299 + c[..., 1] * .587 + c[..., 2] * .114


def pantalla(P):
    """Lo que hace fondo.gdshader (los fondos vienen pre-compensados): contraste 0,6 y
    saturación 0,75, con un desenfoque mínimo."""
    c = cv2.GaussianBlur(P, (0, 0), .6)
    m = P.mean((0, 1))
    c = m + (c - m) * .6
    l = luma(c)[..., None]
    return np.clip(l + (c - l) * .75, 0, 1)


def corrido(img, dx, dy):
    """Corre la imagen sin dejar huecos (repite el borde)."""
    M = np.float32([[1, 0, dx], [0, 1, dy]])
    return cv2.warpAffine(img, M, (W, H), borderMode=cv2.BORDER_REFLECT)


def angulo(x, y):
    return np.arctan2(y - HUB[1], x - HUB[0])


def main():
    fondos = {}
    for nombre, rel in (("calle", "calle/fondo.png"), ("bodega", "bodega/fondo.png"),
                        ("estantes", "estantes/fondo.png"), ("patio", "patio/fondo.png"),
                        ("atardecer", "patio/fondo_atardecer.png"), ("noche", "patio/fondo_noche.png")):
        fondos[nombre] = corrido(pantalla(load(rel)), *CORRE[nombre])
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # El cielo pasa del atardecer (final) a la noche (jefe) entre los dos nodos.
    t = np.clip((xx - 1110) / 160, 0, 1)
    t = (t * t * (3 - 2 * t))[..., None]
    fondos["cielo"] = fondos["atardecer"] * (1 - t) + fondos["noche"] * t

    # Cuñas: por ángulo alrededor del nivel 4 (arctan2 con y hacia abajo crece en sentido horario).
    ang = angulo(xx, yy)
    rayos = [angulo(x * K, y * K) for x, y in RAYOS]
    img = np.zeros((H, W, 3), np.float32)
    for i, amb in enumerate(CUNAS):
        a0, a1 = rayos[i], rayos[(i + 1) % len(rayos)]
        d = (ang - a0) % (2 * np.pi)
        m = d < (a1 - a0) % (2 * np.pi)
        img[m] = fondos[amb][m]

    # Más apagado y oscuro que en el juego: el mapa es el fondo de nodos y cuerdas.
    l = luma(img)[..., None]
    img = (l + (img - l) * .85) * .78
    # Viñeta y oscurecido abajo (el panel con el nombre del nivel) y en las esquinas de arriba.
    d = np.hypot(xx / W - .5, (yy / H - .5) * .75) * 2
    img *= (1 - .35 * np.clip((d - .5) / .7, 0, 1) ** 1.5)[..., None]
    img *= (1 - .45 * np.clip((yy - 880) / 200, 0, 1) ** 1.2)[..., None]

    # Listones de madera entre las cuñas, con su sombra.
    som = np.zeros((H, W), np.uint8)
    lis = np.zeros((H, W), np.uint8)
    luz = np.zeros((H, W), np.uint8)
    for x, y in RAYOS:
        p0 = (int(HUB[0]), int(HUB[1]))
        v = np.array([x * K, y * K]) - HUB
        p1 = tuple((HUB + v / np.linalg.norm(v) * 2600).astype(int))
        cv2.line(som, (p0[0] + 6, p0[1] + 9), (p1[0] + 6, p1[1] + 9), 255, 20, cv2.LINE_AA)
        cv2.line(lis, p0, p1, 255, 14, cv2.LINE_AA)
        n = np.array([-v[1], v[0]]) / np.linalg.norm(v)            # canto claro hacia la luz
        if n[1] > 0:
            n = -n
        o = (n * 4).astype(int)
        cv2.line(luz, (p0[0] + o[0], p0[1] + o[1]), (p1[0] + o[0], p1[1] + o[1]), 255, 3, cv2.LINE_AA)
    som = cv2.GaussianBlur(som.astype(np.float32) / 255, (0, 0), 7)
    img *= (1 - .55 * som)[..., None]
    rng = np.random.default_rng(3)
    veta = cv2.resize(rng.standard_normal((H // 3, W // 40)).astype(np.float32), (W, H)) * .06
    madera = np.array([0.42, 0.28, 0.17], np.float32) * (1 + veta)[..., None]
    a = (lis.astype(np.float32) / 255)[..., None]
    img = img * (1 - a) + madera * a
    a = (luz.astype(np.float32) / 255 * (lis > 128))[..., None]
    img = img * (1 - a) + np.array([0.66, 0.48, 0.31], np.float32) * a

    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(OUT, optimize=True)
    print("listo:", OUT)


if __name__ == "__main__":
    main()
