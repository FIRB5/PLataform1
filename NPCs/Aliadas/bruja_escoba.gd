extends "res://NPCs/Aliadas/bruja.gd"

# Bruja en escoba: flota en su lugar y lleva al mago volando.
# - No lo sigue: se queda donde la dejo, o donde la coloques. Si el mago pasa cerca le lanza su fuego desde ahi
# - Se sube de un salto: si toca la escoba en el aire despues de haber saltado, se queda en ella
# - Vuelan con las flechas, y se voltean hacia el lado al que van
# - El mago tiene tres poses: sentado de espaldas, de pie sobre el gorro de ella y colgado del palo. De espaldas
#   dispara hacia atras; en las otras dos, hacia adelante. Se sube en la que le quede mas cerca, o en la que
#   apunten las flechas
# - Con un toque a la tecla de la pose pasa a la siguiente. Mientras la mantiene no se voltean, para retroceder sin
#   dejar de disparar al mismo lado
# - En cada ataque del mago ella tambien lanza el suyo, siempre por enfrente de la escoba y con su propio fuego
# - Lo que ocupan para chocar y recibir golpes cambia con la pose
# - Con la tecla de esquivar dan una vuelta alrededor del palo hacia donde apunten las flechas. Mientras dura solo
#   le pueden pegar al palo, y no puede atacar. Si mantienen la tecla siguen de cabeza un poco mas, pero despues
#   tardan mas en poder dar otra
# - Un bloque que les cae encima los arrastra derecho hasta el piso y la aplasta, lleve o no al mago
# - Se baja con flecha abajo y salto (se deja caer) o flecha arriba y salto (sale de un salto)
# - Si los golpean volando, el golpe lo recibe ella: muere medio segundo despues, para que de tiempo de saltar

enum Pose { ESPALDA, GORRO, COLGADO }

@export var velocidad_vuelo: float = 160.0 # Pixeles por segundo
@export var aceleracion: float = 900.0
@export var rapidez_ataque: float = 2.0 # Volando ataca este numero de veces mas rapido que a pie
@export var tiempo_esquivar: float = 0.4 # Segundos que dura la vuelta con un toque
@export var esquivar_maximo: float = 0.8 # Segundos que dura si mantiene la tecla
@export var descanso_minimo: float = 1.0 # Segundos que tiene que esperar para dar otra, si dio la mas corta
@export var descanso_maximo: float = 2.0 # Y si dio la mas larga
@export var velocidad_esquivar: float = 240.0 # Pixeles por segundo. Si no toca las flechas, da la vuelta en su lugar
@export var limite_vuelo: float = 0.0 # Segundos que aguanta volando con el mago. En 0 no se cansa
@export var descanso_vuelo: float = 10.0 # Segundos que descansa, si se canso

const BLOQUE_TRAMPA = preload("res://escenas/Trampa/trampa.gd")
const NOMBRES = ["espalda", "gorro", "colgado"]
# Todo esto se mide en el dibujo de 40x60, que mira a la izquierda
const CENTRO_DIBUJO = Vector2(20, 30)
const ORIGEN = Vector2(16, 28) # Lo que se queda en su lugar al cambiar de pose o de lado
# Lo que ocupan en cada pose: el mago, la bruja y el palo
const CAJAS = [
	[Rect2(18, 18, 12, 16), Rect2(6, 19, 13, 17), Rect2(3, 30, 31, 4)],
	[Rect2(6, 8, 12, 15), Rect2(5, 22, 16, 14), Rect2(3, 30, 24, 4)],
	[Rect2(16, 33, 15, 14), Rect2(6, 19, 15, 17), Rect2(3, 30, 28, 4)],
]
const LUGAR_BRUJA = Vector2(12, 29)
const LUGAR_MAGO = [Vector2(24, 26), Vector2(12, 16), Vector2(23, 40)]
const BOLA = [Vector2(31, 20), Vector2(5, 14), Vector2(4, 43)] # De donde sale al disparar
const PUNTA_ESCOBA = Vector2(3, 32) # De donde sale la de la bruja
# Punta del baston en cada cuadro de vuelo
const PUNTAS = [
	[Vector2(25.5, 19), Vector2(25.5, 18), Vector2(25.5, 18), Vector2(25.5, 19), Vector2(25.5, 20), Vector2(25.5, 19)],
	[Vector2(10.5, 9), Vector2(11.5, 9), Vector2(11.5, 8), Vector2(10.5, 8), Vector2(9.5, 9), Vector2(9.5, 10)],
	[Vector2(32, 35), Vector2(32, 34), Vector2(32, 34), Vector2(32, 35), Vector2(32, 36), Vector2(32, 35)],
]

