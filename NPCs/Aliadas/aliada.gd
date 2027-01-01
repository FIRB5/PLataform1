extends CharacterBody2D

# Base de las aliadas. Espera donde la coloques; cuando el mago pasa cerca se le une y lo sigue.
# - Para no atorarse repite el mismo camino que hizo el mago, unos pasos atras. Solo se detiene donde el piso
# - Nadie choca con ella, pero los enemigos la atacan, activa las trampas y muere con todo lo que mata al mago
# - Si el mago vuela en una escoba, lo espera abajo y lo alcanza cuando aterriza
# - Las de escoba no siguen al mago: lo esperan donde las deja
# - Al reiniciar el nivel vuelve a donde estaba. Con la pluma de fenix revive junto al mago

enum Estado { ESPERAR, ACERCARSE, SEGUIR, REUNIRSE, VOLAR, MORIR }

@export var distancia_para_unirse: float = 48.0 # Pixeles. El mago tiene que estar asi de cerca, sin una pared en medio
@export var separacion: int = 8 # Pasos que va detras del mago. Si son varias, se forman

const CAPA_SOLIDO = 1
const CAPA_DANO = 1 << 1
const CAPA_JUGADOR = 1 << 2 # Aqui la ven los enemigos y las trampas, igual que al mago
const CAPA_PLATAFORMA = 1 << 5
const VELOCIDAD = 230.0 # Pixeles por segundo cuando va hacia el mago por su cuenta. El corre a 200
const LEJOS = 24.0 # Si quedo a mas de esto del camino, vuelve a el de un brinco
const MUY_LEJOS = 420.0 # Y a mas de esto, desaparece y aparece junto al mago
const ALTURA_BRINCO = 14.0
const ESPACIO = 13.0 # Al parar no se encima con el mago ni con las otras
const VELOCIDAD_LUGAR = 60.0 # Pixeles por segundo mientras se hace a un lado
const TIEMPO_CAIDA = 0.12 # Segundos en el aire antes de verse cayendo

var _estado: Estado = Estado.ESPERAR
var _muerto: bool = false # Con el mismo nombre que el del mago, porque los enemigos lo consultan
var _mago: Node2D
var _inmune: float = 0.0 # Segundos que le quedan sin recibir dano
var _inicio: Dictionary # Como empezo el nivel, por si la pluma de fenix la revive
var _rastro: Array[Vector2] = [] # Por donde paso el mago y ella todavia no
var _pisos: Array[bool] = [] # Si en ese punto estaba parado
var _en_piso: bool = true # Si el ultimo punto por el que paso era piso
var _turno: int = 0 # Para formarse en el orden en que se unieron
var _perdio_rastro: bool = false # El mago se fue volando
var _tiempo_aire: float = 0.0
# El camino que hace por su cuenta para llegar al del mago
var _desde: Vector2
var _hasta: Vector2
var _avance: float = 0.0
var _dura: float = 0.0
var _brinca: bool = false

@onready var animacion: AnimatedSprite2D = $Animacion
@onready var forma: CollisionShape2D = $CollisionShape2D
@onready var zona: Area2D = $Zona # Detecta lo mismo que la del mago
@onready var sonido_muere: AudioStreamPlayer2D = $SonidoMuere

func _ready() -> void:
	add_to_group("aliadas")
	_inicio = {"escena": scene_file_path, "lugar": global_position, "ajustes": _ajustes()}
	_exponerse(true)
	# Para que varias juntas no se muevan igual
	animacion.frame = randi() % animacion.sprite_frames.get_frame_count(animacion.animation)

func _physics_process(delta: float) -> void:
	_gastar_inmunidad(delta)
	if _la_golpean():
		recibir_golpe()
		return

	match _estado:
		Estado.ESPERAR:
			_quieta(delta)
			_buscar_mago()
		Estado.ACERCARSE:
			_grabar()
			_acercarse(delta)
		Estado.SEGUIR:
			_seguir(delta)
		Estado.REUNIRSE:
			_grabar()
	if _acompana():
		_ayudar(delta)

# Lo que hace cada una por el mago
func _ayudar(_delta: float) -> void:
	pass

func _acompana() -> bool:
	return _estado != Estado.ESPERAR and _estado != Estado.MORIR and is_instance_valid(_mago) and not _mago._muerto

# --- Morir ---

func _la_golpean() -> bool:
	return _inmune <= 0.0 and _estado in [Estado.ESPERAR, Estado.ACERCARSE, Estado.SEGUIR] and zona.has_overlapping_bodies()

func recibir_golpe() -> void:
	if _inmune <= 0.0:
		_morir()

