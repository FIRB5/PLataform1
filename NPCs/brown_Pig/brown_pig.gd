extends "res://NPCs/red_Pig/red_pig.gd"

# Camina, salta y ataca de lado como el puerco rojo, pero sin escudo, y ademas:
# - Al ver al mago lo persigue corriendo y saltando hasta 3 bloques. Lo deja ir si pasa unos segundos
#   sin verlo
# - Al pasar por donde puede revivir a otro enemigo se detiene y lo revive. Si lo golpean o lo
#   congelan, se interrumpe. Donde y como revive cada uno esta en NPCs/Tumba/tumba.gd
# - No agarra monedas

@export var altura_vista: float = 64.0 # Pixeles hacia arriba y hacia abajo en los que lo ve. Son 4 bloques
@export var velocidad_persecucion: float = 120.0 # El mago corre a 200
@export var tiempo_sin_verlo: float = 3.0 # Segundos que lo sigue despues de perderlo de vista
@export_range(0.0, 1.0) var probabilidad_fantasma: float = 0.5 # Los demas puercos reviven como esqueletos

const PUERCO = preload("res://NPCs/green_Pig/green_pig.gd")
const ESQUELETO = preload("res://NPCs/skeleton_Pig/skeleton_pig.tscn")
const FANTASMA = preload("res://NPCs/ghost_Pig/fantasma_revivido.tscn")
const PODRIDO = preload("res://NPCs/rotten_Bat/rotten_bat.tscn")
const LUZ = preload("res://NPCs/brown_Pig/luz_revivir.tscn")

const ALCANCE_TUMBA = Vector2(8, 12) # Que tan cerca tiene que pasar para revivir
const SEPARACION_PODRIDOS = 14.0 # Pixeles a cada lado en los que salen los dos del jabali
const DESCANSO_REVIVIR = 1.0 # Tras interrumpirlo, segundos antes de volver a intentarlo
const MISMA_COLUMNA = 4.0
const MEJORA_MINIMA = 8.0 # Solo salta si queda al menos esto mas cerca de la altura del mago
const TIEMPO_ENTRE_INTENTOS = 0.2

var _perseguido: Node2D
var _tiempo_sin_ver: float = 0.0
var _velocidad_paseo: float
var _tumba: Node2D # La que esta reviviendo
var _luz: Node2D
var _descanso: float = 0.0

@onready var aviso: AnimatedSprite2D = $Aviso
@onready var sonido_alerta: AudioStreamPlayer2D = $SonidoAlerta
@onready var sonido_revivir: AudioStreamPlayer2D = $SonidoRevivir

func _ready() -> void:
	super()
	_velocidad_paseo = velocidad
	aviso.animation_finished.connect(aviso.hide)

func _physics_process(delta: float) -> void:
	_descanso = maxf(_descanso - delta, 0.0)
	super(delta)

func _caminar() -> void:
	if _tumba:
		_seguir_reviviendo()
		return

	_actualizar_persecucion()
	if is_on_floor():
		var ataca := _jugador_a_la_vista() and _puede_atacar(_perseguido)
		if not ataca:
			var tumba := _tumba_cercana()
			if tumba:
				_empezar_a_revivir(tumba)
				return
			if _perseguido and _perseguir():
				return
	super()

# --- Persecucion ---

func _actualizar_persecucion() -> void:
	var visto := _buscar_jugador()
	if visto:
		if not _perseguido:
			_avisar(&"alerta")
			sonido_alerta.play()
		_perseguido = visto
		_tiempo_sin_ver = 0.0
	elif _perseguido:
		_tiempo_sin_ver += get_physics_process_delta_time()
		if _perseguido._muerto:
			_perseguido = null
		elif _tiempo_sin_ver >= tiempo_sin_verlo:
			_perseguido = null
			_avisar(&"perdido")
	velocidad = velocidad_persecucion if _perseguido else _velocidad_paseo

func _jugador_a_la_vista() -> bool:
	return _perseguido != null and _tiempo_sin_ver == 0.0