const ALCANCE_SUBIR = Vector2(20, 20) # A esto de ella, el mago ya toca la escoba
const INCLINACION = 0.5 # Unos 30 grados arriba o abajo de la horizontal
const TIEMPO_TOQUE = 0.2 # Segundos. Si suelta antes la tecla de la pose, es un toque y la cambia
const LADEO = 0.25 # Con la palanca casi vertical no se voltean
const DIFERENCIA_ALTURA = 9.0 # Si se sube sin tocar las flechas: desde aqui cuenta como mas arriba o mas abajo
const EMPUJE = 12 # Pixeles que se puede recorrer para que quepa la pose nueva
const TIEMPO_GOLPE = 0.5 # Segundos entre el golpe y su muerte
const MARGEN_INMUNE = 0.25 # Despues de eso, lo que el mago sigue a salvo
const AVISO_CANSANCIO = 1.5
const FLOTA = 5.0 # Pixeles que va mas arriba que el mago
const PAUSA_SUBIR = 0.3 # Recien que se baja no puede volver a subirse
const EJE_PALO = 32.0 # Altura del palo en el dibujo. Alrededor de el dan la vuelta
const MARGEN_ESQUIVAR = 0.2 # Segundos que se guarda si lo pide mientras ataca o descansa
const TIEMPO_ESTELA = 0.05 # Segundos entre una silueta y la siguiente
const TIEMPO_ZAFARSE = 0.1 # Segundos que puede estar metida en una pared antes de hacerse a un lado
const ALCANCE_ZAFARSE = 24 # Pixeles a los que busca lugar
const LADO_BLOQUE = 16.0
const LUGARES_REVIVIR = [Vector2(-26, -8), Vector2(26, -8), Vector2(-26, -26), Vector2(26, -26), Vector2(0, -30), Vector2(-44, -8), Vector2(44, -8)]
const HOLGURA = 0.5 # Pixeles que los separan del bloque que los arrastra. Si los tocara, el golpe seria en el aire

var _pose: Pose
var _tiempo_fija: float = INF # Lo que lleva presionada la tecla de la pose. En INF la presiono antes de subirse
var _pide_pose: bool = false
var _tiempo_vuelo: float = 0.0
var _tiempo_cansada: float = 0.0
var _tiempo_pausa: float = 0.0
var _tiempo_golpe: float = 0.0 # Mientras no sea 0 ya la golpearon
var _tiempo_vuelta: float = 0.0 # Mientras no sea 0 estan esquivando
var _de_cabeza: float = 0.0 # Lo que se alargo la vuelta
var _descanso_vuelta: float = 0.0
var _descanso_total: float = 1.0
var _pide_vuelta: float = 0.0
var _hacia_vuelta: Vector2
var _estela: float = 0.0
var _reloj: float = 0.0
var _aplastada: bool = false # Un bloque ya la prenso contra el piso
var _tiempo_metida: float = 0.0
var _atraviesa: Array = [] # Los enemigos que los estaban prensando

@onready var montada: AnimatedSprite2D = $Montada
@onready var sonido_subir: AudioStreamPlayer2D = $SonidoSubir
@onready var sonido_esquivar: AudioStreamPlayer2D = $SonidoEsquivar

func _ready() -> void:
	super()
	_reloj = randf() * TAU

