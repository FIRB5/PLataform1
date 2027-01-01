extends Node2D

# La pluma de fenix que se compra en la tienda. Si el mago la lleva, al morir revive en vez de reiniciar el nivel:
# - Revive donde murio. Si ahi lo mataria otra vez (picos, un bloque encima), en el ultimo piso seguro que piso
# - Conserva sus monedas y su fuego, y no cuenta como muerte. La pluma se gasta
# - Las aliadas que murieron en este intento reviven con el, tal como empezaron el nivel
# - Una explosion de fuego quema a los enemigos cercanos. Mientras dura, y un poco mas, nada les hace dano a el ni a ellas
# Mantener la tecla de reiniciar no la usa

@export var tiempo_inmune: float = 2.2 # Segundos sin recibir dano despues de revivir, el y sus aliadas

const EXPLOSION = preload("res://escenas/Pluma_Fenix/explosion_fenix.tscn")
const BLOQUE_TRAMPA = preload("res://escenas/Trampa/trampa.gd")
const PARED_MOVIL = preload("res://escenas/Trampa/pared.gd")
const CAPA_SOLIDO = 1
const CAPA_DANO = 1 << 1
const CAPA_PLATAFORMA = 1 << 5
const ALTO_PIES = 7.0 # Del centro del mago al piso
const CUERPO = Vector2(11, 13) # Un poco menos que lo que mide, para que rozar el piso no cuente
const LEJOS_DE_PICOS = 6.0 # Pixeles libres a cada lado
const CAIDA_MAXIMA = 96.0 # Si murio en el aire, hasta donde busca el piso
const ANCHO_TRAMPA = 16.0 # Medio bloque, medio mago y un margen
const ENTRE_PISOS = 8.0
const PISOS = 60 # Cuantos recuerda
const TIEMPO_CAER = 0.45 # Lo que tarda en bajar hasta el mago
const ALTURA = 46.0

var _pisos: Array[Vector2] = [] # Por donde ha pasado
var _caidas: Array[Dictionary] = [] # Las aliadas que murieron en este intento
var _inicio: Vector2

@onready var mago: CharacterBody2D = get_parent()
@onready var dibujo: Sprite2D = $Dibujo

func _ready() -> void:
	add_to_group("plumas_fenix")
	dibujo.hide()
	_inicio = mago.global_position

func _physics_process(_delta: float) -> void:
	if mago._muerto or mago.escoba or not mago.is_on_floor():
		return
	var lugar := mago.global_position
	if _pisos and _pisos[-1].distance_to(lugar) < ENTRE_PISOS:
		return
	_pisos.append(lugar)
	if _pisos.size() > PISOS:
		_pisos.pop_front()

func la_lleva() -> bool:
	return ControladorGlobal.tiene(&"pluma")

# Baja flotando hasta el, mientras sigue muerto
func caer() -> void:
	dibujo.show()
	var paso := create_tween()
	paso.tween_method(_flotar, 0.0, 1.0, TIEMPO_CAER)

func _flotar(avance: float) -> void:
	dibujo.position = Vector2(sin(avance * TAU) * 4.0, -ALTURA * (1.0 - avance))
	dibujo.modulate.a = minf(avance * 4.0, 1.0)

func revivir() -> void:
	dibujo.hide()
	ControladorGlobal.gastar(&"pluma")
	var lugar := _lugar()
	_soltar_bloques()
	mago.renacer(lugar, tiempo_inmune)

	var nivel := mago.get_parent()
	var explosion := EXPLOSION.instantiate()
	explosion.mago = mago
	nivel.add_child(explosion)
	# Detras del mago, pero delante del fondo
	nivel.move_child(explosion, mago.get_index())

	for aliada in get_tree().get_nodes_in_group("aliadas"):
		if aliada._muerto:
			aliada.hide() # La que revive es otra
		else:
			aliada.hacer_inmune(tiempo_inmune)
	_revivir_aliadas(nivel)

# --- Las aliadas ---

# La llaman ellas al morir. En "inicio" va como empezaron el nivel, y en "con_el" si ya estaban con el mago
func anotar_caida(inicio: Dictionary, con_el: bool) -> void:
	if inicio.escena:
		_caidas.append({"inicio": inicio, "con_el": con_el})

