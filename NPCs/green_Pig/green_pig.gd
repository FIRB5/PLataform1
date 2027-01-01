extends CharacterBody2D

enum Estado { CAMINAR, GIRAR, ATACAR, GOLPEADO, MUERTO }

@export var vida: int = 10
@export var velocidad: float = 40.0 # Pixeles por segundo
@export var distancia_ataque: float = 16.0 # Separacion con el jugador para empezar el ataque
@export var tiempo_giro: float = 0.5 # Segundos que se queda quieto antes de atacar
@export var tiempo_bloqueo: float = 0.25 # De esos segundos, los ultimos en los que ya no cambia de direccion
@export var tiempo_ignorar: float = 1.0 # Segundos sin seguir al jugador tras un borde o pared
@export var lleva_moneda: bool = false # Empieza con una moneda. Tambien se activa al agarrar una
@export var salto_maximo: float = 33.0 # Pixeles que puede subir: 2 bloques y 1 de margen

# Segundos de hielo que le quita cada bola de fuego rojo
const CALOR_FUEGO = 0.6
const MATERIAL_CONGELADO = preload("res://NPCs/Material_congelado.tres")

# Cuadros de pig_Attack en los que se ve el tajo (el primero es el 0)
const CUADROS_GOLPE = [2, 3]

const MARGEN_LOMO = 3.0 # Pixeles entre los pies del mago y un lomo para contar como parado encima
const BLOQUE_TRAMPA = preload("res://escenas/Trampa/trampa.gd")
const PARED_TRAMPA = preload("res://escenas/Trampa/pared.gd")
const DANO_PINCHOS = 1
const TIEMPO_PINCHOS = 0.5 # Segundos entre un dano y el siguiente mientras los siga tocando
const MONEDA = preload("res://escenas/Moneda/moneda.tscn")
const MONEDA_CARGADA = preload("res://NPCs/Moneda_Cargada/moneda_cargada.tscn")
const TUMBA = preload("res://NPCs/Tumba/tumba.gd")

const BLOQUE = 16.0
const RADIO_MONEDA = 7.0
const TIEMPO_ENTRE_SALTOS = 1.0 # Si no logro agarrar la moneda, segundos antes de intentarlo otra vez

var _estado: Estado = Estado.CAMINAR
var _direccion: int = -1 # -1 izquierda, 1 derecha. El sprite original mira a la izquierda
var _jugador: Node2D
var _fallo: bool = false
var _tiempo_giro: float = 0.0
var _tiempo_ignorar: float = 0.0

# Lo que estaba haciendo al quedar aturdido, para retomarlo despues
var _estado_previo: Estado = Estado.CAMINAR

var _tiempo_pinchos: float = 0.0

var _tiempo_congelado: float = 0.0
var _se_animaba: bool = false # Si su animacion seguia corriendo cuando se congelo

var _contenedor: ContenedorMonedas
var _moneda: Node2D # La que lleva
var _moneda_dibujada: Node2D # Su dibujo bajo el brazo
var _salta_por_moneda: bool = false
var _avance_salto: float = 0.0
var _tiempo_sin_saltar: float = 0.0

var _origen: Vector2 # Donde piso el suelo por primera vez. Ahi lo puede revivir el puerco marron
var _tiene_origen: bool = false

@onready var animacion: AnimatedSprite2D = $AnimatedSprite2D
@onready var cuerpo: CollisionShape2D = $CollisionShape2D
@onready var forma_golpe: CollisionShape2D = get_node_or_null("ZonaGolpe/CollisionShape2D") # El de la ballesta no tiene
@onready var sonido_tajo: AudioStreamPlayer2D = get_node_or_null("SonidoTajo") # El de la ballesta tampoco
@onready var rayos_vista: Array[RayCast2D] = [$Rayo/Rayo1, $Rayo/Rayo2]
@onready var suelo_derecha: RayCast2D = $Rayo/SueloDerecha
@onready var suelo_izquierda: RayCast2D = $Rayo/SueloIzquierda
@onready var zona_aplaste: Area2D = $ZonaAplaste

