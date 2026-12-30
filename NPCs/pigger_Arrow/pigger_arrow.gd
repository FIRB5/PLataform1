extends "res://NPCs/green_Pig/green_pig.gd"

# Patrulla, se aturde, se congela y muere como el puerco verde, con estos cambios:
# - Dispara rafagas de 1 a 3 flechas a la izquierda, a la derecha o, si tiene al jugador encima,
#   hacia arriba. No golpea de cerca
# - Despues de cada rafaga se queda quieto recargando
# - No agarra monedas: lleva las patas ocupadas

@export var alcance: float = 128.0 # Pixeles: hasta donde ve al jugador y donde cae la flecha. Son 8 bloques
@export var altura_arriba: float = 64.0 # Pixeles: hasta donde ve hacia arriba y cuanto sube la flecha. Son 4 bloques
@export_range(0.0, 1.0) var probabilidad_segunda: float = 0.5
@export_range(0.0, 1.0) var probabilidad_tercera: float = 0.3 # Solo cuenta si salio la segunda
@export var tiempo_por_flecha: float = 0.4 # Segundos de recarga por cada flecha que disparo y por cada una que sigue

const FLECHA = preload("res://escenas/Proyectil/flecha.tscn")
const PUERCO = preload("res://NPCs/green_Pig/green_pig.gd")
const CAPA_PLATAFORMA = 1 << 5 # Capa 6: las plataformas delgadas, fijas o moviles

# Cuadros de attack_Pigger_Arrow y attack_Up_Pigger_Arrow (el primero es el 0)
const CUADRO_APUNTAR = 1 # Desde aqui se repite para cada flecha seguida
const CUADRO_DISPARO = 2
const CUADRO_FINAL = 4

# De donde sale la flecha, desde el centro del cuerpo
const PUNTA_BALLESTA = Vector2(7, 1.5)
# Lo mismo hacia arriba. La cabeza queda un poco hacia atras, por eso es negativo
const PUNTA_ARRIBA = Vector2(-4.5, -20)

# Como se llama aqui cada animacion que pide el puerco verde
const ANIMACIONES = {
	&"pig_Idle": &"idle_Pigger_Arrow",
	&"pig_Run": &"walk_Pigger_Arrow",
	&"pig_Fall": &"fall_Pigger_Arrow",
	&"pig_Attack": &"attack_Pigger_Arrow",
	&"pig_Hit": &"hit_Pigger_Arrow",
	&"pig_Dead": &"dead_Pigger_Arrow",
}
const ATAQUE_ARRIBA = &"attack_Up_Pigger_Arrow"
const RECARGA = &"reload_Pigger_Arrow"
const GOLPE_SIN_FLECHA = &"hit_Reload_Pigger_Arrow"

var _flechas: int = 1 # Las de esta rafaga
var _disparadas: int = 0
var _ya_disparo: bool = false # Si ya salio la flecha de esta vuelta de la animacion
var _tiempo_recarga: float = 0.0
var _ataca_arriba: bool = false
var _lado_arriba: int = -1 # Hacia donde debe mirar para que la flecha hacia arriba le de
var _columna_arriba: float = 0.0 # Y desde que x sale, en el nivel

@onready var sonido_flecha: AudioStreamPlayer2D = $SonidoFlecha
@onready var rayo_arriba: RayCast2D = $Rayo/Arriba

func _ready() -> void:
	super()
	_flechas = _sortear_flechas()
	# Los rayos van a la altura de la flecha: si lo ve, le puede dar
	for rayo in rayos_vista:
		rayo.target_position.x = signf(rayo.target_position.x) * alcance
	# Sale del centro del cuerpo, pero la altura se cuenta desde la cabeza
	rayo_arriba.target_position.y = -altura_arriba - cuerpo.shape.size.y / 2.0

func _caminar() -> void:
	if not is_on_floor():
		velocity.x = 0.0
		_animar(&"pig_Fall")
		return
	if _tiempo_recarga > 0.0:
		_recargar_Pigger_Arrow()
		return

	_jugador = _buscar_jugador()
	if _jugador:
		_empezar_ataque_Pigger_Arrow()
	else:
		super()

func _empezar_ataque_Pigger_Arrow() -> void:
	velocity.x = 0.0
	# Una vez que ataca ya no cambia de direccion
	_mirar(_lado_arriba if _ataca_arriba else _lado(_jugador))
	_disparadas = 0
	_ya_disparo = false
	_estado = Estado.ATACAR
	_animar(ATAQUE_ARRIBA if _ataca_arriba else &"pig_Attack")

func _atacar() -> void:
	velocity.x = 0.0
	# Entre una flecha y otra la animacion vuelve a CUADRO_APUNTAR; por eso cuenta las que ya salieron
	if _disparadas < _flechas:
		if animacion.frame == CUADRO_FINAL:
			animacion.set_frame_and_progress(CUADRO_APUNTAR, 0.0)
			_ya_disparo = false
		elif animacion.frame >= CUADRO_DISPARO and not _ya_disparo:
			_disparar_Pigger_Arrow()

	if not animacion.is_playing():
		_terminar_ataque_Pigger_Arrow()

