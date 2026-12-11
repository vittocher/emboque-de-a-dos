extends Node2D
class_name Emboque

## Media mitad del emboque: un extremo con peso (palito o campana) que cuelga
## del jugador por una cuerda. El extremo es un RigidBody2D (RopeEnd) con física
## real: se balancea, rota sobre sí mismo y colisiona con el otro extremo.
## La cuerda se dibuja como una línea visual que sigue al extremo.
## En niveles con LevelRules.throw_enabled el jugador además puede tomar el
## extremo en la mano, apuntar y lanzarlo, y recogerlo rápido con la misma tecla
## de lanzar (ver "Tomar y lanzar").

## Nodo del que cuelga la cuerda (la "mano" del jugador).
@export var anchor_node: NodePath
## Prefijo de acciones del Input Map ("p1" o "p2").
@export var input_prefix: String = "p1"
## Escena del extremo (palito.tscn o campana.tscn). Se instancia como RopeEnd.
@export var end_scene: PackedScene
## Tipo de extremo, para que el WinManager sepa cuál es cuál.
@export_enum("palito", "campana") var end_kind: String = "palito"

@export_group("Cuerda")
@export var rope_length: float = 170.0
@export var min_length: float = 60.0
@export var max_length: float = 320.0
@export var length_speed: float = 240.0
## Cuánto se puede estirar la cuerda (px) antes de frenar al jugador. Da tiempo a que el extremo,
## si está libre, lo siga (la restricción del extremo lo trae en pocos ticks): así el salto mide lo
## mismo con cualquier largo. Si el extremo está trabado, igual lo detiene.
@export var limit_stretch: float = 10.0
## Si la cuerda tensa puede frenar/tirar del jugador cuando el extremo se traba.
@export var limit_player_movement: bool = true

@export_group("Enganche")
## Tiempo tras desenganchar antes de poder volver a engancharse (s).
@export var rehook_cooldown: float = 0.35

@export_group("Visual")
@export var rope_segments: int = 18

@export_group("Lanzar")
## Solo en niveles con un nodo LevelRules con throw_enabled. Velocidad con que
## sale el extremo (px/s): viaja en línea recta, sin gravedad, hasta max_length.
@export var throw_speed: float = 1400.0
## Ángulo máximo de la mira sobre la horizontal (grados).
@export_range(0.0, 89.0) var aim_max_angle_deg: float = 60.0
## Velocidad del barrido de la mira (grados/s): va y vuelve entre 0 y el máximo.
@export var aim_sweep_speed_deg: float = 60.0
## Holgura sobre min_length para poder tomar el extremo (px): no se toma a través de un muro.
@export var grab_tolerance: float = 20.0
## Recoger (lanzar con el extremo colgando o en vuelo): rapidez con que la cuerda
## trae el extremo a la mano (px/s). Al llegar queda tomado.
@export var reel_speed: float = 1100.0
@export var aim_line_color: Color = Color(1, 1, 1, 0.85)
@export var aim_line_width: float = 3.0
@export var aim_dash_length: float = 10.0

## REELING va al final: el bot de pruebas compara el estado por número.
enum ThrowState { NONE, HELD, AIMING, FLYING, REELING }

## Dónde queda el extremo tomado, desde la mano (x hacia donde mira el jugador).
## Un poco más abajo que la mano para no tapar el ojo; sigue dentro del cuerpo.
const HOLD_OFFSET := Vector2(8, 10)
## Tope de la velocidad de la mano que se le pasa a la cuerda (px/s).
const MAX_ANCHOR_SPEED := 1200.0
## Paso (px) con que el extremo sube buscando lugar libre al nacer dentro de un bloque.
const SPAWN_STEP := 2.0
## Qué tan rápido llega el extremo a la mano al tomarlo (1/s).
const REEL_SHARPNESS := 30.0
## Margen de tiempo sobre lo que tarda el vuelo en llegar a max_length (s).
const FLIGHT_TIMEOUT_MARGIN := 0.15
## Recogiendo: si el extremo no se acerca en este tiempo (trabado tras un muro), se
## deja de recoger y queda donde está (s).
const REEL_STALL_TIME := 0.2

@onready var _rope_line: Line2D = $Rope

var _anchor: Node2D
var _player: Player
var _end: RopeEnd
var _hook_sensor: Area2D
var _hooked: bool = false
var _hook_position: Vector2 = Vector2.ZERO
var _rehook_timer: float = 0.0
var _hook_area: Area2D            # el gancho del que cuelga (o colgó por última vez)
var _since_unhook: float = 0.0