# Volando con el mago, o mientras desaparece, no la pueden atacar a ella sola
func _exponerse(expuesta: bool) -> void:
	collision_layer = CAPA_JUGADOR if expuesta else 0
	if expuesta:
		add_to_group("victimas")
	else:
		remove_from_group("victimas")

func _morir() -> void:
	if _muerto:
		return
	get_tree().call_group("plumas_fenix", "anotar_caida", _inicio, _ya_estaba_con_el())
	_estado = Estado.MORIR
	_muerto = true
	_exponerse(false)
	set_physics_process(false)
	animacion.play(&"muerte")
	animacion.animation_finished.connect(animacion.hide)
	if not sonido_muere.playing:
		sonido_muere.play()
	create_tween().tween_callback(queue_free).set_delay(maxf(sonido_muere.stream.get_length(), 0.6) + 0.1)

# --- Revivir, con la pluma de fenix del mago ---

func hacer_inmune(segundos: float) -> void:
	_inmune = maxf(_inmune, segundos)

# Parpadea mientras dura
func _gastar_inmunidad(delta: float) -> void:
	if _inmune <= 0.0:
		return
	_inmune = maxf(_inmune - delta, 0.0)
	animacion.self_modulate.a = 0.35 if _inmune > 0.0 and int(_inmune * 12.0) % 2 == 1 else 1.0

# Lo que se le puede cambiar en el Inspector, tal como estaba al empezar
func _ajustes() -> Dictionary:
	var ajustes := {}
	for propiedad in get_property_list():
		if propiedad.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and propiedad.usage & PROPERTY_USAGE_EDITOR:
			ajustes[propiedad.name] = get(propiedad.name)
	return ajustes

func _ya_estaba_con_el() -> bool:
	return is_instance_valid(_mago)

# Sale del fuego junto al mago. Si todavia no estaba con el, vuelve a donde empezo
func revivir(inicio: Dictionary, mago: Node2D) -> void:
	_inicio = inicio
	global_position = mago.global_position if mago else inicio.lugar
	if mago:
		_unirse(mago)

# --- Unirse ---

func _buscar_mago() -> void:
	for mago: Node2D in get_tree().get_nodes_in_group("personajes"):
		if not mago._muerto and mago.is_on_floor() and _a_la_vista(mago, distancia_para_unirse):
			_unirse(mago)
			return

func _unirse(mago: Node2D) -> void:
	_mago = mago
	_turno = Time.get_ticks_usec()
	_alcanzar(_al_lado(mago.global_position))

func _a_la_vista(mago: Node2D, alcance: float) -> bool:
	return global_position.distance_to(mago.global_position) <= alcance and _despejado(global_position, mago.global_position)

# Que no haya una pared entre los dos puntos. Los puercos y las tablas no cuentan
func _despejado(a: Vector2, b: Vector2) -> bool:
	var ignorar: Array[RID] = []
	while true:
		var choque := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(a, b, CAPA_SOLIDO, ignorar))
		if not choque:
			return true
		if not _no_estorba(choque):
			return false
		if ignorar.has(choque.rid):
			return true
		ignorar.append(choque.rid)
	return true

func _no_estorba(choque: Dictionary) -> bool:
	return choque.collider is CharacterBody2D or PhysicsServer2D.body_get_collision_layer(choque.rid) & CAPA_PLATAFORMA

# --- Seguir al mago ---

func _seguir(delta: float) -> void:
	if not is_instance_valid(_mago) or _mago._muerto:
		_quieta(delta)
		return
	if _mago.escoba:
		_perdio_rastro = true
		_olvidar_rastro()
		_quieta(delta)
		return
	if _perdio_rastro:
		_quieta(delta)
		if _mago.is_on_floor():
			_perdio_rastro = false
			_alcanzar(_al_lado(_mago.global_position))
		return

	_grabar()
	var lugar := _lugar()
	var atras := separacion * (lugar + 1)
	var lejos := global_position.distance_to(_mago.global_position)
	if lejos > MUY_LEJOS:
		_alcanzar(_al_lado(_mago.global_position))
		return

	if _rastro.is_empty() or _rastro.size() <= atras and _en_piso:
		# Muy lejos para tan pocos pasos: algo los separo
		if lejos > 60.0 * (lugar + 2) and _mago.is_on_floor():
			_alcanzar(_al_lado(_mago.global_position))
			return
		_quieta(delta)
		return

	# Si se retraso mucho avanza el doble
	_dar_paso()
	if _rastro.size() > atras * 4:
		_dar_paso()

