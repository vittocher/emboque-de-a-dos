extends Node2D
class_name TueTue

## El Tue Tue: el jefe del último nivel, el espíritu de mal agüero que no deja
## embocar. Vuela sin chocar con nada. Lo maneja BossFight según la fase; acá está
## cómo se mueve y ataca en cada modo, siempre con el MISMO patrón (sin azar: se
## puede aprender, y el bot de pruebas puede ganarle).
##
## - FIGHT (fase 1): planea en el centro (ahí es fácil pegarle), y entre planeo y
##   planeo ataca: PICADA a ras del piso (empuja a quien toque) o RÁFAGA desde un
##   costado (arrastra a todos hacia el foso de púas del otro lado). Un extremo
##   LANZADO (o muy rápido) que lo toca le quita una vida; sin vidas → defeated.
## - FOLLOW (fase 2): vuela arriba de la pantalla mientras la cámara sube y cada
##   tanto ataca: PICADA sobre un jugador (se pone encima, lo sigue un rato, marca
##   con una línea dónde va a caer y cae en vertical) o RÁFAGA desde una esquina
##   (arrastra a los jugadores de lado: hay que caminar en contra para no caerse de
##   las islas). Si le pegan con el emboque lanzado queda mareado un rato (opcional).
## - HARASS (fase 3, la cima): no deja de atacar. Entre vueltas cortas hace
##   PICADAS por las repisas (empujan a los jugadores y, con la cuerda, mueven sus
##   extremos), RÁFAGAS (arrastran a los jugadores y soplan los extremos) y CAÍDAS en
##   picada bajo la cortina, donde cuelgan los extremos (golpean a quien esté junto a
##   la cortina y desparraman los extremos). Apenas los dos extremos se acercan, cae
##   sobre ellos. Si le pegan, queda mareado unos segundos: la ventana para embocar.
##   Cuando desparrama los extremos (caída o ráfaga) además les cambia la cuerda: a
##   uno, al azar, se la acorta (su extremo sube) y al otro se la alarga (baja).
## - BEATEN: tras el emboque final se va chillando.
##
## En todo el nivel, el jugador que lo toca recibe un golpe (Player.hurt: empujón,
## aturdido y parpadeo; no hay vida).
##
## Diseño ("look"): la cabeza transformada (como en el video de la intro) o el
## pájaro del primer boceto. Se cambia en el Inspector.

signal hit_taken(hp_left: int)
signal defeated
signal stunned

enum Mode { IDLE, FIGHT, FLEE, FOLLOW, HARASS, BEATEN }
## Estados de la pelea / acoso (el bot de pruebas los lee por número).
## (PECK va al final para no cambiar el número de los demás.)
enum State { IDLE, MOVE, HOVER, TELEGRAPH, SWOOP, GUST, HURT, ORBIT, DIVE, STUNNED, GONE, PECK, SPIKES }

## Los diseños: cuadros (vuelo + grito), trocitos que salen al pegarle, ícono de
## vida del HUD y escala del dibujo.
const LOOKS := [
	{"frames": preload("res://assets/enemigos/tue_tue/tue_tue_frames.tres"),
		"bits": preload("res://assets/enemigos/tue_tue/trozo.png"),
		"icon": preload("res://assets/enemigos/tue_tue/vida.png"), "scale": 0.42},
	{"frames": preload("res://assets/enemigos/tue_tue/alternativos/pajaro/pajaro_frames.tres"),
		"bits": preload("res://assets/enemigos/tue_tue/alternativos/pajaro/pluma.png"),
		"icon": preload("res://assets/enemigos/tue_tue/alternativos/pajaro/vida.png"), "scale": 0.5},
]

## Cuál dibujo usar: la cabeza transformada (el del video) o el pájaro (el primero).
@export_enum("Cabeza (transformado)", "Pájaro") var look: int = 0:
	set(value):
		look = value
		if is_node_ready():
			_apply_look()