func _physics_process(delta: float) -> void:
	_reloj += delta
	_tiempo_pausa = maxf(_tiempo_pausa - delta, 0.0)
	_tiempo_cansada = maxf(_tiempo_cansada - delta, 0.0)
	_descanso_vuelta = maxf(_descanso_vuelta - delta, 0.0)
	if _tiempo_golpe > 0.0:
		_aguantar_golpe(delta)
		return
	if _sola() and _arrastrada_sola(delta):
		return
	super(delta)
	if _estado == Estado.ESPERAR and is_instance_valid(_mago) and not _mago._muerto:
		_ayudar(delta)
	if _tiempo_pausa <= 0.0 and _tiempo_cansada <= 0.0:
		_ofrecer_subir()

# --- Flotar ---

# Solo lo reconoce, para darle fuego cuando pase cerca. No se une a el
func _buscar_mago() -> void:
	if not is_instance_valid(_mago):
		_mago = get_tree().get_first_node_in_group("personajes")

func _quieta(_delta: float) -> void:
	velocity = Vector2.ZERO
	# Aunque no se mueva. Si no, su zona no siente los golpes que empiezan cuando ya esta ahi
	global_position = global_position
	animacion.position.y = sin(_reloj * 3.0) * 1.5
	_animar(&"idle")

# --- Subirse ---

func _ofrecer_subir() -> void:
	if _estado != Estado.ESPERAR:
		return
	for mago: Node2D in get_tree().get_nodes_in_group("personajes"):
		var lejos := (mago.global_position - global_position).abs()
		if mago._muerto or mago.escoba or not mago.salto or mago.is_on_floor() or lejos.x > ALCANCE_SUBIR.x or lejos.y > ALCANCE_SUBIR.y:
			continue
		if _despejado(global_position, mago.global_position):
			_subir(mago)
			return

func _subir(mago: Node2D) -> void:
	var flechas := _flechas()
	var diferencia := mago.global_position - (global_position + Vector2(0, FLOTA))
	var pose := Pose.ESPALDA
	if flechas != Vector2.ZERO:
		pose = _pose_hacia(flechas)
	elif diferencia.y < -DIFERENCIA_ALTURA:
		pose = Pose.GORRO
	elif diferencia.y > DIFERENCIA_ALTURA:
		pose = Pose.COLGADO

	var lado := 1.0 if mago.animacion.flip_h else -1.0
	if _apunta_al_lado(flechas):
		lado = signf(flechas.x)
	elif pose == Pose.ESPALDA and diferencia.x != 0.0:
		# El mago va atras, asi que ella mira al otro lado
		lado = -signf(diferencia.x)

	# Si asi no caben los dos, prueba las otras poses
	var lugar := Vector2.INF
	for otra: Pose in [pose, Pose.ESPALDA, Pose.GORRO, Pose.COLGADO]:
		var origen := global_position + _en_dibujo(ORIGEN, LUGAR_BRUJA, lado)
		lugar = _lugar_libre(otra, lado, origen, mago.global_position, 20, true)
		if lugar != Vector2.INF:
			pose = otra
			break
	if lugar == Vector2.INF:
		return

	_mago = mago
	_pose = pose
	_estado = Estado.VOLAR
	_exponerse(false)
	_tiempo_vuelo = 0.0
	_tiempo_fija = INF
	_pide_pose = false
	velocity = Vector2.ZERO
	mago.subir_a_escoba(self, lugar, _cajas(pose, lado))
	animacion.hide()
	montada.show()
	_mirar_volando(lado)
	global_position = lugar
	_acomodar()
	sonido_subir.play()

# Si justo ahi no caben, prueba alrededor
func _lugar_libre(pose: Pose, lado: float, origen: Vector2, desde: Vector2, maximo: int, tablas: bool) -> Vector2:
	if _caben(pose, lado, origen, tablas) and _despejado(desde, origen):
		return origen
	for distancia in range(2, maximo + 1, 2):
		for hacia: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var lugar := origen + hacia * distancia
			if _caben(pose, lado, lugar, tablas) and _despejado(desde, lugar):
				return lugar
	return Vector2.INF