var _throw_enabled: bool = false
var _throw_state: ThrowState = ThrowState.NONE
var _carry_offset: Vector2 = Vector2.ZERO
var _aim_time: float = 0.0
var _throw_dir: Vector2 = Vector2.RIGHT
var _flight_time: float = 0.0
var _last_end_pos: Vector2 = Vector2.ZERO
var _release_used: bool = false  # soltar se usó para dejar el extremo: no alarga hasta soltar la tecla
var _reel_best_dist: float = 0.0
var _reel_stall: float = 0.0

func _enter_tree() -> void:
	add_to_group(&"emboques")

func _ready() -> void:
	_anchor = get_node_or_null(anchor_node) as Node2D
	_instance_end()
	if _anchor != null and _end != null:
		_player = _find_character_body(_anchor) as Player
		if _player != null:
			# Saltar desde la cuerda suelta el gancho (lo decide el jugador).
			_player.swing_jumped.connect(_unhook)
			_player.jump_cut.connect(_on_jump_cut)
			_player.hurt_taken.connect(_on_player_hurt)
		_end.global_position = _spawn_position()
		_end.anchor_position = _anchor.global_position
		_end.rope_length = rope_length
		_end.constrained = true
	var rules := LevelRules.of(get_tree())
	_throw_enabled = rules != null and rules.throw_enabled and _player != null

## Dónde nace el extremo: [member rope_length] bajo la mano (atravesando plataformas, como
## la cuerda: así cuelga bajo la repisa en tronco_1). Si ese punto cae DENTRO de terreno o de
## una caja, sube hasta quedar justo encima. Nacer dentro de un bloque lo dispara: en caja_1 el
## piso de partida está a menos de rope_length de la mano de J1 y, con el muro de la izquierda
## al lado, el extremo a veces salía volando fuera del nivel y J1 aparecía sin emboque.
func _spawn_position() -> Vector2:
	var from := _anchor.global_position
	var target := from + Vector2(0, rope_length)
	var space := get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	q.collision_mask = _end.collision_mask & ~(4 | 8)  # terreno y cajas (no el otro extremo)
	q.exclude = [_end.get_rid()]
	var pos := target
	while pos.y > from.y:
		if not _end_overlaps(space, q, pos):
			return pos
		pos.y -= SPAWN_STEP
	return target  # no hay lugar libre bajo la mano: como antes

## true si el extremo, puesto en [param pos] (sin girar), toca algo de la máscara de [param q].
func _end_overlaps(space: PhysicsDirectSpaceState2D, q: PhysicsShapeQueryParameters2D, pos: Vector2) -> bool:
	for cs in _end.get_children():
		if cs is CollisionShape2D and not cs.disabled and cs.shape != null:
			q.shape = cs.shape
			q.transform = Transform2D(0.0, pos) * cs.transform
			if not space.intersect_shape(q, 1).is_empty():
				return true
	return false

func _instance_end() -> void:
	if end_scene == null:
		push_warning("Emboque '%s' sin end_scene asignada" % name)
		return
	_end = end_scene.instantiate() as RopeEnd
	add_child(_end)
	_hook_sensor = _end.get_node_or_null("HookSensor")
	if _hook_sensor != null:
		_hook_sensor.area_entered.connect(_on_hook_sensor_area_entered)

## Sube por el árbol desde el ancla hasta encontrar el cuerpo del jugador.
func _find_character_body(node: Node) -> CharacterBody2D:
	var current := node
	while current != null:
		if current is CharacterBody2D:
			return current
		current = current.get_parent()
	return null

func _physics_process(delta: float) -> void:
	if _anchor == null or _end == null:
		return
	_rehook_timer = maxf(0.0, _rehook_timer - delta)
	_since_unhook += delta
	# Antes de _update_length: tomar el extremo exige que la cuerda YA estuviera
	# al mínimo antes de esta pulsación.
	if _throw_enabled:
		_update_throw(delta)
		if is_held():
			_end.anchor_position = _anchor.global_position
			_end.anchor_velocity = Vector2.ZERO
			return
	# Recogiendo, el largo lo maneja _update_reel.
	if _throw_state != ThrowState.REELING:
		_update_length(delta)

	if _hooked:
		if Input.is_action_just_pressed(input_prefix + "_down"):
			_unhook()
		elif _player != null:
			_player.set_swing_length(rope_length)

	# Pasar los parámetros de la cuerda al extremo rígido (los usa en su
	# _integrate_forces, que corre después en el mismo frame).
	_end.calm_whip = _throw_state == ThrowState.NONE
	_end.anchor_velocity = ((_anchor.global_position - _end.anchor_position) / delta).limit_length(MAX_ANCHOR_SPEED)
	_end.anchor_position = _anchor.global_position
	_end.rope_length = rope_length
	_end.hooked = _hooked
	_end.hook_position = _hook_position

	# Recogiendo no se arrastra al jugador: el extremo viene a la mano, no al revés.
	if _throw_state != ThrowState.REELING:
		_limit_player()
	_update_rope_visual()

