extends AnimatedSprite2D

# El mago del selector de niveles: camina hasta la puerta elegida, y al aceptar entra por ella

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")
const VELOCIDAD = 200.0 # Pixeles por segundo, igual que en el juego
const AL_LADO = 9.0 # Que tan lejos del marco se para
const TIEMPO_ENTRAR = 0.4

var _puerta: Control
var _entra: bool = false

@onready var llama: Sprite2D = $Llama

func _process(delta: float) -> void:
	if _puerta:
		_caminar(delta)
	var punta: Vector2 = FUEGO_MAGO.PUNTAS[animation][frame]
	llama.position = Vector2(-punta.x if flip_h else punta.x, punta.y - 5.5)

# La primera vez ya esta ahi; despues camina de una puerta a otra
func ir_a(puerta: Control) -> void:
	var ya_esta := _puerta != null
	_puerta = puerta
	if not ya_esta:
		position.x = _lugar()
		flip_h = true
		play(&"idle")

# Para que la proxima vez que se abra el selector aparezca junto a la elegida
func salir() -> void:
	_puerta = null

# Camina hasta enfrente de la puerta, la abre y se pierde en lo oscuro
func entrar(puerta: Control) -> void:
	_puerta = puerta
	_entra = true
	while position.x != _lugar():
		await get_tree().process_frame
	_puerta = null
	puerta.abrir()
	play(&"run")
	var paso := create_tween().set_parallel()
	paso.tween_property(self, "position:y", position.y - 5.0, TIEMPO_ENTRAR)
	paso.tween_property(self, "scale", Vector2(0.75, 0.75), TIEMPO_ENTRAR)
	paso.tween_property(self, "modulate", Color(0.0, 0.0, 0.0, 0.0), TIEMPO_ENTRAR).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await paso.finished

func _caminar(delta: float) -> void:
	var lugar := _lugar()
	if position.x == lugar:
		flip_h = true
		play(&"idle")
		return
	flip_h = lugar > position.x
	play(&"run")
	position.x = move_toward(position.x, lugar, VELOCIDAD * delta)

# Se mide cada vez, porque con muchos niveles las puertas se recorren
func _lugar() -> float:
	var caja := (get_parent() as Control).get_global_transform().affine_inverse() * _puerta.get_global_rect()
	return roundf(caja.get_center().x if _entra else caja.position.x - AL_LADO)