func _avisar(nombre: StringName) -> void:
	aviso.show()
	aviso.play(nombre)

# Devuelve si ya decidio que hacer. Si no, camina, ataca o salta la pared como el puerco rojo
func _perseguir() -> bool:
	var otro := _rectangulo(_perseguido.get_node("CollisionShape2D"))
	var distancia := otro.get_center().x - cuerpo.global_position.x
	var altura := _rectangulo(cuerpo).end.y - otro.end.y # Positiva si el mago esta mas arriba
	if _tiempo_ignorar <= 0.0 and absf(distancia) > MISMA_COLUMNA:
		_mirar(1 if distancia > 0.0 else -1)

	# Con el mago mas arriba, o con un hueco enfrente que el mago ya cruzo
	if altura > BLOQUE / 2.0 or (altura > -BLOQUE / 2.0 and _hay_hueco()):
		if _saltar_hacia(altura):
			return true
	# Justo abajo de el y sin como subir: lo espera
	if altura > BLOQUE / 2.0 and absf(distancia) <= MISMA_COLUMNA:
		velocity.x = 0.0
		_animar(&"pig_Idle")
		return true
	return false

func _hay_hueco() -> bool:
	var adelante := global_transform.translated(Vector2(_direccion * cuerpo.shape.size.x / 2.0, 0))
	return not test_move(adelante, Vector2(0, BLOQUE))

# Prueba varios saltos y da el que lo deje mas cerca de la altura del mago
func _saltar_hacia(altura: float) -> bool:
	if _tiempo_sin_saltar > 0.0:
		return false
	_tiempo_sin_saltar = TIEMPO_ENTRE_INTENTOS

	var mejor := absf(altura) - MEJORA_MINIMA if altura > BLOQUE / 2.0 else BLOQUE / 2.0
	var salto := Vector2.ZERO
	var justo := clampf(altura + 2.0, BLOQUE + 1.0, salto_maximo)
	for alto: float in [justo, salto_maximo]:
		for avance: float in [_direccion * velocidad, _direccion * velocidad / 2.0, 0.0]:
			var caida := _donde_cae(alto, avance)
			var falta := absf(altura + caida)
			if falta < mejor and (avance != 0.0 or altura > BLOQUE / 2.0):
				mejor = falta
				salto = Vector2(avance, -_impulso(alto))
	if salto == Vector2.ZERO:
		return false

	# En el aire avanza igual que cuando salta por una moneda: siempre a la misma velocidad
	_salta_por_moneda = true
	_avance_salto = salto.x
	velocity = salto
	_animar(&"pig_Jump")
	return true

# Lo ve a los dos lados, aunque solo le asome la cabeza por la orilla de una pared
func _ve_a(jugador: Node2D) -> bool:
	var ojos := cuerpo.global_position - Vector2(0, 2)
	var otro := _rectangulo(jugador.get_node("CollisionShape2D"))
	var distancia := (otro.get_center() - ojos).abs()
	if distancia.x > alcance_vista or distancia.y > altura_vista:
		return false
	return _linea_libre(ojos, otro.get_center()) or _linea_libre(ojos, Vector2(otro.get_center().x, otro.position.y))

# Los otros puercos no le tapan la vista
func _linea_libre(desde: Vector2, hasta: Vector2) -> bool:
	var ignora: Array[RID] = [get_rid()]
	while true:
		var rayo := PhysicsRayQueryParameters2D.create(desde, hasta, 1, ignora)
		var choque := get_world_2d().direct_space_state.intersect_ray(rayo)
		if choque.is_empty():
			return true
		if not choque.collider is PUERCO:
			return false
		ignora.append(choque.rid)
	return false

# --- Revivir ---

func _tumba_cercana() -> Node2D:
	if _descanso > 0.0:
		return null
	for tumba: Node2D in get_tree().get_nodes_in_group(&"tumbas"):
		var distancia := (tumba.global_position - _pies()).abs()
		if not tumba.ocupada and distancia.x <= ALCANCE_TUMBA.x and distancia.y <= ALCANCE_TUMBA.y:
			return tumba
	return null