## Alarga (soltar) o acorta (tirar) la cuerda de forma continua.
func _update_length(delta: float) -> void:
	if _controls_locked():
		return
	var change := 0.0
	if _release_used and not Input.is_action_pressed(input_prefix + "_release"):
		_release_used = false
	if Input.is_action_pressed(input_prefix + "_release") and not _release_used:
		change += length_speed * delta
	if Input.is_action_pressed(input_prefix + "_pull"):
		change -= length_speed * delta
	if change != 0.0:
		rope_length = clampf(rope_length + change, min_length, max_length)

## Si el extremo está más lejos que rope_length (trabado, o el jugador enganchado
## en el suelo), tira del jugador hacia el extremo. Con deslizamiento para que
## el piso no anule el tirón lateral. Colgando tenso no hace falta: el péndulo
## del jugador ya respeta el largo exacto.
func _limit_player() -> void:
	if not limit_player_movement or _player == null:
		return
	if _hooked and _player.is_swing_taut():
		return
	var anchor_pos := _anchor.global_position
	var target := _hook_position if _hooked else _end.global_position
	var to_end := target - anchor_pos
	var dist := to_end.length()
	var limit := rope_length + (0.0 if _hooked else limit_stretch)
	if dist > limit + 1.0 and dist > 0.001:
		_move_sliding(_player, (to_end / dist) * (dist - limit))

## Mueve un cuerpo por 'motion' deslizando sobre las superficies con las que
## choca (como move_and_slide, pero con un desplazamiento explícito).
func _move_sliding(body: PhysicsBody2D, motion: Vector2) -> void:
	var slides := 4
	var remaining_motion := motion
	while slides > 0 and remaining_motion.length() > 0.001:
		var col := body.move_and_collide(remaining_motion)
		if col == null:
			return
		remaining_motion = col.get_remainder().slide(col.get_normal())
		slides -= 1

func _on_hook_sensor_area_entered(area: Area2D) -> void:
	# El sensor solo detecta puntos de enganche (por su máscara de colisión).
	# En la mano no engancha; lanzado sí (es la gracia de lanzar). Recogiendo
	# tampoco: se lo está trayendo de vuelta.
	# Un gancho con metadata "rehook_delay" no vuelve a enganchar el mismo extremo
	# hasta ese rato después de soltarse (al saltar desde la cuerda a la repisa de al
	# lado, el extremo pasaría de nuevo por el gancho y lo amarraría).
	if area == _hook_area and _since_unhook < float(area.get_meta(&"rehook_delay", 0.0)):
		return
	if not _hooked and _rehook_timer <= 0.0 and not is_held() and not _end.is_attached() \
			and _throw_state != ThrowState.REELING:
		if _throw_state == ThrowState.FLYING:
			_end_flight()
		_hooked = true
		_hook_area = area
		_hook_position = area.global_position
		Sfx.play(&"hook")
		# Enganche instantáneo: la cuerda toma el largo actual y el balanceo parte ya.
		rope_length = clampf(_anchor.global_position.distance_to(_hook_position), min_length, max_length)
		if _player != null:
			_player.attach_swing(_hook_position, rope_length)

## Suelta el enganche (abajo, o el jugador saltó desde la cuerda).
func _unhook() -> void:
	_hooked = false
	_rehook_timer = rehook_cooldown
	_since_unhook = 0.0
	if _player != null:
		_player.detach_swing()
		# El extremo sale junto al jugador: si quedara quieto en el gancho, la
		# cuerda frenaría de golpe el lanzamiento.
		_end.linear_velocity = _player.velocity

## El jugador cortó su salto: el extremo que venía subiendo con él también (si no,
## seguiría de largo y le pasaría por encima).
func _on_jump_cut() -> void:
	if _throw_state == ThrowState.NONE and not _hooked and not _end.is_attached():
		_end.linear_velocity.y = maxf(_end.linear_velocity.y, _player.velocity.y)

# --- Tomar y lanzar (solo si el nivel lo permite: LevelRules.throw_enabled) ---

