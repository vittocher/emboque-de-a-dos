# Guía de assets — cómo cambiar el arte y los sonidos

**Regla de oro:** cada cosa que se ve en el juego sale de **un solo archivo**. Para
cambiarla en TODOS los niveles, se reemplaza ese archivo por otro **con el mismo
nombre** (mismo formato, idealmente la misma proporción) y listo: ningún nivel
apunta directo a una imagen, todos usan las escenas reutilizables de `scenes/`,
y esas escenas apuntan a `assets/`.

Después de reemplazar un archivo, abrir el proyecto en Godot (re-importa solo) o
correr `godot --headless --import --path .`.

> No mover ni renombrar archivos fuera de Godot: si hay que moverlos, hacerlo
> desde el FileSystem del editor (mueve también el `.import` y actualiza las rutas).

## Personajes y emboque

| Qué se ve | Archivo(s) a reemplazar | Escena que lo usa | Notas |
|---|---|---|---|
| Jugador 1 (rojo) | `assets/jugadores/p1/walk/P1_WALK_01.png`, `P1_WALK_02.png`, `throw/P1_THROW.png` | `scenes/player.tscn` (vía `p1_frames.tres`) | Dibujos **mirando a la izquierda** (el código los da vuelta). `jump`, `fall`, `swing` y `push` hoy reusan esos cuadros (provisorias): para el arte definitivo, abrir `p1_frames.tres` en Godot y cambiar los cuadros de esa animación (mismo nombre). |
| Jugador 2 (azul) | `assets/jugadores/p2/...` (mismos nombres con `P2_`) | `scenes/player.tscn` (vía `p2_frames.tres`) | Igual que J1. |
| Campana | `assets/emboque/campana.png` | `scenes/campana.tscn` | Si cambia la proporción, ajustar la escala del `Sprite` en esa escena para que calce con la colisión (~18×24 px). |
| Palito | `assets/emboque/palito.png` | `scenes/palito.tscn` | Colisión 22×6 px. |
| Cuerda (en el juego y en el mapa de niveles) | `assets/emboque/cuerda.png` | `scenes/emboque.tscn`, mapa (`level_selector.gd`) | Se repite a lo largo: tiene que ser "seamless" horizontal. |

## Terreno y fondo

| Qué se ve | Archivo(s) | Dónde | Notas |
|---|---|---|---|
| Pisos y plataformas | `assets/entorno/colision/piso.png` (tabla sola), `piso_left.png` + `piso_neutral.png` (se repite) + `piso_right.png` | `scenes/terrain_art.tscn` | TerrainArt viste **todos** los bloques de todos los niveles. Proporción 4:1. |
| Muros y el cuerpo de los bloques gruesos | `assets/entorno/colision/pared.png` | `scenes/terrain_art.tscn` | Proporción 1:4 (vertical). |
| Compuertas | `pared.png` (como un muro) + franjas del color de su canal | `scenes/gate.tscn` | Los colores de canal están en `scripts/mechanisms/channel.gd` (`COLORS`). |
| Plataformas móviles y cuencos | las piezas de piso | `scenes/moving_platform.tscn`, `scenes/bowl.tscn` | |
| Fondo de los niveles | `assets/entorno/fondo/paredazul.png` | `scenes/background.tscn` | 1280×720. |

## Peligros (animados, 3 cuadros a 9 FPS)

| Qué | Archivos | Escena |
|---|---|---|
| Púas (matan al jugador) | `assets/hazards/jugadores/spikes_1..3.png` | `scenes/player_death_zone.tscn` |
| Caca (mata al emboque) | `assets/hazards/emboques/caca_1..3.png` | `scenes/emboque_death_zone.tscn` |
| Fuego (mata a los dos) | `assets/hazards/ambos/fuego_1..3.png` | `scenes/both_death_zone.tscn` |

Los cuadros se repiten a lo ancho de la zona sin deformarse (`HazardArt`). En una zona más alta que ancha (columna de
fuego, caca colgante) se apilan hacia arriba, cada uno pisando al de abajo; las púas no se apilan. Las filas de adentro
de una columna de caca de ratón usan `emboques/caca_raton_pila_1..3.png` (granos amontonados, sin rayitas de olor): las
rayitas quedan solo en la punta. Un arte nuevo con algo que no debe repetirse en cada fila puede traer su versión "pila"
del mismo modo (`caca_stack_frames` del ambiente o `stack_frames` del nodo `Art`).

