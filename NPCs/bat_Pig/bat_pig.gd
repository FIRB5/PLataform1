extends "res://NPCs/Voladores/puerco_volador.gd"

# Duerme colgado del techo. Si el mago pasa cerca por debajo, despierta y se lanza en picada a donde
# estaba. Despues queda unos segundos a su altura, y si sigue vivo vuelve al techo a dormir.
# Congelado se cae al suelo. El mago se puede parar encima, pero si se queda lo muerde hacia arriba. Los
# chicos ademas se hunden con su peso

@export var ancho_alerta: float = 48.0 # Pixeles a cada lado en los que lo despierta el mago
@export var alto_alerta: float = 160.0 # Y hacia abajo. Son 10 bloques
@export var velocidad_picada: float = 170.0
@export var velocidad_subida: float = 60.0
@export var tiempo_bajo: float = 2.5 # Segundos que queda a la altura del mago
@export var tiempo_descanso: float = 1.0 # Segundos en el techo antes de poder despertar otra vez
@export var tiempo_entre_ataques: float = 1.0 # Segundos desde que termina un ataque hasta que puede empezar otro
@export var tiempo_encima: float = 1.2 # Segundos que aguanta al mago encima antes de morderlo
@export var aguanta_peso: bool = true # Si no, se hunde mientras el mago este parado encima
@export var velocidad_hundirse: float = 16.0 # Pixeles por segundo. 16 es 1 bloque

# Dependen del tamano del dibujo de cada murcielago
@export_group("Dibujo")
@export var altura_colgado: float = 9.0 # Del techo a su centro
@export var dibujo_colgado: float = 15.0 # De cabeza, lo que se baja el dibujo para quedar sobre su cuerpo
@export var dibujo_en_suelo: float = -9.0
@export var tumba: TUMBA.Tipo = TUMBA.Tipo.VOLADOR

enum Fase { DORMIDO, DESPERTAR, PICADA, MORDER, BAJO, SUBIR, CAMBIAR, AVISAR } # CAMBIAR solo lo usan los chicos. AVISAR es antes de la picada

const PUERCO = preload("res://NPCs/green_Pig/green_pig.gd")
const CUADROS_MORDIDA = [1, 2, 3] # De pig_Attack, el primero es el 0
const ALCANCE_TECHO = 200.0 # Hasta donde busca el techo al empezar
const CUADRO_SE_SUELTA = 4 # De pig_Despierta. Antes de ese cuadro esta de cabeza
const SOBRE_EL_MAGO = 6.0 # Baja hasta esta altura sobre el centro del mago, para no rozar el suelo
const CAPA_LOMO = 64 # La capa 7, que solo toca el mago
const ALTO_MORDIDA_ARRIBA = 10.0
const BORDE_LOMO = 3.0 # Pixeles de ala a cada lado en los que tambien se puede parar
const TIEMPO_SOLTAR = 0.4 # Lo que tarda el mago en caer a traves de el
const TIEMPO_MAXIMO = 4.0 # Si algo le estorba para volver, lo atraviesa

var _fase: Fase = Fase.DORMIDO
var _casa: Vector2
var _colgado: bool = false
var _tiempo: float = 0.0 # El que lleva en esta fase
var _descanso: float = 0.0
var _destino: Vector2
var _caida: float = 0.0
var _lomo: CollisionShape2D
var _carga: Node2D # El mago que lleva encima
var _sin_lomo: float = 0.0 # Segundos en los que no se puede pisar
var _pasajero: Node2D # El ultimo que llevo. Sigue contando aunque brinque
var _tiempo_carga: float = 0.0
var _espera_mordida: float = 0.0
var _muerde_arriba: bool = false
var _golpe_arriba: CollisionShape2D

@onready var sonido_chillido: AudioStreamPlayer2D = $SonidoChillido
@onready var sonido_mordida: AudioStreamPlayer2D = $SonidoMordida

func _ready() -> void:
	super()
	_crear_lomo()
	_animar(&"pig_Dormido")
	_acomodar_dibujo()

