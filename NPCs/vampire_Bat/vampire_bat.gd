extends "res://NPCs/Voladores/murcielago_suelto.gd"

# Duerme en el techo y baja en picada como el murcielago grande, y abajo vuela derecho. El primer golpe
# nunca lo mata: lo convierte en vampiro, que vuela en olas, mas rapido, y ya no regresa al techo

@export var cuadros_vampiro: SpriteFrames
@export var velocidad_vampiro: float = 90.0
@export var ola_vampiro: float = 20.0 # Pixeles que sube y baja

const BAJADA = 24.0 # Al transformarse baja un poco, para que las alas no queden dentro del techo
const TIEMPO_BAJADA = 0.4

var _es_vampiro: bool = false

func _caminar() -> void:
	super()
	if _fase == Fase.CAMBIAR and _tiempo < TIEMPO_BAJADA:
		velocity.y = BAJADA

func recibir_golpe(dano: int, direccion_bola: int = 0) -> void:
	if _es_vampiro:
		super(dano, direccion_bola)
	else:
		_transformarse(dano)

func recibir_hielo(dano: int, segundos: float, direccion_bola: int = 0) -> void:
	if _es_vampiro:
		super(dano, segundos, direccion_bola)
	else:
		_transformarse(dano)

func _transformarse(dano: int) -> void:
	if _estado == Estado.MUERTO or _fase == Fase.CAMBIAR:
		return
	vida = maxi(vida - dano, 1)
	_empezar_cambio(&"pig_Transforma")

func _terminar_cambio() -> void:
	_es_vampiro = true
	animacion.sprite_frames = cuadros_vampiro
	velocidad_vuelo = velocidad_vampiro
	altura_ola = ola_vampiro
	super()