func _disparar_Pigger_Arrow() -> void:
	_disparadas += 1
	_ya_disparo = true
	var flecha := FLECHA.instantiate()
	flecha.add_collision_exception_with(self)
	# Se agrega al nivel y no al puerco, para que no se mueva con el y se borre al reiniciar
	get_parent().add_child(flecha)
	sonido_flecha.play()
	if _ataca_arriba:
		flecha.lanzar_arriba(
			Vector2(_columna_arriba, cuerpo.global_position.y),
			Vector2(_columna_arriba, _punta_arriba(_direccion).y), altura_arriba)
	else:
		flecha.lanzar(
			cuerpo.to_global(Vector2(PUNTA_BALLESTA.x * _direccion, PUNTA_BALLESTA.y)),
			Vector2(cuerpo.global_position.x + _direccion * alcance, _rectangulo(cuerpo).end.y))

# La recarga cuenta las flechas que disparo y las que va a disparar despues
func _terminar_ataque_Pigger_Arrow() -> void:
	_flechas = _sortear_flechas()
	_tiempo_recarga = tiempo_por_flecha * (_disparadas + _flechas)
	_estado = Estado.CAMINAR

func _sortear_flechas() -> int:
	if randf() >= probabilidad_segunda:
		return 1
	return 3 if randf() < probabilidad_tercera else 2

func _recargar_Pigger_Arrow() -> void:
	velocity.x = 0.0
	_tiempo_recarga = maxf(_tiempo_recarga - get_physics_process_delta_time(), 0.0)
	_dibujar_recarga()

# Una vuelta de la animacion por flecha. El cuadro sale del tiempo que falta, asi que si
# lo aturden o lo congelan sigue donde iba
func _dibujar_recarga() -> void:
	if animacion.animation != RECARGA:
		animacion.play(RECARGA)
		animacion.pause()
	var avance := 1.0 - fmod(_tiempo_recarga, tiempo_por_flecha) / tiempo_por_flecha
	animacion.frame = mini(int(avance * animacion.sprite_frames.get_frame_count(RECARGA)), animacion.sprite_frames.get_frame_count(RECARGA) - 1)

func _animar(nombre: StringName) -> void:
	# Recargando tiene la ballesta vacia, tambien cuando lo aturden
	if _tiempo_recarga > 0.0 and nombre == &"pig_Idle":
		_dibujar_recarga()
		return
	if _tiempo_recarga > 0.0 and nombre == &"pig_Hit":
		nombre = GOLPE_SIN_FLECHA
	super(ANIMACIONES.get(nombre, nombre))

# Primero a los lados y luego hacia arriba
func _buscar_jugador() -> Node2D:
	_ataca_arriba = false
	for rayo in rayos_vista:
		_ver_a_traves(rayo)
	var visto = super()
	if visto:
		return visto

	for jugador: Node2D in get_tree().get_nodes_in_group("personajes"):
		if not jugador._muerto and _apuntar_arriba(jugador):
			_ataca_arriba = true
			return jugador
	return null

# Si lo tiene encima, elige hacia donde mirar y desde donde sale la flecha para que le de
func _apuntar_arriba(jugador: Node2D) -> bool:
	var caja := _rectangulo(cuerpo)
	var otro := _rectangulo(jugador.get_node("CollisionShape2D"))
	var altura := caja.position.y - otro.end.y
	if _separacion(jugador) >= 0.0 or altura < -4.0 or altura > altura_arriba:
		return false

	# La cabeza queda de un lado distinto segun hacia donde mire: prueba primero sin voltearse
	for lado: int in [_direccion, -_direccion]:
		_lado_arriba = lado
		_columna_arriba = _punta_arriba(lado).x
		if _columna_arriba > otro.position.x and _columna_arriba < otro.end.x:
			return _despejado_arriba(jugador)

	# Parado en la orilla del puerco: la flecha se corre hacia el, para que no sea un lugar seguro
	if altura > 4.0:
		return false
	_lado_arriba = 1 if otro.get_center().x < caja.get_center().x else -1
	_columna_arriba = clampf(_punta_arriba(_lado_arriba).x, otro.position.x + 1.0, otro.end.x - 1.0)
	return true

func _punta_arriba(lado: int) -> Vector2:
	return cuerpo.to_global(Vector2(PUNTA_ARRIBA.x * lado, PUNTA_ARRIBA.y))

# No hay un techo entre los dos
func _despejado_arriba(jugador: Node2D) -> bool:
	rayo_arriba.global_position.x = _columna_arriba
	rayo_arriba.force_raycast_update()
	_ver_a_traves(rayo_arriba)
	return rayo_arriba.get_collider() == jugador

# Ni otros puercos ni las plataformas delgadas le tapan la vista
func _ver_a_traves(rayo: RayCast2D) -> void:
	while rayo.get_collider() is PUERCO or _es_plataforma(rayo):
		rayo.add_exception_rid(rayo.get_collider_rid())
		rayo.force_raycast_update()

func _es_plataforma(rayo: RayCast2D) -> bool:
	return rayo.is_colliding() and PhysicsServer2D.body_get_collision_layer(rayo.get_collider_rid()) & CAPA_PLATAFORMA

func _forma_ataque() -> CollisionShape2D:
	return null

func _buscar_contenedor() -> ContenedorMonedas:
	return null