## True si el jugador tiene el extremo en la mano (tomado o apuntando).
func is_held() -> bool:
	return _throw_state == ThrowState.HELD or _throw_state == ThrowState.AIMING

## True mientras el extremo va lanzado (en vuelo recto, recién soltado de la mira).
func is_flying() -> bool:
	return _throw_state == ThrowState.FLYING

## Corta el vuelo de un lanzamiento (p. ej. al pegarle al Tue Tue): el extremo
## vuelve a caer con gravedad desde donde está.
func stop_flight() -> void:
	if _throw_state == ThrowState.FLYING:
		_end_flight()

## Tomar: cuerda ya al mínimo + tirar otra vez, o lanzar (lo recoge rápido desde
## donde esté). Tomado: soltar lo deja caer, lanzar empieza a apuntar. Apuntando:
## lanzar otra vez lo lanza. En vuelo: lanzar lo recoge. Así lanzar sola hace el
## ciclo recoger → apuntar → lanzar.
func _update_throw(delta: float) -> void:
	var throw_pressed := _just_pressed("_throw")
	match _throw_state:
		ThrowState.NONE:
			if _just_pressed("_pull") and _can_grab():
				_grab()
			elif throw_pressed and _can_reel():
				_start_reel()
		ThrowState.HELD:
			if _just_pressed("_release"):
				_drop()
			elif throw_pressed:
				_start_aim()
		ThrowState.AIMING:
			if _just_pressed("_release"):
				_drop()
			elif throw_pressed:
				_throw()
			else:
				_aim_time += delta
				queue_redraw()
		ThrowState.FLYING:
			if throw_pressed and _can_reel():
				_end_flight()
				_start_reel()
			else:
				_update_flight(delta)
		ThrowState.REELING:
			_update_reel(delta)
	if is_held():
		_carry(delta)

## El jugador aturdido (golpeado) tampoco maneja la cuerda.
func _controls_locked() -> bool:
	return _player != null and _player.is_stunned()

func _just_pressed(action: String) -> bool:
	return not _controls_locked() and Input.is_action_just_pressed(input_prefix + action)

## Golpeado mientras apuntaba: pierde la mira (el extremo queda en la mano).
func _on_player_hurt() -> void:
	if _throw_state == ThrowState.AIMING:
		_throw_state = ThrowState.HELD
		_player.aiming = false
		queue_redraw()

func _can_grab() -> bool:
	return not _hooked and not _end.is_attached() and rope_length <= min_length \
		and _anchor.global_position.distance_to(_end.global_position) <= min_length + grab_tolerance

func _grab() -> void:
	_throw_state = ThrowState.HELD
	_carry_offset = _end.global_position - _anchor.global_position
	_end.set_held(true)
	_rope_line.visible = false
	Sfx.play(&"grab")

## Lleva el extremo en la mano: llega con un tirón corto y después va pegado a
## ella (sin colisiones, así que moverlo directo no atraviesa nada).
func _carry(delta: float) -> void:
	var weight := 1.0 - exp(-REEL_SHARPNESS * delta)
	_carry_offset = _carry_offset.lerp(Vector2(HOLD_OFFSET.x * _player.facing, HOLD_OFFSET.y), weight)
	_end.global_position = _anchor.global_position + _carry_offset
	var facing_rotation := 0.0 if _player.facing > 0 else PI
	_end.global_rotation = lerp_angle(_end.global_rotation, facing_rotation, weight)

## Suelta el extremo de la mano: vuelve a colgar con la cuerda al mínimo (así
## basta tirar una vez para volver a tomarlo). Esa pulsación de soltar no alarga.
func _drop() -> void:
	_throw_state = ThrowState.NONE
	_player.aiming = false
	rope_length = min_length
	_release_used = true
	_end.set_held(false)
	_end.linear_velocity = _player.velocity
	_rope_line.visible = true
	queue_redraw()

func _start_aim() -> void:
	_throw_state = ThrowState.AIMING
	_aim_time = 0.0
	_player.aiming = true
	queue_redraw()

## Dirección de la mira: barre de 0° (horizontal, hacia donde mira) a
## aim_max_angle_deg hacia arriba y vuelve.
func _aim_direction() -> Vector2:
	var angle := deg_to_rad(pingpong(_aim_time * aim_sweep_speed_deg, aim_max_angle_deg))
	return Vector2(_player.facing * cos(angle), -sin(angle))