@export_group("Pelea")
@export var max_hp: int = 5
## Puntos donde planea (al centro, lejos de las plataformas y a tiro de un
## lanzamiento desde el piso: el alcance es el largo máximo de la cuerda).
## (a la altura de la mano en lo alto de un salto: así también le llega una sopaipilla
## lanzada saltando, que va recta).
@export var hover_points: PackedVector2Array = PackedVector2Array([Vector2(640, 440), Vector2(560, 430), Vector2(720, 430)])
@export var hover_time: float = 3.2
## Bamboleo mientras planea (px): de lado y arriba/abajo.
@export var hover_sway: Vector2 = Vector2(40, 10)
## Rapidez al cambiar de lugar (px/s).
@export var fly_speed: float = 430.0
## Bordes del piso de la arena (la picada va de un borde al otro).
@export var arena_left: float = 140.0
@export var arena_right: float = 1140.0
## Altura de la picada (a la altura del pecho de quien está en el piso).
@export var swoop_y: float = 588.0
@export var swoop_speed: float = 700.0
@export var telegraph_time: float = 0.9
## Empujón al jugador que toca en picada (x hacia donde va la picada).
@export var swoop_knockback: Vector2 = Vector2(820, -220)
## Ráfaga: desde dónde sopla (altura), cuánto dura y con qué rapidez arrastra.
@export var gust_y: float = 480.0
@export var gust_time: float = 2.6
@export var gust_push: float = 270.0
## Fuerza de la ráfaga sobre los extremos (px/s², por masa).
@export var gust_end_force: float = 900.0
## Un extremo que lo toca le pega si va lanzado o a más de esto (px/s).
@export var hit_min_speed: float = 550.0
## Tras un golpe fuera de la pelea: invulnerable este rato (s).
@export var hurt_time: float = 0.7
## Tras un golpe en la pelea: ESCUDO mágico (invencible) este rato y sube rápido a
## esta altura (no se le pueden dar todos los golpes seguidos).
@export var shield_time: float = 2.6
@export var shield_flee_y: float = 130.0
@export var shield_flee_speed: float = 1100.0
## Púas del piso (como en Hollow Knight): dónde está el piso de la arena, desde
## dónde las hace salir el Tue Tue, tramos de púas y huecos seguros (px).
@export var spikes_floor_y: float = 620.0
@export var spikes_x_range: Vector2 = Vector2(140, 1140)
@export var spikes_segment: float = 150.0
@export var spikes_gap: float = 100.0
@export var spikes_hover: Vector2 = Vector2(640, 190)
## Empujón a un jugador que lo toca (fuera de los ataques; x hacia afuera de él).
@export var contact_knockback: Vector2 = Vector2(380, -240)

@export_group("Subida")
## Descanso antes del primer ataque y entre ataque y ataque (s): da vueltas arriba.
@export var climb_first_rest: float = 3.0
@export var climb_rest_time: float = 2.2
## Picada: altura sobre la que avisa (px bajo el borde de arriba de la pantalla),
## cuánto rato sigue al jugador (y a qué rapidez) antes de fijar dónde cae, aviso
## total y rapidez de la caída.
@export var peck_height: float = 95.0
@export var peck_track_time: float = 0.55
@export var peck_track_speed: float = 320.0
@export var peck_telegraph_time: float = 1.0
@export var peck_speed: float = 640.0
## Empujón de la picada (x hacia afuera del pájaro).
@export var peck_knockback: Vector2 = Vector2(300, -180)
## Ráfaga de la subida: duración y arrastre (más suave que en la arena: con
## 320 px/s caminando en contra igual se avanza).
@export var climb_gust_time: float = 2.0
@export var climb_gust_push: float = 170.0
## Mareado en la subida (s): no ataca.
@export var climb_stun_time: float = 4.0

@export_group("Acoso en la cima")
@export var orbit_radius: Vector2 = Vector2(260, 120)
## Vuelta entre ataque y ataque (s): corta, casi no da respiro.
@export var orbit_time: float = 1.6
## Picadas y ráfagas de la cima: altura respecto del punto del emboque (a la altura
## del pecho de quien está en las repisas) y medio ancho del recorrido.
@export var summit_line_dy: float = -92.0
@export var summit_half_width: float = 320.0
## Empujón de la picada en la cima: aleja a los jugadores de la cortina (y, con la
## cuerda, a su extremo del otro) sin tirarlos siempre de las repisas.
@export var summit_knockback: Vector2 = Vector2(420, -200)
## Ráfaga de la cima: más corta y suave que la de la arena (las repisas son angostas).
@export var summit_gust_time: float = 1.8
@export var summit_gust_push: float = 220.0
## Caída sobre el punto del emboque: empujón a quien toque (x hacia afuera).
@export var dive_knockback: Vector2 = Vector2(420, -260)
## Radio en que la caída desparrama los extremos y con qué rapidez salen (px/s).
@export var blow_radius: float = 260.0
@export var blow_speed: float = 650.0
@export var stun_time: float = 8.0
## Si los dos extremos se acercan a menos de esto (px) cae sobre ellos sin esperar
## a terminar la vuelta (no deja embocar), pero no antes de orbit_min_time. Colgando
## quietos en la cima quedan a ~108 px: reacciona cuando los balancean para juntarlos.
@export var react_radius: float = 80.0
## Aviso antes de caer sobre el punto del emboque (más corto que el de los otros ataques).
@export var dive_telegraph_time: float = 0.55
@export var orbit_min_time: float = 0.5
## Al desparramar los extremos: cuánto se acorta la cuerda de uno (mín, máx) y cuánto
## se alarga la del otro, al azar, y en cuánto tiempo (s).
@export var rope_shorten: Vector2 = Vector2(20, 45)
@export var rope_lengthen: Vector2 = Vector2(15, 75)
@export var rope_shift_time: float = 0.35

