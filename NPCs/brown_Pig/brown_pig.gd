extends "res://NPCs/red_Pig/red_pig.gd"

# Camina, salta y ataca de lado como el puerco rojo, pero sin escudo, y ademas:
# - Al ver al mago lo persigue corriendo y saltando hasta 3 bloques
# - Si lo pierde de vista va al ultimo lugar donde lo vio y lo busca alrededor, primero hacia donde iba.
#   Si no lo encuentra, lo deja ir
# - Al pasar por donde puede revivir a otro enemigo se detiene y lo revive. Si lo golpean o lo
#   congelan, se interrumpe. Donde y como revive cada uno esta en NPCs/Tumba/tumba.gd
# - No agarra monedas

@export var altura_vista: float = 64.0 # Pixeles hacia arriba y hacia abajo en los que lo ve. Son 4 bloques
@export var velocidad_persecucion: float = 120.0 # El mago corre a 200
@export var tiempo_busqueda: float = 5.0 # Segundos que lo busca en el ultimo lugar donde lo vio
@export var radio_busqueda: float = 48.0 # Pixeles que se aleja de ese lugar al buscarlo. Son 3 bloques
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
const TIEMPO_PARA_LLEGAR = 4.0 # Si no logra llegar al ultimo lugar, lo busca donde se haya quedado
const PAUSA_BUSQUEDA = 0.4 # Segundos que se detiene a mirar antes de cambiar de lado

var _perseguido: Node2D
var _a_la_vista: bool = false
var _ultimo_lugar: Vector2 # Los pies del mago la ultima vez que lo vio
var _ultimo_en_aire: bool = false
var _ultimo_rumbo: int = 0 # Hacia donde iba: -1 izquierda, 1 derecha
var _buscando: bool = false # Ya llego y lo busca alrededor
var _tiempo_busqueda: float = 0.0 # Desde que lo perdio de vista, y otra vez desde que llego
var _pausa: float = 0.0
var _lado_busqueda: int = 0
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
	# Tambien mientras ataca, para saber por donde se fue
	if _estado != Estado.MUERTO and not _esta_congelado() and not _tumba:
		_actualizar_persecucion()
	super(delta)

func _caminar() -> void:
	if _tumba:
		_seguir_reviviendo()
		return

	if is_on_floor():
		var ataca := _a_la_vista and _puede_atacar(_perseguido)
		if not ataca:
			var tumba := _tumba_cercana()
			if tumba:
				_empezar_a_revivir(tumba)
				return
			if _perseguido and (_perseguir() if _a_la_vista else _buscar_al_perdido()):
				return
	super()

# --- Persecucion ---

func _actualizar_persecucion() -> void:
	# Si perseguia a una aliada que ya desaparecio
	if not is_instance_valid(_perseguido):
		_perseguido = null
	var visto := _buscar_jugador()
	if visto:
		# Tambien se sorprende si lo encuentra mientras lo buscaba
		if not _perseguido or _buscando:
			_avisar(&"alerta")
			sonido_alerta.play()
		_perseguido = visto
		_buscando = false
		_recordar_lugar()
	elif _perseguido and _perseguido._muerto:
		_olvidar()
	elif _perseguido:
		if _a_la_vista:
			_perder_de_vista()
		# Cuenta tambien en el aire: si no, brincando sin alcanzarlo nunca se rendiria
		_tiempo_busqueda += get_physics_process_delta_time()
	_a_la_vista = visto != null
	velocidad = velocidad_persecucion if _perseguido and not _buscando else _velocidad_paseo

func _recordar_lugar() -> void:
	var otro := _rectangulo(_perseguido.get_node("CollisionShape2D"))
	_ultimo_lugar = Vector2(otro.get_center().x, otro.end.y)
	_ultimo_en_aire = not _perseguido.is_on_floor()
	_ultimo_rumbo = int(signf(_perseguido.velocity.x))

func _olvidar() -> void:
	_perseguido = null
	_buscando = false

func _avisar(nombre: StringName) -> void:
	aviso.show()
	aviso.play(nombre)

# Devuelve si ya decidio que hacer. Si no, camina, ataca o salta la pared como el puerco rojo
func _perseguir() -> bool:
	if _saltar_al_ultimo_lugar():
		return true
	# Justo abajo de el y sin como subir: lo espera
	if _altura_del_lugar() > BLOQUE / 2.0 and absf(_distancia_al_lugar()) <= MISMA_COLUMNA:
		_quedarse_quieto()
		return true
	return false

