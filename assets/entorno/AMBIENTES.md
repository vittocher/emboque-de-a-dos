# Ambientes: fondos y piezas

Arte de los cuatro ambientes del documento "Emboque de a Dos: diseño de ambientes", hecho a partir de las fotos
CC0 / dominio público de `fotos/` (fuentes en `fotos/FUENTES.md`): recortadas, con el color llevado a la paleta de
cada ambiente (Lab: luminosidad y tono) y retocadas. Cada nivel del mapa usa el de su rama (ver "Cómo se conectan").
Todo lo genera `tools/ambientes/hacer_ambientes.py` (ver "Rehacerlos").

| Carpeta | Ramas | Ambiente |
|---|---|---|
| `estantes/` | tronco | La pieza: pared clara, repisas de libros, ventana con cortina. Usa la madera actual de `colision/`. |
| `patio/` | lanzar, viento (final al atardecer, jefe de noche) | Cielo nublado, ligustrina, cerco de tablas café, dos tendederos con ropa (el de la izquierda más alto); de noche, mucho más oscuro; plataformas de tronco con pasto. |
| `calle/` | peligros, móviles | Una hilera de casas pareadas pintadas de colores apagados, cerros detrás, postes de luz con sus cables; plataformas de solera de concreto, pilares de hormigón. |
| `bodega/` | cajas, placas | Muro de estantes con cajoncitos y cajas de lado a lado, ampolletas; plataformas de cartón con cinta, muros de perfil de aluminio (foto real). |

## Qué es cada archivo

- **`fondo.png`** (1920×1080): fondo completo para el nodo `Background` **con su shader** (`fondo.gdshader`). Viene
  "pre-compensado": el shader le baja el contraste y la saturación y el resultado en pantalla son los colores del
  documento. Como mide 1920, el Sprite va con `scale` × 2/3 (× 2/3 × 1,25 en los niveles grandes).
  Patio trae también `fondo_atardecer.png` (final) y `fondo_noche.png` (jefe).
- **Terreno** (mismo formato que `colision/`, lo usa `TerrainArt`): `piso_left` / `piso_neutral_1|2` / `piso_right`
  (320×80, se repiten a lo ancho; `neutral_2` es una variante), `piso_1|2|3` (una tabla suelta y variantes),
  `pared` (80×320, muros), `pared_delgada` (muros finos: coligüe, tubo, riel de aluminio) y `relleno` (320×320, para
  el cuerpo de bloques gruesos: ligustrina, adoquín, pila de cajas).

**Capas sueltas** (no están en el repo: el juego no las usa y `fondo.png` ya las trae compuestas). Se generan con
`hacer_ambientes.py --capas`: `fondo_lejano` (solo el fondo de todo, para parallax), `medio_*` (capa media con
transparencia; las de 960 se repiten sin costura), `frente_*` (delante del juego: cortina, hojas, cables, rack),
`soporte_*` (lo que sostiene una repisa: escuadra, rama, andamio, poste) y `decor_*` (cuadro, ventana, ropa tendida,
ampolleta, poste de luz). Esas capas **no** van con `fondo.gdshader` (ya traen su desenfoque y color).

## Reglas de color que cumplen

Medido sobre el resultado en pantalla (después del shader): fondo con luminosidad L 35–62 en la zona de juego
(mediana: estantes 47, patio 53 / atardecer 50, calle 51, bodega 39; la noche del jefe va a propósito más abajo, 24, y los
jugadores se siguen leyendo), saturación ≤ 30 %, sin rojo ni
celeste saturados; el borde de las plataformas ~25 puntos más claro que el fondo detrás (pasto del patio L 77,
canto de la solera 94, del cartón 87). La bodega no usa los colores de los canales (amarillo, celeste, rosado,
morado) y el cartón se distingue de las cajas empujables (madera color miel con contorno dorado).

## Cómo se conectan