## Orden fijo de la pelea: planear en un punto / picada desde un lado / ráfaga
## desde un lado (from = -1 izquierda, 1 derecha).
## spikes: púas del piso (set 0 / 1 = dos distribuciones de huecos distintas).
const FIGHT_PATTERN := [
	{"do": "hover", "at": 0},
	{"do": "swoop", "from": 1},
	{"do": "hover", "at": 1},
	{"do": "spikes", "set": 0},
	{"do": "hover", "at": 2},
	{"do": "gust", "from": -1},
	{"do": "hover", "at": 0},
	{"do": "swoop", "from": -1},
	{"do": "hover", "at": 1},
	{"do": "spikes", "set": 1},
	{"do": "hover", "at": 2},
	{"do": "gust", "from": 1},
]

## Orden fijo del acoso en la cima (entre cada ataque, una vuelta corta).
const HARASS_PATTERN := [
	{"do": "orbit"}, {"do": "swoop", "from": 1},
	{"do": "orbit"}, {"do": "dive"},
	{"do": "orbit"}, {"do": "gust", "from": -1},
	{"do": "orbit"}, {"do": "swoop", "from": -1},
	{"do": "orbit"}, {"do": "dive"},
	{"do": "orbit"}, {"do": "gust", "from": 1},
]

## Orden fijo de la subida: picada a J1 / ráfaga desde la izquierda / picada a J2 /
## ráfaga desde la derecha (who = 0 J1, 1 J2).
const CLIMB_PATTERN := [
	{"do": "peck", "who": 0}, {"do": "gust", "from": -1},
	{"do": "peck", "who": 1}, {"do": "gust", "from": 1},
]

var mode: Mode = Mode.IDLE
var state: State = State.IDLE
var hp: int = 5
## Paso actual del patrón (el bot lo lee).
var step: Dictionary = {}

var _pattern_i := -1
var _harass_i := -1
var _t := 0.0                 # tiempo en el estado actual
var _target := Vector2.ZERO
var _move_then := ""          # qué hacer al llegar (MOVE)
var _swoop_dir := 0
var _swoop_hit := {}          # jugadores ya empujados en este ataque
var _hurt := 0.0              # invulnerable mientras > 0
var _camera: Camera2D
var _harass_center := Vector2.ZERO
var _orbit_phase := 0.0
var _phase := 0.0             # reloj del bamboleo
var _hover_base := Vector2.ZERO
var _climb_i := -1
var _rest := 0.0              # descanso actual de la subida
var _peck_target: Player
var _peck_x := 0.0            # dónde cae la picada (fijo al terminar de seguirlo)
var _peck_bottom := 0.0       # hasta dónde baja (respecto del borde de arriba de la pantalla; 0 = ya sube)
var _rope_tweens := {}
var _via := Vector2.ZERO      # paso previo por arriba al ir a atacar (no atraviesa a nadie)
var _via_on := false

@onready var _art: Node2D = $Art
@onready var _sprite: AnimatedSprite2D = $Art/Sprite
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hitbox: Area2D = $Hitbox
@onready var _feathers: CPUParticles2D = $Feathers
@onready var _gust_fx: CPUParticles2D = $GustFx
@onready var _stars: Node2D = $Art/Stars
var _shield: MagicShield
var _spikes: GroundSpikes

func _ready() -> void:
	_shield = MagicShield.new()
	_shield.name = "Shield"
	add_child(_shield)
	hp = max_hp
	_apply_look()
	_hurtbox.body_entered.connect(_on_hurtbox_body_entered)
	_stars.visible = false
	_gust_fx.emitting = false
	visible = false

func _apply_look() -> void:
	var l: Dictionary = LOOKS[clampi(look, 0, LOOKS.size() - 1)]
	_sprite.sprite_frames = l.frames
	_sprite.scale = Vector2.ONE * float(l.scale)
	_sprite.play(&"fly")
	_feathers.texture = l.bits

## Ícono de una vida en la barra del HUD (según el diseño).
func hp_icon() -> Texture2D:
	return LOOKS[clampi(look, 0, LOOKS.size() - 1)].icon

# --- Órdenes de BossFight ---

func start_fight() -> void:
	mode = Mode.FIGHT
	visible = true
	hp = max_hp
	_pattern_i = -1
	_next_pattern()
	_screech()

## Derrotado en la pelea: chilla, da una vuelta y se escapa hacia arriba.
func flee() -> void:
	_shield.active = false
	mode = Mode.FLEE
	_set_state(State.MOVE)
	_gust_fx.emitting = false
	_target = Vector2(position.x, position.y - 900)
	_screech()

