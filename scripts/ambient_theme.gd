@tool
extends Resource
class_name AmbientTheme

## Ambiente de un nivel (ver assets/entorno/AMBIENTES.md): el fondo y el arte del
## terreno. Hay uno por ambiente en scenes/ambientes/<nombre>.tres; cada nivel toma
## el suyo de [method for_level] (la rama del LevelCatalog o un "ambient" propio).
## Lo leen el fondo (scripts/background.gd) y TerrainArt. Lo que quede vacío usa lo
## de siempre (paredazul / la madera de assets/entorno/colision).

## Fondo completo (va con fondo.gdshader). Si no mide 1280×720, el fondo se
## escala para cubrir lo mismo.
@export var background: Texture2D

@export_group("Terreno")
## Piso de un solo cuadro (tabla con ambos extremos).
@export var floor_texture: Texture2D
## Variantes de [member floor_texture] (se eligen al azar, siempre las mismas por lugar).
@export var floor_variants: Array[Texture2D] = []
## Extremo izquierdo de un piso de varios cuadros.
@export var floor_left: Texture2D
## Tramo del medio (se repite).
@export var floor_middle: Texture2D
## Variantes del tramo del medio.
@export var floor_middle_variants: Array[Texture2D] = []
## Extremo derecho.
@export var floor_right: Texture2D
## Muros.
@export var wall_texture: Texture2D
## Muros delgados (hasta TerrainArt.thin_wall_width de ancho).
@export var thin_wall_texture: Texture2D
## Cuerpo de los bloques gruesos (bajo la tabla de piso de arriba).
@export var fill_texture: Texture2D
## Probabilidad de que una pieza use una variante.
@export_range(0.0, 1.0) var variant_chance := 0.25

@export_group("Peligros")
## Arte de los peligros en este ambiente (lo lee HazardArt según su [code]kind[/code]).
## Vacío = el de siempre (púas, caca, fuego de assets/hazards).
@export var spikes_frames: SpriteFrames
@export var caca_frames: SpriteFrames
## Cuadros para las filas de adentro de una columna de caca (HazardArt apila los
## cuadros en las zonas altas): sin las rayitas de olor, que quedan solo en la punta.
## Vacío = los mismos de [member caca_frames].
@export var caca_stack_frames: SpriteFrames
@export var fire_frames: SpriteFrames

const DIR := "res://scenes/ambientes/"

## Ambiente de cada rama del mapa (prefijo del id del nivel). Un nivel puede traer
## su propio "ambient" en LevelCatalog.LEVELS (el final, el jefe, los del equipo).
const BRANCH_AMBIENT := {
	"tronco": "estantes",
	"peligro": "calle",
	"movil": "calle",
	"caja": "bodega",
	"placa": "bodega",
	"lanzar": "patio",
	"viento": "patio",
}

## Nombre del ambiente del nivel cuya raíz es [param level] ("" = ninguno): la
## metadata "ambient" de la raíz si la tiene; si no, su entrada del catálogo.
static func name_for(level: Node) -> String:
	if level == null:
		return ""
	if level.has_meta("ambient"):
		return String(level.get_meta("ambient"))
	var path := level.scene_file_path
	if path.is_empty():
		return ""
	for entry: Dictionary in LevelCatalog.LEVELS:
		if entry.scene == path:
			return _name_for_entry(entry)
	return ""

## Ambiente de una entrada de LevelCatalog: su "ambient" o el de su rama.
static func _name_for_entry(entry: Dictionary) -> String:
	if entry.has("ambient"):
		return entry.ambient
	return BRANCH_AMBIENT.get(String(entry.get("id", "")).get_slice("_", 0), "")

## Ambiente del nivel que contiene a [param node] (null = el arte de siempre): sube
## por los padres hasta dar con la raíz de un nivel que tenga ambiente. Para nodos
## que no son hijos directos de la raíz (las zonas de peligro, que son escenas).
static func for_node(node: Node) -> AmbientTheme:
	while node != null:
		var ambient := name_for(node)
		if not ambient.is_empty():
			return _load(ambient)
		node = node.get_parent()
	return null

## Ambiente del nivel cuya raíz es [param level] (null = el arte de siempre).
static func for_level(level: Node) -> AmbientTheme:
	return _load(name_for(level))

## Ambiente del nivel del catálogo con id [param level_id] (null si no tiene).
## Lo usa la pantalla de victoria (para el fondo del nivel recién ganado).
static func for_id(level_id: String) -> AmbientTheme:
	var entry := LevelCatalog.get_level(level_id)
	return null if entry.is_empty() else _load(_name_for_entry(entry))

static func _load(ambient: String) -> AmbientTheme:
	if ambient.is_empty():
		return null
	var path := DIR + ambient + ".tres"
	if not ResourceLoader.exists(path):
		push_warning("AmbientTheme: no existe " + path)
		return null
	return load(path) as AmbientTheme

## Elige [param base] o una de [param variants] según [param key] (mismo lugar =
## misma pieza, también al recargar).
func pick(base: Texture2D, variants: Array[Texture2D], key: Variant) -> Texture2D:
	if variants.is_empty() or base == null:
		return base
	var h := absi(hash(key))
	if float(h % 1000) / 1000.0 >= variant_chance:
		return base
	return variants[(h / 1000) % variants.size()]
