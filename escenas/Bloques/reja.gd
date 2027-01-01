@tool
extends "res://escenas/Bloques/bloque_rompible.gd"

# Reja de acero. Las bolas no le hacen nada: solo la rompe un jabali embistiendo, y cae completa, con
# todas las rejas que la toquen. Si el mago choca contra una o le pega, suena y cuenta como si golpeara todas.
# En "Diseno" se elige la apariencia, y el cambio se ve ahi mismo en el editor:
# - Barrotes: mide 1 bloque. Se ponen una junto a otra, como en un tileset, para armar cualquier tamano.
#   Solo la de arriba de cada columna lleva la hilera de ladrillo
# - Puerco: mide 2 bloques. Con barrotes abajo queda mas alta
# El origen es el centro del bloque de abajo.

enum Diseno { BARROTES, PUERCO }

@export var diseno: Diseno = Diseno.BARROTES:
	set(valor):
		diseno = valor
		_refrescar()

const NOMBRES: Array[StringName] = [&"barrotes", &"puerco"]
const BLOQUES_DE_ALTO: Array[int] = [1, 2]
const GRUPO = &"rejas"
const MARGEN = 2.0 # Pixeles de separacion con los que todavia cuentan como pegadas

@onready var forma: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	super()
	set_notify_transform(Engine.is_editor_hint())
	_refrescar()

# En el editor, al mover o borrar una reja las de junto se vuelven a dibujar
func _notification(aviso: int) -> void:
	if not Engine.is_editor_hint():
		return
	if aviso == NOTIFICATION_TRANSFORM_CHANGED:
		_refrescar()
	elif aviso == NOTIFICATION_EXIT_TREE:
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, GRUPO, &"_mostrar")

func recibir_embestida(direccion: int = 0) -> void:
	if _roto:
		return
	# Los pedazos del dibujo vuelan a la derecha
	animacion.flip_h = direccion < 0
	super(direccion)
	for otra in _otras():
		if not otra._roto and _toca(otra):
			otra.sonido_embestido.volume_db = -80.0 # Con una que suene basta
			otra.recibir_embestida(direccion)

# Todas las que estan pegadas son una sola reja
func _golpeado() -> Rect2:
	var caja := _caja()
	for otra in _pegadas():
		caja = caja.merge(otra._caja())
	return caja

func _temblar() -> void:
	for otra in _pegadas():
		otra._temblar_sola()

func _temblar_sola() -> void:
	super._temblar()

func _pegadas() -> Array[Node]:
	var juntas: Array[Node] = [self]
	var i := 0
	while i < juntas.size():
		for otra in _otras():
			if not otra._roto and not juntas.has(otra) and juntas[i]._toca(otra):
				juntas.append(otra)
		i += 1
	return juntas

func _refrescar() -> void:
	if is_inside_tree():
		get_tree().call_group(GRUPO, &"_mostrar")

func _mostrar() -> void:
	if not is_node_ready() or not is_inside_tree() or _roto:
		return
	var medida := _medida()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = medida.size
	forma.shape = rectangulo
	forma.position = medida.get_center()
	animacion.offset = medida.get_center()
	super()

func _variante(nombre: StringName) -> StringName:
	var completo := "%s_%s" % [nombre, NOMBRES[diseno]]
	if diseno == Diseno.BARROTES and _tiene_reja_arriba():
		completo += "_unido"
	return StringName(completo)

# Lo que ocupa, contando desde su origen
func _medida() -> Rect2:
	var alto := LADO * BLOQUES_DE_ALTO[diseno]
	return Rect2(-LADO / 2.0, LADO / 2.0 - alto, LADO, alto)

func _caja() -> Rect2:
	return global_transform * _medida()

# Las demas rejas de su mismo nivel
func _otras() -> Array[Node]:
	return get_tree().get_nodes_in_group(GRUPO).filter(func(otra: Node) -> bool: return otra != self and otra.owner == owner)

func _tiene_reja_arriba() -> bool:
	var arriba := global_transform * Vector2(0.0, -LADO)
	return _otras().any(func(otra: Node) -> bool: return otra._caja().has_point(arriba))

# Pegada por un lado, no en diagonal
func _toca(otra: Node) -> bool:
	var caja := _caja()
	return caja.grow_individual(MARGEN, -MARGEN, MARGEN, -MARGEN).intersects(otra._caja()) \
			or caja.grow_individual(-MARGEN, MARGEN, -MARGEN, MARGEN).intersects(otra._caja())