## Fase 2: vuela arriba de la pantalla mientras [param camera] sube.
func follow(camera: Camera2D) -> void:
	mode = Mode.FOLLOW
	visible = true
	_camera = camera
	_climb_i = -1
	_rest = climb_first_rest
	_set_state(State.ORBIT)
	position = camera.global_position + Vector2(0, -470)

## Fase 3: acosa los extremos alrededor de [param center] (donde se emboca).
func harass(center: Vector2) -> void:
	mode = Mode.HARASS
	visible = true
	_gust_fx.emitting = false
	_art.position = Vector2.ZERO
	_stars.visible = false
	queue_redraw()
	_harass_center = center
	_orbit_phase = 0.0
	_harass_i = -1
	_next_harass()
	_screech()

## Embocaron: se va chillando y no vuelve.
func beaten() -> void:
	mode = Mode.BEATEN
	_set_state(State.MOVE)
	_gust_fx.emitting = false
	_target = position + Vector2(0, -800)
	_stars.visible = false
	_screech()

# --- Bucle ---

func _physics_process(delta: float) -> void:
	_t += delta
	_phase += delta
	_hurt = maxf(0.0, _hurt - delta)
	match mode:
		Mode.FIGHT:
			_fight(delta)
		Mode.FLEE, Mode.BEATEN:
			_fly_to(_target, fly_speed * 1.6, delta)
			_art.rotation += delta * 9.0
			if position.distance_to(_target) < 10.0:
				_set_state(State.GONE)
				visible = false
				_art.rotation = 0.0
		Mode.FOLLOW:
			_follow(delta)
		Mode.HARASS:
			_harass(delta)
	_touch_players()
	_animate(delta)

func _fight(delta: float) -> void:
	match state:
		State.HOVER:
			position = _hover_base + Vector2(sin(_t * 1.9) * hover_sway.x, sin(_t * 3.1) * hover_sway.y)
			if _t >= hover_time:
				_next_pattern()
		State.HURT:
			# Con el escudo puesto sube rápido y espera arriba a que se le pase.
			_fly_to(_target, shield_flee_speed, delta)
			if _t >= shield_time:
				_shield.active = false
				_next_pattern(true)
		_:
			_attack(delta)

func _harass(delta: float) -> void:
	match state:
		State.ORBIT:
			_orbit_phase += delta * 1.3
			# Por sobre las cabezas de quienes están en las repisas (saltando sí se lo topan).
			var want := _harass_center + Vector2(cos(_orbit_phase) * orbit_radius.x,
				-200.0 - absf(sin(_orbit_phase)) * orbit_radius.y)
			if position.y > _harass_center.y - 190.0:
				# Tras caer al punto del emboque, sube derecho (por el hueco entre las
				# repisas) antes de ponerse a dar vueltas: no atraviesa a nadie.
				want = Vector2(position.x, _harass_center.y - 200.0)
			_fly_to(want, fly_speed, delta)
			if _t >= orbit_min_time and _ends_close():
				# Están por embocar: cae sobre el punto del emboque ya (fuera del patrón).
				_begin_attack({"do": "dive"})
			elif _t >= orbit_time:
				_next_harass()
		State.STUNNED:
			_fly_to(_target + Vector2(0, sin(_t * 2.0) * 8.0), fly_speed, delta)
			if _t >= stun_time:
				_stars.visible = false
				_set_state(State.ORBIT)
				_screech()
		State.MOVE:
			# Yendo a atacar: si los extremos se juntan, cambia de idea y cae al punto del emboque.
			if step.get("do", "") != "dive" and _ends_close():
				_begin_attack({"do": "dive"})
			else:
				_attack(delta)
		_:
			_attack(delta)

