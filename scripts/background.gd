extends Sprite2D

## Fondo del nivel (scenes/background.tscn). Al empezar toma el fondo del ambiente
## del nivel (AmbientTheme); si es de otro tamaño que la textura de la escena, se
## escala para cubrir lo mismo. Sin ambiente queda la textura de la escena.
## Solo en juego: en el editor se ve la de siempre (cambiarla ahí la guardaría en
## cada nivel).

func _ready() -> void:
	var amb := AmbientTheme.for_level(get_parent())
	if amb == null or amb.background == null or amb.background == texture:
		return
	if texture != null:
		scale *= texture.get_size() / amb.background.get_size()
	texture = amb.background
