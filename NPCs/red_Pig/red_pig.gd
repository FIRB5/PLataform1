extends "res://NPCs/green_Pig/green_pig.gd"

# Hace todo lo del puerco verde, con estos cambios:
# - Escudo: si no esta atacando ni congelado, detiene las bolas de fuego que le llegan de frente
# - Ataca de lado o hacia arriba
# - Salta paredes de hasta 2 bloques y se deja caer de las plataformas
# - Sigue al jugador en su misma fila, un bloque arriba o uno abajo

@export var alcance_vista: float = 60.0 # Pixeles a cada lado en los que ve al jugador
@export var tiempo_sin_aturdir: float = 0.5 # Tras un bloqueo, segundos en que bloquea sin volver a aturdirse

# Altura de la mirada sobre el suelo: pasa por encima de medio bloque y por debajo de una plataforma delgada
const ALTURA_OJOS = 8.5
const TIEMPO_ATERRIZAJE = 0.1

var _ataca_arriba: bool = false
var _en_aire: bool = false
var _tiempo_aterrizaje: float = 0.0
var _tiempo_sin_aturdir: float = 0.0

# El puerco marron no tiene estos tres: no ataca hacia arriba ni lleva escudo
@onready var forma_golpe_arriba: CollisionShape2D = get_node_or_null("ZonaGolpe/GolpeArriba")
@onready var sonido_escudo: AudioStreamPlayer2D = get_node_or_null("SonidoEscudo")
@onready var sonido_tajo_arriba: AudioStreamPlayer2D = get_node_or_null("SonidoTajoArriba")

func _physics_process(delta: float) -> void:
	if not _esta_congelado():
		_tiempo_aterrizaje = maxf(_tiempo_aterrizaje - delta, 0.0)
		# Empieza a contar cuando ya se recupero del aturdimiento
		if _estado != Estado.GOLPEADO:
			_tiempo_sin_aturdir = maxf(_tiempo_sin_aturdir - delta, 0.0)
	super(delta)

func _caminar() -> void:
	# En el aire no decide nada: sigue hacia donde iba hasta tocar el suelo
	if not is_on_floor():
		_en_aire = true
		velocity.x = _avance_salto if _salta_por_moneda else _direccion * velocidad
		animacion.play("pig_Jump" if velocity.y < 0.0 else "pig_Fall")
		return

	_salta_por_moneda = false
	if _en_aire:
		_en_aire = false
		_tiempo_aterrizaje = TIEMPO_ATERRIZAJE

	velocity.x = 0.0
	_jugador = _buscar_jugador()
	if _jugador:
		var separacion := _separacion(_jugador)
		if separacion > distancia_ataque:
			_fallo = false
		if _puede_atacar(_jugador):
			_estado = Estado.GIRAR
			_tiempo_giro = tiempo_giro
			_ataca_arriba = false
			animacion.play("pig_Idle")
			return
		# Con el jugador justo encima o debajo sigue de largo, para no voltearse sin parar
		if _tiempo_ignorar <= 0.0 and separacion >= 0.0:
			_mirar(_lado(_jugador))
	else:
		_fallo = false

	if _saltar_por_moneda():
		return

	if _bloqueado(_direccion):
		var salto := _altura_salto(_direccion)
		if salto > 0.0:
			_saltar(salto)
			return
		# La pared es demasiado alta: se da la vuelta, si puede salir por el otro lado
		if _bloqueado(-_direccion) and _altura_salto(-_direccion) <= 0.0:
			animacion.play("pig_Idle")
			return
		_mirar(-_direccion)
		_tiempo_ignorar = tiempo_ignorar
		return

	velocity.x = _direccion * velocidad
	animacion.play("pig_Ground" if _tiempo_aterrizaje > 0.0 else "pig_Run")

# Los bordes no lo detienen, solo lo que tenga enfrente
func _bloqueado(lado: int) -> bool:
	return test_move(global_transform, Vector2(lado, 0))

