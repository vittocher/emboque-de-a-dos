extends RefCounted
class_name LevelCatalog

## Catálogo de niveles del juego: qué escena es cada nivel, su nombre, dónde va en
## el mapa y de qué niveles depende. Es la ÚNICA lista de niveles: el mapa, el
## WinManager (id y nombre al ganar) y la pantalla de victoria la leen de acá.
##
## Desbloqueo (como en el concepto): un nivel se desbloquea al completar
## CUALQUIERA de los niveles de su "from" (o al menos "need" de ellos, si la
## entrada lo trae). El primer nivel no tiene "from": siempre está abierto.
##
## Opcionales: "special": true (nodo más grande y dorado), "rope": false (sin cuerdas en el mapa, p. ej. el final, que depende
## de niveles lejanos), "hint" (clave del texto del mapa mientras está bloqueado) y
## "throw": true (el nivel deja lanzar el emboque: LevelRules.throw_enabled en su
## escena; el mapa lo marca con un anillo verde. Va acá y no se lee de la escena para
## no cargar los 30 niveles al abrir el mapa).
##
## El NOMBRE de cada nivel está en i18n/textos.csv, con la clave LEVEL_<ID> (ver
## name_key): así se traduce como cualquier otro texto.
##
## Para agregar un nivel: crear la escena (heredando scenes/levels/level_base.tscn)
## y agregar una entrada acá. "pos" es su lugar en el mapa (1280×720).
##
## Música: cada rama tiene su cueca (MUSIC_BY_BRANCH, la rama es lo que va antes del
## "_" en el id). Una entrada con "music" usa esa pista en vez de la de su rama.

## Pista de música de cada rama (audio/musica/: un compilado de cuecas instrumentales
## libres de uso, cortado en canciones). Los menús y el mapa usan la cueca de siempre
## (SettingsManager.MENU_MUSIC).
const MUSIC_BY_BRANCH := {
	"tronco": "res://audio/musica/cueca_01.mp3",
	"peligro": "res://audio/musica/cueca_02.mp3",
	"movil": "res://audio/musica/cueca_03.mp3",
	"caja": "res://audio/musica/cueca_04.mp3",
	"placa": "res://audio/musica/cueca_05.mp3",
	"lanzar": "res://audio/musica/cueca_06.mp3",
	"viento": "res://audio/musica/cueca_07.mp3",
	# El final vuelve a la primera cueca del viaje.
	"final": "res://audio/musica/cueca_01.mp3",
	# El jefe tiene la suya, más intensa ("Vino Tinto", cueca instrumental en guitarra).
	"jefe": "res://audio/musica/jefe.mp3",
}