func _dar_paso() -> void:
	if _rastro.is_empty():
		return
	var punto := _punto(_rastro[0])
	# Una plataforma la movio, o se cayo mientras esperaba
	if global_position.distance_to(punto) > LEJOS:
		# Entra al camino unos pasos atras de el, no justo donde esta
		var atras := separacion * (_lugar() + 1)
		var piso := _pisos.slice(0, maxi(_pisos.size() - atras, 1)).rfind(true)
		if piso < 0:
			piso = _pisos.find(true)
		if piso >= 0:
			var hasta := _rastro[piso]
			_rastro = _rastro.slice(piso + 1)
			_pisos = _pisos.slice(piso + 1)
			_alcanzar(hasta)
			return

	_en_piso = _pisos[0]
	_rastro.pop_front()
	_pisos.pop_front()
	var antes := global_position
	global_position = punto if global_position.distance_to(punto) < 6.0 else global_position.lerp(punto, 0.5)
	velocity = Vector2.ZERO
	_tiempo_aire = 0.0
	_moverse(global_position - antes)

# Donde va ella cuando el mago paso por ahi
func _punto(del_mago: Vector2) -> Vector2:
	return del_mago

func _grabar() -> void:
	if not is_instance_valid(_mago) or _mago._muerto or _mago.escoba:
		return
	var lugar := _mago.global_position
	var piso: bool = _mago.is_on_floor()
	if _rastro.is_empty() or _rastro[-1].distance_to(lugar) > 0.2 or _pisos[-1] != piso:
		_rastro.append(lugar)
		_pisos.append(piso)

func _olvidar_rastro() -> void:
	_rastro.clear()
	_pisos.clear()

# Cuantas van delante de ella
func _lugar() -> int:
	return get_tree().get_nodes_in_group("aliadas").filter(func(otra): return otra != self and otra._mago == _mago and otra._acompana() and otra._va_antes_que(self)).size()

func _va_antes_que(otra: Node2D) -> bool:
	return _turno < otra._turno

# A cuanto del mago se para, segun su lugar en la fila
func _separada() -> float:
	return ESPACIO * (_lugar() + 1)

# --- Quedarse en su lugar ---

func _quieta(delta: float) -> void:
	_ignorar_cuerpos()
	velocity = Vector2(_hacerse_a_un_lado(), velocity.y + get_gravity().y * delta)
	move_and_slide()
	_tiempo_aire = 0.0 if is_on_floor() else _tiempo_aire + delta
	_en_piso = true
	if _tiempo_aire >= TIEMPO_CAIDA:
		_animar(&"caida")
	elif velocity.x != 0.0:
		_mirar(signf(velocity.x))
		_animar(&"caminar")
		return
	else:
		_animar(&"idle")
	if _estado != Estado.ESPERAR and is_instance_valid(_mago) and absf(_mago.global_position.x - global_position.x) > 4.0:
		_mirar(signf(_mago.global_position.x - global_position.x))

# Si el mago se paro justo donde esta ella, camina hasta tener espacio. No se baja de la orilla
func _hacerse_a_un_lado() -> float:
	if _estado != Estado.SEGUIR or not is_on_floor() or not is_instance_valid(_mago) or _mago.velocity.x != 0.0 or not _mago.is_on_floor():
		return 0.0
	var diferencia := global_position - _mago.global_position
	if absf(diferencia.y) > ESPACIO or (absf(diferencia.x) >= _separada() and not _encimada()):
		return 0.0
	# Primero hacia atras de el
	var atras := -1.0 if _mago.animacion.flip_h else 1.0
	var lado := signf(diferencia.x) if absf(diferencia.x) > 2.0 else atras
	for hacia: float in [lado, -lado]:
		if _cabe(global_position + Vector2(hacia * 4.0, 0.0)):
			return hacia * VELOCIDAD_LUGAR
	return 0.0

# Otra que va antes en la fila esta parada en el mismo lugar
func _encimada() -> bool:
	return get_tree().get_nodes_in_group("aliadas").any(func(otra):
		var lejos: Vector2 = (otra.global_position - global_position).abs()
		return otra != self and otra._mago == _mago and otra._acompana() and otra._va_antes_que(self) and lejos.x < ESPACIO - 2.0 and lejos.y < ESPACIO)

# Un lugar junto a ese punto, del lado de donde viene
func _al_lado(punto: Vector2) -> Vector2:
	var lado := -1.0 if global_position.x < punto.x else 1.0
	for hacia: float in [lado, -lado]:
		var junto := punto + Vector2(hacia * _separada(), 0.0)
		if _despejado(punto, junto) and _cabe(junto):
			return junto
	return punto