func _ready() -> void:
	add_to_group("enemigos") # Las brujas que acompanan al mago los buscan aqui
	# Los rayos cuelgan de "Rayo", asi que hay que pedirles que ignoren al propio cerdo
	for rayo: RayCast2D in $Rayo.get_children():
		rayo.add_exception(self)
	zona_aplaste.body_entered.connect(_on_zona_aplaste_body_entered)
	_mirar(_direccion)
	_animar("pig_Run")
	_contenedor = _buscar_contenedor()
	if lleva_moneda:
		_empezar_con_moneda()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif not _tiene_origen:
		_tiene_origen = true
		_origen = _pies()

	_sufrir_pinchos(delta)
	if _esta_congelado():
		_seguir_congelado(delta)
		return

	_tiempo_ignorar = maxf(_tiempo_ignorar - delta, 0.0)
	_tiempo_sin_saltar = maxf(_tiempo_sin_saltar - delta, 0.0)

	match _estado:
		Estado.CAMINAR:
			_caminar()
		Estado.GIRAR:
			_girar(delta)
		Estado.ATACAR:
			_atacar()
		Estado.GOLPEADO:
			_golpeado()
		Estado.MUERTO:
			_morir()

	move_and_slide()
	_agarrar_moneda()

# El de la ballesta la cambia, porque sus animaciones tienen otros nombres
func _animar(nombre: StringName) -> void:
	animacion.play(nombre)

func _caminar() -> void:
	velocity.x = 0.0
	if not is_on_floor():
		if _salta_por_moneda:
			velocity.x = _avance_salto
			_animar("pig_Jump" if velocity.y < 0.0 else "pig_Fall")
		return
	_salta_por_moneda = false

	_jugador = _buscar_jugador()
	if _jugador:
		var separacion := _separacion(_jugador)
		if separacion > distancia_ataque:
			_fallo = false
		if separacion <= _distancia_para_atacar():
			_estado = Estado.GIRAR
			_tiempo_giro = tiempo_giro
			# Espera de pie: la pose de ataque solo se ve cuando el ataque ya empezo
			_animar("pig_Idle")
			return
		if _tiempo_ignorar <= 0.0:
			_mirar(_lado(_jugador))
	else:
		_fallo = false

	if _saltar_por_moneda():
		return

	if _bloqueado(_direccion):
		# Sin salida por ningun lado: se queda quieto
		if _bloqueado(-_direccion):
			_animar("pig_Idle")
			return
		_mirar(-_direccion)
		_tiempo_ignorar = tiempo_ignorar

	velocity.x = _direccion * velocidad
	_animar("pig_Run")

func _girar(delta: float) -> void:
	velocity.x = 0.0
	var tiempo_antes := _tiempo_giro
	_tiempo_giro -= delta

	# Elige el lado una sola vez, al entrar en el tramo bloqueado
	if tiempo_antes > tiempo_bloqueo and _tiempo_giro <= tiempo_bloqueo and is_instance_valid(_jugador):
		_elegir_ataque()

	if _tiempo_giro <= 0.0:
		_empezar_ataque()

# Los que vuelan la cambian, porque antes avisan
func _empezar_ataque() -> void:
	_estado = Estado.ATACAR
	_animar(_animacion_ataque())
	# Empieza con el gruñido: el corte del sonido sale junto con el tajo
	if _sonido_ataque():
		_sonido_ataque().play()

func _atacar() -> void:
	velocity.x = 0.0
	# La zona de golpe solo existe mientras se ve el tajo
	var forma := _forma_ataque()
	forma.disabled = not (animacion.frame in CUADROS_GOLPE)

	if not animacion.is_playing():
		forma.disabled = true
		_fallo = true
		_estado = Estado.CAMINAR

# Estas cuatro las cambia el puerco rojo, que tambien ataca hacia arriba
func _elegir_ataque() -> void:
	_mirar(_lado(_jugador))

func _animacion_ataque() -> StringName:
	return &"pig_Attack"

func _forma_ataque() -> CollisionShape2D:
	return forma_golpe

func _sonido_ataque() -> AudioStreamPlayer2D:
	return sonido_tajo

