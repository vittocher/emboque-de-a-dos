extends Control
class_name LevelNode

## Un nivel en el mapa: ficha de madera (mismo shader que los botones del menú,
## con canto y sombra) con su número. Estados: bloqueado (oscuro, sin número),
## disponible (madera con un anillo que late: "jugá este") y completado (número
## dorado; una sopaipilla al lado si se juntaron todas). Resaltada crece y se
## aclara; al apretarla se hunde. Los sonidos de elegir los pone el mapa (entrar
## o "bloqueado"); el de pasar encima, UiFx.

signal chosen(level_id: String)
signal focused(level_id: String)

const SIZE := 64.0
## Alto del canto de la ficha (px); igual que `depth` del material.
const DEPTH := 5.0

var level_id := ""
var unlocked := false
var completed := false
var all_collected := false

@onready var _fondo: ColorRect = $Fondo
@onready var _number: Label = $Number
@onready var _btn: Button = $Btn
@onready var _ring: Control = $Ring
@onready var _sopaipilla: TextureRect = $Sopaipilla

## El nivel deja lanzar el emboque: anillo verde sutil alrededor.
var throw_level := false
var _hover := false
var _focus := false
var _pulse := 0.0
var _base_scale := 1.0
var _press := 0.0
var _press_tween: Tween
var _lit_tween: Tween

func _ready() -> void:
	pivot_offset = Vector2(SIZE, SIZE) * 0.5
	_btn.pressed.connect(func() -> void: chosen.emit(level_id))
	_btn.mouse_entered.connect(func() -> void:
		_hover = true
		_btn.grab_focus())
	_btn.mouse_exited.connect(func() -> void: _hover = false; _refresh())
	_btn.focus_entered.connect(func() -> void:
		_focus = true
		_refresh()
		focused.emit(level_id))
	_btn.focus_exited.connect(func() -> void: _focus = false; _refresh())
	_btn.button_down.connect(_animate_press.bind(1.0, 0.05))
	_btn.button_up.connect(_animate_press.bind(0.0, 0.14))
	_ring.draw.connect(_draw_ring)

func setup(id: String, number: int, is_unlocked: bool, is_completed: bool, got_all: bool,
		special: bool = false, can_throw: bool = false) -> void:
	level_id = id
	throw_level = can_throw
	_ring.queue_redraw()
	unlocked = is_unlocked
	completed = is_completed
	all_collected = got_all
	# Sin números: el mapa no marca un orden (cada uno elige su camino).
	_number.text = ""
	_number.visible = false
	_sopaipilla.visible = completed and all_collected
	var mat := _fondo.material as ShaderMaterial
	if not unlocked:
		mat.set_shader_parameter("wood_dark", Color(0.10, 0.09, 0.10))
		mat.set_shader_parameter("wood_light", Color(0.22, 0.19, 0.19))
		mat.set_shader_parameter("gold_dim", Color(0.28, 0.25, 0.25))
	elif special:
		# El final: madera dorada y más grande.
		mat.set_shader_parameter("wood_dark", Color(0.45, 0.28, 0.06))
		mat.set_shader_parameter("wood_light", Color(0.86, 0.62, 0.22))
		mat.set_shader_parameter("gold_dim", Color(0.98, 0.82, 0.3))
	if completed and not special:
		# Completado (sin número que lo marque): borde dorado encendido.
		mat.set_shader_parameter("gold_dim", Color(0.98, 0.82, 0.3))
	_base_scale = 1.3 if special else 1.0
	scale = Vector2.ONE * _base_scale
	_refresh()

func button() -> Button:
	return _btn

func _process(delta: float) -> void:
	_pulse += delta
	if unlocked and not completed:
		_ring.queue_redraw()

func _refresh() -> void:
	var active := _focus or _hover
	var mat := _fondo.material as ShaderMaterial
	if _lit_tween != null:
		_lit_tween.kill()
	_lit_tween = create_tween().set_parallel()
	_lit_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("active", v),
		float(mat.get_shader_parameter("active")), 1.0 if active else 0.0, 0.12)
	var target := Vector2.ONE * _base_scale * (1.14 if active else 1.0)
	_lit_tween.tween_property(self, "scale", target, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Golpe de apretar (al elegirla con Enter no hay button_down).
func bump() -> void:
	_apply_press(1.0)
	_animate_press(0.0, 0.18)

func _animate_press(target: float, seconds: float) -> void:
	if _press_tween != null:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_method(_apply_press, _press, target, seconds) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## Hundida 0..1: la cara del disco y el número bajan juntos.
func _apply_press(amount: float) -> void:
	_press = amount
	(_fondo.material as ShaderMaterial).set_shader_parameter("press", amount)
	_number.offset_top = DEPTH * amount
	_number.offset_bottom = -DEPTH + DEPTH * amount

## Anillo que late alrededor de los niveles disponibles sin completar (y, pegado al
## borde, el anillo verde de los niveles donde se lanza el emboque).
func _draw_ring() -> void:
	var center := Vector2(SIZE, SIZE) * 0.5
	if throw_level:
		var a := 0.6 if unlocked else 0.28
		_ring.draw_arc(center, SIZE * 0.5 + 2.5, 0.0, TAU, 48, Color(LevelRules.THROW_COLOR, a), 4.0, true)
		_ring.draw_arc(center, SIZE * 0.5 + 5.5, 0.0, TAU, 48, Color(LevelRules.THROW_COLOR, a * 0.3), 3.0, true)
	if not unlocked or completed:
		return
	var t := 0.5 + 0.5 * sin(_pulse * 3.2)
	_ring.draw_arc(center, SIZE * 0.5 + 8.0 + t * 4.0, 0.0, TAU, 48,
		Color(0.98, 0.82, 0.30, 0.25 + 0.45 * (1.0 - t)), 3.0, true)

## Aparición (al desbloquearse recién).
func pop_in(delay: float) -> void:
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "scale", Vector2.ONE * _base_scale, 0.45) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Sacudida corta (al intentar entrar a un nivel bloqueado).
func shake() -> void:
	var base := position
	var tween := create_tween()
	for dx in [-6.0, 6.0, -4.0, 4.0, 0.0]:
		tween.tween_property(self, "position", base + Vector2(dx, 0), 0.04)