**Por ambiente:** un ambiente puede usar otros peligros. Hoy la **Bodega** (cajas, placas, level_4) usa
`jugadores/clavos_1..3.png`, `emboques/caca_raton_1..3.png` y `ambos/velas_1..3.png` (cada uno con su
`*_frames.tres`); se asignan en `scenes/ambientes/bodega.tres` (grupo "Peligros": `spikes_frames`, `caca_frames`,
`fire_frames`). Para darle peligros propios a otro ambiente: 3 PNG cuadrados (320×320, transparentes, el dibujo
apoyado abajo), un `SpriteFrames` como los de arriba y asignarlo en el `.tres` del ambiente. Los PNG se optimizan
sin pérdida (oxipng) y se importan con mipmaps (se dibujan chicos).

**Brillo y sombra de los peligros** (en el nodo `Art` de cada escena de arriba, grupos "Brillo" y "Halo" del
Inspector): el fuego tiene un **brillo rojo** que parpadea y la caca uno **verde** que respira (`glow_color`: el
alfa es la intensidad; `glow_radius`, `glow_flicker`, `glow_breathe`; `glow_front` = cuánto tiñe también al
terreno y a los jugadores cercanos; `glow_core` = degradado: la luz vale `glow_core` × alfa en el centro de la
zona y baja hasta 0 en el borde del radio, con la curva `glow_core_power`). Las púas tienen una **sombra oscura con su forma** (`halo_color`,
`halo_blur`, `halo_grow`). Se ven en el editor al abrir un nivel.

## Sombras (para que todo se despegue del fondo)

Se calculan solas a partir del dibujo: al cambiar un PNG, su sombra cambia con él.

- **Terreno:** cada bloque proyecta una sombra difusa hacia abajo a la derecha + un oscurecimiento parejo
  alrededor (oclusión ambiental). Se ajusta en `scenes/terrain_art.tscn`, grupo "Sombra".
- **Extremos, cuerda, cajas, sopaipillas, ganchos, placas:** un nodo `DropShadow` hijo del sprite copia el
  dibujo, oscuro y difuminado (`shadow_offset`, `blur`, `color`, `grow`).
- **Fondo:** se dibuja más plano, apenas desenfocado y con las esquinas más oscuras (material de
  `scenes/background.tscn`: `blur`, `contrast`, `saturation`, `brightness`, `vignette`), para que los
  personajes se lean primero. Un fondo nuevo pasa por el mismo filtro.
- **Personajes:** un poco más saturados y contrastados (material del `Sprite` en `scenes/player.tscn`) y con
  una sombra suave alrededor (`DropShadow`).
- **Jugadores:** una sombra ovalada **permanente** en el piso bajo ellos (`ContactShadow` en
  `scenes/player.tscn`): en el aire se achica y aclara, y marca dónde van a caer. Los extremos tienen una
  igual, solo cuando están cerca del piso.

## Objetos

| Qué | Archivo(s) | Escena | Notas |
|---|---|---|---|
| Caja | `assets/props/caja/caja.png` | `scenes/push_box.tscn` | 64×64 px en el juego. Se dibuja más cálida y con un contorno dorado que late (material del nodo `Sprite`: tono, saturación, brillo, contorno), para distinguirla del terreno. Si el arte nuevo ya se distingue solo, bajar esos valores. |
| Gancho | `assets/props/enganche/hoyo.png` | `scenes/hook_point.tscn` | ~36 px. |
| Sopaipilla (coleccionable; también en el mapa y la victoria) | `assets/props/puntos/sopaipilla_1..3.png` | `scenes/collectible.tscn` | |
| Placa de presión | `assets/props/placa/placa_base.png` (base) y `placa_tapa.png` (tapa) | `scenes/pressure_plate.tscn` | La **tapa se tiñe** con el color del canal: dibujarla en gris claro/blanco. |
| Rayitas de viento | `assets/props/viento/rafaga.png` | `scenes/wind_zone.tscn` | Blanca con transparencia; se tiñe y se mueve sola. |