## Ataques (iguales en la arena y en la cima; cambian los bordes y la altura):
## ir al punto de partida → avisar → picada / ráfaga / caída.
func _attack(delta: float) -> void:
	match state:
		State.MOVE:
			var spd := fly_speed * (1.0 if mode == Mode.FIGHT else 1.3)
			if _via_on:
				# Primero por arriba (sobre las cabezas) y recién al costado baja.
				if _fly_to(_via, spd, delta):
					_via_on = false
				return
			if _fly_to(_target, spd, delta):
				match _move_then:
					"hover":
						_set_state(State.HOVER)
						_hover_base = position
					"spikes":
						_set_state(State.SPIKES)
						_spawn_spikes(int(step.get("set", 0)))
						_screech()
					"telegraph":
						_set_state(State.TELEGRAPH)
						_screech()
		State.TELEGRAPH:
			# Tiembla y chilla: se viene el ataque.
			_art.position = Vector2(randf_range(-3, 3), randf_range(-3, 3))
			var wait := dive_telegraph_time if step.get("do", "") == "dive" else telegraph_time
			if _t >= wait:
				_art.position = Vector2.ZERO
				_swoop_hit.clear()
				match str(step.get("do", "")):
					"swoop":
						_set_state(State.SWOOP)
						_swoop_dir = -int(step.from)
						Sfx.play(&"swoop")
					"gust":
						_set_state(State.GUST)
						_start_gust_fx(-int(step.from))
						Sfx.play(&"gust")
					"dive":
						_set_state(State.DIVE)
						Sfx.play(&"swoop", 0.85)
		State.SPIKES:
			# Arriba al centro, temblando mientras asoman las púas; cuando se esconden, sigue.
			_art.position = Vector2(randf_range(-2, 2), randf_range(-2, 2))
			if _spikes == null or not is_instance_valid(_spikes) or _t >= _spikes.total_time():
				_art.position = Vector2.ZERO
				_attack_done()
		State.SWOOP:
			position.x += _swoop_dir * swoop_speed * delta
			_knock_players(func(_p: Player) -> int: return _swoop_dir,
				swoop_knockback if mode != Mode.HARASS else summit_knockback)
			var end_x := _lane_right() + 60.0 if _swoop_dir > 0 else _lane_left() - 60.0
			if (position.x - end_x) * _swoop_dir >= 0.0:
				_attack_done()
		State.GUST:
			position.y = _gust_line() + sin(_t * 9.0) * 6.0
			_blow(-int(step.from), delta)
			if _t >= (gust_time if mode == Mode.FIGHT else summit_gust_time):
				_gust_fx.emitting = false
				if mode == Mode.HARASS:
					_shuffle_ropes()
				_attack_done()
		State.DIVE:
			_knock_players(func(p: Player) -> int:
				return 1 if p.global_position.x >= _harass_center.x else -1, dive_knockback)
			if _fly_to(_harass_center + Vector2(0, 20), swoop_speed * 1.1, delta):
				_scatter_ends()
				_attack_done()

## Terminó un ataque: el siguiente paso del patrón que corresponda.
func _attack_done() -> void:
	if mode == Mode.HARASS:
		_next_harass()
	else:
		_next_pattern()

## Pasa al siguiente paso del patrón de pelea. [param skip_hover]: tras un golpe no
## vuelve a planear, ataca directamente.
func _next_pattern(skip_hover := false) -> void:
	for _i in FIGHT_PATTERN.size():
		_pattern_i = (_pattern_i + 1) % FIGHT_PATTERN.size()
		step = FIGHT_PATTERN[_pattern_i]
		if not (skip_hover and step.do == "hover"):
			break
	if step.do == "hover":
		_set_state(State.MOVE)
		_target = hover_points[int(step.at) % hover_points.size()]
		_move_then = "hover"
	else:
		_begin_attack(step)

## Siguiente paso del acoso en la cima.
func _next_harass() -> void:
	_harass_i = (_harass_i + 1) % HARASS_PATTERN.size()
	var s: Dictionary = HARASS_PATTERN[_harass_i]
	if s.do == "orbit":
		step = s
		_set_state(State.ORBIT)
	else:
		_begin_attack(s)

## Vuela al punto de partida de un ataque; al llegar avisa (tiembla y chilla).
func _begin_attack(s: Dictionary) -> void:
	step = s
	_set_state(State.MOVE)
	_move_then = "telegraph"
	_via_on = false
	match str(s.do):
		"swoop":
			var x := _lane_right() + 40.0 if int(s.from) > 0 else _lane_left() - 40.0
			_target = Vector2(x, _swoop_line())
		"gust":
			var gx := _lane_right() - 60.0 if int(s.from) > 0 else _lane_left() + 60.0
			_target = Vector2(gx, _gust_line())
		"dive":
			_target = _harass_center + Vector2(0, -200)
		"spikes":
			_target = spikes_hover
			_move_then = "spikes"
	_set_via()


## Si el punto de partida está más abajo, primero sube/cruza por arriba (160 px sobre
## él) y baja recién encima: tocarlo duele, y en línea recta atravesaría a los
## jugadores (en las repisas de la cima, en el piso de la arena).
func _set_via() -> void:
	_via = Vector2(_target.x, minf(position.y, _target.y - 160.0))
	_via_on = step.get("do", "") != "dive" and _target.y > position.y + 40.0 \
		and position.distance_to(_via) > 10.0

# Bordes y alturas de los ataques: la arena (fase 1) o las repisas de la cima.
func _lane_left() -> float:
	return arena_left if mode != Mode.HARASS else _harass_center.x - summit_half_width

func _lane_right() -> float:
	return arena_right if mode != Mode.HARASS else _harass_center.x + summit_half_width

func _swoop_line() -> float:
	return swoop_y if mode != Mode.HARASS else _harass_center.y + summit_line_dy

func _gust_line() -> float:
	return gust_y if mode != Mode.HARASS else _harass_center.y + summit_line_dy

