extends Node2D

@export var area_2d: Area2D
@export var reproductor: AudioStreamPlayer2D

var contenedor_monedas: ContenedorMonedas

# Donde flota, sin contar el vaiven. Los puercos calculan su salto con este punto
var reposo: Vector2

const CAPA_SOLIDO = 1
const CAPA_DANO = 2
const CAPA_JUGADOR = 4
const RADIO = 7.0
const BLOQUE = 16.0
const ALTURA_SOBRE_SUELO = 13.0 # Con el vaiven baja 5 pixeles y no llega a tocar el suelo
const ALTURA_BRINCO = 18.0

var _cargada: bool = false # La lleva un puerco
var _cayendo: bool = false
var _congelada: bool = false # Esta dentro de un bloque de hielo por un disparo
var _tween: Tween

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	area_2d.body_entered.connect(_recogida)
	# Solo hace falta vigilar que no la tapen cuando la solto un puerco
	set_physics_process(false)
	reposo = global_position
	if not _cargada:
		_iniciar_animacion()

func _physics_process(_delta: float) -> void:
	if _cargada or _cayendo:
		return

	# Si un bloque trampa o una pared movil la tapa, brinca a un lado para que se pueda recoger
	for choque in _choques(reposo, 1.0, CAPA_SOLIDO):
		var cuerpo: Node2D = choque.collider
		if cuerpo is RigidBody2D and not cuerpo.freeze:
			_caer_desde(reposo, reposo, cuerpo)
			return
	
func _recogida(quien):
	# Las aliadas pasan sin tomarla: solo cuentan las que junta el mago
	if _cargada or quien.is_in_group("aliadas"):
		return

	if contenedor_monedas:
		contenedor_monedas.moneda_recogida()
	else:
		push_warning("%s no cuenta para ganar: el nivel no tiene ContenedorMonedas" % name)
	reproductor.reparent(get_parent())
	reproductor.play()
	queue_free()


func _iniciar_animacion():
	_tween = create_tween()
	_tween.set_loops(0)
	_tween.tween_property(self, "position:y", position.y -5, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position:y", position.y +5, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


# Un puerco la puede agarrar si esta flotando y nadie la tiene
func libre() -> bool:
	return not _cargada and not _cayendo and not is_queued_for_deletion()


# La agarra un puerco: deja de verse, y el mago no la puede recoger hasta que la suelte
func tomar() -> void:
	_cargada = true
	hide()
	area_2d.set_deferred("monitoring", false)
	if _tween:
		_tween.kill()


# El puerco murio. Sale de su mano y cae cerca de su cuerpo; el bloque es el que lo aplasto, si fue eso
func soltar(mano: Vector2, cuerpo: Vector2, bloque: Node2D = null) -> void:
	_cargada = false
	show()
	area_2d.set_deferred("monitoring", true)
	set_physics_process(true)
	if _congelada:
		# Se queda flotando donde estaba antes del disparo
		_congelada = false
		global_position = reposo
		_iniciar_animacion()
	else:
		_caer_desde(mano, cuerpo, bloque)


# La llama la bola azul al tocarla: queda dentro de un bloque de hielo solido, y sale cuando lo derriten o lo
# rompen. Si no se puede congelar, la bola sigue de largo
func congelar() -> bool:
	if not libre():
		return false
	var lugar := _lugar_del_hielo()
	# Encima del mago o de un puerco no, porque los dejaria atorados adentro
	for choque in _choques(lugar, BLOQUE / 2.0, CAPA_SOLIDO | CAPA_JUGADOR):
		if choque.collider is CharacterBody2D and not choque.collider.is_in_group("aliadas"):
			return false

	_congelada = true
	tomar()
	# Con load y no preload, porque el bloque tambien carga la escena de la moneda
	var hielo: Node2D = load("res://escenas/Bloques/hielo_con_moneda.tscn").instantiate()
	hielo.encerrar(self)
	# La bola avisa a media fisica, y ahi no se puede agregar algo solido
	_poner_hielo.call_deferred(hielo, lugar)
	return true


func _poner_hielo(hielo: Node2D, lugar: Vector2) -> void:
	get_parent().add_child(hielo)
	hielo.global_position = lugar
	hielo.sonido_choque.play()


# Si flota cerca del piso, el bloque se apoya en el. Si no, se queda en el aire
func _lugar_del_hielo() -> Vector2:
	var suelo := _rayo(reposo, reposo + Vector2.DOWN * BLOQUE, null)
	return Vector2(reposo.x, suelo.position.y - BLOQUE / 2.0) if suelo else reposo


func _caer_desde(inicio: Vector2, centro: Vector2, bloque: Node2D) -> void:
	_cayendo = true
	reposo = _buscar_lugar(centro, bloque)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_brinco.bind(inicio, reposo), 0.0, 1.0, 0.45 + inicio.distance_to(reposo) / 400.0)
	_tween.tween_callback(_posar)


func _brinco(avance: float, inicio: Vector2, final: Vector2) -> void:
	global_position = inicio.lerp(final, avance) + Vector2.UP * ALTURA_BRINCO * 4.0 * avance * (1.0 - avance)


func _posar() -> void:
	_cayendo = false
	_iniciar_animacion()


# Prueba debajo del puerco y luego cada vez mas lejos, empezando por el lado del mago
func _buscar_lugar(centro: Vector2, bloque: Node2D) -> Vector2:
	var lado := 1.0
	var mago := get_tree().get_first_node_in_group("personajes") as Node2D
	if mago and mago.global_position.x < centro.x:
		lado = -1.0

	var con_picos := Vector2.INF
	for distancia: float in [0.0, 8.0, 17.0, 25.0, 33.0]:
		for signo: float in [lado, -lado]:
			var x := centro.x + distancia * signo
			if bloque:
				# Fuera de la columna donde va a quedar el bloque
				x = bloque.global_position.x + (17.0 + distancia) * signo
			if _rayo(centro, Vector2(x, centro.y), bloque):
				continue # Hay una pared en medio
			var suelo := _rayo(Vector2(x, centro.y), Vector2(x, centro.y + 400.0), bloque)
			if not suelo:
				continue

			var lugar: Vector2 = suelo.position + Vector2.UP * ALTURA_SOBRE_SUELO
			if _choques(lugar, RADIO, CAPA_SOLIDO).any(func(choque): return not choque.collider is CharacterBody2D):
				continue
			if not _choques(lugar, RADIO, CAPA_DANO).any(func(choque): return choque.collider is TileMapLayer):
				return lugar
			if con_picos == Vector2.INF:
				con_picos = lugar

	# No hay un lugar mejor: junto a los picos o, si ni eso, donde murio el puerco
	return con_picos if con_picos != Vector2.INF else centro


# Lo primero solido entre dos puntos. Los puercos no cuentan, y el bloque que lo aplasto tampoco
func _rayo(desde: Vector2, hasta: Vector2, bloque: Node2D) -> Dictionary:
	var ignorar: Array[RID] = []
	if bloque:
		ignorar.append(bloque.get_rid())
	while true:
		var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, CAPA_SOLIDO, ignorar)
		var choque := get_world_2d().direct_space_state.intersect_ray(consulta)
		if not choque or not choque.collider is CharacterBody2D:
			return choque
		ignorar.append(choque.rid)
	return {}


func _choques(lugar: Vector2, radio: float, capa: int) -> Array[Dictionary]:
	var circulo := CircleShape2D.new()
	circulo.radius = radio
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = circulo
	consulta.transform = Transform2D(0.0, lugar)
	consulta.collision_mask = capa
	return get_world_2d().direct_space_state.intersect_shape(consulta)