func _physics_process(delta: float) -> void:
	_tiempo += delta
	# Cuenta desde que termino, aunque el hielo haya cortado el ataque
	_espera_mordida = tiempo_entre_ataques if _estado == Estado.ATACAR else maxf(_espera_mordida - delta, 0.0)
	if not _colgado:
		_colgarse()
	_sentir_carga(delta)
	super(delta)
	_acomodar_dibujo()

# Una plataforma que solo se pisa desde arriba. De lado y desde abajo el mago lo sigue atravesando
func _crear_lomo() -> void:
	var caja := cuerpo.shape.get_rect()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(maxf(caja.size.x, forma_golpe.shape.get_rect().size.x) + 2.0 * BORDE_LOMO, 4.0)
	_lomo = CollisionShape2D.new()
	_lomo.shape = forma
	_lomo.one_way_collision = true
	_lomo.position = cuerpo.position + Vector2(0, caja.position.y + forma.size.y / 2.0)
	var plataforma := AnimatableBody2D.new()
	plataforma.name = "Lomo"
	plataforma.sync_to_physics = false
	plataforma.collision_layer = CAPA_LOMO
	plataforma.collision_mask = 0
	plataforma.add_child(_lomo)
	add_child(plataforma)

	# La mordida normal no alcanza al que esta parado encima: esta si
	var boca := RectangleShape2D.new()
	boca.size = Vector2(forma.size.x, ALTO_MORDIDA_ARRIBA)
	_golpe_arriba = CollisionShape2D.new()
	_golpe_arriba.shape = boca
	_golpe_arriba.disabled = true
	_golpe_arriba.position = cuerpo.position + Vector2(0, caja.position.y - boca.size.y / 2.0 + 1.0)
	$ZonaGolpe.add_child(_golpe_arriba)

func _sentir_carga(delta: float) -> void:
	if _estado == Estado.MUERTO:
		return
	_sin_lomo -= delta
	_lomo.disabled = _sin_lomo > 0.0
	_carga = null if _lomo.disabled else _mago_encima(_rectangulo(_lomo))
	# Si sube y el mago ya no cabe bajo el techo, lo deja caer en vez de aplastarlo
	if _carga and velocity.y < 0.0 and _carga.test_move(_carga.global_transform, Vector2(0, -2)):
		_sin_lomo = TIEMPO_SOLTAR

	# Brincar en su lugar no reinicia la cuenta
	if _carga:
		_pasajero = _carga
	if _esta_congelado() or not (_carga or _brinca_encima(_pasajero, _rectangulo(_lomo))):
		_tiempo_carga = 0.0
		_pasajero = null
	else:
		_tiempo_carga += delta

# El dano llega justo a los "Tiempo Encima", asi que el aviso empieza antes
func _toca_morder_arriba() -> bool:
	return (_fase in [Fase.BAJO, Fase.SUBIR] and _espera_mordida <= 0.0
		and _tiempo_carga >= tiempo_encima - tiempo_aviso - UN_POCO)

func _empezar_mordida_arriba() -> void:
	_muerde_arriba = true
	_empezar_aviso()

func _forma_ataque() -> CollisionShape2D:
	return _golpe_arriba if _muerde_arriba else forma_golpe

func _sonido_ataque() -> AudioStreamPlayer2D:
	return sonido_mordida

func _cortar_ataque() -> void:
	_forma_ataque().set_deferred("disabled", true)
	_muerde_arriba = false
	sonido_mordida.stop()

# Con el mago encima los chicos no pueden subir ni irse: bajan despacio hasta el suelo
func _ajustar_velocidad(delta: float) -> void:
	if not _carga or aguanta_peso or _fase == Fase.PICADA or _estado == Estado.MUERTO:
		return
	_tiempo -= delta
	velocity.y = 0.0 if _en_suelo() else velocidad_hundirse
	_quedarse_a_esta_altura()

