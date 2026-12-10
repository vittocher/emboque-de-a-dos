extends Node2D
class_name MagicShield

## Escudo mágico del Tue Tue (invencible tras un golpe en la pelea): una burbuja
## violeta que late y brilla con runas que giran. Al bloquear un golpe destella
## ([method flash]). Lo enciende y apaga TueTue con [member active].

@export var radius := 64.0
@export var color := Color(0.62, 0.45, 1.0)

var active := false:
	set(value):
		active = value
		visible = value or _flash > 0.0

var _t := 0.0
var _flash := 0.0
var _fade := 0.0  # 0..1: aparece y desaparece suave

func _ready() -> void:
	z_index = 3
	visible = false

func flash() -> void:
	_flash = 0.25
	visible = true

func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	_fade = move_toward(_fade, 1.0 if active else 0.0, delta * 6.0)
	visible = _fade > 0.0 or _flash > 0.0
	if visible:
		queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 7.0)
	var r := radius * (0.96 + 0.04 * pulse)
	var a := _fade * (0.75 + 0.25 * pulse) + _flash * 2.0
	# Relleno (capas para que se vea suave) y borde.
	for k in 4:
		var rk := r * (1.0 - k * 0.08)
		draw_circle(Vector2.ZERO, rk, Color(color, 0.06 * a))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(color.lightened(0.3), 0.75 * a), 4.0, true)
	draw_arc(Vector2.ZERO, r - 7.0, 0.0, TAU, 64, Color(color, 0.35 * a), 2.0, true)
	# Runas: arcos cortos que giran.
	for k in 6:
		var ang := _t * 1.6 + k * TAU / 6.0
		draw_arc(Vector2.ZERO, r + 6.0, ang, ang + 0.45, 8, Color(1.0, 0.95, 1.0, 0.8 * a), 3.0, true)
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, r, Color(1, 1, 1, _flash * 1.2))
