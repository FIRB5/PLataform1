extends RigidBody2D

@export var raycast: RayCast2D
@export var vibracion: float = 0.0 # Pixeles que tiembla el dibujo mientras cae. En 0 no tiembla

var _cayendo: bool = false
var _tomo_velocidad: bool = false
var _atravesados: Array = [] # Los que va aplastando. No choca con ellos hasta que se separen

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

	_soltar_atravesados()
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

# Sigue cayendo a traves de el, en vez de detenerse en su cabeza
func atravesar(cuerpo: PhysicsBody2D) -> void:
	if not cuerpo in _atravesados:
		_atravesados.append(cuerpo)
		add_collision_exception_with(cuerpo)
		sleeping = false

# Ya en el piso, vuelve a ser solido para quien se haya quitado
func _soltar_atravesados() -> void:
	if _atravesados.is_empty() or linear_velocity.y > 1.0:
		return
	var caja := PhysicsShapeQueryParameters2D.new()
	caja.shape = RectangleShape2D.new()
	caja.shape.size = Vector2(20, 20)
	caja.transform = Transform2D(0.0, global_position)
	caja.collision_mask = collision_mask
	var tocados := get_world_2d().direct_space_state.intersect_shape(caja).map(func(toque): return toque.collider)
	for cuerpo in _atravesados.duplicate():
		if is_instance_valid(cuerpo) and cuerpo in tocados:
			continue
		if is_instance_valid(cuerpo):
			remove_collision_exception_with(cuerpo)
		_atravesados.erase(cuerpo)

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