# La llama la bola de fuego al chocar con el cerdo. El verde no usa hacia donde iba la bola; el rojo si
func recibir_golpe(dano: int, _direccion_bola: int = 0) -> void:
	if _estado == Estado.MUERTO:
		return

	vida -= dano
	if vida <= 0:
		_empezar_muerte()
	# Congelado no se aturde: el fuego lo descongela antes
	elif _esta_congelado():
		_quitar_hielo(CALOR_FUEGO)
	# Si esta atacando solo pierde vida: el ataque no se detiene
	elif _estado != Estado.ATACAR and _estado != Estado.GOLPEADO:
		_aturdir(&"pig_Hit")

# Dura lo que dure la animacion
func _aturdir(nombre: StringName) -> void:
	_estado_previo = _estado
	_estado = Estado.GOLPEADO
	_animar(nombre)

# --- Pinchos ---

# Solo le quitan vida: no lo aturden ni le cortan lo que este haciendo
func _sufrir_pinchos(delta: float) -> void:
	_tiempo_pinchos = maxf(_tiempo_pinchos - delta, 0.0)
	# Al restar cuadros no siempre llega exacto a cero
	if not is_zero_approx(_tiempo_pinchos) or _estado == Estado.MUERTO or not _toca_pinchos():
		return

	_tiempo_pinchos = TIEMPO_PINCHOS
	if vida > DANO_PINCHOS:
		vida -= DANO_PINCHOS
		animacion.self_modulate = Color(4, 4, 4)
		create_tween().tween_property(animacion, "self_modulate", Color.WHITE, 0.15)
	else:
		recibir_golpe(DANO_PINCHOS)

# Los del escenario son parte de los ladrillos. La pared trampa es solida y nunca se encima con el, asi
# que se busca 1 pixel alrededor
func _toca_pinchos() -> bool:
	if zona_aplaste.get_overlapping_bodies().any(func(tocado): return tocado is TileMapLayer):
		return true

	var caja := _rectangulo(cuerpo).grow(1.0)
	var alrededor := PhysicsShapeQueryParameters2D.new()
	alrededor.shape = RectangleShape2D.new()
	alrededor.shape.size = caja.size
	alrededor.transform = Transform2D(0.0, caja.get_center())
	alrededor.collision_mask = zona_aplaste.collision_mask
	return get_world_2d().direct_space_state.intersect_shape(alrededor).any(
		func(toque): return toque.collider is Node and toque.collider.get_parent() is PARED_TRAMPA)

# --- Hielo ---

# La llama la bola azul. El escudo del rojo no la detiene
func recibir_hielo(dano: int, segundos: float, _direccion_bola: int = 0) -> void:
	# Si ya esta congelado, otro ataque de hielo no le hace nada: ni dano ni mas tiempo
	if _estado == Estado.MUERTO or _esta_congelado():
		return

	vida -= dano
	if vida <= 0:
		_empezar_muerte()
		return

	_tiempo_congelado = segundos
	_se_animaba = animacion.is_playing()
	# El destello blanco del golpe, congelado, seria solo una mancha: pasa a su ultimo cuadro
	if _estado == Estado.GOLPEADO:
		animacion.frame = animacion.sprite_frames.get_frame_count(animacion.animation) - 1
	animacion.pause()
	animacion.material = MATERIAL_CONGELADO
	# Si estaba a medio tajo, congelado no hace dano. Durante un choque solo se puede en diferido
	var forma := _forma_ataque()
	if forma:
		forma.set_deferred("disabled", true)
	# El sonido del tajo tambien se queda a medias, y sigue al descongelarse
	if _estado == Estado.ATACAR and _sonido_ataque():
		_sonido_ataque().stream_paused = true

func _esta_congelado() -> bool:
	return _tiempo_congelado > 0.0

# Si una bola le haria algo. A un congelado, otro hielo no le hace nada
func se_le_puede_pegar(con_hielo: bool) -> bool:
	return _estado != Estado.MUERTO and not (con_hielo and _esta_congelado())

# El lugar que ocupa su cuerpo en el nivel
func caja_cuerpo() -> Rect2:
	return _rectangulo(cuerpo)

# Su estado no cambia: solo deja de avanzar, y al descongelarse sigue donde se quedo
func _seguir_congelado(delta: float) -> void:
	velocity.x = 0.0
	move_and_slide()
	_quitar_hielo(delta)