func _caben(pose: Pose, lado: float, origen: Vector2, tablas: bool) -> bool:
	for caja in _cajas(pose, lado):
		var cuerpo := RectangleShape2D.new()
		cuerpo.size = caja.size - Vector2.ONE
		for choque in _choques(cuerpo, origen + caja.get_center()):
			if not (tablas and _es_tabla(choque)):
				return false
	return true

# Las cajas de esa pose, desde el origen y segun a donde mire
func _cajas(pose: Pose, lado: float) -> Array[Rect2]:
	var suyas: Array[Rect2] = []
	for caja: Rect2 in CAJAS[pose]:
		suyas.append(Rect2(_en_dibujo(caja.get_center(), ORIGEN, lado) - caja.size / 2.0, caja.size))
	return suyas

# Las tablas se atraviesan desde abajo. Los puercos no, asi que ahi no caben
func _es_tabla(choque: Dictionary) -> bool:
	return PhysicsServer2D.body_get_collision_layer(choque.rid) & CAPA_PLATAFORMA != 0

# De una medida del dibujo a la distancia real, segun a donde mire
func _en_dibujo(punto: Vector2, desde: Vector2, lado: float) -> Vector2:
	return Vector2((punto.x - desde.x) * -lado, punto.y - desde.y)

func _desde_origen(punto: Vector2) -> Vector2:
	return _en_dibujo(punto, ORIGEN, _lado_vuelo())

# --- Volar ---

# La llama el mago en cada paso, en lugar de caminar
func volar(delta: float) -> void:
	var quiere := _flechas()
	var baja := 0.0 if _aplastada else _la_arrastran(_mago, _cajas(_pose, _lado_vuelo()), delta)
	_atender_pose(delta, not _aplastada and baja <= 0.0 and _tiempo_golpe <= 0.0)
	if _aplastada or baja > 0.0:
		# Con un bloque encima no pueden volar ni esquivar, solo saltar de la escoba
		if esquivando():
			_terminar_vuelta()
		_mago.velocity = Vector2(0.0, baja / delta)
	else:
		_pedir_vuelta(delta, quiere)
		if esquivando():
			_mago.velocity = _hacia_vuelta * velocidad_esquivar
		else:
			_mago.velocity = _mago.velocity.move_toward(quiere * velocidad_vuelo, aceleracion * delta)
			_voltear(quiere)
	var antes: float = _mago.global_position.y
	_mago.move_and_slide()
	# Ya no pudo bajar lo mismo que el bloque
	if baja > 0.0 and _mago.global_position.y - antes < baja - 0.1:
		_aplastada = true
		recibir_golpe()
	if not _aplastada:
		_zafarse(delta)
	global_position = _mago.global_position
	_acomodar()
	if esquivando():
		_dejar_estela(delta)

	_tiempo_vuelo += delta
	if Input.is_action_just_pressed("saltar"):
		# Recien golpeada no hay que atinarle a las dos teclas
		if Input.is_action_pressed("ui_down"):
			_bajar(0.0)
		elif Input.is_action_pressed("ui_up") or _tiempo_golpe > 0.0:
			_bajar(_mago.JUMP_VELOCITY)
	elif limite_vuelo > 0.0 and _tiempo_vuelo >= limite_vuelo:
		_tiempo_cansada = descanso_vuelo
		_bajar(0.0)

# Un enemigo que les cae encima puede meterlos en el piso o en una pared, y de ahi no salen solos. Los recorre lo
# justo para sacarlos, y a ese enemigo lo atraviesan hasta que se separen. Sus golpes si les siguen pegando
func _zafarse(delta: float) -> void:
	_soltar_enemigos()
	var aqui := _mago.global_position
	if not _metida(aqui):
		_tiempo_metida = 0.0
		return
	_tiempo_metida += delta
	if _tiempo_metida < TIEMPO_ZAFARSE:
		return
	_tiempo_metida = 0.0
	for enemigo in _enemigos_encima():
		if not enemigo in _mago.get_collision_exceptions():
			_atraviesa.append(enemigo)
			_mago.add_collision_exception_with(enemigo)
	for distancia in range(2, ALCANCE_ZAFARSE + 1, 2):
		for vuelta in 8:
			var lugar := aqui + Vector2(distancia, 0.0).rotated(vuelta * PI / 4.0)
			if not _metida(lugar) and _despejado(aqui, lugar):
				_mago.global_position = lugar
				return