func _quedarse_a_esta_altura() -> void:
	_destino.y = global_position.y

# Se pega al techo que tenga encima, para que no haya que colocarlo exacto. El mapa tarda unos
# cuadros en tener colisiones
func _colgarse() -> void:
	var centro := cuerpo.global_position
	var rayo := PhysicsRayQueryParameters2D.create(centro, centro + Vector2.UP * ALCANCE_TECHO, 1)
	var techo := get_world_2d().direct_space_state.intersect_ray(rayo)
	if techo:
		global_position.y = techo.position.y + altura_colgado
	elif _tiempo < 0.2:
		return
	else:
		push_warning("%s no tiene un techo encima: va a dormir en el aire" % name)
	_colgado = true
	_casa = global_position

func _pasar_a(fase: Fase) -> void:
	_fase = fase
	_tiempo = 0.0

func _caminar() -> void:
	if _toca_morder_arriba():
		_empezar_mordida_arriba()
		return

	match _fase:
		Fase.DORMIDO:
			_descanso -= get_physics_process_delta_time()
			_animar(&"pig_Dormido")
			if _colgado and _descanso <= 0.0:
				_jugador = _buscar_jugador()
				if _jugador:
					_despertar()
		Fase.DESPERTAR:
			if not animacion.is_playing():
				_pasar_a(Fase.AVISAR)
				_empezar_aviso()
		Fase.BAJO:
			# Si algo corto su picada, termina de bajar: asi siempre queda al alcance de las bolas
			velocity.y = clampf((_destino.y - global_position.y) * 4.0, -velocidad_subida, velocidad_subida) + 14.0 * cos(_tiempo * 6.0)
			if is_instance_valid(_jugador):
				_mirar(_lado(_jugador))
			if _tiempo >= tiempo_bajo:
				_pasar_a(Fase.SUBIR)
		Fase.SUBIR:
			_subir()

func _despertar() -> void:
	_pasar_a(Fase.DESPERTAR)
	_mirar(_lado(_jugador))
	_animar(&"pig_Despierta")
	sonido_chillido.play()

# Elige a donde va al soltarse: si el mago se mueve despues, no lo sigue
func _lanzarse() -> void:
	if not is_instance_valid(_jugador):
		_estado = Estado.CAMINAR
		_pasar_a(Fase.SUBIR)
		return
	_mirar(_lado(_jugador))
	_destino = _centro(_jugador) + Vector2(0, -SOBRE_EL_MAGO) - cuerpo.position
	_pasar_a(Fase.PICADA)
	_animar(&"pig_Picada")

func _atacar() -> void:
	if _esta_avisando():
		if not _termina_aviso():
			return
		if _fase == Fase.AVISAR:
			_lanzarse()
		else:
			_morder()

	if _fase == Fase.PICADA:
		forma_golpe.disabled = false
		var delta := get_physics_process_delta_time()
		var camino := _destino - global_position
		velocity = camino.normalized() * velocidad_picada
		if camino.length() <= velocidad_picada * delta:
			velocity = camino / delta
			_morder()
		elif _choco() or _tiempo > TIEMPO_MAXIMO:
			velocity = Vector2.ZERO
			_morder()
		return

	if _seguir_mordida():
		_quedarse_bajo()

func _morder() -> void:
	_pasar_a(Fase.MORDER)
	_animar_ataque(CUADROS_MORDIDA[0])

# Devuelve true cuando termina
func _seguir_mordida() -> bool:
	_forma_ataque().disabled = not (animacion.frame in CUADROS_MORDIDA)
	if animacion.is_playing():
		return false
	_forma_ataque().disabled = true
	if _muerde_arriba:
		_muerde_arriba = false
		_tiempo_carga = 0.0
	_estado = Estado.CAMINAR
	return true

func _quedarse_bajo() -> void:
	_pasar_a(Fase.BAJO)
	_animar(&"pig_Idle")