func _quitar_hielo(segundos: float) -> void:
	# Nunca baja de cero, aunque el fuego le quite mas de lo que le quedaba
	_tiempo_congelado = maxf(_tiempo_congelado - segundos, 0.0)
	if not _esta_congelado():
		_descongelar()

func _descongelar() -> void:
	_tiempo_congelado = 0.0
	animacion.material = null
	if _sonido_ataque():
		_sonido_ataque().stream_paused = false
	if _se_animaba:
		_se_animaba = false
		animacion.play()

# Un bloque trampa lo aplasta sin importar la vida que le quede
func _on_zona_aplaste_body_entered(peligro: Node2D) -> void:
	var bloque := peligro.get_parent()
	# Los tajos de otros cerdos tambien estan en la capa Damage: solo cuentan los bloques
	if _estado == Estado.MUERTO or not bloque is BLOQUE_TRAMPA:
		return

	# Asi el bloque sigue cayendo hasta el suelo en vez de empujar al cerdo muerto
	add_collision_exception_with(bloque)
	_empezar_muerte(bloque)

# El bloque es el que lo aplasto, para que la moneda no caiga debajo de el
func _empezar_muerte(bloque: Node2D = null) -> void:
	_estado = Estado.MUERTO
	_descongelar()
	if _sonido_ataque():
		_sonido_ataque().stop()
	_soltar_moneda(bloque)
	# Durante un choque las colisiones solo se pueden cambiar en diferido
	if forma_golpe:
		forma_golpe.set_deferred("disabled", true)
	# Sin capa ya no estorba al mago ni detiene otras bolas, pero sigue apoyado en el suelo
	set_deferred("collision_layer", 0)
	_animar("pig_Dead")

# Aturdido: espera a que termine el destello y retoma lo que hacia
func _golpeado() -> void:
	velocity.x = 0.0
	if not animacion.is_playing():
		_estado = _estado_previo
		# Si estaba esperando para atacar sigue quieto; si caminaba, pig_Run la reemplaza enseguida
		_animar("pig_Idle")

func _morir() -> void:
	velocity.x = 0.0
	if not animacion.is_playing():
		_dejar_tumba()
		queue_free()

# El verde, el rojo y el de la ballesta reviven donde empezaron. Los demas la cambian
func _dejar_tumba() -> void:
	if _tiene_origen:
		_poner_tumba(TUMBA.Tipo.PUERCO, _origen)

func _poner_tumba(tipo: TUMBA.Tipo, lugar: Vector2) -> void:
	var tumba := TUMBA.new()
	tumba.tipo = tipo
	tumba.scale = scale
	get_parent().add_child(tumba)
	tumba.global_position = lugar

# Tras fallar se acerca hasta donde llega el golpe, para no fallar siempre desde el mismo sitio
func _distancia_para_atacar() -> float:
	if _fallo:
		return minf(distancia_ataque, forma_golpe.shape.size.x - 1.0)
	return distancia_ataque

# A quien ataca: al mago o a una de sus aliadas, lo que vea mas cerca
func _buscar_jugador() -> Node2D:
	var vistos := rayos_vista.map(func(rayo): return rayo.get_collider())
	for victima in _victimas():
		if victima in vistos:
			return victima
	return null

# El mago y sus aliadas que siguen vivos, empezando por el mas cercano
func _victimas() -> Array[Node]:
	var vivas := get_tree().get_nodes_in_group("victimas").filter(func(victima): return not victima._muerto)
	var desde := cuerpo.global_position
	vivas.sort_custom(func(a, b): return desde.distance_squared_to(a.global_position) < desde.distance_squared_to(b.global_position))
	return vivas

# Pixeles libres entre el borde del cerdo y el borde del jugador
func _separacion(jugador: Node2D) -> float:
	var cerdo := _rectangulo(cuerpo)
	var otro := _rectangulo(jugador.get_node("CollisionShape2D"))
	return maxf(otro.position.x - cerdo.end.x, cerdo.position.x - otro.end.x)

func _rectangulo(colision: CollisionShape2D) -> Rect2:
	return colision.global_transform * colision.shape.get_rect()