func _soltar_enemigos(todos: bool = false) -> void:
	if _atraviesa.is_empty():
		return
	var encima := [] if todos else _enemigos_encima()
	for enemigo in _atraviesa.duplicate():
		if is_instance_valid(enemigo) and enemigo in encima:
			continue
		if is_instance_valid(enemigo):
			_mago.remove_collision_exception_with(enemigo)
		_atraviesa.erase(enemigo)

func _enemigos_encima() -> Array:
	var encima := []
	for caja in _cajas(_pose, _lado_vuelo()):
		var cuerpo := RectangleShape2D.new()
		cuerpo.size = caja.size + Vector2(2, 2)
		for choque in _choques(cuerpo, _mago.global_position + caja.get_center()):
			if choque.collider is CharacterBody2D and not choque.collider in encima:
				encima.append(choque.collider)
	return encima

# En algo que no se mueve: los enemigos y las tablas no cuentan
func _metida(lugar: Vector2) -> bool:
	for caja in _cajas(_pose, _lado_vuelo()):
		var cuerpo := RectangleShape2D.new()
		cuerpo.size = caja.size - Vector2(2, 2)
		if not _choques(cuerpo, lugar + caja.get_center()).all(_no_estorba):
			return true
	return false

# --- Bloques que caen encima ---

func _sola() -> bool:
	return _estado == Estado.ESPERAR

func _arrastrada_sola(delta: float) -> bool:
	var caja := forma.shape.get_rect()
	caja.position += forma.position
	var baja := _la_arrastran(self, [caja], delta)
	if baja <= 0.0:
		return false
	_ignorar_cuerpos()
	if move_and_collide(Vector2(0.0, baja)) or _la_golpean():
		recibir_golpe()
	return true

# Pixeles que los baja en este paso el bloque que les va cayendo encima, o 0 si no hay. En el aire no tiene contra
# que aplastarlos, asi que se los lleva
func _la_arrastran(quien: CharacterBody2D, cajas: Array[Rect2], delta: float) -> float:
	var todas := cajas[0]
	for caja in cajas:
		todas = todas.merge(caja)
	var buscar := RectangleShape2D.new()
	buscar.size = todas.size + Vector2(0.0, LADO_BLOQUE)

	var baja := 0.0
	for choque in _choques(buscar, quien.global_position + todas.get_center() - Vector2(0.0, LADO_BLOQUE / 2.0)):
		var bloque: Node2D = choque.collider as Node2D
		if not bloque is BLOQUE_TRAMPA or not _esta_cayendo(bloque):
			continue
		var paso: float = maxf(bloque.linear_velocity.y, 0.0) * delta
		for caja in cajas:
			var lejos := quien.global_position + caja.get_center() - bloque.global_position
			var falta := lejos.y - (caja.size.y + LADO_BLOQUE) / 2.0
			# De lado no cuenta: tiene que venirle de arriba
			if absf(lejos.x) < (caja.size.x + LADO_BLOQUE) / 2.0 - 0.5 and falta > -LADO_BLOQUE / 2.0 and falta < paso + HOLGURA:
				bloque.atravesar(quien)
				baja = maxf(baja, paso + HOLGURA - falta)
	return baja

# Si se detuvo y nada lo sostiene, es que esta parado sobre ellos
func _esta_cayendo(bloque: RigidBody2D) -> bool:
	if bloque.freeze or bloque.linear_velocity.y > 1.0:
		return not bloque.freeze
	var abajo := RectangleShape2D.new()
	abajo.size = Vector2(LADO_BLOQUE - 2.0, 1.0)
	return _choques(abajo, bloque.global_position + Vector2(0.0, LADO_BLOQUE / 2.0 + 1.0)).all(func(choque): return choque.collider == bloque)