# Mientras lo ve, el ultimo lugar es donde esta. Se voltea hacia alla y salta si hace falta
func _saltar_al_ultimo_lugar() -> bool:
	var distancia := _distancia_al_lugar()
	var altura := _altura_del_lugar()
	if _tiempo_ignorar <= 0.0 and absf(distancia) > MISMA_COLUMNA:
		_mirar(1 if distancia > 0.0 else -1)

	# Con el mago mas arriba, o con un hueco enfrente que el mago ya cruzo
	if altura > BLOQUE / 2.0 or (altura > -BLOQUE / 2.0 and _hay_hueco()):
		return _saltar_hacia(altura)
	return false

func _distancia_al_lugar() -> float:
	return _ultimo_lugar.x - cuerpo.global_position.x

# Positiva si el lugar esta mas arriba
func _altura_del_lugar() -> float:
	return _pies().y - _ultimo_lugar.y

func _quedarse_quieto() -> void:
	velocity.x = 0.0
	_animar(&"pig_Idle")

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

# --- Busqueda: ya no lo ve ---

func _perder_de_vista() -> void:
	_tiempo_busqueda = 0.0
	_tiempo_ignorar = 0.0
	# Si lo vio por ultima vez en el aire, va al suelo que tenia debajo
	if _ultimo_en_aire:
		var rayo := PhysicsRayQueryParameters2D.create(_ultimo_lugar - Vector2(0, 1), _ultimo_lugar + Vector2(0, BLOQUE * 16.0), collision_mask, [get_rid()])
		var suelo := get_world_2d().direct_space_state.intersect_ray(rayo)
		if suelo:
			_ultimo_lugar.y = suelo.position.y

# Igual que _perseguir: devuelve si ya decidio que hacer
func _buscar_al_perdido() -> bool:
	return _buscar_alrededor() if _buscando else _ir_al_ultimo_lugar()

func _ir_al_ultimo_lugar() -> bool:
	if _tiempo_busqueda >= TIEMPO_PARA_LLEGAR:
		_buscar_aqui()
		return true
	var podia_saltar := _tiempo_sin_saltar <= 0.0
	if _saltar_al_ultimo_lugar():
		return true
	if _pared_alta():
		_buscar_aqui()
		return true
	if absf(_distancia_al_lugar()) <= MISMA_COLUMNA:
		# Si el lugar esta mas arriba, antes de rendirse intenta saltar desde aqui
		if podia_saltar or _altura_del_lugar() <= BLOQUE / 2.0:
			_empezar_a_buscar()
		else:
			_quedarse_quieto()
		return true
	# Otro puerco le estorba: espera a que se quite
	if _bloqueado(_direccion) and _altura_salto(_direccion) <= 0.0:
		_quedarse_quieto()
		return true
	return false

# No pudo llegar: lo busca donde se quedo
func _buscar_aqui() -> void:
	_ultimo_lugar = _pies()
	_empezar_a_buscar()

func _empezar_a_buscar() -> void:
	_buscando = true
	_tiempo_busqueda = 0.0
	_pausa = PAUSA_BUSQUEDA
	_lado_busqueda = _ultimo_rumbo if _ultimo_rumbo != 0 else _direccion
	_quedarse_quieto()
	_avisar(&"perdido")

# Va y viene alrededor del lugar, deteniendose a mirar en cada extremo
func _buscar_alrededor() -> bool:
	if _tiempo_busqueda >= tiempo_busqueda:
		_olvidar()
		return false

	if _pausa > 0.0:
		_pausa -= get_physics_process_delta_time()
		_quedarse_quieto()
		if _pausa <= 0.0:
			_mirar(_lado_busqueda)
		return true

	var alejado := -_distancia_al_lugar() * _direccion
	var estorbo := _bloqueado(_direccion) and _altura_salto(_direccion) <= 0.0
	# En los bordes se da la vuelta, a menos que el lugar este mas abajo
	var borde := _hay_borde() and _altura_del_lugar() > -BLOQUE / 2.0
	if alejado < radio_busqueda and not estorbo and not borde:
		return false

	_pausa = PAUSA_BUSQUEDA
	_lado_busqueda = -_direccion
	_quedarse_quieto()
	return true

# Una pared que no puede saltar. Otro puerco no cuenta, porque se mueve
func _pared_alta() -> bool:
	var choque := KinematicCollision2D.new()
	if not test_move(global_transform, Vector2(_direccion, 0), choque) or choque.get_collider() is CharacterBody2D:
		return false
	return _altura_salto(_direccion) <= 0.0

# Con un paso mas ya no tendria suelo enfrente
func _hay_borde() -> bool:
	var adelante := global_transform.translated(Vector2(_direccion * _rectangulo(cuerpo).size.x, 0))
	return not test_move(adelante, Vector2(0, BLOQUE))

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
