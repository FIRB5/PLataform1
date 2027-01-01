extends "res://NPCs/bat_Pig/bat_pig.gd"

# Lo que comparten el murcielago que se transforma y el podrido. Cuando estan abajo no se quedan en su
# lugar: vuelan de lado a lado a la altura del mago y lo muerden al pasar. Dan la vuelta al topar con una
# pared o cuando ya se pasaron del mago

@export var velocidad_vuelo: float = 60.0
@export var altura_ola: float = 0.0 # Pixeles que sube y baja al volar. En 0 vuela derecho
@export var largo_ola: float = 112.0 # Pixeles que avanza en cada ola

const ALCANCE_VUELO = 176.0 # Pixeles a la redonda en los que sigue al mago. Son 11 bloques
const PASARSE = 40.0 # Pixeles que se pasa del mago antes de dar la vuelta
const VELOCIDAD_LINEA = 40.0 # Que tan rapido cambia de altura para seguirlo
const VELOCIDAD_VERTICAL = 150.0
const MARGEN_MORDIDA = 4.0 # Durante la mordida sigue avanzando, asi que puede empezarla un poco antes

var _suelto: bool = false # Ya no vuelve al techo
var _linea: float = 0.0 # La altura alrededor de la que vuela
var _avance: float = 0.0

func _caminar() -> void:
	if _fase == Fase.CAMBIAR:
		if not animacion.is_playing():
			_terminar_cambio()
		return
	if _fase != Fase.BAJO:
		super()
		return

	_volar()
	if _toca_morder_arriba():
		_empezar_mordida_arriba()
	elif _espera_mordida <= 0.0 and _va_a_alcanzarlo():
		_empezar_aviso()
	elif not _suelto and _tiempo >= tiempo_bajo:
		_pasar_a(Fase.SUBIR)

# La picada y su mordida son las del murcielago grande. Abajo muerde sin dejar de volar
func _atacar() -> void:
	if _fase != Fase.BAJO:
		super()
		return

	_volar()
	if _esta_avisando():
		if not _termina_aviso():
			return
		_animar_ataque(CUADROS_MORDIDA[0])
	if _seguir_mordida():
		_animar(&"pig_Idle")

func _volar() -> void:
	var delta := get_physics_process_delta_time()
	_jugador = _mago_cerca()
	if _jugador:
		var distancia := _centro(_jugador) - cuerpo.global_position
		if distancia.x * _direccion < -PASARSE:
			_mirar(-_direccion)
		# Lo mas bajo de la ola queda a la altura del mago. Si lo lleva encima no cambia de altura
		var linea := _centro(_jugador).y - SOBRE_EL_MAGO - cuerpo.position.y * scale.y - altura_ola
		if not _carga:
			_linea = move_toward(_linea, linea, VELOCIDAD_LINEA * delta)
	if _topa_con_pared():
		_mirar(-_direccion)

	_avance += velocidad_vuelo * delta
	var altura := _altura_en(_avance)
	velocity.x = _direccion * velocidad_vuelo
	velocity.y = clampf((altura - global_position.y) / delta, -VELOCIDAD_VERTICAL, VELOCIDAD_VERTICAL)

func _altura_en(avance: float) -> float:
	return _linea - altura_ola * sin(TAU * avance / largo_ola)

func _mago_cerca() -> Node2D:
	for mago: Node2D in _victimas():
		var centro := _centro(mago)
		if centro.distance_to(cuerpo.global_position) < ALCANCE_VUELO and _despejado(cuerpo.global_position, centro):
			return mago
	return null

# Calcula donde va a estar al terminar el aviso: si el mago no se mueve de ahi, lo muerde
func _va_a_alcanzarlo() -> bool:
	if not _jugador:
		return false
	var otro := _rectangulo(_jugador.get_node("CollisionShape2D"))
	# De frente no alcanza al que tiene encima ni al que le esta cayendo
	if otro.end.y < _rectangulo(cuerpo).position.y + MARGEN_LOMO:
		return false
	var avance := velocidad_vuelo * tiempo_aviso
	var golpe := _rectangulo(forma_golpe).grow(MARGEN_MORDIDA)
	golpe.position += Vector2(_direccion * avance, _altura_en(_avance + avance) - global_position.y)
	return golpe.intersects(otro)

func _topa_con_pared() -> bool:
	var choque := KinematicCollision2D.new()
	if not test_move(global_transform, Vector2(_direccion * 2.0, 0), choque):
		return false
	if choque.get_collider() is PUERCO:
		add_collision_exception_with(choque.get_collider())
		return false
	return true

func _quedarse_a_esta_altura() -> void:
	super()
	_linea = global_position.y
	_avance = 0.0

func _quedarse_bajo() -> void:
	super()
	_linea = global_position.y
	_avance = 0.0

# --- Cambio: se transforma o revive. Mientras dura no recibe dano ---

func _empezar_cambio(nombre: StringName) -> void:
	_estado = Estado.CAMINAR
	_pasar_a(Fase.CAMBIAR)
	_cortar_ataque()
	collision_mask = 1
	_animar(nombre)
	sonido_chillido.play()

func _terminar_cambio() -> void:
	_suelto = true
	_quedarse_bajo()

func _sufrir_pinchos(delta: float) -> void:
	if _fase != Fase.CAMBIAR:
		super(delta)

func recibir_golpe(dano: int, direccion_bola: int = 0) -> void:
	if _fase != Fase.CAMBIAR:
		super(dano, direccion_bola)

func recibir_hielo(dano: int, segundos: float, direccion_bola: int = 0) -> void:
	if _fase != Fase.CAMBIAR:
		super(dano, segundos, direccion_bola)
