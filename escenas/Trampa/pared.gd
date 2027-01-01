extends RigidBody2D

@export var velocidad: float = 400.0
# Relativa a la trampa: si la rotas, la direccion gira con ella
@export var direccion: Vector2 = Vector2.RIGHT
@export var regresar: bool = false # Despues de chocar vuelve a su origen por el mismo camino, y puede lanzarse otra vez
@export var espera: float = 1.0 # Con "regresar", segundos que se queda donde choco antes de volver
var activada: bool = false

# Segundos sin avanzar para saber que ya choco
const TIEMPO_CHOQUE = 0.1
# Segundos que alguien le estorba el regreso para lanzarse otra vez y no dejarlo prensado en su hueco
const TIEMPO_PRENSADO = 0.3

var _inicio: Vector2 # De donde sale y a donde vuelve
var _regresando: bool = false
var _avance: float = 0.0 # Lo mas lejos que ha llegado en este lanzamiento
var _detenida: float = 0.0 # Segundos que lleva sin avanzar

@onready var raycast = $RayCast2D
@onready var forma: CollisionShape2D = $CollisionShape2D

func _ready():
	gravity_scale = 0
	lock_rotation = true
	direccion = direccion.normalized().rotated(global_rotation)
	_inicio = global_position

func _physics_process(delta):
	if not activada:
		if _regresando:
			_volver(delta)
		# Tambien mientras regresa: si alguien le pasa enfrente, se lanza de nuevo desde donde va
		_buscar_jugador()
	else:
		# Forzamos la velocidad constantemente para que el jugador no la frene
		linear_velocity = direccion * velocidad
		if regresar:
			_esperar_choque(delta)

func _buscar_jugador():
	if raycast.is_colliding():
		var colision = raycast.get_collider()
		# El rayo puede recordar un objeto que se acaba de borrar
		if colision and colision.is_in_group("victimas"):
			disparar()

func disparar():
	activada = true
	_regresando = false
	_avance = (global_position - _inicio).dot(direccion)
	_detenida = 0.0
	# Despertar el cuerpo físico por si acaso
	sleeping = false

func _esperar_choque(delta: float) -> void:
	var avance := (global_position - _inicio).dot(direccion)
	# Un margen, porque apretada contra la pared tiembla un poco
	if avance > _avance + velocidad * 0.02:
		_avance = avance
		_detenida = 0.0
		return
	_detenida += delta
	if _detenida >= TIEMPO_CHOQUE + espera:
		activada = false
		_regresando = true
		_avance = avance
		_detenida = 0.0

func _volver(delta: float) -> void:
	var falta := _inicio - global_position
	if falta.length() < 0.1:
		_regresando = false
		linear_velocity = Vector2.ZERO
		return
	# En el ultimo cuadro avanza solo lo que le falta, para quedar justo en su lugar
	linear_velocity = falta.limit_length(velocidad * delta) / delta

	var avance := -falta.dot(direccion)
	if avance < _avance - velocidad * 0.02:
		_avance = avance
		_detenida = 0.0
		return
	_detenida += delta
	if _detenida >= TIEMPO_PRENSADO and _prensa_a_alguien(falta.normalized() * 2.0):
		disparar()

# Si al avanzar eso toca al mago o a una aliada. Busca entre todo lo que toca, porque tambien roza el piso
func _prensa_a_alguien(movimiento: Vector2) -> bool:
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma.shape
	consulta.transform = forma.global_transform.translated(movimiento)
	consulta.collision_mask = collision_mask
	for toque in get_world_2d().direct_space_state.intersect_shape(consulta):
		if toque.collider.is_in_group("victimas"):
			return true
	return false