# --- Esquivar ---

func esquivando() -> bool:
	return _tiempo_vuelta > 0.0

func _pedir_vuelta(delta: float, quiere: Vector2) -> void:
	_pide_vuelta = maxf(_pide_vuelta - delta, 0.0)
	if Input.is_action_just_pressed("esquivar"):
		_pide_vuelta = MARGEN_ESQUIVAR

	if esquivando():
		_seguir_vuelta(delta)
	elif _pide_vuelta > 0.0 and _descanso_vuelta <= 0.0 and _tiempo_golpe <= 0.0 and not _mago._atacando:
		_voltear(quiere)
		_hacia_vuelta = quiere
		_tiempo_vuelta = tiempo_esquivar
		_de_cabeza = 0.0
		_pide_vuelta = 0.0
		_estela = 0.0
		_mago.exponer_solo_el_palo(true)
		sonido_esquivar.play()

# A la mitad quedan de cabeza, y ahi se quedan mientras mantenga la tecla
func _seguir_vuelta(delta: float) -> void:
	var mitad := tiempo_esquivar / 2.0
	var alarga := Input.is_action_pressed("esquivar") and _de_cabeza < esquivar_maximo - tiempo_esquivar
	if alarga and _tiempo_vuelta >= mitad and _tiempo_vuelta - delta < mitad:
		_de_cabeza += delta
		_tiempo_vuelta = mitad
		return
	_tiempo_vuelta -= delta
	if _tiempo_vuelta <= 0.0:
		_terminar_vuelta()

func _terminar_vuelta() -> void:
	_tiempo_vuelta = 0.0
	var alargo := clampf(_de_cabeza / maxf(esquivar_maximo - tiempo_esquivar, 0.01), 0.0, 1.0)
	_descanso_total = lerpf(descanso_minimo, descanso_maximo, alargo)
	_descanso_vuelta = _descanso_total
	_mago.exponer_solo_el_palo(false)
	montada.scale.y = 1.0

# De 1 (esta esquivando o acaba de hacerlo) a 0 (ya puede otra vez). La usa la interfaz
func fraccion_vuelta() -> float:
	if esquivando():
		return 1.0
	return _descanso_vuelta / _descanso_total if _descanso_total > 0.0 else 0.0

# De 1 (derechos) a -1 (de cabeza) y de regreso
func _giro() -> float:
	if not esquivando():
		return 1.0
	return cos(TAU * _tiempo_vuelta / tiempo_esquivar)

# A donde va a dar un punto del dibujo con lo que llevan de vuelta
func _girado(punto: Vector2) -> Vector2:
	return Vector2(punto.x, EJE_PALO + (punto.y - EJE_PALO) * _giro())

# Va dejando siluetas que se desvanecen
func _dejar_estela(delta: float) -> void:
	_estela -= delta
	if _estela > 0.0:
		return
	_estela = TIEMPO_ESTELA
	var silueta := Sprite2D.new()
	silueta.texture = montada.sprite_frames.get_frame_texture(montada.animation, montada.frame)
	silueta.texture_filter = montada.texture_filter
	silueta.flip_h = montada.flip_h
	silueta.scale = montada.scale
	silueta.modulate = Color(1.0, 0.55, 0.3, 0.45) if fuego == FUEGO_MAGO.Tipo.ROJO else Color(0.4, 0.75, 1.0, 0.45)
	get_parent().add_child(silueta)
	silueta.global_position = montada.global_position
	var tween := silueta.create_tween()
	tween.tween_property(silueta, "modulate:a", 0.0, 0.22)
	tween.tween_callback(silueta.queue_free)

# --- La pose ---

func _flechas() -> Vector2:
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

# Para subirse. Con la palanca hay que apuntar claramente arriba o abajo; con las flechas las diagonales cuentan
func _pose_hacia(flechas: Vector2) -> Pose:
	if absf(flechas.normalized().y) >= INCLINACION:
		return Pose.GORRO if flechas.y < 0.0 else Pose.COLGADO
	return Pose.ESPALDA

