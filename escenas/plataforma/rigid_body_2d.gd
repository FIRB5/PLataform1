extends RigidBody2D

@export var velocidad: float = 40.0 # Pixeles por segundo
@export var espera: float = 1.0 # Segundos que se detiene arriba y abajo

var _origen: Vector2
var _destino: Vector2
var _subiendo: bool = true
var _tiempo_espera: float = 0.0

@onready var raycast: RayCast2D = $RayCast2D

func _ready() -> void:
	# En modo cinematico no le afecta la gravedad ni el peso del jugador,
	# solo se mueve por codigo y arrastra a quien este encima
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	freeze = true

	# El largo del RayCast2D es la altura que sube la plataforma
	_origen = position
	_destino = _origen + Vector2.UP * raycast.target_position.length()
	_tiempo_espera = espera

func _physics_process(delta: float) -> void:
	if _tiempo_espera > 0.0:
		_tiempo_espera -= delta
		return

	var objetivo := _destino if _subiendo else _origen
	position = position.move_toward(objetivo, velocidad * delta)

	# Al llegar a un extremo espera un momento y cambia de sentido
	if position.is_equal_approx(objetivo):
		_subiendo = not _subiendo
		_tiempo_espera = espera
