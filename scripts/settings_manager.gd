extends Node

## AUTOLOAD (SettingsManager). Volumen (general/música/efectos), pantalla completa,
## idioma (ver Languages) y persistencia. Los buses "Music" y "SFX" vienen en res://default_bus_layout.tres
## (Godot lo carga al arrancar); _ensure_buses() solo es un respaldo.

const SETTINGS_PATH := "user://settings.cfg"
## Música de los menús, el mapa y la intro. Cada nivel tiene la de su rama
## (LevelCatalog.MUSIC_BY_BRANCH); cambia sola al cambiar de escena (_on_scene_changed).
const MENU_MUSIC := "res://audio/cueca.ogg"
## Escenas que no cambian la música: siguen con la del nivel del que vienen.
const KEEP_MUSIC_SCENES := ["res://scenes/ui/victory.tscn"]
## Duración del fundido cruzado al pasar de una pista a otra (segundos reales).
const MUSIC_CROSSFADE := 1.2
const DEFAULT_MASTER_VOLUME := 1.0
const DEFAULT_MUSIC_VOLUME := 1.0
## Ganancia fija de la música (lineal) bajo el slider: las pistas sonaban muy fuertes y obligaban a
## bajarlas al entrar. Con el slider al 100 %, la música suena a un tercio (−9,5 dB).
const MUSIC_BASE_GAIN := 1.0 / 3.0
const DEFAULT_SFX_VOLUME := 1.0
const DEFAULT_FULLSCREEN := false
## Nombres de los buses de audio (Master es el bus 0 del motor). Music y SFX
## envían a Master: así Master queda como fader general y Music/SFX se balancean
## aparte.
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

var master_volume: float = DEFAULT_MASTER_VOLUME
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var fullscreen: bool = DEFAULT_FULLSCREEN
## Código del idioma (ver Languages). Vacío hasta cargar: la primera vez se usa
## el del sistema si el juego lo tiene.
var language: String = ""

var _music_player: AudioStreamPlayer      # el que suena
var _music_fading: AudioStreamPlayer      # el anterior, apagándose en el fundido cruzado
var _music_tween: Tween
var _music_path := ""                     # pista actual
var _music_positions := {}                # ruta → segundo donde quedó (al volver, sigue de ahí)
var _music_pitch := 1.0
## true mientras alguien (la intro) pidió silencio.
var _music_held := false
var _music_duck_db := 0.0  # bajada temporal de la música (subida de tensión del emboque)
var _sfx_duck_db := 0.0    # bajada temporal de los efectos (ídem)

func _ready() -> void:
	_ensure_buses()
	_load_settings()
	_apply_settings()
	# La música se elige diferido: si la escena de arranque es la intro, alcanza a
	# pedir silencio (stop_music) antes de que suene el primer instante.
	_start_music.call_deferred()
	get_tree().scene_changed.connect(_on_scene_changed)

func _exit_tree() -> void:
	for player in [_music_player, _music_fading]:
		if player != null:
			player.stop()

## Respaldo: crea los buses Music y SFX si faltaran (p. ej. si alguien borra
## default_bus_layout.tres). OJO: en web, un bus creado en runtime deja el audio
## mudo (el motor web los desordena), así que el layout tiene que existir; esto
## solo evita errores en escritorio.
func _ensure_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume("Master", master_volume)
	_save_settings()

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(MUSIC_BUS, music_volume)
	_save_settings()

func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(SFX_BUS, sfx_volume)
	_save_settings()

func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_window_mode()
	_save_settings()

## Cambia el idioma de todo el juego (los textos en pantalla se actualizan solos).
func set_language(code: String) -> void:
	if not Languages.available().has(code):
		code = Languages.DEFAULT
	language = code
	TranslationServer.set_locale(language)
	_save_settings()

## Pasa al idioma siguiente de la lista (botón de idioma del menú principal).
func cycle_language() -> void:
	set_language(Languages.next_after(language))

## Restaura volúmenes y pantalla (el idioma se mantiene: no es un "valor").
func reset_to_defaults() -> void:
	master_volume = DEFAULT_MASTER_VOLUME
	music_volume = DEFAULT_MUSIC_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	fullscreen = DEFAULT_FULLSCREEN
	_apply_settings()
	_save_settings()

func _apply_settings() -> void:
	_apply_bus_volume("Master", master_volume)
	_apply_bus_volume(MUSIC_BUS, music_volume)
	_apply_bus_volume(SFX_BUS, sfx_volume)
	# En web el navegador solo deja entrar a pantalla completa tras un clic o
	# tecla: el juego arranca en ventana (se activa desde Ajustes).
	if OS.has_feature("web"):
		fullscreen = false
	else:
		_apply_window_mode()
	if language == "" or not Languages.available().has(language):
		language = Languages.system_default()
	TranslationServer.set_locale(language)

func _apply_bus_volume(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	# maxf evita -inf en linear_to_db(0), que silenciaría el bus para siempre.
	var db := linear_to_db(maxf(value, 0.0001))
	if bus_name == MUSIC_BUS:
		db += linear_to_db(MUSIC_BASE_GAIN) + _music_duck_db
	elif bus_name == SFX_BUS:
		db += _sfx_duck_db
	AudioServer.set_bus_volume_db(idx, db)

func _apply_window_mode() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if fullscreen
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	get_window().mode = (
		Window.MODE_FULLSCREEN
		if fullscreen
		else Window.MODE_WINDOWED
	)

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	master_volume = clampf(
		float(config.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)),
		0.0,
		1.0
	)
	music_volume = clampf(
		float(config.get_value("audio", "music_volume", DEFAULT_MUSIC_VOLUME)),
		0.0,
		1.0
	)
	sfx_volume = clampf(
		float(config.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)),
		0.0,
		1.0
	)
	fullscreen = bool(config.get_value("display", "fullscreen", DEFAULT_FULLSCREEN))
	language = String(config.get_value("general", "language", ""))

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("general", "language", language)
	config.save(SETTINGS_PATH)

