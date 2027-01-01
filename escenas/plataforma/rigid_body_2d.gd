extends RigidBody2D

@export var velocidad: float = 40.0 # Pixeles por segundo
@export var espera: float = 1.0 # Segundos que se detiene arriba y abajo
@export var reaparecer: bool = false # Al llegar arriba desaparece y vuelve a salir en su origen, en vez de bajar

# Con "reaparecer", los ultimos segundos de la subida en los que se desvanece, como aviso
const TIEMPO_DESVANECER = 0.3
# Cuadros que no es solida al reaparecer. Si volviera a su origen siendo solida, arrastraria a quien este encima
const CUADROS_OCULTA = 4

var _origen: Vector2
var _destino: Vector2
var _subiendo: bool = true
var _tiempo_espera: float = 0.0
var _cuadros_oculta: int = 0 # Los que le faltan para volver a ser solida

@onready var raycast: RayCast2D = $RayCast2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var forma: CollisionShape2D = $CollisionShape2D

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
	if _cuadros_oculta > 0:
		_volver_al_origen()
		return

	if _tiempo_espera > 0.0:
		_tiempo_espera -= delta
		return

	var objetivo := _destino if _subiendo else _origen
	position = position.move_toward(objetivo, velocidad * delta)

	if reaparecer and _subiendo:
		sprite.modulate.a = clampf(position.distance_to(_destino) / (velocidad * TIEMPO_DESVANECER), 0.0, 1.0)
		if position.is_equal_approx(_destino):
			forma.disabled = true
			_cuadros_oculta = CUADROS_OCULTA
		return

	# Al llegar a un extremo espera un momento y cambia de sentido
	if position.is_equal_approx(objetivo):
		_subiendo = not _subiendo
		_tiempo_espera = espera

# Primero se mueve y unos cuadros despues vuelve a ser solida, ya quieta
func _volver_al_origen() -> void:
	position = _origen
	_cuadros_oculta -= 1
	if _cuadros_oculta == 0:
		forma.disabled = false
		sprite.modulate.a = 1.0
		_tiempo_espera = espera