## Empuja a los jugadores que toca (una vez por ataque a cada uno), hacia el lado
## que diga [param side_of] (±1).
func _knock_players(side_of: Callable, kb: Vector2) -> void:
	for body in _hitbox.get_overlapping_bodies():
		if body is Player and not _swoop_hit.has(body):
			_swoop_hit[body] = true
			var side: int = side_of.call(body)
			if (body as Player).hurt(Vector2(kb.x * side, kb.y)):
				Sfx.play(&"boss_hit", 1.4, -6.0)

## Tocarlo duele siempre (no solo en los ataques): empujón hacia afuera del pájaro,
## aturdido y parpadeo. Mareado no hace daño.
func _touch_players() -> void:
	if not visible or state == State.STUNNED or state == State.GONE:
		return
	if mode != Mode.FIGHT and mode != Mode.FOLLOW and mode != Mode.HARASS:
		return
	for body in _hitbox.get_overlapping_bodies():
		if body is Player:
			var pl := body as Player
			var side := signf(pl.global_position.x - position.x)
			if side == 0.0:
				side = 1.0
			if pl.hurt(Vector2(contact_knockback.x * side, contact_knockback.y)):
				Sfx.play(&"boss_hit", 1.4, -6.0)

## Ráfaga hacia [param dir]: arrastra a todos los jugadores y empuja los extremos
## que cuelgan (no los lanzados: el tiro sigue recto).
func _blow(dir: int, _delta: float) -> void:
	var push := gust_push
	var end_force := gust_end_force
	if mode == Mode.HARASS:
		push = summit_gust_push
	elif mode == Mode.FOLLOW:
		push = climb_gust_push
		end_force *= 0.5
	for p in get_tree().get_nodes_in_group(&"players"):
		(p as Player).add_push(Vector2(dir * push, 0))
	for e in _emboques():
		var end := e.get_end()
		if end != null and not e.is_flying() and not e.is_held() and not end.is_attached():
			end.apply_central_force(Vector2(dir * end_force * end.mass, -0.35 * end_force * end.mass))

func _start_gust_fx(dir: int) -> void:
	_gust_fx.direction = Vector2(dir, 0)
	_gust_fx.position = Vector2(dir * 40, 0)
	_gust_fx.emitting = true

## La subida: da vueltas arriba de la pantalla (que sigue subiendo) y entre
## descanso y descanso ataca según CLIMB_PATTERN.
func _follow(delta: float) -> void:
	if _camera == null:
		return
	var top := _camera.global_position.y - 360.0
	match state:
		State.ORBIT:
			var want := Vector2(640.0 + sin(_phase * 0.7) * 330.0, top + 75.0 + sin(_phase * 2.3) * 14.0)
			_fly_to(want, fly_speed, delta)
			if _t >= _rest:
				_next_climb()
		State.STUNNED:
			_fly_to(Vector2(_target.x, top + 90.0 + sin(_t * 2.0) * 8.0), fly_speed, delta)
			if _t >= climb_stun_time:
				_stars.visible = false
				_rest = climb_rest_time
				_set_state(State.ORBIT)
				_screech()
		State.MOVE:
			if _fly_to(_climb_spot(top), fly_speed * 1.3, delta):
				_set_state(State.TELEGRAPH)
				_screech()
		State.TELEGRAPH:
			_art.position = Vector2(randf_range(-3, 3), randf_range(-3, 3))
			var pos := _climb_spot(top)
			if step.do == "peck":
				# Sigue al jugador un rato y después fija dónde cae (la línea lo marca).
				position.y = pos.y
				if _t < peck_track_time:
					position.x = move_toward(position.x, pos.x, peck_track_speed * delta)
				_peck_x = position.x
				queue_redraw()
				if _t >= peck_telegraph_time:
					_art.position = Vector2.ZERO
					_swoop_hit.clear()
					_peck_bottom = minf(_peck_target.global_position.y + 170.0, top + 680.0) - top
					_set_state(State.PECK)
					Sfx.play(&"swoop")
			else:
				position = pos
				if _t >= telegraph_time:
					_art.position = Vector2.ZERO
					_set_state(State.GUST)
					_start_gust_fx(-int(step.from))
					Sfx.play(&"gust")
		State.PECK:
			# Cae en vertical hasta pasar al jugador y vuelve a subir por la misma línea
			# (así quien la esquivó sabe por dónde no pararse).
			position.x = _peck_x
			if _peck_bottom > 0.0 and position.y < top + _peck_bottom:
				position.y += peck_speed * delta
			else:
				_peck_bottom = 0.0
				position.y -= peck_speed * 0.8 * delta
				if position.y <= top + peck_height:
					_climb_done()
			_knock_players(func(p: Player) -> int:
				return 1 if p.global_position.x >= position.x else -1, peck_knockback)
		State.GUST:
			position = _climb_spot(top) + Vector2(0, sin(_t * 9.0) * 6.0)
			_blow(-int(step.from), delta)
			if _t >= climb_gust_time:
				_gust_fx.emitting = false
				_climb_done()