func _start_music() -> void:
	var track := _track_for_scene(get_tree().current_scene)
	play_track(track if track != "" else MENU_MUSIC, 0.0)

## Pista que corresponde a [param scene] ("" = seguir con la que suena).
func _track_for_scene(scene: Node) -> String:
	if scene == null:
		return ""
	var path := scene.scene_file_path
	if path in KEEP_MUSIC_SCENES:
		return ""
	var track := LevelCatalog.music_for_scene(path)
	if track != "":
		return track
	# Menús, mapa e intro: la cueca de siempre. Escenas fuera del catálogo (niveles
	# de prueba) siguen con lo que sonaba.
	return MENU_MUSIC if path.begins_with("res://scenes/ui/") else ""

func _on_scene_changed() -> void:
	play_track(_track_for_scene(get_tree().current_scene))

## Pasa a la pista [param path] con un fundido cruzado de [param fade_time] s.
## Si ya es la que suena, no hace nada (morir o reintentar no la reinicia). Cada
## pista sigue desde donde quedó la última vez que sonó.
func play_track(path: String, fade_time: float = MUSIC_CROSSFADE) -> void:
	if path == "" or path == _music_path:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("No se pudo cargar la música: %s" % path)
		return
	if "loop" in stream:
		stream.loop = true
	if _music_tween != null:
		_music_tween.kill()
	if _music_fading != null:
		_music_fading.queue_free()
		_music_fading = null
	if _music_player != null:
		if _music_player.playing:
			_music_positions[_music_path] = _music_player.get_playback_position()
		_music_fading = _music_player
	_music_path = path
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = stream
	_music_player.bus = MUSIC_BUS
	_music_player.pitch_scale = _music_pitch
	# Sigue sonando en la pausa (si no, el volumen de música no se oye al ajustarlo).
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_player)
	if _music_held:
		_drop_fading()
		return
	_music_player.play(_resume_position(path, stream))
	_fade_music(fade_time)

## Funde la pista actual hacia arriba y la anterior (si hay) hacia abajo.
func _fade_music(fade_time: float) -> void:
	if fade_time <= 0.0:
		_set_music_mix(1.0)
		_drop_fading()
		return
	_set_music_mix(0.0)
	# Tiempo real y también en la pausa (la cámara lenta del closeup no lo alarga).
	_music_tween = create_tween().set_ignore_time_scale(true)
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_method(_set_music_mix, 0.0, 1.0, fade_time)
	_music_tween.tween_callback(_drop_fading)

## 0 = solo la pista anterior, 1 = solo la nueva (en volumen lineal, sin hueco al medio).
func _set_music_mix(t: float) -> void:
	if _music_player != null:
		_music_player.volume_db = linear_to_db(maxf(t, 0.0001))
	if _music_fading != null:
		_music_fading.volume_db = linear_to_db(maxf(1.0 - t, 0.0001))

func _drop_fading() -> void:
	if _music_fading != null:
		_music_fading.queue_free()
		_music_fading = null

func _resume_position(path: String, stream: AudioStream) -> float:
	var pos: float = _music_positions.get(path, 0.0)
	var length := stream.get_length()
	# Muy cerca del final, mejor desde el principio (si no, suena un segundo y vuelve).
	return 0.0 if length > 0.0 and pos > length - 5.0 else pos

## Pista que suena (ruta). Útil para tests.
func current_track() -> String:
	return _music_path

## Detiene la música (la intro la apaga mientras corre el video).
func stop_music() -> void:
	_music_held = true
	if _music_tween != null:
		_music_tween.kill()
	_drop_fading()
	if _music_player != null:
		_music_player.stop()

## Tono/velocidad de la música (1 = normal; menos = más lenta y grave, como una
## cinta frenada). Lo usa el CloseupManager para que la cámara lenta del emboque
## también se escuche; al salir del nivel vuelve a 1.
func set_music_pitch(pitch: float) -> void:
	_music_pitch = clampf(pitch, 0.05, 4.0)
	for player in [_music_player, _music_fading]:
		if player != null:
			player.pitch_scale = _music_pitch

## Baja temporalmente la música (dB, 0 = normal) sin tocar el volumen elegido en
## Ajustes: la usa la subida de tensión del emboque (TensionFx) para que el click
## suene en el silencio. Se aplica sobre el bus Music.
func set_music_duck(db: float) -> void:
	_music_duck_db = minf(db, 0.0)
	_apply_bus_volume(MUSIC_BUS, music_volume)

## Igual que set_music_duck, para el bus de efectos (SFX).
func set_sfx_duck(db: float) -> void:
	_sfx_duck_db = minf(db, 0.0)
	_apply_bus_volume(SFX_BUS, sfx_volume)

## Vuelve a sonar la música tras stop_music (la pista actual, desde donde quedó),
## con fundido de entrada opcional. No hace nada si ya está sonando.
func play_music(fade_in_time: float = 0.0) -> void:
	_music_held = false
	if _music_player == null or _music_player.playing:
		return
	_music_player.play(_resume_position(_music_path, _music_player.stream))
	_fade_music(fade_in_time)
