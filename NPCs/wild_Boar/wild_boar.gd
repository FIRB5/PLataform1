extends "res://NPCs/green_Pig/green_pig.gd"

# Patrulla, se congela y muere como el puerco verde, con estos cambios:
# - Al ver al mago rasca el suelo y embiste en linea recta. No frena ni en los bordes
# - Patrullando salta lo que mida hasta "Salto Maximo". Embistiendo, 1 bloque cuando mucho. En 0 no salta
# - Si choca con algo mas alto queda mareado unos segundos, y ahi no hace dano
# - Los bloques rompibles no los salta: los rompe y sigue de largo
# - De frente la embestida mata al mago. Si el mago se le sube al lomo se detiene, y 1 segundo despues lo
#   lanza hacia arriba
# - Ve al mago con todos los RayCast2D de "Rayo" que se llamen Rayo1, Rayo2, Rayo3...
# - Tras una reja o un bloque rompible no ataca a nadie, hasta que el mago choque contra el o le pegue
# - No agarra monedas

@export var alcance: float = 128.0 # Pixeles a cada lado en los que ve al mago. Son 8 bloques
@export var velocidad_embestida: float = 180.0 # El mago corre a 200
@export var tiempo_mareado: float = 3.0 # Segundos que queda mareado al chocar
@export var tiempo_embestida: float = 3.0 # Si en estos segundos no choca con nada, se cansa y se detiene
@export var tiempo_para_lanzar: float = 1.0 # Segundos desde que siente al mago en el lomo hasta que lo lanza
@export_range(3.0, 12.0) var bloques_lanzamiento: float = 6.0 # Lo que sube el mago. Si salta a la vez, el doble

const PUERCO = preload("res://NPCs/green_Pig/green_pig.gd")
const TIEMPO_AGACHADO = 0.2 # Antes de lanzarlo se agacha: avisa cuando hay que saltar para subir el doble
const TIEMPO_RUIDO = 1.0 # Segundos que ve a traves de lo rompible despues de oir que lo golpearon
const ESCALON = 9.0 # Desnivel que sube embistiendo, sin chocar: medio bloque y 1 de margen

var _tiempo_corriendo: float = 0.0
var _mareo: float = 0.0
var _lanzando: bool = false
var _notado: Node2D # El mago que siente en el lomo
var _tiempo_notado: float = 0.0
var _ruido: Rect2 # Lo ultimo que oyo que golpearon
var _tiempo_ruido: float = 0.0
var _avance_aire: float = 0.0 # Patrullando, lo que avanza al saltar o al bajar de un desnivel

@onready var sonido_bufido: AudioStreamPlayer2D = $SonidoBufido
@onready var sonido_choque: AudioStreamPlayer2D = $SonidoChoque

func _ready() -> void:
	super()
	add_to_group(&"jabalies")
	rayos_vista.clear()
	for rayo: RayCast2D in $Rayo.get_children():
		if rayo.name.begins_with("Rayo"):
			rayo.target_position *= alcance / absf(rayo.target_position.x)
			rayos_vista.append(rayo)

# Mareado, congelado o muerto no siente a nadie
func _physics_process(delta: float) -> void:
	_tiempo_ruido = maxf(_tiempo_ruido - delta, 0.0)
	if _estado != Estado.GOLPEADO and _estado != Estado.MUERTO and not _esta_congelado() and not _lanzando and not _notado:
		var mago := _mago_encima(_rectangulo(cuerpo))
		if mago:
			_notar(mago)
	super(delta)

func _caminar() -> void:
	_notado = null
	if not is_on_floor():
		velocity.x = _avance_aire
		return
	_avance_aire = 0.0

	_jugador = _buscar_jugador()
	if _jugador:
		velocity.x = 0.0
		_estado = Estado.GIRAR
		_tiempo_giro = tiempo_giro
		_mirar(_lado(_jugador))
		_animar(&"pig_Prepara")
		sonido_bufido.play()
	elif not _pasar_desnivel():
		super()

# Patrullando salta las paredes que alcanza, y tambien baja los desniveles de esa altura: si no, se
# quedaria para siempre arriba del primer escalon que suba
func _pasar_desnivel() -> bool:
	if salto_maximo <= 0.0:
		return false

	if test_move(global_transform, Vector2(_direccion, 0)):
		var alto := _altura_salto(_direccion)
		if alto <= 0.0:
			return false
		velocity.y = -_impulso(alto)
	else:
		var suelo := suelo_derecha if _direccion > 0 else suelo_izquierda
		var adelante := global_transform.translated(Vector2(_direccion * _rectangulo(cuerpo).size.x, 0))
		if suelo.is_colliding() or not test_move(adelante, Vector2(0, salto_maximo)):
			return false

	_avance_aire = _direccion * velocidad
	velocity.x = _avance_aire
	_animar(&"pig_Run")
	return true