# El mago que esta parado sobre esa caja, o que le acaba de caer encima
func _mago_encima(lomo: Rect2) -> Node2D:
	for mago: Node2D in get_tree().get_nodes_in_group("personajes"):
		var otro := _rectangulo(mago.get_node("CollisionShape2D"))
		if mago._muerto or mago.velocity.y < 0.0 or absf(otro.end.y - lomo.position.y) > MARGEN_LOMO:
			continue
		if otro.position.x < lomo.end.x and otro.end.x > lomo.position.x:
			return mago
	return null

# Salto de su lomo pero sigue en el aire arriba de el
func _brinca_encima(mago: Node2D, lomo: Rect2) -> bool:
	if not is_instance_valid(mago) or mago._muerto or mago.is_on_floor():
		return false
	var otro := _rectangulo(mago.get_node("CollisionShape2D"))
	return (otro.end.y < lomo.position.y + MARGEN_LOMO
		and otro.position.x < lomo.end.x and otro.end.x > lomo.position.x)

# El punto del suelo donde esta parado
func _pies() -> Vector2:
	var caja := _rectangulo(cuerpo)
	return Vector2(caja.get_center().x, caja.end.y)

func _lado(jugador: Node2D) -> int:
	return 1 if jugador.global_position.x > cuerpo.global_position.x else -1

# Hay un borde o una pared en esa direccion
func _bloqueado(lado: int) -> bool:
	var suelo := suelo_derecha if lado > 0 else suelo_izquierda
	return not suelo.is_colliding() or test_move(global_transform, Vector2(lado, 0))

func _mirar(lado: int) -> void:
	# Desde que empieza el ataque hasta que acaba no puede cambiar de direccion
	if _estado == Estado.ATACAR:
		return

	_direccion = lado
	animacion.flip_h = lado > 0
	# El cuerpo no esta centrado en el dibujo: al voltearlo se compensa para que siga encima
	animacion.position.x = cuerpo.position.x * 2.0 if lado > 0 else 0.0
	if forma_golpe:
		forma_golpe.position.x = cuerpo.position.x + lado * (cuerpo.shape.size.x + forma_golpe.shape.size.x) / 2.0

# --- Saltos: los usan el rojo, el marron y el jabali ---

# Pixeles que tiene que subir para pasar lo que tiene enfrente, o 0 si no puede
func _altura_salto(lado: int, desde := global_transform) -> float:
	var choque := KinematicCollision2D.new()
	# A otro cerdo no se le sube encima
	if test_move(desde, Vector2(lado, 0), choque) and choque.get_collider() is CharacterBody2D:
		return 0.0

	# Prueba de medio bloque en medio bloque, con 1 pixel de margen
	var altura := BLOQUE / 2.0 + 1.0
	while altura <= salto_maximo:
		if test_move(desde, Vector2(0, -altura)):
			return 0.0 # Hay techo
		if not test_move(desde.translated(Vector2(0, -altura)), Vector2(lado * 2, 0)):
			return altura
		altura += BLOQUE / 2.0
	return 0.0

# Recorre el salto antes de darlo. Devuelve cuanto baja respecto a donde esta, o INF si pega en un
# techo o no encuentra suelo
func _donde_cae(alto: float, avance: float) -> float:
	var delta := get_physics_process_delta_time()
	var lugar := global_transform
	var subida := -_impulso(alto)
	for i in 80:
		var paso := Vector2(avance, subida) * delta
		if not test_move(lugar, paso):
			lugar.origin += paso
		else:
			var choque := KinematicCollision2D.new()
			if test_move(lugar, Vector2(0, paso.y), choque):
				if subida < 0.0:
					return INF
				return lugar.origin.y + choque.get_travel().y - global_position.y
			lugar.origin.y += paso.y
		subida += get_gravity().y * delta
	return INF

# --- Monedas ---

# Sube por los padres hasta dar con el contenedor de su nivel
func _buscar_contenedor() -> ContenedorMonedas:
	var nodo := get_parent()
	while nodo:
		for hijo in nodo.get_children():
			if hijo is ContenedorMonedas:
				return hijo
		nodo = nodo.get_parent()
	return null

