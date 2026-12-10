extends Area2D
class_name SopaipillaDagger

## Sopaipilla lanzada como una daga (nivel del jefe): sale de la mano hacia donde
## mira el jugador, recta, rápida y sin caer. Le pega al Tue Tue igual que el
## emboque lanzado (le quita una vida en la pelea, lo marea en la subida y la cima)
## y, para que no sea tan fácil, también le pega al COMPAÑERO (golpe: empujón,
## aturdido y parpadeo). Se deshace al chocar con el terreno o al llegar lejos.
## La crea BossFight (ver [method BossFight.throw_dagger]).

const FRAMES := preload("res://assets/props/puntos/sopaipilla_frames.tres")

## Rapidez (px/s) y alcance (s de vuelo).
var speed := 1150.0
var lifetime := 1.1
## Empujón al compañero que le pega (x hacia donde vuela).
var knockback := Vector2(340, -200)

var dir := 1
var thrower: Node2D
var boss: TueTue

var _t := 0.0
var _done := false
var _sprite: AnimatedSprite2D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2  # terreno + jugadores
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	shape.shape = circle
	add_child(shape)
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = FRAMES
	_sprite.scale = Vector2.ONE * 0.07
	_sprite.play()
	add_child(_sprite)
	z_index = 2
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	position.x += dir * speed * delta
	_sprite.rotation += dir * delta * 22.0
	if boss != null and boss.visible and position.distance_to(boss.position) < 55.0:
		boss.take_hit(Vector2(dir * speed, 0.0), null)
		_poof()
		return
	if _t >= lifetime:
		_poof()

func _on_body_entered(body: Node) -> void:
	if _done or body == thrower:
		return
	if body is Player:
		if (body as Player).hurt(Vector2(knockback.x * dir, knockback.y)):
			Sfx.play(&"boss_hit", 1.6, -6.0)
	_poof()

## Se deshace (migas que saltan) y se borra.
func _poof() -> void:
	_done = true
	set_deferred("monitoring", false)
	var tw := create_tween()
	tw.tween_property(_sprite, "scale", _sprite.scale * 1.8, 0.12)
	tw.parallel().tween_property(_sprite, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)