func _empezar_a_revivir(tumba: Node2D) -> void:
	velocity.x = 0.0
	_salta_por_moneda = false
	_en_aire = false
	_tumba = tumba
	_tumba.ocupada = true
	_luz = LUZ.instantiate()
	_tumba.get_parent().add_child(_luz)
	_luz.global_position = _tumba.global_position
	_animar(&"pig_Revivir")
	sonido_revivir.play()

func _seguir_reviviendo() -> void:
	velocity.x = 0.0
	if animacion.is_playing():
		return
	_revivir(_tumba)
	_tumba.queue_free()
	_tumba = null
	_luz = null # Se borra sola al terminar

func _dejar_de_revivir() -> void:
	if not _tumba:
		return
	_tumba.ocupada = false
	_tumba = null
	# Puede haberse borrado sola, si ya estaba terminando
	if is_instance_valid(_luz):
		_luz.queue_free()
	_luz = null
	_descanso = DESCANSO_REVIVIR
	sonido_revivir.stop()

func _revivir(tumba: Node2D) -> void:
	match tumba.tipo:
		tumba.Tipo.PUERCO:
			_revivir_puerco(tumba)
		tumba.Tipo.JABALI:
			# Uno sale hacia cada lado
			for lado: int in [-1, 1]:
				var centro := tumba.global_position - Vector2(0, BLOQUE / 2.0)
				var libre := _linea_libre(centro, centro + Vector2(lado * SEPARACION_PODRIDOS * 2.0, 0))
				_revivir_podrido(tumba, lado * SEPARACION_PODRIDOS if libre else 0.0)._mirar(lado)
		_:
			_revivir_podrido(tumba)

func _revivir_puerco(tumba: Node2D) -> void:
	var puerco: Node2D
	# El esqueleto necesita que su lugar este libre. El fantasma no
	if randf() < probabilidad_fantasma or _ocupado(tumba):
		puerco = FANTASMA.instantiate()
	else:
		puerco = ESQUELETO.instantiate()
		puerco.empieza_tirado = true
	puerco.scale = tumba.scale
	tumba.get_parent().add_child(puerco)
	puerco.global_position += tumba.global_position - puerco._pies()

func _revivir_podrido(tumba: Node2D, separacion: float = 0.0) -> Node2D:
	var podrido := PODRIDO.instantiate()
	podrido.scale = tumba.scale
	tumba.get_parent().add_child(podrido)
	podrido.aparecer(tumba.global_position + Vector2(separacion, 0), tumba.tipo == tumba.Tipo.CHIQUITO)
	return podrido

# Hay un muro o un bloque trampa en su lugar. Los puercos no cuentan: el esqueleto espera a que se quiten
func _ocupado(tumba: Node2D) -> bool:
	var caja := PhysicsShapeQueryParameters2D.new()
	caja.shape = RectangleShape2D.new()
	caja.shape.size = cuerpo.shape.size * tumba.scale - Vector2(2, 2)
	caja.transform = Transform2D(0.0, tumba.global_position - Vector2(0, cuerpo.shape.size.y * tumba.scale.y / 2.0 + 1.0))
	caja.collision_mask = 1
	for choque in get_world_2d().direct_space_state.intersect_shape(caja):
		if not choque.collider is CharacterBody2D:
			return true
	return false

func recibir_golpe(dano: int, direccion_bola: int = 0) -> void:
	_dejar_de_revivir()
	super(dano, direccion_bola)

func recibir_hielo(dano: int, segundos: float, direccion_bola: int = 0) -> void:
	if not _esta_congelado():
		_dejar_de_revivir()
	super(dano, segundos, direccion_bola)

func _empezar_muerte(bloque: Node2D = null) -> void:
	_dejar_de_revivir()
	aviso.hide()
	super(bloque)

func _escudo_detiene(_direccion_bola: int) -> bool:
	return false

func _buscar_contenedor() -> ContenedorMonedas:
	return null

func _dejar_tumba() -> void:
	pass