## El Tue Tue (jefe del último nivel)

Hay **dos diseños** y se elige con **`look`** en el Inspector del nodo `TueTue` (en `scenes/boss/tue_tue.tscn` o en
el nivel `scenes/levels/jefe.tscn`): **"Cabeza (transformado)"** (el que se usa) o **"Pájaro"** (el primer boceto,
guardado por si se vuelve a él). El cambio también pone las partículas al pegarle y el ícono de la barra de vida.
Los dos son **provisorios**, dibujados por código (`tools/generate_tuetue_art.py`). Para el definitivo,
reemplazar los PNG con el mismo nombre (dibujado **de frente**, centrado en la cabeza; si cambia el tamaño del
cuadro, ajustar la escala en `LOOKS` de `scripts/boss/tue_tue.gd`).

**Cabeza transformada** (como en el video de la intro: cabeza verde que vuela con orejas de murciélago, estilo papel
recortado), en `assets/enemigos/tue_tue/` (cuadros de 640×380 px, en el juego a escala 0,42):

| Qué | Archivo(s) | Notas |
|---|---|---|
| Vuelo (aleteo de las orejas, 8 FPS) | `vuelo_1.png`, `vuelo_2.png`, `vuelo_3.png` (orejas arriba, al medio, abajo) | Animación `fly` de `tue_tue_frames.tres` (orden 1-2-3-2). Al atacar aletea al doble. |
| Grito (aviso de ataque, 0,6 s) | `grito.png` | Boca abierta con lengua, cejas enojadas, ojos rojos: viene una picada, una ráfaga o la caída. |
| Trocitos de papel al pegarle | `trozo.png` | Partículas `Feathers`. |
| Vida en la barra del HUD | `vida.png` | Cabecita; las vidas perdidas se apagan. |

**Pájaro** (alternativo), en `assets/enemigos/tue_tue/alternativos/pajaro/`: `vuelo_1..3.png` + `grito.png`
(`pajaro_frames.tres`, 360×280 a escala 0,5), `pluma.png` (partículas) y `vida.png` (pluma dorada).

Los dos usan `assets/enemigos/tue_tue/estrella.png` (estrellitas de mareado, `Art/Stars`) y las rayitas de la ráfaga
`assets/props/viento/rafaga.png` (`GustFx`). La barra de vida es `scenes/boss/boss_bar.tscn` (madera morada, mismo
shader que el puntaje).

Sonidos: `tuetue.wav` (su grito: dos silbidos que caen), `boss_hit.wav` (golpe + graznido + aleteo), `gust.wav`
(ráfaga) y `swoop.wav` (picada). Ver la tabla de sonidos.

## Celebración del emboque

Al embocar salen dos efectos de partículas, sin imágenes (formas dibujadas por shader): se ajustan abriendo la
escena y tocando cada `CPUParticles2D` en el Inspector (cantidad, velocidad, colores en `Color Ramp` /
`Color Initial Ramp`, tamaño en `Scale`).

| Qué | Escena | Notas |
|---|---|---|
| Destello y estrellitas doradas alrededor del emboque | `scenes/fx/emboque_burst.tscn` | `Flash` (destello inicial), `Burst` (estallido), `Sparkle` (destellos que quedan). La forma de estrella está en `shaders/destello.gdshader` (rayos, tamaño del centro). |
| Subida de tensión (antes de embocar) | `scenes/fx/tension_fx.tscn` | En el Inspector de la raíz: en cuánto cae el silencio antes del golpe (la música se corta de golpe justo antes del click; cuánto antes se ajusta en `silence_lead` del `WinManager`), cuánto bajan los demás efectos, fuerza de la viñeta (oscurecer bordes) y color/tamaño/latido del halo dorado de los extremos. |
| Confetti y chispas en pantalla | `scenes/fx/win_confetti.tscn` | Salen de las esquinas de abajo (`ConfettiLeft/Right`, `SparksLeft/Right`). Colores del confetti: `Color Initial Ramp` (hoy bandera chilena + dorado). Para usar un dibujo propio de papelito o chispa, ponerlo en `Texture` (blanco: se tiñe solo). |