func _apunta_al_lado(flechas: Vector2) -> bool:
	return absf(flechas.normalized().x) >= LADEO

func _voltear(flechas: Vector2) -> void:
	if _apunta_al_lado(flechas) and not fija():
		_cambiar(_pose, signf(flechas.x))

# Mientras mantenga la tecla no se voltean
func fija() -> bool:
	return Input.is_action_pressed("cambiar_pose")

# Si la toca a media vuelta, cambia al terminarla. Con un bloque encima o recien golpeados no se puede
func _atender_pose(delta: float, puede: bool) -> void:
	if Input.is_action_just_pressed("cambiar_pose"):
		_tiempo_fija = 0.0
	_tiempo_fija += delta
	if Input.is_action_just_released("cambiar_pose") and _tiempo_fija <= TIEMPO_TOQUE:
		_pide_pose = true
	if not puede:
		_pide_pose = false
	elif _pide_pose and not esquivando():
		_pide_pose = false
		_siguiente_pose()

# Si ahi no cabe, se salta a la otra
func _siguiente_pose() -> void:
	for cuantas in range(1, Pose.size()):
		if _cambiar((_pose + cuantas) % Pose.size() as Pose, _lado_vuelo()):
			return

# Si no caben ahi, se recorren un poco. Una tabla solo la atraviesan si ya la iban cruzando
func _cambiar(pose: Pose, lado: float) -> bool:
	if pose == _pose and lado == _lado_vuelo():
		return true
	var aqui := _mago.global_position
	var lugar := _lugar_libre(pose, lado, aqui, aqui, EMPUJE, not _caben(_pose, _lado_vuelo(), aqui, false))
	if lugar == Vector2.INF:
		return false
	_pose = pose
	_mirar_volando(lado)
	_mago.global_position = lugar
	_mago.ocupar(_cajas(pose, lado))
	return true

# Su dibujo, el baston, el escudo y la barra del mago siguen a la pose
func _acomodar() -> void:
	if _tiempo_golpe > 0.0:
		pass
	elif _mago._atacando:
		_animar_montada("ataque_azul" if _mago._fuego_ataque == FUEGO_MAGO.Tipo.AZUL else "ataque_rojo")
		montada.frame = mini(_mago.animacion.frame, 2)
	else:
		_animar_montada("vuelo")
	montada.scale.y = _giro()
	montada.position = _desde_origen(_girado(CENTRO_DIBUJO))
	montada.self_modulate = _mago.animacion.modulate # Enrojece mientras mantiene la tecla de reiniciar
	montada.modulate.a = 0.45 if _por_cansarse() and int(_reloj * 10.0) % 2 == 0 else 0.7 if esquivando() else 1.0

	var cuadro := montada.frame if montada.animation.ends_with("vuelo") else 0
	_mago.fuego.punta_volando = _desde_origen(_girado(PUNTAS[_pose][cuadro]))
	if _mago.escudo:
		_mago.escudo.position = _desde_origen(_girado(LUGAR_MAGO[_pose]))
	_mago.barra_reinicio.position = _mago._lugar_barra + _desde_origen(LUGAR_MAGO[_pose])

func _por_cansarse() -> bool:
	return limite_vuelo > 0.0 and _tiempo_vuelo > limite_vuelo - AVISO_CANSANCIO

func _animar_montada(nombre: String) -> void:
	montada.play(NOMBRES[_pose] + "_" + nombre)

# De espaldas, el mago mira y dispara para el otro lado
func _mirar_volando(lado: float) -> void:
	montada.flip_h = lado > 0.0
	animacion.flip_h = lado > 0.0
	_mago.animacion.flip_h = (lado > 0.0) != (_pose == Pose.ESPALDA)

func _lado_vuelo() -> float:
	return 1.0 if montada.flip_h else -1.0

# De donde sale la bola, desde el origen de los dos
func punta_disparo() -> Vector2:
	return _desde_origen(BOLA[_pose])