func _revivir_aliadas(nivel: Node) -> void:
	for caida in _caidas:
		var aliada: Node2D = load(caida.inicio.escena).instantiate()
		for ajuste in caida.inicio.ajustes:
			aliada.set(ajuste, caida.inicio.ajustes[ajuste])
		nivel.add_child(aliada)
		aliada.revivir(caida.inicio, mago if caida.con_el else null)
		aliada.hacer_inmune(tiempo_inmune)
	_caidas.clear()

# --- Donde revive ---

func _lugar() -> Vector2:
	var lugares: Array[Vector2] = [_sobre_el_piso(mago.global_position)]
	for i in range(_pisos.size() - 1, -1, -1):
		lugares.append(_pisos[i])
	lugares = lugares.filter(func(lugar): return lugar != Vector2.INF and _seguro(lugar))
	# Mejor donde no le caiga una trampa
	for lugar in lugares:
		if not _le_cae_una_trampa(lugar):
			return lugar
	return lugares[0] if lugares else _inicio

# Si murio en el aire, el piso que tenia debajo
func _sobre_el_piso(lugar: Vector2) -> Vector2:
	var choque := _rayo(lugar, lugar + Vector2(0, CAIDA_MAXIMA), CAPA_SOLIDO | CAPA_PLATAFORMA)
	return Vector2(lugar.x, choque.position.y - ALTO_PIES) if choque else Vector2.INF

func _seguro(lugar: Vector2) -> bool:
	var cuerpo := Rect2(lugar - CUERPO / 2.0 - Vector2(0, 0.5), CUERPO)
	# Arriba tambien, por si tiene un bloque apoyado en la cabeza
	if _hay(cuerpo, CAPA_SOLIDO) or _hay(cuerpo.grow_individual(LEJOS_DE_PICOS, 4, LEJOS_DE_PICOS, 2), CAPA_DANO):
		return false
	# Con piso, y que no sea un bloque que se cae ni una pared que se mueve
	var piso := _rayo(lugar, lugar + Vector2(0, ALTO_PIES + 5.0), CAPA_SOLIDO | CAPA_PLATAFORMA)
	return not piso.is_empty() and not piso.collider is BLOQUE_TRAMPA and not piso.collider is PARED_MOVIL

# Si tiene un bloque apoyado en la cabeza, se lo llevaria arrastrando a donde revive
func _soltar_bloques() -> void:
	for trampa: RigidBody2D in mago.get_parent().find_children("*", "RigidBody2D", true, false):
		if trampa is BLOQUE_TRAMPA and trampa.global_position.distance_to(mago.global_position) < ANCHO_TRAMPA * 2.0:
			trampa.atravesar(mago)

# Un bloque que cuelga arriba o ya viene cayendo, o una pared que ya se lanzo hacia el
func _le_cae_una_trampa(lugar: Vector2) -> bool:
	for trampa: RigidBody2D in mago.get_parent().find_children("*", "RigidBody2D", true, false):
		var hacia := Vector2.DOWN
		if trampa is PARED_MOVIL:
			if not trampa.activada and not trampa._regresando:
				continue
			hacia = trampa.direccion if trampa.activada else -trampa.direccion
		elif not trampa is BLOQUE_TRAMPA or trampa._tomo_velocidad and not trampa._cayendo:
			continue # El que ya cayo no se vuelve a mover
		var falta := lugar - trampa.global_position
		if falta.dot(hacia) > -ANCHO_TRAMPA and absf(falta.dot(hacia.orthogonal())) < ANCHO_TRAMPA and not _rayo(trampa.global_position, lugar, CAPA_SOLIDO):
			return true
	return false

# Los enemigos y sus tajos no cuentan: se mueven, y al revivir no le hacen dano
func _hay(caja: Rect2, capas: int) -> bool:
	var forma := RectangleShape2D.new()
	forma.size = caja.size
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma
	consulta.transform = Transform2D(0.0, caja.get_center())
	consulta.collision_mask = capas
	consulta.collide_with_areas = true
	return get_world_2d().direct_space_state.intersect_shape(consulta).any(func(choque):
		return not choque.collider is CharacterBody2D and not choque.collider.get_parent() is CharacterBody2D)

func _rayo(desde: Vector2, hasta: Vector2, capas: int) -> Dictionary:
	var ignorar: Array[RID] = []
	while true:
		var choque := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(desde, hasta, capas, ignorar))
		if not choque or not choque.collider is CharacterBody2D or ignorar.has(choque.rid):
			return choque
		ignorar.append(choque.rid)
	return {}