El "click" de zoom de la cámara y las piezas pegadas se ajustan en el Inspector del `CloseupManager` (grupo
"Click al embocar") y del `WinManager` (grupo "Celebración") de cada nivel.

## Menús

| Qué | Archivo | Escena | Notas |
|---|---|---|---|
| Portada del menú principal (título y controles dibujados) | `assets/ui/portada.png` (español) y `assets/ui/en/portada.png` (inglés) | `scenes/ui/main_menu.tscn` | Es el patio de fonda al atardecer (ambiente de los niveles) y se **genera**: el título, los personajes, el emboque y los controles salen de la portada original del equipo (`assets/ui/alternativos/portada_original.png` y `en/portada_original.png`). El título lo reescribe `tools/portada/titulo.py` a pincel (fuente Knewave en `tools/portada/fuentes/`, licencia OFL; colores, tamaño y giro arriba del script). Para cambiar algo de eso, editar la original y correr `tools/portada/hacer_portada.sh`; para una portada hecha a mano, reemplazar directo `portada.png` (1920×1080). |
| Menú de pausa | `assets/ui/pause_menu.webp` (español) y `assets/ui/en/pause_menu.webp` (inglés) | `scenes/ui/pause_menu.tscn` | Ver "Menú de pausa" en CLAUDE.md. Los botones pintados tienen que quedar en el mismo lugar en todos los idiomas. |
| Banderas de idioma (al lado del nombre en el botón de idioma del menú, en Ajustes y en la pausa) | `assets/ui/banderas/es.svg` (Chile) y `assets/ui/banderas/en.svg` (Reino Unido) | `Languages.flag_of` | SVG en 3:2; se importan al doble de tamaño con mipmaps. Una bandera por código de idioma: un idioma nuevo solo necesita su `<código>.svg`. |
| Fuentes de la interfaz | `assets/ui/fuentes/` (`titulo.tres` = Titan One, `texto.tres` = Barlow Semi Condensed SemiBold, `texto_negrita.tres` = Barlow Bold; licencia OFL, con su `OFL_*.txt`) | todo el juego (`texto.tres` es la fuente por defecto del proyecto) | Para cambiar una fuente en todo el juego: poner el `.ttf` nuevo en esa carpeta y cambiar el `base_font` del `.tres`. Que tenga ñ, tildes y ¡. |
| Paneles de madera con cuerda | `assets/ui/panel_cuerda.png` (384×384, 9 partes: margen 42, sombra 14) | `scenes/ui/panel_cuerda.tres` (Ajustes, pausa, victoria), `controls_panel.tscn`, `level_hint.tscn` | Se **genera** (`py -3.12 tools/ui/hacer_ui.py`). Si se reemplaza a mano: bordes y centro tienen que repetirse sin costura cada 300 px. |
| Banderines de la victoria | `assets/ui/banderines.png` (1920×300) | `scenes/ui/victory.tscn` | Se genera con `tools/ui/hacer_ui.py`. |
| Fondo de la victoria | (el `fondo.png` del ambiente del nivel ganado) | `scripts/ui/victory.gd` | Cambia solo con el ambiente. |
| Fondo del mapa de niveles | `assets/ui/mapa_fondo.png` (1920×1080) | `scenes/ui/level_selector.tscn` | Se **genera** con los fondos de los ambientes (`py -3.12 tools/mapa/hacer_mapa.py`): una cuña por ambiente, alineadas con las ramas del mapa. Si se reemplaza a mano, que cada rama quede sobre su ambiente. |
| Botones de madera, nodos del mapa | (procedurales: `shaders/madera_boton.gdshader`) | `scenes/ui/boton_madera.tscn`, `scenes/ui/level_node.tscn` | Colores de la madera en los parámetros del shader. |
| Video de intro | `video/intro.ogv` | `scenes/ui/intro.tscn` | Arrastrar el video (mp4…) sobre `tools/convertir_video.bat` y listo. Ver `video/README.md`. |

### Imágenes con texto en otros idiomas