# De donde sale la de la bruja, y hacia donde
func punta_escoba() -> Vector2:
	return _desde_origen(PUNTA_ESCOBA)

func lado_frente() -> int:
	return int(_lado_vuelo())

# La usa la interfaz
func pose() -> Pose:
	return _pose

# Golpeada ya no ataca
func puede_atacar() -> bool:
	return _tiempo_golpe <= 0.0

# Mientras vuelan no hace falta el ademan: van juntos
func _empezar_magia() -> void:
	if _estado != Estado.VOLAR:
		super()

func _le_hace_falta() -> bool:
	return _mago.fuego.fraccion(fuego) < LLENO and (_estado == Estado.VOLAR or _a_la_vista(_mago, alcance))

# --- Bajarse ---

func _bajar(impulso: float) -> void:
	if esquivando():
		_terminar_vuelta()
	_soltar_enemigos(true)
	var mago := _mago
	var suyo: Vector2 = mago.global_position + _desde_origen(LUGAR_MAGO[_pose])
	global_position = mago.global_position + _desde_origen(LUGAR_BRUJA)
	mago.bajar_de_escoba(suyo, Vector2(mago.velocity.x, impulso))
	montada.hide()
	animacion.show()
	animacion.position.y = 0.0
	_animar(&"volar")
	_tiempo_pausa = PAUSA_SUBIR
	_estado = Estado.ESPERAR
	_exponerse(true)

# El mago murio volando, por ejemplo al reiniciar
func soltar() -> void:
	_bajar(0.0)

# --- El golpe ---

func recibir_golpe() -> void:
	if _inmune > 0.0:
		_aplastada = false
		return
	if _estado != Estado.VOLAR:
		super()
		return
	if _tiempo_golpe > 0.0:
		return
	if esquivando():
		_terminar_vuelta.call_deferred() # El golpe llega en medio de la fisica, y ahi no se pueden cambiar las cajas
	_tiempo_golpe = TIEMPO_GOLPE
	_por_lanzar = false
	_mago.hacer_inmune(TIEMPO_GOLPE + MARGEN_INMUNE)
	Mando.vibrar(0.6, 0.3)
	_animar_montada("golpe")
	sonido_subir.stop()
	sonido_muere.play()

# Si ya la habian golpeado y el mago revive antes de que muera, se salva
func hacer_inmune(segundos: float) -> void:
	super(segundos)
	_tiempo_golpe = 0.0
	animacion.self_modulate = Color.WHITE

# Solo si ya habia volado con el
func _ya_estaba_con_el() -> bool:
	return _tiempo_vuelo > 0.0

# Flotando junto al mago, donde quepa
func revivir(inicio: Dictionary, mago: Node2D) -> void:
	_inicio = inicio
	global_position = mago.global_position if mago else inicio.lugar
	if not mago:
		return
	_mago = mago
	_tiempo_vuelo = 0.01 # Ya volo con el, por si vuelve a morir
	for lejos: Vector2 in LUGARES_REVIVIR:
		var lugar := mago.global_position + lejos
		var ocupado := get_tree().get_nodes_in_group("aliadas").any(func(otra): return otra != self and not otra._muerto and otra.global_position.distance_to(lugar) < 16.0)
		if not ocupado and _libre(lugar) and not _peligroso(lugar) and _despejado(mago.global_position, lugar):
			global_position = lugar
			return

# Si el mago ya salto, ella se queda parpadeando donde estaba
func _aguantar_golpe(delta: float) -> void:
	_tiempo_golpe -= delta
	animacion.self_modulate = Color(4, 4, 4) if int(_reloj * 16.0) % 2 == 0 else Color(1.5, 0.4, 0.4)
	if _tiempo_golpe <= 0.0:
		_morir()

func _morir() -> void:
	if _estado == Estado.VOLAR:
		_bajar(0.0)
	animacion.self_modulate = Color.WHITE
	# Ese dibujo es mas ancho, y ella no va en el centro
	animacion.position = Vector2(5 * -_lado(), -1)
	super()