func _empezar_con_moneda() -> void:
	lleva_moneda = false
	if not _contenedor:
		push_warning("%s no puede llevar moneda: el nivel no tiene ContenedorMonedas" % name)
		return
	var moneda := MONEDA.instantiate()
	_contenedor.agregar_moneda(moneda)
	_tomar_moneda(moneda)

func _tomar_moneda(moneda: Node2D) -> void:
	lleva_moneda = true
	_moneda = moneda
	_moneda.tomar()
	_moneda_dibujada = MONEDA_CARGADA.instantiate()
	animacion.add_child(_moneda_dibujada)

func _soltar_moneda(bloque: Node2D) -> void:
	if not lleva_moneda:
		return
	lleva_moneda = false
	_moneda.soltar(_moneda_dibujada.centro(), cuerpo.global_position, bloque)
	_moneda_dibujada.queue_free()

# Caminando o saltando, se queda con la primera moneda libre que toca
func _agarrar_moneda() -> void:
	if lleva_moneda or not _contenedor or _estado != Estado.CAMINAR:
		return
	var alcance := _rectangulo(cuerpo).grow(RADIO_MONEDA)
	for moneda: Node2D in _contenedor.monedas_libres():
		if alcance.has_point(moneda.global_position):
			_tomar_moneda(moneda)
			return

# Si con un salto alcanza una moneda que esta en su camino, salta por ella
func _saltar_por_moneda() -> bool:
	if lleva_moneda or not _contenedor or _tiempo_sin_saltar > 0.0:
		return false

	var caja := _rectangulo(cuerpo)
	for moneda: Node2D in _contenedor.monedas_libres():
		# Lo que tiene que subir para que su cabeza llegue al centro de la moneda
		var altura: float = caja.position.y - moneda.reposo.y
		if altura <= 0.0 or altura > salto_maximo:
			continue

		var distancia: float = (moneda.reposo.x - caja.get_center().x) * _direccion
		# Salta cuando lo mas alto del salto queda justo en la moneda, o antes si ya no puede avanzar
		var ideal := velocidad * _impulso(altura) / get_gravity().y
		if distancia < -caja.size.x / 2.0 or (distancia > ideal and not _bloqueado(_direccion)):
			continue

		# Hacia adelante o, si ahi hay un borde o una pared, derecho hacia arriba
		for avance: float in [_direccion * velocidad, 0.0]:
			if _salto_llega(moneda.reposo, altura, avance):
				_salta_por_moneda = true
				_avance_salto = avance
				_tiempo_sin_saltar = TIEMPO_ENTRE_SALTOS
				velocity = Vector2(avance, -_impulso(altura))
				_animar("pig_Jump")
				return true
	return false

# La velocidad justa para subir esa altura. La resta compensa que el juego avanza por cuadros
func _impulso(altura: float) -> float:
	var gravedad := get_gravity().y
	return sqrt(2.0 * gravedad * altura) - gravedad * get_physics_process_delta_time() / 2.0

# Recorre el salto antes de darlo: no debe pegar en un techo, tiene que tocar la moneda y caer bien
func _salto_llega(moneda: Vector2, altura: float, avance: float) -> bool:
	var delta := get_physics_process_delta_time()
	var caja := _rectangulo(cuerpo)
	var lugar := global_transform
	var subida := -_impulso(altura)
	var toca := false

	for i in 90:
		var choque := KinematicCollision2D.new()
		if test_move(lugar, Vector2(0, subida * delta), choque):
			var caida := lugar.origin.y + choque.get_travel().y - global_position.y
			return subida > 0.0 and toca and _cae_bien(caida)
		lugar.origin.y += subida * delta
		if not test_move(lugar, Vector2(avance * delta, 0)):
			lugar.origin.x += avance * delta
		if Rect2(caja.position + lugar.origin - global_position, caja.size).grow(2.0).has_point(moneda):
			toca = true
		subida += get_gravity().y * delta
	return false

# Al verde los bordes lo detienen, asi que tiene que caer a la misma altura. El rojo cae donde sea
func _cae_bien(caida: float) -> bool:
	return absf(caida) < 2.0