## Lanza desde la mano por la línea de la mira; la cuerda pasa al máximo.
## La forma del extremo cabe dentro del jugador, así que nunca parte dentro de un muro.
func _throw() -> void:
	_throw_dir = _aim_direction()
	_throw_state = ThrowState.FLYING
	_player.aiming = false
	_flight_time = 0.0
	rope_length = max_length
	_end.global_position = _anchor.global_position
	_end.global_rotation = _throw_dir.angle()
	_end.set_held(false)
	_end.start_flight(_throw_dir * throw_speed)
	_last_end_pos = _end.global_position
	_rope_line.visible = true
	queue_redraw()
	Sfx.play(&"throw")

## En vuelo (sin gravedad): termina cuando la cuerda se tensa, cuando algo lo
## frena (se mide el avance real, no linear_velocity) o por tiempo.
func _update_flight(delta: float) -> void:
	_flight_time += delta
	var progress := (_end.global_position - _last_end_pos).dot(_throw_dir)
	_last_end_pos = _end.global_position
	var taut := _anchor.global_position.distance_to(_end.global_position) >= rope_length - 1.0
	var blocked := progress < throw_speed * delta * 0.5
	var timed_out := _flight_time > max_length / throw_speed + FLIGHT_TIMEOUT_MARGIN
	if taut or blocked or timed_out:
		_end_flight()

func _end_flight() -> void:
	_throw_state = ThrowState.NONE
	_end.end_flight()

## Recoger: no enganchado (enganchado, la cuerda es del gancho: se trepa con tirar)
## ni pegado al otro extremo (ya se embocó).
func _can_reel() -> bool:
	return not _hooked and not _end.is_attached()

func _start_reel() -> void:
	_throw_state = ThrowState.REELING
	_reel_best_dist = _anchor.global_position.distance_to(_end.global_position)
	_reel_stall = 0.0
	Sfx.play(&"throw", 1.35, -4.0)

## Acorta la cuerda rápido desde el largo ACTUAL (no desde rope_length: tras un
## lanzamiento la cuerda está al máximo pero el extremo puede estar más cerca) y la
## restricción de la cuerda trae el extremo, con colisiones. Llega a la mano →
## queda tomado. Soltar lo cancela; si se traba, se deja de recoger.
func _update_reel(delta: float) -> void:
	var dist := _anchor.global_position.distance_to(_end.global_position)
	if _hooked or _end.is_attached():
		_throw_state = ThrowState.NONE
		return
	if _just_pressed("_release"):
		_stop_reel(dist)
		_release_used = true
		return
	if dist <= min_length + grab_tolerance:
		rope_length = min_length
		_grab()
		return
	if dist < _reel_best_dist - 1.0:
		_reel_best_dist = dist
		_reel_stall = 0.0
	else:
		_reel_stall += delta
		if _reel_stall > REEL_STALL_TIME:
			_stop_reel(dist)
			return
	rope_length = maxf(min_length, minf(rope_length, dist) - reel_speed * delta)

## Deja de recoger con la cuerda al largo actual: el extremo queda donde está, sin
## tirón para el jugador.
func _stop_reel(dist: float) -> void:
	_throw_state = ThrowState.NONE
	rope_length = clampf(dist, min_length, max_length)

func _draw() -> void:
	if _throw_state != ThrowState.AIMING:
		return
	var hand := _anchor.global_position
	draw_dashed_line(to_local(hand), to_local(hand + _aim_direction() * max_length),
		aim_line_color, aim_line_width, aim_dash_length)

## Redibuja la cuerda como una curva con soltura (catenaria aproximada).
func _update_rope_visual() -> void:
	var a := _anchor.global_position
	var b := _end.global_position
	var dist := a.distance_to(b)
	var slack := maxf(0.0, rope_length - dist)
	# Lanzado sale recta, como un látigo; recogiendo, también va tensa.
	var straight := _throw_state == ThrowState.FLYING or _throw_state == ThrowState.REELING
	var sag := 0.0 if straight else minf(slack * 0.5, 90.0)
	var mid := (a + b) * 0.5 + Vector2(0, sag)

	var pts := PackedVector2Array()
	for i in range(rope_segments + 1):
		var t := float(i) / float(rope_segments)
		var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		pts.append(_rope_line.to_local(p))
	_rope_line.points = pts

# --- API para el WinManager ---

func get_end() -> RopeEnd:
	return _end

func get_end_position() -> Vector2:
	return _end.global_position if _end != null else global_position

## Devuelve el Area2D de la cavidad (solo la campana lo tiene; palito → null).
func get_cavity_sensor() -> Area2D:
	return _end.get_node_or_null("CavitySensor") if _end != null else null
