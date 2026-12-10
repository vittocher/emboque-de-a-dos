extends Node2D
class_name GroundSpikes

## Púas del piso (ataque del Tue Tue en la pelea, como en Hollow Knight): primero
## asoman en el piso, chiquitas y temblando (AVISO, no dañan); después salen hacia
## arriba de golpe y ahí sí golpean a quien esté encima (Player.hurt). Entre los
## tramos de púas quedan huecos seguros: hay que pararse en uno durante el aviso.
## Va en el mundo, con la posición en la superficie del piso; la crea TueTue.

## Tramos con púas (x0, x1) en coordenadas del mundo.
var segments: Array[Vector2] = []
var warn_time := 1.1
var rise_time := 0.08
var hold_time := 0.7
var retract_time := 0.3
var height := 78.0
## Empujón a quien pinchan (x hacia el hueco más cercano).
var knockback := Vector2(220, -460)

var _t := 0.0
var _h := 0.0          # alto actual de las púas
var _rumble := false

func total_time() -> float:
	return warn_time + rise_time + hold_time + retract_time

## Huecos seguros entre los tramos, dentro de [param lo]..[param hi].
func safe_spots(lo: float, hi: float) -> Array[float]:
	var out: Array[float] = []
	var x := lo
	var sorted := segments.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for s in sorted:
		if s.x - x >= 60.0:
			out.append((x + s.x) * 0.5)
		x = maxf(x, s.y)
	if hi - x >= 60.0:
		out.append((x + hi) * 0.5)
	return out

func _ready() -> void:
	z_index = 2
	Sfx.play(&"step", 0.55, 2.0)

func _physics_process(delta: float) -> void:
	_t += delta
	var t := _t - warn_time
	if t < 0.0:
		_h = 0.0
	elif t < rise_time:
		_h = height * t / rise_time
		if not _rumble:
			_rumble = true
			Sfx.play(&"swoop", 1.5)
	elif t < rise_time + hold_time:
		_h = height
	elif t < rise_time + hold_time + retract_time:
		_h = height * (1.0 - (t - rise_time - hold_time) / retract_time)
	else:
		queue_free()
		return
	if _h > 6.0:
		_hurt_players()
	queue_redraw()

func _hurt_players() -> void:
	for p in get_tree().get_nodes_in_group(&"players"):
		var pl := p as Player
		var px := pl.global_position.x
		var feet := pl.global_position.y + 32.0
		for s in segments:
			if px + 20.0 > s.x and px - 20.0 < s.y and feet > global_position.y - _h:
				var side := -1.0 if px < (s.x + s.y) * 0.5 else 1.0
				if pl.hurt(Vector2(knockback.x * side, knockback.y)):
					Sfx.play(&"boss_hit", 1.2, -4.0)
				break

func _draw() -> void:
	var warn := _t < warn_time
	for s in segments:
		var x0 := s.x - global_position.x
		var x1 := s.y - global_position.x
		var n := maxi(2, int((x1 - x0) / 22.0))
		var w := (x1 - x0) / n
		if warn:
			# Aviso: grietas rojizas y puntitas que tiemblan (no dañan).
			var glow := 0.35 + 0.25 * sin(_t * 18.0)
			draw_rect(Rect2(x0, -5.0, x1 - x0, 6.0), Color(0.9, 0.25, 0.15, glow))
			for k in n:
				var cx := x0 + w * (k + 0.5) + randf_range(-1.5, 1.5)
				var h := 9.0 + 3.0 * sin(_t * 25.0 + k)
				_spike(cx, w * 0.5, h)
		else:
			for k in n:
				var cx := x0 + w * (k + 0.5)
				var h := _h * (0.85 + 0.15 * float((k * 7) % 3) / 2.0)
				_spike(cx, w * 0.55, h)

func _spike(cx: float, half: float, h: float) -> void:
	if h <= 0.5:
		return
	var pts := PackedVector2Array([Vector2(cx - half, 0), Vector2(cx, -h), Vector2(cx + half, 0)])
	draw_colored_polygon(pts, Color(0.9, 0.86, 0.78))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), Color(0.18, 0.12, 0.12), 2.0, true)
	draw_line(Vector2(cx, -h), Vector2(cx + half * 0.4, -h * 0.35), Color(1, 1, 1, 0.5), 1.5)