- Un tema por ambiente en `scenes/ambientes/<nombre>.tres` (`AmbientTheme`): fondo + piezas del terreno. Hay seis:
  `estantes` (solo el fondo; el terreno sigue siendo la madera de `colision/`), `patio`, `patio_atardecer` (final),
  `patio_noche` (jefe), `calle` y `bodega`. Para cambiar una pieza en todos los niveles de un ambiente, reemplazar el
  PNG con el mismo nombre o editar el `.tres`.
- Qué ambiente usa cada nivel: el de su rama (`AmbientTheme.BRANCH_AMBIENT`: tronco → estantes, peligro y movil →
  calle, caja y placa → bodega, lanzar y viento → patio) o el `"ambient"` de su entrada en `LevelCatalog.LEVELS`
  (level_2, level_4, final, jefe). Una escena fuera del catálogo puede traer la metadata `ambient` en su raíz; sin
  nada, queda el arte de siempre (main, level_3, las pruebas, la portada).
- `TerrainArt` usa: `piso_1` (o, al azar, `piso_2` / `piso_3`) para las plataformas de una tabla; `piso_left` +
  `piso_neutral_1` (a veces `_2`) + `piso_right` para las largas; `pared` en los muros; `pared_delgada` en muros de
  30 px o menos; `relleno` en el cuerpo de los bloques gruesos. La variante depende del lugar: es siempre la misma.
- El fondo lo cambia `scripts/background.gd` al empezar el nivel (en el editor se sigue viendo `paredazul`).
- Peligros: el tema puede traer su propio arte (`spikes_frames`, `caca_frames`, `fire_frames`, SpriteFrames de
  `assets/hazards/`). Bodega y Estantes usan clavos, caca de ratón y velas; Patio y Calle, los de siempre. El viento
  todavía no cambia con el ambiente.

Importación: todo con mipmaps (el shader del fondo los usa); fondos con compresión con pérdida (calidad 0,9).
Importados pesan ~4,8 MB en total.

**Ojo con el peso:** el export web es `all_resources`, así que estas carpetas entran al build se usen o no (por eso la
compresión con pérdida). `fotos/` tiene `.gdignore` y no entra.

**Regla de los fondos** (feedback del equipo): cada fondo es UN lugar, no un collage de fotos, y todo lo que cuelga
se amarra a algo (los cables a postes, la ropa y los banderines a postes o varas). La Calle sale de una sola foto de
casas pareadas (se repite cada 3 casas; cada casa con su color) y la Bodega de un solo estante (columnas que empiezan
en repisas distintas para que no se note el espejo).

**Desenfoque:** poco, para que se note que son fotos (feedback). Las capas traen la mitad del desenfoque horneado de
antes y el shader `fondo.gdshader` va con `blur` 0,9 (antes 1,5) en `scenes/background.tscn`.

**Muros de la Bodega:** perfiles de aluminio ranurados (tipo T) dibujados por el generador (`perfil()`): cantos
redondeados, ranuras oscuras con bisel (el de la derecha brilla: luz de la izquierda), cepillado fino a lo largo y el
grano de la foto del riel (`fotos/bodega/perfil_aluminio.jpg`). Cada cuadro es un tramo: junta arriba y abajo (al
repetirse, la unión entre dos tramos; en el muro cae justo en su borde de arriba) y un tornillo de botón en cada ranura
junto a ella. `pared` (80×320, tramos de 240 en un muro de 60) es la cara de un perfil 40×80, con dos ranuras;
`pared_delgada` (48×576, tramos de 192 en un muro de 16) es un 20×20 con una. Antes eran la foto estirada a lo
largo y se leían como rayas.

## Rehacerlos

`python tools/ambientes/hacer_ambientes.py [estantes|patio|calle|bodega ...] [--capas]` (Python con numpy,
opencv-python y Pillow; sin nombres, los cuatro) reescribe los PNG de cada carpeta desde las fotos y luego hay que
reimportar en Godot. Es determinista: con las mismas fotos sale lo mismo. Los colores de cada ambiente están en el
script (paletas y `grade(...)`).