## Dónde se pone para el ataque de la subida en curso: sobre el jugador (picada) o
## en una esquina de arriba (ráfaga).
func _climb_spot(top: float) -> Vector2:
	if step.do == "peck" and is_instance_valid(_peck_target):
		return Vector2(clampf(_peck_target.global_position.x, 60.0, 1220.0), top + peck_height)
	# Ráfaga: arriba en la esquina, sobre las torres (no topa a quien trepa la cuerda).
	return Vector2(70.0 if int(step.get("from", -1)) < 0 else 1210.0, top + 50.0)

func _next_climb() -> void:
	_climb_i = (_climb_i + 1) % CLIMB_PATTERN.size()
	step = CLIMB_PATTERN[_climb_i]
	_peck_target = null
	if step.do == "peck":
		var prefix := "p%d" % (int(step.who) + 1)
		for p in get_tree().get_nodes_in_group(&"players"):
			if (p as Player).input_prefix == prefix:
				_peck_target = p
		if _peck_target == null:
			_climb_done()
			return
	_set_state(State.MOVE)

func _climb_done() -> void:
	_rest = climb_rest_time
	_set_state(State.ORBIT)
	queue_redraw()

## Los dos extremos colgando cerca uno del otro (están por embocar).
func _ends_close() -> bool:
	var ends: Array[RopeEnd] = []
	for e in _emboques():
		var end := e.get_end()
		if end == null or e.is_held():
			return false
		ends.append(end)
	return ends.size() == 2 and ends[0].global_position.distance_to(ends[1].global_position) < react_radius

## La caída en la cima: los extremos cerca del punto del emboque salen volando.
func _scatter_ends() -> void:
	Sfx.play(&"gust", 1.3)
	_feathers.restart()
	for e in _emboques():
		var end := e.get_end()
		if end == null or e.is_held() or end.is_attached():
			continue
		var off := end.global_position - _harass_center
		if off.length() > blow_radius:
			continue
		var dir_x := signf(off.x) if absf(off.x) > 4.0 else (1.0 if e.end_kind == "palito" else -1.0)
		end.linear_velocity = Vector2(dir_x * blow_speed, -blow_speed * 0.55)
	_shuffle_ropes()

## Les cambia la cuerda al desparramarlos: a uno (al azar) se la acorta y al otro se
## la alarga, cada uno una cantidad al azar. Así no basta con esperar a que los
## extremos vuelvan a juntarse solos: hay que volver a encontrar los largos.
func _shuffle_ropes() -> void:
	var ems: Array[Emboque] = []
	for e in _emboques():
		if e.get_end() != null and not e.is_held() and not e.get_end().is_attached():
			ems.append(e)
	if ems.size() < 2:
		return
	ems.shuffle()
	# El que se acorta tiene que tener cuerda para acortar.
	if ems[0].rope_length <= ems[0].min_length + 10.0:
		ems.reverse()
	_shift_rope(ems[0], -randf_range(rope_shorten.x, rope_shorten.y))
	_shift_rope(ems[1], randf_range(rope_lengthen.x, rope_lengthen.y))
	Sfx.play(&"swing", 1.35, -4.0)

func _shift_rope(e: Emboque, amount: float) -> void:
	var to := clampf(e.rope_length + amount, e.min_length, e.max_length)
	var old: Tween = _rope_tweens.get(e)
	if old != null:
		old.kill()
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(e, "rope_length", to, rope_shift_time).set_trans(Tween.TRANS_SINE)
	_rope_tweens[e] = tw

# --- Golpes ---

func _on_hurtbox_body_entered(body: Node) -> void:
	if not body is RopeEnd:
		return
	var end := body as RopeEnd
	var emboque := end.get_parent() as Emboque
	var flying := emboque != null and emboque.is_flying()
	if not flying and end.linear_velocity.length() < hit_min_speed:
		return
	var v := end.linear_velocity
	if take_hit(v, emboque) != HIT_NONE:
		end.linear_velocity = -v * 0.25

const HIT_NONE := 0      # no le pasó nada (ya mareado, o fuera de la pelea)
const HIT_BLOCKED := 1   # lo paró el escudo
const HIT_OK := 2