Las imágenes que traen **texto dibujado** (portada y menú de pausa) tienen una versión
por idioma: el **mismo nombre** dentro de una subcarpeta con el código del idioma
(`assets/ui/en/portada.png`). El juego la elige sola según el idioma; si falta, usa la
original en español. Las de inglés que hay hoy son **provisorias** (el arte original
con el texto reescrito por código, con fuentes parecidas): conviene que diseño haga
las definitivas con el mismo encuadre.

Los textos del juego (botones, menús, nombres de niveles) **no** son imágenes: están
en `i18n/textos.csv` (una columna por idioma).

## Sonidos (`audio/`)

Todos los efectos están en `audio/sfx/` y registrados en `scripts/sfx.gd` (`SOUNDS`:
nombre → archivo + volumen). Reemplazar el archivo con el mismo nombre (WAV u OGG).

| Archivo | Cuándo suena |
|---|---|
| `step.wav` | Pasos al caminar |
| `jump.wav` | Salto (y al lanzarse desde la cuerda, más agudo) |
| `die.wav` | Al morir |
| `hook.wav` | Al engancharse |
| `swing.wav` | Pasada del balanceo |
| `box_push.wav` | Loop al arrastrar una caja |
| `grab.wav` / `throw.wav` | Tomar / lanzar el emboque |
| `plate.wav` | Placa de presión (al pisar y al soltar, más agudo) |
| `gate.wav` | Compuerta que se mueve |
| `wind.wav` | Loop de las corrientes de aire |
| `emboque_click.wav` | Al embocar: el "click" del palito entrando en la campana |
| `sparkle.wav` | Al embocar: brillo sutil de las partículas doradas |
| `confetti_pop.wav` | Al embocar: pop del confetti desde las esquinas |
| `tuetue.wav` | Grito del Tue Tue (al aparecer, al avisar un ataque, al escapar) |
| `boss_hit.wav` | Al pegarle al Tue Tue (y, más agudo y bajo, cuando su picada empuja a alguien) |
| `gust.wav` | Ráfaga del Tue Tue (y cuando en la cima desparrama los extremos) |
| `swoop.wav` | Picada del Tue Tue |
| `ui_hover.wav` | Interfaz: mouse encima de un botón / mover el foco con flechas (muy corto y suave) |
| `ui_click.wav` | Interfaz: apretar un botón (más agudo al prender una casilla) |
| `ui_confirm.wav` | Interfaz: Jugar, entrar a un nivel, Continuar (el sonido "especial") |
| `ui_back.wav` | Interfaz: Volver, Menú principal, Esc |
| `ui_locked.wav` | Mapa: elegir un nivel bloqueado |
| `ui_tick.wav` | Sliders de volumen y conteo del puntaje en la victoria (se le cambia el tono) |
| `ui_open.wav` | Abrir la pausa (al cerrarla suena más grave) |
| `ui_unlock.wav` | Nivel nuevo desbloqueado en el mapa / récord nuevo |
| `audio/cueca.ogg` | Música de los menús, el mapa y la intro |
| `audio/musica/jefe.mp3` | Música del jefe (el Tue Tue) |
| `audio/musica/cueca_01..07.mp3` | Música de cada rama de niveles (qué rama usa cuál: `MUSIC_BY_BRANCH` en `scripts/level_catalog.gd`). Para cambiar una, reemplazar el archivo con el mismo nombre (MP3 u OGG; si cambia la extensión, cambiar la ruta ahí). Se repite en loop: conviene que termine con un fundido corto. |

Los efectos actuales son placeholders sintetizados con `tools/generate_sfx.py`.

## Hacer un nivel nuevo (para diseño)

1. *Scene → New Inherited Scene* desde `scenes/levels/level_base.tscn` (ya trae
   fondo, cámara, muros laterales, jugadores, emboques, victoria, pausa, puntaje).
2. Agregar bloques (`scenes/block.tscn`, con su `size` en el Inspector), ganchos,
   peligros, cajas, placas, compuertas, plataformas, viento, cuencos y sopaipillas.
3. Mover `Player1` / `Player2` a su inicio (en el aire: el extremo nace 170 px
   debajo de la mano).
4. Agregar el nivel a `scripts/level_catalog.gd` (aparece solo en el mapa).