const LEVELS: Array[Dictionary] = [
	# --- Tronco: lo básico (moverse, la cuerda, los ganchos) ---
	{"id": "tronco_1", "scene": "res://scenes/levels/tronco_1.tscn",
		"pos": Vector2(640, 606), "from": []},
	{"id": "tronco_2", "scene": "res://scenes/levels/tronco_2.tscn",
		"pos": Vector2(640, 531), "from": ["tronco_1"]},
	{"id": "tronco_3", "scene": "res://scenes/levels/tronco_3.tscn",
		"pos": Vector2(640, 456), "from": ["tronco_2"]},
	{"id": "tronco_4", "scene": "res://scenes/levels/tronco_4.tscn",
		"pos": Vector2(640, 376), "from": ["tronco_3"]},
	# --- Rama: peligros (púas, caca, fuego) ---
	{"id": "peligro_1", "scene": "res://scenes/levels/peligro_1.tscn",
		"pos": Vector2(560, 324), "from": ["tronco_4"]},
	{"id": "peligro_2", "scene": "res://scenes/levels/peligro_2.tscn",
		"pos": Vector2(478, 274), "from": ["peligro_1"]},
	{"id": "peligro_3", "scene": "res://scenes/levels/peligro_3.tscn",
		"pos": Vector2(396, 226), "from": ["peligro_2"]},
	{"id": "level_2", "scene": "res://scenes/level_2.tscn",
		"pos": Vector2(314, 180), "from": ["peligro_3"], "ambient": "calle",
		"music": "res://audio/musica/cueca_02.mp3"},
	# --- Rama: cajas ---
	{"id": "caja_1", "scene": "res://scenes/levels/caja_1.tscn",
		"pos": Vector2(550, 408), "from": ["tronco_4"]},
	{"id": "caja_2", "scene": "res://scenes/levels/caja_2.tscn",
		"pos": Vector2(458, 434), "from": ["caja_1"]},
	{"id": "caja_3", "scene": "res://scenes/levels/caja_3.tscn",
		"pos": Vector2(366, 460), "from": ["caja_2"]},
	{"id": "level_4", "scene": "res://scenes/level_4.tscn",
		"pos": Vector2(274, 486), "from": ["caja_3"], "ambient": "bodega",
		"music": "res://audio/musica/cueca_04.mp3"},
	# --- Rama: lanzar ---
	{"id": "lanzar_1", "scene": "res://scenes/levels/lanzar_1.tscn", "throw": true,
		"pos": Vector2(722, 324), "from": ["tronco_4"]},
	{"id": "lanzar_2", "scene": "res://scenes/levels/lanzar_2.tscn", "throw": true,
		"pos": Vector2(804, 274), "from": ["lanzar_1"]},
	{"id": "lanzar_3", "scene": "res://scenes/levels/lanzar_3.tscn", "throw": true,
		"pos": Vector2(886, 226), "from": ["lanzar_2"]},
	{"id": "lanzar_4", "scene": "res://scenes/levels/lanzar_4.tscn", "throw": true,
		"pos": Vector2(968, 178), "from": ["lanzar_3"]},
	# --- Rama: placas y compuertas (sale de las cajas) ---
	{"id": "placa_1", "scene": "res://scenes/levels/placa_1.tscn",
		"pos": Vector2(424, 520), "from": ["caja_2"]},
	{"id": "placa_2", "scene": "res://scenes/levels/placa_2.tscn",
		"pos": Vector2(336, 558), "from": ["placa_1"]},
	{"id": "placa_3", "scene": "res://scenes/levels/placa_3.tscn",
		"pos": Vector2(246, 580), "from": ["placa_2"]},
	{"id": "placa_4", "scene": "res://scenes/levels/placa_4.tscn",
		"pos": Vector2(158, 610), "from": ["placa_3"]},
	# --- Rama: plataformas que se mueven (sale de los peligros) ---
	{"id": "movil_1", "scene": "res://scenes/levels/movil_1.tscn",
		"pos": Vector2(500, 188), "from": ["peligro_2"]},
	{"id": "movil_2", "scene": "res://scenes/levels/movil_2.tscn",
		"pos": Vector2(530, 108), "from": ["movil_1"]},
	{"id": "movil_3", "scene": "res://scenes/levels/movil_3.tscn",
		"pos": Vector2(450, 66), "from": ["movil_2"]},
	{"id": "movil_4", "scene": "res://scenes/levels/movil_4.tscn",
		"pos": Vector2(368, 50), "from": ["movil_3"]},
	# --- Rama: viento (sale de lanzar) ---
	{"id": "viento_1", "scene": "res://scenes/levels/viento_1.tscn",
		"pos": Vector2(888, 336), "from": ["lanzar_2"]},
	{"id": "viento_2", "scene": "res://scenes/levels/viento_2.tscn",
		"pos": Vector2(976, 374), "from": ["viento_1"]},
	{"id": "viento_3", "scene": "res://scenes/levels/viento_3.tscn",
		"pos": Vector2(1064, 406), "from": ["viento_2"]},
	{"id": "viento_4", "scene": "res://scenes/levels/viento_4.tscn",
		"pos": Vector2(1150, 440), "from": ["viento_3"]},
	# --- Final: se abre con 4 de los 6 finales de rama ---
	{"id": "final", "scene": "res://scenes/levels/final.tscn", "throw": true,
		"pos": Vector2(700, 112), "need": 4, "special": true, "rope": false,
		"hint": "MAP_HINT_FINAL", "ambient": "patio_atardecer",
		"from": ["level_2", "level_4", "lanzar_4", "placa_4", "movil_4", "viento_4"]},
	# --- Jefe: la pelea con el Tue Tue (después del final) ---
	{"id": "jefe", "scene": "res://scenes/levels/jefe.tscn", "throw":true,
		"pos": Vector2(840, 70), "special": true, "hint": "MAP_HINT_JEFE", "ambient": "patio_noche",
		"from": ["final"]},
]

## Clave de traducción del nombre del nivel (i18n/textos.csv): "LEVEL_TRONCO_1".
static func name_key(id: String) -> String:
	return "LEVEL_" + id.to_upper()

## Nombre del nivel en el idioma actual.
static func display_name(id: String) -> String:
	return Languages.text(name_key(id))

## Entrada del nivel con ese id (diccionario vacío si no existe).
static func get_level(id: String) -> Dictionary:
	for level in LEVELS:
		if level.id == id:
			return level
	return {}

## Entrada del nivel cuya escena es [param scene_path] (vacío si no está en el catálogo).
static func find_by_scene(scene_path: String) -> Dictionary:
	for level in LEVELS:
		if level.scene == scene_path:
			return level
	return {}

## Pista de música del nivel (ruta), o "" si no es un nivel del catálogo.
static func music_of(id: String) -> String:
	var level := get_level(id)
	if level.is_empty():
		return ""
	if level.has("music"):
		return level.music
	return MUSIC_BY_BRANCH.get(id.get_slice("_", 0), "")

## Pista de música de la escena [param scene_path] ("" si no es un nivel del catálogo).
static func music_for_scene(scene_path: String) -> String:
	var level := find_by_scene(scene_path)
	return "" if level.is_empty() else music_of(level.id)

## Número del nivel (1, 2, 3…) según su orden en el catálogo.
static func number_of(id: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i].id == id:
			return i + 1
	return 0

## Abierto si se completaron los niveles de los que depende (no basta con haberlo
## completado: así una partida vieja o un cambio del árbol no deja niveles
## abiertos fuera de orden).
static func is_unlocked(id: String) -> bool:
	if ScoreBoard.unlock_all:
		return true
	return _requirements_met(id, "")

## True si [param id] estaría desbloqueado aunque [param excluded] no estuviera
## completado (el mapa lo usa para saber qué desbloqueó la última victoria).
static func was_unlocked_without(id: String, excluded: String) -> bool:
	return _requirements_met(id, excluded)

static func _requirements_met(id: String, excluded: String) -> bool:
	var level := get_level(id)
	if level.is_empty():
		return false
	var from: Array = level.get("from", [])
	if from.is_empty():
		return true
	var done := from.filter(func(f: String) -> bool:
		return f != excluded and ScoreBoard.is_completed(f)).size()
	return done >= int(level.get("need", 1))

## Niveles que dependen de [param id] (las conexiones que salen de él en el mapa).
static func next_of(id: String) -> Array[String]:
	var result: Array[String] = []
	for level in LEVELS:
		if id in level.get("from", []):
			result.append(level.id)
	return result
