extends Sprite2D

# El fuego que lanza una bruja. Al llegar al baston se lo deja completo al mago

const DIBUJOS = [preload("res://sprites/bola_fuego.png"), preload("res://sprites/bola_azul.png")]
const VIAJE = 0.25 # Segundos que tarda en llegar

var _mago: Node2D
var _tipo: int
var _desde: Vector2
var _avance: float = 0.0

func preparar(mago: Node2D, tipo: int) -> void:
	_mago = mago
	_tipo = tipo
	texture = DIBUJOS[tipo]

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_mago) or _mago._muerto:
		queue_free()
		return
	if _avance == 0.0:
		_desde = global_position
	_avance = minf(_avance + delta / VIAJE, 1.0)
	global_position = _desde.lerp(_mago.fuego.punta_baston(), _avance) + Vector2(0.0, -40.0 * _avance * (1.0 - _avance))
	frame = int(_avance * 6.0) % 3
	if _avance >= 1.0:
		_mago.fuego.recargar(_tipo)
		queue_free()