## Un golpe (el emboque lanzado o una sopaipilla) con velocidad [param v]. En la
## pelea le quita una vida y se pone el escudo; en la subida y la cima lo marea.
func take_hit(v: Vector2, emboque: Emboque) -> int:
	if mode != Mode.FIGHT and not ((mode == Mode.HARASS or mode == Mode.FOLLOW) and state != State.STUNNED):
		return HIT_NONE
	if _hurt > 0.0:
		if mode == Mode.FIGHT and _shield.active:
			_shield.flash()
			Sfx.play(&"grab", 1.8, -4.0)
			if emboque != null:
				emboque.stop_flight()
			return HIT_BLOCKED
		return HIT_NONE
	if emboque != null:
		emboque.stop_flight()
	_hurt = hurt_time
	_feathers.restart()
	_flash()
	Sfx.play(&"boss_hit")
	_gust_fx.emitting = false
	_art.position = Vector2.ZERO
	if mode == Mode.FIGHT:
		hp -= 1
		hit_taken.emit(hp)
		if hp <= 0:
			defeated.emit()
			return HIT_OK
		# Escudo mágico: invencible un rato y sube rápido, lejos del piso.
		_hurt = shield_time
		_shield.active = true
		_set_state(State.HURT)
		_target = Vector2(clampf(position.x + signf(v.x) * 60.0, 260.0, 1020.0), shield_flee_y)
	elif mode == Mode.FOLLOW:
		# En la subida: mareado arriba al centro (entre los dos caminos) un rato.
		_set_state(State.STUNNED)
		_target = Vector2(640, 0)
		_stars.visible = true
		queue_redraw()
		stunned.emit()
	else:
		# En la cima: mareado en un rincón alto.
		_set_state(State.STUNNED)
		var side := -1.0 if position.x > _harass_center.x else 1.0
		_target = _harass_center + Vector2(side * -380.0, -250.0)
		_stars.visible = true
		stunned.emit()
	return HIT_OK

## Púas del piso: tramos de [member spikes_segment] con huecos de [member spikes_gap]
## (el set 1 corre los huecos a medio camino).
func _spawn_spikes(set_i: int) -> void:
	if _spikes != null and is_instance_valid(_spikes):
		_spikes.queue_free()
	_spikes = GroundSpikes.new()
	var x := spikes_x_range.x + (0.0 if set_i % 2 == 0 else (spikes_segment + spikes_gap) * 0.5)
	while x < spikes_x_range.y - 10.0:
		_spikes.segments.append(Vector2(x, minf(x + spikes_segment, spikes_x_range.y)))
		x += spikes_segment + spikes_gap
	_spikes.position = Vector2(640, spikes_floor_y)
	get_parent().add_child(_spikes)

## El hueco sin púas más cercano a [param x] (para el bot de pruebas); x si no hay púas.
func spike_safe_x(x: float) -> float:
	if _spikes == null or not is_instance_valid(_spikes):
		return x
	var best := x
	var best_d := INF
	for s in _spikes.safe_spots(spikes_x_range.x, spikes_x_range.y):
		if absf(s - x) < best_d:
			best_d = absf(s - x)
			best = s
	return best

## Aviso de la picada de la subida: una línea punteada hasta donde va a caer (tenue
## mientras sigue al jugador, fuerte cuando ya fijó el lugar).
func _draw() -> void:
	if mode != Mode.FOLLOW or state != State.TELEGRAPH or step.get("do", "") != "peck":
		return
	if not is_instance_valid(_peck_target):
		return
	var locked := _t >= peck_track_time
	var bottom := minf(_peck_target.global_position.y + 170.0, _camera.global_position.y + 320.0)
	var col := Color(1.0, 0.3, 0.2, 0.75 if locked else 0.3)
	draw_dashed_line(Vector2(0, 50), Vector2(0, bottom - position.y), col, 5.0 if locked else 3.0, 14.0)

func _flash() -> void:
	var tw := create_tween()
	_sprite.modulate = Color(3, 3, 3)
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.25)

# --- Utilidades ---

func _set_state(s: State) -> void:
	state = s
	_t = 0.0

## Vuela hacia [param to] (sin pasarse). True al llegar.
func _fly_to(to: Vector2, speed: float, delta: float) -> bool:
	position = position.move_toward(to, speed * delta)
	return position.distance_to(to) < 1.0

func _emboques() -> Array[Emboque]:
	var out: Array[Emboque] = []
	for n in get_tree().get_nodes_in_group(&"emboques"):
		out.append(n as Emboque)
	return out

func _screech() -> void:
	Sfx.play(&"tuetue", randf_range(0.97, 1.03))
	_sprite.play(&"screech")
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(_sprite):
			_sprite.play(&"fly"))

func _animate(delta: float) -> void:
	# Aletea más rápido al soplar o picar; mareado, las estrellas giran.
	var fast := state == State.GUST or state == State.SWOOP or state == State.DIVE or state == State.PECK
	_sprite.speed_scale = 2.2 if fast else 1.0
	if _stars.visible:
		_stars.rotation += delta * 4.0
	if mode == Mode.FIGHT or mode == Mode.HARASS or mode == Mode.FOLLOW:
		# Se inclina hacia donde va.
		var lean := 0.0
		if state == State.SWOOP:
			lean = 0.35 * _swoop_dir
		_art.rotation = lerp_angle(_art.rotation, lean, minf(1.0, delta * 8.0))