# Con lo que toco en el cuadro anterior. A los otros puercos los atraviesa
func _choco() -> bool:
	for i in get_slide_collision_count():
		var otro := get_slide_collision(i).get_collider()
		if not otro is PUERCO:
			return true
		add_collision_exception_with(otro)
	return false

func _subir() -> void:
	var delta := get_physics_process_delta_time()
	var camino := _casa - global_position
	velocity = camino.normalized() * velocidad_subida
	if _tiempo > TIEMPO_MAXIMO:
		collision_mask = 0
	if camino.length() > velocidad_subida * delta:
		_animar(&"pig_Idle")
		return
	velocity = Vector2.ZERO
	global_position = _casa
	collision_mask = 1
	_descanso = tiempo_descanso
	_pasar_a(Fase.DORMIDO)
	_animar(&"pig_Dormido")

# Un golpe lo despierta
func _golpeado() -> void:
	super()
	if _estado == Estado.CAMINAR and _fase in [Fase.DORMIDO, Fase.DESPERTAR]:
		var cerca := _victimas()
		_jugador = cerca[0] if cerca else get_tree().get_first_node_in_group("personajes")
		_despertar()
		animacion.frame = CUADRO_SE_SUELTA

func _ve_a(jugador: Node2D) -> bool:
	var distancia := _centro(jugador) - cuerpo.global_position
	return (absf(distancia.x) <= ancho_alerta and distancia.y > 0.0 and distancia.y <= alto_alerta
		and _despejado(cuerpo.global_position, _centro(jugador)))

# Es casi igual de los dos lados y su zona de golpe esta al centro: solo se voltea el dibujo
func _mirar(lado: int) -> void:
	_direccion = lado
	animacion.flip_h = lado > 0

func _acomodar_dibujo() -> void:
	var nombre := animacion.animation
	var de_cabeza := nombre == &"pig_Dormido" or (nombre == &"pig_Despierta" and animacion.frame < CUADRO_SE_SUELTA)
	animacion.offset.y = dibujo_colgado if de_cabeza else dibujo_en_suelo if nombre == &"pig_Dead" else 0.0
	# Para morder al que lleva encima se pone de cabeza
	animacion.flip_v = _muerde_arriba
	if _muerde_arriba:
		animacion.offset.y = cuerpo.position.y * 2.0

# --- Hielo y muerte: se cae ---

func recibir_hielo(dano: int, segundos: float, direccion_bola: int = 0) -> void:
	super(dano, segundos, direccion_bola)
	if not _esta_congelado():
		return
	_cortar_ataque()
	# De cabeza o con las garras abajo se hundiria en el suelo al caer
	if animacion.animation in [&"pig_Dormido", &"pig_Despierta", &"pig_Picada", &"pig_Aviso"]:
		animacion.play(&"pig_Idle")
		animacion.frame = 2
		animacion.pause()

func _seguir_congelado(delta: float) -> void:
	_caer(delta)
	super(delta)

func _dejar_tumba() -> void:
	_poner_tumba(tumba, _pies())

func _caer(delta: float) -> void:
	_caida = 0.0 if _en_suelo() else _caida + get_gravity().y * delta
	velocity.y = _caida

func _en_suelo() -> bool:
	return test_move(global_transform, Vector2(0, 1))

func _descongelar() -> void:
	super()
	_caida = 0.0
	if _estado == Estado.CAMINAR or _estado == Estado.ATACAR:
		_estado = Estado.CAMINAR
		_destino = global_position
		_quedarse_bajo()

func _empezar_muerte(bloque: Node2D = null) -> void:
	_cortar_ataque()
	super(bloque)
	_caida = 0.0
	_tiempo = 0.0
	_lomo.set_deferred("disabled", true)
	collision_mask = 1
	_animar(&"pig_Cae")

func _morir() -> void:
	if animacion.animation != &"pig_Cae":
		super()
		return
	_caer(get_physics_process_delta_time())
	if _en_suelo():
		_animar(&"pig_Dead")
	elif _tiempo > TIEMPO_MAXIMO:
		queue_free()
