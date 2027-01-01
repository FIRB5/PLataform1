@tool
extends StaticBody2D

# Bloque solido que se puede romper. Los cinco usan este script y solo cambian sus ajustes:
# - Ladrillo agrietado: aguanta 2 bolas de cualquier color
# - Caja de madera: el fuego rojo la quema y se pasa a las que la tocan
# - Hielo con moneda: el fuego rojo lo derrite y suelta la moneda. Tambien sale al darle a una moneda con la bola azul
# - Hielo: igual pero sin nada adentro, y el mago resbala al pasar por encima
# - Reja de acero: las bolas no le hacen nada. Lo que tiene de distinto esta en reja.gd
# Un jabali embistiendo los rompe todos de un golpe. Tambien le tapan la vista, pero si el mago choca contra uno o
# le pega, los jabalies lo oyen y embisten a quien este detras.
# El origen es el centro del bloque, como en los bloques trampa.

@export var lo_dana_el_rojo: bool = true
@export var lo_dana_el_azul: bool = false
@export var golpes: int = 1 # Bolas que aguanta
@export var se_contagia: bool = false # Al romperse con una bola, rompe a los que lo tocan y tambien se contagian
@export var lleva_moneda: bool = false: # La suelta al romperse, y cuenta para ganar el nivel
	set(valor):
		lleva_moneda = valor
		_mostrar()
@export var resbala: bool = false # El mago patina al pasar por encima
@export var cuadro_libre: int = 0 # Cuadro de "romper" en el que deja de ser solido. En 0, de inmediato

const MONEDA = preload("res://escenas/Moneda/moneda.tscn")
const CUADRO_CONTAGIO = 2 # Cuadro de "romper" en el que se pasa a los demas
const LADO = 16.0

var _roto: bool = false
var _moneda: Node2D

@onready var animacion: AnimatedSprite2D = $Animacion
@onready var sonido_golpe: AudioStreamPlayer2D = $SonidoGolpe
@onready var sonido_resiste: AudioStreamPlayer2D = $SonidoResiste
@onready var sonido_romper: AudioStreamPlayer2D = $SonidoRomper
@onready var sonido_embestido: AudioStreamPlayer2D = $SonidoEmbestido
@onready var sonido_choque: AudioStreamPlayer2D = $SonidoChoque

func _ready() -> void:
	if Engine.is_editor_hint():
		_mostrar()
		return
	if lleva_moneda and not _moneda:
		_guardar_moneda()
	_mostrar()
	animacion.frame_changed.connect(_on_cuadro)

func recibir_golpe(_dano: int, _direccion_bola: int = 0) -> void:
	_recibir_bola(lo_dana_el_rojo)

func recibir_hielo(_dano: int, _segundos: float, _direccion_bola: int = 0) -> void:
	_recibir_bola(lo_dana_el_azul)

# Deja de ser solido en este mismo momento, para que el jabali siga corriendo
func recibir_embestida(_direccion: int = 0) -> void:
	if not _roto:
		_romper(&"embestido", sonido_embestido)
	_dejar_pasar()

# La llama el mago al chocar de lado con el
func recibir_choque() -> void:
	if _roto:
		return
	sonido_choque.play()
	_temblar()
	_hacer_ruido()

func _hacer_ruido() -> void:
	get_tree().call_group(&"jabalies", &"oir", _golpeado())

# Lo que ocupa en el nivel lo que golpearon
func _golpeado() -> Rect2:
	return global_transform * Rect2(-LADO / 2.0, -LADO / 2.0, LADO, LADO)

# Lo enciende otro bloque que se esta quemando
func contagiar() -> void:
	if se_contagia and not _roto:
		_romper(&"romper", sonido_romper)