# Que no haya nada solido ahi, y que tenga piso debajo
func _cabe(lugar: Vector2) -> bool:
	return _libre(lugar) and _hay_piso(lugar) and not _peligroso(lugar)

func _libre(lugar: Vector2) -> bool:
	var caja := RectangleShape2D.new()
	caja.size = forma.shape.size - Vector2(1, 2)
	return _choques(caja, lugar + forma.position).all(_no_estorba)

# Si ahi hay picos o algo que la mataria
func _peligroso(lugar: Vector2) -> bool:
	return not _choques(forma.shape, lugar + forma.position, CAPA_DANO).is_empty()

func _hay_piso(lugar: Vector2) -> bool:
	if not _despejado(lugar, lugar + Vector2(0, 12)):
		return true
	var choque := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(lugar, lugar + Vector2(0, 12), CAPA_PLATAFORMA))
	return not choque.is_empty()

# Los puercos estan en la capa de lo solido. Sin esto la empujarian al pasar
func _ignorar_cuerpos() -> void:
	var caja := RectangleShape2D.new()
	caja.size = forma.shape.size + Vector2(12, 12)
	for choque in _choques(caja, forma.global_position):
		if choque.collider is CharacterBody2D:
			add_collision_exception_with(choque.collider)

func _choques(caja: Shape2D, lugar: Vector2, capa: int = CAPA_SOLIDO) -> Array[Dictionary]:
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = caja
	consulta.transform = Transform2D(0.0, lugar)
	consulta.collision_mask = capa
	consulta.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(consulta)

# --- Volver al camino del mago ---

# De cerca va corriendo o de un brinco. De lejos, o con una pared o picos en medio, desaparece y aparece alla
func _alcanzar(punto: Vector2) -> void:
	_desde = global_position
	_hasta = _punto(punto)
	_brinca = _tiene_que_brincar()
	if _desde.distance_to(_hasta) > 120.0 or not _despejado(_desde, _hasta) or not _camino_seguro():
		_reunirse(punto)
		return
	_estado = Estado.ACERCARSE
	_avance = 0.0
	_dura = clampf(_desde.distance_to(_hasta) / VELOCIDAD, 0.05, 0.8)
	velocity = Vector2.ZERO

# Si sube, baja o hay un hueco en medio
func _tiene_que_brincar() -> bool:
	var medio := _desde.lerp(_hasta, 0.5)
	return absf(_hasta.y - _desde.y) > 5.0 or _despejado(medio, medio + Vector2(0, 16))

func _en_camino(avance: float) -> Vector2:
	var arco := ALTURA_BRINCO * 4.0 * avance * (1.0 - avance) if _brinca else 0.0
	return _desde.lerp(_hasta, avance) - Vector2(0.0, arco)

func _camino_seguro() -> bool:
	var partes := ceili(_desde.distance_to(_hasta) / 6.0)
	for i in range(1, partes + 1):
		if _peligroso(_en_camino(float(i) / partes)):
			return false
	return true

func _acercarse(delta: float) -> void:
	var antes := global_position
	_avance = minf(_avance + delta / _dura, 1.0)
	global_position = _en_camino(_avance)
	_en_piso = not _brinca
	_moverse(global_position - antes)
	if _avance >= 1.0:
		_en_piso = true
		_estado = Estado.SEGUIR

func _reunirse(punto: Vector2) -> void:
	_estado = Estado.REUNIRSE
	_exponerse(false)
	_olvidar_rastro()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.tween_callback(_aparecer.bind(punto))
	tween.tween_property(self, "modulate:a", 1.0, 0.15)
	tween.tween_callback(_llegar)

func _aparecer(punto: Vector2) -> void:
	global_position = _punto(punto)
	velocity = Vector2.ZERO
	_en_piso = true

func _llegar() -> void:
	_estado = Estado.SEGUIR
	_exponerse(true)

# --- Dibujo ---

func _moverse(avance: Vector2) -> void:
	if absf(avance.x) > 0.1:
		_mirar(signf(avance.x))
	if _en_piso:
		_animar(&"caminar" if avance.length() > 0.1 else &"idle")
	else:
		_animar(&"salto" if avance.y < 0.0 else &"caida")

# El sprite original mira a la izquierda
func _mirar(lado: float) -> void:
	animacion.flip_h = lado > 0.0

func _lado() -> int:
	return 1 if animacion.flip_h else -1

# Mientras hace magia no la cambia por otra
func _animar(nombre: StringName) -> void:
	if not _haciendo_magia():
		animacion.play(nombre)

func _haciendo_magia() -> bool:
	return animacion.animation == &"magia" and animacion.is_playing()
