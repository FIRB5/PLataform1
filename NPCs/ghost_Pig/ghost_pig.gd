extends "res://NPCs/Voladores/puerco_volador.gd"

# Persigue despacio al mago atravesando las paredes, y de cerca da el mismo tajo que el puerco verde.
# Dentro de una pared se ve transparente y no ataca. Los bloques trampa no lo aplastan
# El que revive el puerco marron (fantasma_revivido.tscn) dura unos segundos y no recibe dano: los
# ataques solo lo empujan

@export var alcance_vista: float = 96.0 # Pixeles a la redonda en los que siente al mago
@export var alcance_persecucion: float = 144.0 # Si se aleja mas que esto, lo deja ir
@export var aceleracion: float = 120.0 # Con menos, mas inercia: tarda mas en cambiar de direccion
@export var tiempo_de_vida: float = 0.0 # Segundos antes de desvanecerse. En 0 no se desvanece
@export var inmune: bool = false
@export var empuje: float = 120.0 # Velocidad con la que lo empuja una bola si es inmune

const PASEO = Vector2(20, 5) # Cuanto se mueve alrededor de su lugar cuando no persigue a nadie
const TIEMPO_AVISO = 2.0 # Antes de desvanecerse parpadea estos segundos
const ALFA_EN_PARED = 0.4
const MARGEN_LADO = 5.0 # Con el mago casi en la misma columna no se voltea, para no temblar

var _casa: Vector2
var _tiempo: float = 0.0
var _vuelo: Vector2 = Vector2.ZERO

@onready var sonido_gemido: AudioStreamPlayer2D = $SonidoGemido

func _ready() -> void:
	super()
	_casa = global_position
	_tiempo = randf_range(0.0, TAU)

func _physics_process(delta: float) -> void:
	if tiempo_de_vida > 0.0 and _estado != Estado.MUERTO:
		tiempo_de_vida -= delta
		if tiempo_de_vida <= 0.0:
			_empezar_muerte()
	super(delta)
	var alfa := ALFA_EN_PARED if _en_pared() or _parpadea() else 1.0
	animacion.self_modulate.a = move_toward(animacion.self_modulate.a, alfa, (8.0 if _parpadea_pronto() else 3.0) * delta)

func _parpadea_pronto() -> bool:
	return tiempo_de_vida > 0.0 and tiempo_de_vida < TIEMPO_AVISO

func _parpadea() -> bool:
	return _parpadea_pronto() and fmod(tiempo_de_vida, 0.4) < 0.2

# Cuando no esta decidiendo a donde ir, sigue de largo y va frenando
func _frenar() -> void:
	_vuelo = _vuelo.move_toward(Vector2.ZERO, 2.0 * aceleracion * get_physics_process_delta_time())
	velocity = _vuelo

func _girar(delta: float) -> void:
	super(delta)
	_frenar()

func _empezar_ataque() -> void:
	_empezar_aviso()

func _atacar() -> void:
	if _esta_avisando():
		if not _termina_aviso():
			_frenar()
			return
		_animar_ataque(CUADROS_GOLPE[0])
	super()
	_frenar()

func _golpeado() -> void:
	super()
	_frenar()

func _morir() -> void:
	super()
	_frenar()

func _caminar() -> void:
	var delta := get_physics_process_delta_time()
	_tiempo += delta
	var perseguia := _jugador != null
	_jugador = _buscar_jugador()
	if _jugador and not perseguia:
		sonido_gemido.play()

	var destino := _casa + PASEO * Vector2(sin(_tiempo * 0.8), sin(_tiempo * 1.7))
	if _jugador:
		if _separacion(_jugador) > distancia_ataque:
			_fallo = false
		if _puede_atacar():
			_estado = Estado.GIRAR
			_tiempo_giro = tiempo_giro
			_animar(&"pig_Idle")
			return
		destino = _junto_a(_jugador)
	else:
		_fallo = false

	var camino := destino - cuerpo.global_position if _jugador else destino - global_position
	# Cerca de su destino frena, para no pasarse
	_vuelo = _vuelo.move_toward(camino.limit_length(velocidad), aceleracion * delta)
	velocity = _vuelo
	if _jugador:
		if absf(_centro(_jugador).x - cuerpo.global_position.x) > MARGEN_LADO:
			_mirar(_lado(_jugador))
	elif absf(_vuelo.x) > 2.0:
		_mirar(1 if _vuelo.x > 0.0 else -1)
	_animar(&"pig_Run")

# Al lado del mago y a su altura, donde el tajo si le llega
func _junto_a(jugador: Node2D) -> Vector2:
	var lado := -1.0 if _centro(jugador).x > cuerpo.global_position.x else 1.0
	return _centro(jugador) + Vector2(lado * (cuerpo.shape.size.x + forma_golpe.shape.size.x) / 2.0, -2.0)

func _puede_atacar() -> bool:
	var tajo := _rectangulo(forma_golpe)
	var otro := _rectangulo(_jugador.get_node("CollisionShape2D"))
	var separacion := _separacion(_jugador)
	return (separacion <= _distancia_para_atacar() and separacion > -otro.size.x / 2.0
		and otro.position.y < tajo.end.y and otro.end.y > tajo.position.y
		and not _en_pared() and _despejado(cuerpo.global_position, otro.get_center()))

func _ve_a(jugador: Node2D) -> bool:
	# Ya persiguiendolo, lo sigue hasta mas lejos
	var alcance := alcance_persecucion if jugador == _jugador else alcance_vista
	return _centro(jugador).distance_to(cuerpo.global_position) < alcance

func _en_pared() -> bool:
	var punto := PhysicsPointQueryParameters2D.new()
	punto.position = cuerpo.global_position
	punto.collision_mask = 1
	return not get_world_2d().direct_space_state.intersect_point(punto, 1).is_empty()

func _on_zona_aplaste_body_entered(_peligro: Node2D) -> void:
	pass

func recibir_golpe(dano: int, direccion_bola: int = 0) -> void:
	if inmune:
		_empujar(direccion_bola)
	else:
		super(dano, direccion_bola)

func recibir_hielo(dano: int, segundos: float, direccion_bola: int = 0) -> void:
	if inmune:
		_empujar(direccion_bola)
	else:
		super(dano, segundos, direccion_bola)

func _empujar(lado: int) -> void:
	if _estado == Estado.MUERTO:
		return
	_vuelo.x = lado * empuje
	sonido_gemido.play()
	# Si apenas se preparaba para atacar, tiene que volver a empezar
	if _estado == Estado.GIRAR or _esta_avisando():
		_sonido_ataque().stop()
		_estado = Estado.CAMINAR