func _recibir_bola(lo_dana: bool) -> void:
	if _roto:
		return
	_hacer_ruido()
	if not lo_dana:
		sonido_resiste.play()
		_temblar()
		return

	golpes -= 1
	if golpes > 0:
		animacion.play(&"golpeado")
		sonido_golpe.play()
		_temblar()
	else:
		_romper(&"romper", sonido_romper)
		if cuadro_libre <= 0:
			# La bola avisa a media fisica, y ahi no se puede cambiar lo solido
			_dejar_pasar.call_deferred()

func _romper(nombre: StringName, sonido: AudioStreamPlayer2D) -> void:
	_roto = true
	# Los pedazos se ven por encima de los bloques de junto
	z_index = 1
	if not animacion.sprite_frames.has_animation(nombre):
		nombre = &"romper"
	nombre = _variante(nombre)
	animacion.animation_finished.connect(animacion.hide)
	animacion.play(nombre)
	sonido.play()
	# Se borra cuando ya termino el dibujo y tambien el sonido
	var cuadros := animacion.sprite_frames
	var dura := cuadros.get_frame_count(nombre) / cuadros.get_animation_speed(nombre)
	create_tween().tween_callback(queue_free).set_delay(maxf(dura, sonido.stream.get_length()) + 0.1)

func _on_cuadro() -> void:
	if not _roto or animacion.animation == &"embestido":
		return
	if animacion.frame == CUADRO_CONTAGIO and se_contagia:
		_contagiar_vecinos()
	if animacion.frame >= cuadro_libre:
		_dejar_pasar()

func _dejar_pasar() -> void:
	collision_layer = 0
	if _moneda:
		_moneda.soltar(global_position, global_position)
		_moneda = null

# Solo los que lo tocan por un lado, no los que estan en diagonal
func _contagiar_vecinos() -> void:
	for medida in [Vector2(LADO + 4.0, LADO / 2.0), Vector2(LADO / 2.0, LADO + 4.0)]:
		var caja := RectangleShape2D.new()
		caja.size = medida
		var consulta := PhysicsShapeQueryParameters2D.new()
		consulta.shape = caja
		consulta.transform = global_transform
		consulta.collision_mask = collision_layer
		for choque in get_world_2d().direct_space_state.intersect_shape(consulta):
			if choque.collider.has_method("contagiar"):
				choque.collider.contagiar()

func _temblar() -> void:
	var tween := create_tween()
	for x: float in [1.0, -1.0, 1.0, 0.0]:
		tween.tween_property(animacion, "position:x", x, 0.04)

# --- Moneda ---

# La llama la moneda que se congelo, antes de poner el bloque en el nivel. Es la misma, asi que no cuenta dos veces
func encerrar(moneda: Node2D) -> void:
	_moneda = moneda
	lleva_moneda = true

func _guardar_moneda() -> void:
	var contenedor := _buscar_contenedor()
	if not contenedor:
		push_warning("%s no puede llevar moneda: el nivel no tiene ContenedorMonedas" % name)
		lleva_moneda = false
		return
	_moneda = MONEDA.instantiate()
	_moneda.tomar()
	# Al empezar el nivel, si el bloque esta dentro del contenedor, este aun no acepta hijos nuevos
	contenedor.agregar_moneda.call_deferred(_moneda)

# Sube por los padres hasta dar con el contenedor de su nivel. Tambien sirve si el bloque esta dentro de el
func _buscar_contenedor() -> ContenedorMonedas:
	var nodo := get_parent()
	while nodo:
		if nodo is ContenedorMonedas:
			return nodo
		for hijo in nodo.get_children():
			if hijo is ContenedorMonedas:
				return hijo
		nodo = nodo.get_parent()
	return null

# Tambien se usa en el editor, para ver el bloque tal como quedara
func _mostrar() -> void:
	if is_node_ready() and not _roto:
		animacion.play(_variante(&"entero"))

# Con que dibujo se muestra. El hielo es transparente, asi que tiene otro dibujo para cuando no lleva nada adentro
func _variante(nombre: StringName) -> StringName:
	var vacio := StringName(nombre + "_vacio")
	return vacio if not lleva_moneda and animacion.sprite_frames.has_animation(vacio) else nombre