func _girar(delta: float) -> void:
	if _notado:
		_aguantar(delta)
		return
	super(delta)
	if _estado == Estado.ATACAR:
		_tiempo_corriendo = 0.0

func _atacar() -> void:
	if _lanzando:
		velocity.x = 0.0
		if not animacion.is_playing():
			_lanzando = false
			_estado = Estado.CAMINAR
		return

	_tiempo_corriendo += get_physics_process_delta_time()
	velocity.x = _direccion * velocidad_embestida
	forma_golpe.disabled = false
	_soltar_lomo()
	var paso := Vector2(velocity.x * get_physics_process_delta_time(), 0.0)
	_romper_bloques(paso)
	if is_on_floor() and salto_maximo > 0.0 and (_saltar_pared() or _saltar_a_plataforma()):
		return

	var choque := KinematicCollision2D.new()
	if test_move(global_transform, paso, choque):
		if choque.get_collider() is PUERCO:
			# A los otros puercos los pasa de largo
			add_collision_exception_with(choque.get_collider())
		# Mientras sube puede ir pegado a la pared que esta saltando
		elif velocity.y >= 0.0 and not _subir_escalon(paso):
			_chocar()
	elif _tiempo_corriendo > tiempo_embestida and is_on_floor():
		_terminar_embestida()
		_estado = Estado.CAMINAR

# Deja atras a los puercos que lleve parados en el lomo. Lo empujan contra el piso, y chocaria con el
func _soltar_lomo() -> void:
	var lomo := PhysicsShapeQueryParameters2D.new()
	lomo.shape = cuerpo.shape
	lomo.transform = cuerpo.global_transform.translated(Vector2(0, -MARGEN_LOMO))
	lomo.exclude = [get_rid()]
	for toque in get_world_2d().direct_space_state.intersect_shape(lomo):
		if toque.collider is PUERCO:
			add_collision_exception_with(toque.collider)

# Se da cuenta de que tiene al mago encima: se detiene, y si no se baja a tiempo lo lanza
func _notar(mago: Node2D) -> void:
	_terminar_embestida()
	_estado = Estado.GIRAR
	_notado = mago
	_tiempo_notado = tiempo_para_lanzar
	_animar(&"pig_Prepara")
	sonido_bufido.play()

func _aguantar(delta: float) -> void:
	velocity.x = 0.0
	_tiempo_notado -= delta
	if _tiempo_notado <= TIEMPO_AGACHADO:
		_animar(&"pig_Lanza")
		animacion.frame = 0
	var encima := _mago_encima(_rectangulo(cuerpo)) == _notado
	# Saltar en su lugar no lo salva: si se cumple el tiempo en el aire, lo lanza al caer
	if not encima and not _brinca_encima(_notado, _rectangulo(cuerpo)):
		_estado = Estado.CAMINAR
	elif _tiempo_notado <= 0.0 and (encima or _notado.acaba_de_saltar()):
		_lanzar(_notado)

func _lanzar(mago: Node2D) -> void:
	var despegado := _rectangulo(cuerpo).position.y - _rectangulo(mago.get_node("CollisionShape2D")).end.y
	mago.lanzar(bloques_lanzamiento * BLOQUE, maxf(despegado, 0.0))
	_estado = Estado.ATACAR
	_lanzando = true
	_notado = null
	_animar(&"pig_Lanza")
	animacion.frame = 1
	sonido_bufido.play()

func _es_rompible(cuerpo_tocado: Object) -> bool:
	return cuerpo_tocado.has_method("recibir_embestida")

# Todos los que toque en este paso: puede haber varios encimados
func _romper_bloques(paso: Vector2) -> void:
	var choque := KinematicCollision2D.new()
	while test_move(global_transform, paso, choque) and _es_rompible(choque.get_collider()):
		choque.get_collider().recibir_embestida(_direccion)

# Embistiendo no brinca mas de 1 bloque (y 1 pixel de margen), aunque patrullando alcance mas
func _salto_embestida() -> float:
	return minf(salto_maximo, BLOQUE + 1.0)

# Una plataforma en movimiento le suma su velocidad al despegar: se la quita, para que no llegue mas alto
func _brincar_embistiendo(alto: float) -> void:
	velocity.y = -_impulso(alto) - get_platform_velocity().y

# Salta antes de llegar a la pared, para pasarla en lo mas alto del salto y sin frenar
func _saltar_pared() -> bool:
	var choque := KinematicCollision2D.new()
	if not test_move(global_transform, Vector2(_direccion * _avance_al_subir(_salto_embestida()), 0), choque):
		return false
	if choque.get_collider() is PUERCO or _es_rompible(choque.get_collider()):
		return false

	var alto := _altura_salto(_direccion, global_transform.translated(choque.get_travel()))
	if alto <= ESCALON or alto > _salto_embestida() or absf(choque.get_travel().x) > _avance_al_subir(alto) or test_move(global_transform, Vector2(0, -alto)):
		return false
	_brincar_embistiendo(alto)
	return true

