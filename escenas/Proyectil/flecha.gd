extends CharacterBody2D

# De lado sale horizontal y baja en parabola hasta tocar el suelo en su destino.
# Hacia arriba sube frenandose, se voltea y cae.
# Mata al mago por estar en la capa Damage, igual que las trampas.
# Atraviesa a los otros puercos y las plataformas delgadas

@export var velocidad: float = 100.0 # Pixeles por segundo, siempre en horizontal
@export var tiempo_en_suelo: float = 0.5 # Segundos que se queda tirada antes de desaparecer

const PUERCO = preload("res://NPCs/green_Pig/green_pig.gd")
const TIEMPO_VIDA = 6.0 # Por si se cae del nivel
# Capa 6: las plataformas delgadas, fijas o moviles. Las bolas del mago tambien las atraviesan
const CAPA_PLATAFORMA = 1 << 5
const MARGEN_PLATAFORMA = 4.0 # Pixeles. Mas de lo que se mueve una plataforma en un cuadro

var _direccion: int = -1 # -1 izquierda, 1 derecha. El sprite original mira a la izquierda
var _gravedad: float = 0.0
var _tiempo: float = 0.0
var _tiempo_llegada: float = 0.0

@onready var dibujo: Sprite2D = $Sprite2D
@onready var forma: CollisionShape2D = $CollisionShape2D

# El destino es donde su punta debe tocar el suelo
func lanzar(origen: Vector2, destino: Vector2) -> void:
	global_position = origen
	_direccion = 1 if destino.x > origen.x else -1
	dibujo.flip_h = _direccion > 0

	var mitad: Vector2 = forma.shape.size / 2.0
	_tiempo_llegada = (absf(destino.x - origen.x) - mitad.x) / velocidad
	# La gravedad justa para bajar esa altura en ese tiempo
	_gravedad = 2.0 * (destino.y - origen.y - mitad.y) / (_tiempo_llegada * _tiempo_llegada)
	velocity = Vector2(_direccion * velocidad, 0.0)

# Sube esa altura desde la punta de la ballesta. Empieza dentro del puerco, para no
# aparecer del otro lado de un techo bajo
func lanzar_arriba(centro: Vector2, punta: Vector2, altura: float) -> void:
	global_position = centro
	rotation = PI / 2.0
	_tiempo_llegada = INF
	# La gravedad justa para quedarse sin velocidad a esa altura
	_gravedad = velocidad * velocidad / (2.0 * altura)
	velocity = Vector2(0.0, -velocidad)
	_avanzar(punta - centro)

func _physics_process(delta: float) -> void:
	_tiempo += delta
	if _tiempo > TIEMPO_VIDA:
		queue_free()
		return

	# Si en su destino no habia suelo, se cae como cualquier objeto
	if _tiempo > _tiempo_llegada:
		_gravedad = get_gravity().y
		dibujo.rotation = _direccion * atan2(velocity.y, velocidad)

	_avanzar(velocity * delta + Vector2(0, _gravedad * delta * delta / 2.0))
	velocity.y += _gravedad * delta
	# De regreso del disparo hacia arriba, la punta va hacia abajo
	if _tiempo_llegada == INF:
		dibujo.flip_h = velocity.y > 0.0

func _avanzar(tramo: Vector2) -> void:
	_ignorar_plataformas(tramo)
	var choque := move_and_collide(tramo)
	# A los otros puercos los atraviesa sin hacerles nada
	while choque and choque.get_collider() is PUERCO:
		add_collision_exception_with(choque.get_collider())
		choque = move_and_collide(choque.get_remainder())
	if not choque:
		return

	# Un techo solo la detiene: desde ahi cae
	if velocity.y < 0.0:
		velocity.y = 0.0
	else:
		_caer()

# Antes de tocarlas: una plataforma que sube la empujaria sin que cuente como choque.
# Con el RID, porque las plataformas fijas son del mismo mapa que los muros
func _ignorar_plataformas(tramo: Vector2) -> void:
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma.shape
	consulta.transform = forma.global_transform
	consulta.motion = tramo
	consulta.margin = MARGEN_PLATAFORMA
	consulta.collision_mask = CAPA_PLATAFORMA
	for plataforma in get_world_2d().direct_space_state.intersect_shape(consulta):
		PhysicsServer2D.body_add_collision_exception(get_rid(), plataforma.rid)

# Ya en el suelo o contra una pared no hace dano
func _caer() -> void:
	set_physics_process(false)
	collision_layer = 0
	var final := create_tween()
	final.tween_interval(tiempo_en_suelo)
	final.tween_property(self, "modulate:a", 0.0, 0.2)
	final.tween_callback(queue_free)
