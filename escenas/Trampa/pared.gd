extends RigidBody2D

@export var velocidad: float = 400.0
# Relativa a la trampa: si la rotas, la direccion gira con ella
@export var direccion: Vector2 = Vector2.RIGHT
var activada: bool = false

@onready var raycast = $RayCast2D

func _ready():
	gravity_scale = 0
	lock_rotation = true
	direccion = direccion.normalized().rotated(global_rotation)

func _physics_process(_delta):
	if not activada:
		_buscar_jugador()
	else:
		# Forzamos la velocidad constantemente para que el jugador no la frene
		linear_velocity = direccion * velocidad

func _buscar_jugador():
	if raycast.is_colliding():
		var colision = raycast.get_collider()
		# El rayo puede recordar un objeto que se acaba de borrar
		if colision and colision.is_in_group("personajes"):
			disparar()

func disparar():
	activada = true
	# Despertar el cuerpo físico por si acaso
	sleeping = false 