# Pixeles que avanza embistiendo mientras sube esa altura
func _avance_al_subir(alto: float) -> float:
	return velocidad_embestida * _impulso(alto) / get_gravity().y

# El mago esta parado mas arriba y no hay pared: salta cuando el salto lo deja en su mismo piso. Si el
# mago esta en el aire no salta, para que se pueda esquivar
func _saltar_a_plataforma() -> bool:
	if not is_instance_valid(_jugador) or not _jugador.is_on_floor():
		return false
	var otro := _rectangulo(_jugador.get_node("CollisionShape2D"))
	var altura := _rectangulo(cuerpo).end.y - otro.end.y
	var alto := _salto_embestida()
	if altura < BLOQUE / 2.0 or altura > alto or _lado(_jugador) != _direccion:
		return false
	if absf(altura + _donde_cae(alto, _direccion * velocidad_embestida)) > 2.0:
		return false
	_brincar_embistiendo(alto)
	return true

# Un desnivel pequeno no lo detiene
func _subir_escalon(paso: Vector2) -> bool:
	if not is_on_floor():
		return false
	for alto in range(1, int(ESCALON) + 1):
		var subida := Vector2(0, -alto)
		if test_move(global_transform, subida):
			return false # Hay techo
		if not test_move(global_transform.translated(subida), paso):
			global_position += subida
			return true
	return false

func _chocar() -> void:
	_terminar_embestida()
	_estado = Estado.GOLPEADO
	_mareo = tiempo_mareado
	_animar(&"pig_Mareado")
	sonido_choque.play()

func _terminar_embestida() -> void:
	velocity.x = 0.0
	forma_golpe.disabled = true

func recibir_golpe(dano: int, direccion_bola: int = 0) -> void:
	super(dano, direccion_bola)
	# Mareado tambien se le nota el golpe, pero no se recupera antes
	if _mareo > 0.0 and vida > 0 and not _esta_congelado():
		_animar(&"pig_Hit")

func _golpeado() -> void:
	if _mareo <= 0.0:
		super()
		if _estado == Estado.GIRAR:
			_animar(&"pig_Prepara")
		return

	velocity.x = 0.0
	_mareo -= get_physics_process_delta_time()
	if animacion.animation == &"pig_Hit" and not animacion.is_playing():
		_animar(&"pig_Mareado")
	if _mareo <= 0.0:
		_estado = Estado.CAMINAR

# Otros puercos no le tapan la vista. Las rejas y los bloques rompibles si, a menos que los golpeen
func _buscar_jugador() -> Node2D:
	for rayo in rayos_vista:
		while rayo.get_collider() is PUERCO:
			rayo.add_exception(rayo.get_collider())
			rayo.force_raycast_update()
	var visto := super()
	return visto if visto or _tiempo_ruido <= 0.0 else _buscar_tras_ruido()

# La llaman las rejas y los bloques rompibles cuando el mago choca con ellos o les pega
func oir(golpeado: Rect2) -> void:
	var yo := _rectangulo(cuerpo)
	# Solo si esta a su altura, o un bloque mas arriba por si el mago lo golpeo saltando
	if golpeado.end.y > yo.position.y - BLOQUE and golpeado.position.y < yo.end.y:
		_ruido = golpeado
		_tiempo_ruido = TIEMPO_RUIDO

# Por un momento ve a traves de lo rompible, pero solo a quien este del otro lado de lo que golpearon
func _buscar_tras_ruido() -> Node2D:
	var vistos: Array[Object] = []
	for rayo in rayos_vista:
		var atravesados: Array[CollisionObject2D] = []
		while rayo.is_colliding() and (rayo.get_collider() is PUERCO or _es_rompible(rayo.get_collider())):
			atravesados.append(rayo.get_collider())
			rayo.add_exception(rayo.get_collider())
			rayo.force_raycast_update()
		vistos.append(rayo.get_collider())
		for atravesado in atravesados:
			if not atravesado is PUERCO:
				rayo.remove_exception(atravesado)
		rayo.force_raycast_update()

	var donde := _ruido.get_center().x
	var lado := signf(donde - cuerpo.global_position.x)
	for victima in _victimas():
		if victima in vistos and (victima.global_position.x - donde) * lado > 0.0:
			return victima
	return null

func _buscar_contenedor() -> ContenedorMonedas:
	return null

# Donde murio reviven dos murcielagos podridos
func _dejar_tumba() -> void:
	_poner_tumba(TUMBA.Tipo.JABALI, _pies())
