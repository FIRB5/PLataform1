extends "res://NPCs/green_Pig/green_pig.gd"

# Lo que comparten el fantasma y el murcielago. La vida, los golpes y el hielo son los del puerco
# verde, pero no caen, no toman monedas y no son solidos: el mago los atraviesa sin dano y solo lo
# mata su ataque, que siempre se ve y se oye venir. Sobre los murcielagos ademas se puede parar. Cada uno decide en _caminar hacia donde vuela

@export var tiempo_aviso: float = 0.4 # Segundos que se ve la animacion de ataque antes de hacer dano
@export var tiempo_aviso_sonido: float = 0.3 # Segundos que suena el ataque antes de hacer dano

const UN_POCO = 0.001 # Al sumar cuadros, el tiempo no siempre da exacto

var _tiempo_avisado: float = 0.0

func _physics_process(delta: float) -> void:
	velocity = _velocidad_inicial()
	if _esta_congelado():
		_seguir_congelado(delta)
		return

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

	_ajustar_velocidad(delta)
	move_and_slide()

func _empezar_aviso() -> void:
	_estado = Estado.ATACAR
	_tiempo_avisado = 0.0
	_animar(&"pig_Aviso")

func _esta_avisando() -> bool:
	return _estado == Estado.ATACAR and animacion.animation == &"pig_Aviso"

# Avanza el aviso. Devuelve true cuando ya toca hacer dano
func _termina_aviso() -> bool:
	var suena := tiempo_aviso - tiempo_aviso_sonido - UN_POCO
	var antes := _tiempo_avisado
	_tiempo_avisado += get_physics_process_delta_time()
	if antes < suena and _tiempo_avisado >= suena:
		_sonido_ataque().play()
	return _tiempo_avisado >= tiempo_aviso - UN_POCO

# Entra a pig_Attack directo en el cuadro en que ya hace dano
func _animar_ataque(cuadro: int) -> void:
	_animar(&"pig_Attack")
	animacion.frame = cuadro

# Con cual empieza cada cuadro, antes de que su estado la cambie
func _velocidad_inicial() -> Vector2:
	return Vector2.ZERO

# Lo ultimo antes de moverse
func _ajustar_velocidad(_delta: float) -> void:
	pass

func _seguir_congelado(delta: float) -> void:
	move_and_slide()
	_quitar_hielo(delta)

func _buscar_jugador() -> Node2D:
	for jugador: Node2D in get_tree().get_nodes_in_group("personajes"):
		if not jugador._muerto and _ve_a(jugador):
			return jugador
	return null

func _ve_a(_jugador_cerca: Node2D) -> bool:
	return false

func _centro(jugador: Node2D) -> Vector2:
	return _rectangulo(jugador.get_node("CollisionShape2D")).get_center()

# No hay nada solido entre los dos puntos
func _despejado(desde: Vector2, hasta: Vector2) -> bool:
	var rayo := PhysicsRayQueryParameters2D.create(desde, hasta, 1, [get_rid()])
	rayo.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(rayo).is_empty()

func _buscar_contenedor() -> ContenedorMonedas:
	return null

func _dejar_tumba() -> void:
	pass
