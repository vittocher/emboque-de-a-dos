extends SceneTree
## Dibuja la escena de la miniatura (para Newgrounds) con el arte real del juego, en dos capas:
##   fondo.png  = el patio al atardecer, repisas vestidas por TerrainArt, fuego y sopaipillas;
##   frente.png = los dos jugadores, las cuerdas, la campana y el palito (fondo transparente).
## componer.py les pone sombra y el título. Coordenadas de nivel (1280×720); la ventana es de
## 1920×1080 (el juego la escala ×1,5). La cuadrada se dibuja igual y componer.py recorta el centro
## (720 unidades de nivel = 1080 px).
## Uso (desde la raíz del proyecto; lo llama tools/miniatura/hacer_miniatura.sh):
##   godot --path . --resolution 1920x1080 -s tools/miniatura/render.gd -- <carpeta_salida> ancho
##   godot --path . --resolution 1920x1080 -s tools/miniatura/render.gd -- <carpeta_salida> cuadrada
## Sin --headless (necesita dibujar).
const C := 640.0          # centro de la vista
const LEDGE_Y := 535.0    # techo de las repisas donde pisan los jugadores
const PIT_Y := 668.0      # piso del foso de fuego entre ellas
const FEET := 152.0       # de los pies al centro del cuadro de 320 px del jugador

var fondo: Array[Node] = []
var frente: Array[Node] = []

func _initialize() -> void:
	_run.call_deferred()

func block(root: Node, x0: float, y0: float, x1: float, y1: float) -> void:
	var b = load("res://scenes/block.tscn").instantiate()
	b.position = Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	b.size = Vector2(x1 - x0, y1 - y0)
	root.add_child(b)

func sprite(root: Node, tex: String, pos: Vector2, scale: float, rot_deg := 0.0, flip := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(tex)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = pos
	s.scale = Vector2.ONE * scale
	s.rotation_degrees = rot_deg
	s.flip_h = flip
	root.add_child(s)
	frente.append(s)
	return s

## Cuerda con la textura del juego: una curva que cuelga entre la mano y el extremo.
func rope(root: Node, a: Vector2, b: Vector2, sag: float) -> void:
	var l := Line2D.new()
	l.texture = load("res://assets/emboque/cuerda.png")
	l.texture_mode = Line2D.LINE_TEXTURE_TILE
	l.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.width = 6.0
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	var ctrl := (a + b) * 0.5 + Vector2(0, sag)
	for i in 41:
		var t := i / 40.0
		l.add_point(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	root.add_child(l)
	frente.append(l)

## Rayitas de "¡toc!" alrededor del emboque, como en la portada.
func sparks(root: Node, center: Vector2, angles: Array, r0: float, r1: float) -> void:
	for ang in angles:
		var d := Vector2.from_angle(deg_to_rad(ang))
		var l := Line2D.new()
		l.width = 7.0
		l.default_color = Color(0.99, 0.83, 0.25)
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		l.add_point(center + d * r0)
		l.add_point(center + d * r1)
		root.add_child(l)
		frente.append(l)

## Oculta todo lo que dibuja un nodo (TerrainArt es un Node: se ocultan sus hijos).
func _hide(n: Node) -> void:
	if n is CanvasItem:
		n.visible = false
	else:
		for c in n.get_children():
			_hide(c)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "."
	var formato: String = args[1] if args.size() > 1 else "ancho"
	var ancho := formato == "ancho"
	var half := (1280.0 if ancho else 720.0) * 0.5   # media vista, en unidades de nivel
	var inner := 175.0 if ancho else 120.0            # del centro al borde de cada repisa
	var pscale := 0.78 if ancho else 0.6              # escala de los jugadores (en juego, 0,21)
	var px := (inner + 120.0) if ancho else (inner + 108.0)   # del centro a cada jugador

	var root := Node2D.new()
	root.name = "Miniatura"
	root.set_meta("ambient", "patio_atardecer")
	var bg = load("res://scenes/background.tscn").instantiate()
	root.add_child(bg)
	fondo.append(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(C, 360)
	root.add_child(cam)
	block(root, C - half - 60, LEDGE_Y, C - inner, 760)
	block(root, C + inner, LEDGE_Y, C + half + 60, 760)
	block(root, C - inner, PIT_Y, C + inner, 760)
	var ta = load("res://scenes/terrain_art.tscn").instantiate()
	root.add_child(ta)
	fondo.append(ta)
	var fire = load("res://scenes/both_death_zone.tscn").instantiate()
	fire.position = Vector2(C, PIT_Y - 22)
	fire.scale = Vector2(inner * 2 / 100.0, 1.5)
	root.add_child(fire)
	fondo.append(fire)
	# Sopaipillas flotando (lo que se junta en los niveles).
	var sop: Array = [Vector2(C - half + 70, 150), Vector2(C - half + 125, 120), Vector2(C + half - 70, 150),
		Vector2(C + half - 125, 120)] if ancho else [Vector2(C - half + 50, 285), Vector2(C + half - 50, 285)]
	for p in sop:
		var s = load("res://scenes/collectible.tscn").instantiate()
		s.position = p
		s.scale = Vector2.ONE * 1.6
		root.add_child(s)
		fondo.append(s)

	# Jugadores: el cuadro de lanzar (brazo arriba) mirando al centro; el brazo de arriba
	# tira de la cuerda. Los PNG miran a la izquierda.
	var feet := LEDGE_Y - FEET * pscale
	var p1 := Vector2(C - px, feet)
	var p2 := Vector2(C + px, feet)
	var hand := Vector2(108, -122) * pscale   # mano levantada, con el cuadro dado vuelta
	var h1 := p1 + hand
	var h2 := p2 + Vector2(-hand.x, hand.y)
	# El emboque en el aire, al centro: la campana (boca abajo) cae sobre la punta del palito.
	var ey := 378.0 if ancho else 382.0     # altura de la boca de la campana
	var es := 1.0 if ancho else 0.9
	var campana := Vector2(C + 4 * es, ey - 66 * es)
	var tip_dir := Vector2.from_angle(deg_to_rad(-82))
	var tip := Vector2(C + 2 * es, ey + 44 * es)
	var palito := tip - tip_dir * 82 * es
	var handle := palito - tip_dir * 70 * es
	rope(root, h1, campana + Vector2(-20, -40) * es, 60)
	rope(root, h2, handle, 70)
	sparks(root, Vector2(C, ey + 20 * es), [165, 200, 230, -50, -20, 15], 58 * es, 88 * es)
	sprite(root, "res://assets/emboque/palito.png", palito, 0.3 * es, 53)
	sprite(root, "res://assets/emboque/campana.png", campana, 0.3 * es, -6)
	sprite(root, "res://assets/jugadores/p1/throw/P1_THROW.png", p1, pscale, -4, true)
	sprite(root, "res://assets/jugadores/p2/throw/P2_THROW.png", p2, pscale, 4, false)

	get_root().add_child(root)
	current_scene = root
	for i in 20:
		await process_frame
	await create_timer(0.6).timeout
	for n in frente:
		n.visible = false
	await process_frame
	await process_frame
	get_root().get_texture().get_image().save_png(out_dir.path_join("fondo.png"))
	for n in frente:
		n.visible = true
	for n in root.get_children():
		if not n in frente:
			_hide(n)
	get_root().transparent_bg = true
	await process_frame
	await process_frame
	get_root().get_texture().get_image().save_png(out_dir.path_join("frente.png"))
	quit()