func _saltar(altura: float) -> void:
	velocity.y = -_impulso(altura)
	velocity.x = _direccion * velocidad
	animacion.play("pig_Jump")

func _buscar_jugador() -> Node2D:
	for jugador in get_tree().get_nodes_in_group("personajes"):
		if not jugador._muerto and _ve_a(jugador):
			return jugador
	return null

func _ve_a(jugador: Node2D) -> bool:
	var pies_cerdo := _rectangulo(cuerpo).end.y
	var otro := _rectangulo(jugador.get_node("CollisionShape2D"))
	var distancia := absf(otro.get_center().x - cuerpo.global_position.x) - otro.size.x / 2.0
	# Solo su fila, la de arriba y la de abajo
	if distancia > alcance_vista or absf(otro.end.y - pies_cerdo) > BLOQUE * 1.5:
		return false

	# Lo ve si no hay pared a la altura del cerdo o a la del jugador: asi un escalon no lo tapa
	return _despejado(rayos_vista[0], pies_cerdo, otro) or _despejado(rayos_vista[1], otro.end.y, otro)

func _despejado(rayo: RayCast2D, pies: float, otro: Rect2) -> bool:
	rayo.global_position = Vector2(cuerpo.global_position.x, pies - ALTURA_OJOS)
	rayo.target_position = rayo.to_local(Vector2(otro.get_center().x, pies - ALTURA_OJOS))
	rayo.force_raycast_update()
	return not rayo.is_colliding()

func _puede_atacar(jugador: Node2D) -> bool:
	if _esta_encima(jugador):
		return true
	# De lado solo si el tajo le llega de alto: a uno que esta un bloque abajo no le da
	var tajo := _rectangulo(forma_golpe)
	var otro := _rectangulo(jugador.get_node("CollisionShape2D"))
	return _separacion(jugador) <= _distancia_para_atacar() and otro.position.y < tajo.end.y and otro.end.y > tajo.position.y

# Esta sobre el cerdo (incluso parado en su cabeza) y el tajo hacia arriba le llega
func _esta_encima(jugador: Node2D) -> bool:
	if not forma_golpe_arriba:
		return false
	var altura := _rectangulo(cuerpo).position.y - _rectangulo(jugador.get_node("CollisionShape2D")).end.y
	return _separacion(jugador) < 0.0 and altura > -4.0 and altura < forma_golpe_arriba.shape.size.y

func _elegir_ataque() -> void:
	_ataca_arriba = _esta_encima(_jugador)
	if not _ataca_arriba:
		_mirar(_lado(_jugador))

func _animacion_ataque() -> StringName:
	return &"pig_Attack_Up" if _ataca_arriba else &"pig_Attack"

func _forma_ataque() -> CollisionShape2D:
	return forma_golpe_arriba if _ataca_arriba else forma_golpe

func _sonido_ataque() -> AudioStreamPlayer2D:
	return sonido_tajo_arriba if _ataca_arriba else sonido_tajo

func recibir_golpe(dano: int, direccion_bola: int = 0) -> void:
	if _escudo_detiene(direccion_bola) and not _esta_congelado() and _estado != Estado.ATACAR and _estado != Estado.MUERTO:
		_bloquear()
	else:
		super(dano, direccion_bola)

# De frente quiere decir que la bola iba en sentido contrario a donde mira
func _escudo_detiene(direccion_bola: int) -> bool:
	return direccion_bola == -_direccion

# El escudo siempre evita el dano, pero no siempre lo aturde: si no, disparando sin parar quedaria congelado
func _bloquear() -> void:
	sonido_escudo.play() # Suena en cada bloqueo, aunque no lo aturda
	if _estado == Estado.GOLPEADO or _tiempo_sin_aturdir > 0.0:
		return
	_tiempo_sin_aturdir = tiempo_sin_aturdir
	_aturdir(&"pig_Block")

func _cae_bien(_caida: float) -> bool:
	return true

func _empezar_muerte(bloque: Node2D = null) -> void:
	super(bloque)
	if forma_golpe_arriba:
		forma_golpe_arriba.set_deferred("disabled", true)
