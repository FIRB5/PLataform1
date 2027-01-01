extends AnimatedSprite2D

# El mago dentro de la tienda. Camina y salta como en un nivel, pero aqui nada le hace dano

@export var desde: float # Entre que puntos puede caminar
@export var hasta: float

const VELOCIDAD = 130.0 # Mas despacio que en el nivel, para que sea facil pararse frente a cada cosa
const SALTO = -300.0
const GRAVEDAD = 980.0

var quieto: bool = true
var _rapidez: float = 0.0

@onready var _piso: float = position.y

func colocar(lugar: float) -> void:
	position = Vector2(lugar, _piso)
	_rapidez = 0.0
	flip_h = true
	play(&"idle")

func _process(delta: float) -> void:
	var lado := 0.0 if quieto else signf(Input.get_axis("ui_left", "ui_right"))
	position.x = clampf(position.x + lado * VELOCIDAD * delta, desde, hasta)
	if lado:
		flip_h = lado > 0.0

	var en_piso := position.y >= _piso and _rapidez >= 0.0
	if en_piso and not quieto and Input.is_action_just_pressed("saltar"):
		_rapidez = SALTO
		en_piso = false
	if not en_piso:
		_rapidez += GRAVEDAD * delta
		position.y += _rapidez * delta
		if position.y >= _piso:
			position.y = _piso
			_rapidez = 0.0

	if not en_piso:
		play(&"jump")
	elif lado:
		play(&"run")
	else:
		play(&"idle")
