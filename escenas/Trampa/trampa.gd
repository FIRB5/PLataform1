extends RigidBody2D

@export var raycast: RayCast2D
@export var vibracion: float = 0.0 # Pixeles que tiembla el dibujo mientras cae. En 0 no tiembla

var _cayendo: bool = false
var _tomo_velocidad: bool = false

# Si caen varios bloques casi a la vez suena uno solo, para que no sature
const CUADROS_ENTRE_GOLPES = 4
static var _ultimo_golpe: int = -CUADROS_ENTRE_GOLPES

@onready var dibujo: Sprite2D = $Sprite2D
@onready var polvo: CPUParticles2D = $Polvo
@onready var polvo_ligero: CPUParticles2D = $PolvoLigero # Pista para el jugador atento mientras el bloque espera
@onready var sonido_golpe: AudioStreamPlayer2D = $SonidoGolpe

func _physics_process(_delta:float) -> void:
	if raycast.get_collider() != null:
		freeze = false

	if _cayendo:
		_caer()
	elif not freeze and not _tomo_velocidad:
		_cayendo = true
		polvo.emitting = true
		polvo_ligero.emitting = false
		
func _ready() -> void:
	gravity_scale = 0.7
	# Cada bloque empieza en otro momento, para que los que estan juntos no suelten polvo a la vez
	polvo_ligero.preprocess = randf_range(0.0, polvo_ligero.lifetime * 2.0)

# Solo es visual: tiembla el dibujo, no el bloque, asi cae y golpea igual que siempre
func _caer() -> void:
	# Cambia de lado cada 2 cuadros
	dibujo.position.x = vibracion if Engine.get_physics_frames() % 4 < 2 else -vibracion

	if linear_velocity.y > 20.0:
		_tomo_velocidad = true
	elif _tomo_velocidad or sleeping:
		# Ya choco con algo
		if _tomo_velocidad:
			_sonar()
		_cayendo = false
		_tomo_velocidad = true
		polvo.emitting = false
		dibujo.position = Vector2.ZERO

func _sonar() -> void:
	var cuadro := Engine.get_physics_frames()
	if cuadro - _ultimo_golpe >= CUADROS_ENTRE_GOLPES:
		_ultimo_golpe = cuadro
		sonido_golpe.play()
