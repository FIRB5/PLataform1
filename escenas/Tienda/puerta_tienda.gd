extends Node2D

# La puerta de la tienda. La escena principal la agrega al nivel cuando toca que salga.
# Empieza escondida y anota por donde pasa el mago. A los pocos segundos aparece en un piso por el que ya camino y
# al que puede regresar: nunca sobre picos, junto a la orilla, debajo de un bloque trampa ni encima de alguien.
# Se entra a pie, con flecha arriba. Al salir de la tienda se hunde en el piso.
# Si una princesa acompana al mago, entra con el.

signal entraron

enum Estado { ESCONDIDA, APARECIENDO, LISTA, USADA }

@export var espera_minima: float = 3.0 # Segundos que tarda en salir, como minimo
@export var espera_maxima: float = 15.0
@export var lejos_de_la_orilla: float = 32.0 # Pixeles entre la puerta y las paredes de los lados del nivel

const MEDIDA = Vector2(24, 32)
const CAPA_SOLIDO = 1
const CAPA_DANO = 1 << 1
const CAPA_RECOLECTABLE = 1 << 3
const CAPA_PLATAFORMA = 1 << 5
const LEJOS_DE_PICOS = 8.0 # Pixeles libres de picos a cada lado de la puerta
const LEJOS_DE_ENEMIGOS = 40.0
const ESCALON = 5.0 # Lo que el mago sube caminando
const CUERPO_MAGO = Vector2(10, 13) # Un poco menos que lo que mide, para que rozar el piso no cuente
const CADA_CUANTO = 0.25 # Segundos entre un intento y otro de encontrar lugar
const PRUEBAS = 12 # Lugares que revisa en cada intento
const PUNTOS_CAMINO = 3600 # Recuerda el ultimo minuto
const CERCA = 11.0 # Pixeles a los que se puede entrar
const TIEMPO_ENTRAR = 0.35
const LEJOS_PARA_CAMINAR = 64.0

var mago: Node2D
var princesa: Node2D # La que entro con el, si habia
var _estado: Estado = Estado.ESCONDIDA
var _falta: float
var _camino: Array[Vector2] = [] # Por donde paso el mago
var _pisos: Array[bool] = [] # Si en ese punto estaba parado
var _interior: Vector2 # Donde terminan la pared izquierda y la derecha del nivel

@onready var dibujo: AnimatedSprite2D = $Dibujo
@onready var resplandor: Sprite2D = $Resplandor
@onready var tecla: Control = $Tecla
@onready var sonido: AudioStreamPlayer2D = $Sonido

func _ready() -> void:
	add_to_group("puertas_tienda")
	hide()
	_falta = randf_range(espera_minima, espera_maxima)
	_interior = _medir_interior()
	dibujo.animation_finished.connect(_al_terminar)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(mago) or mago._muerto:
		tecla.hide()
		return
	match _estado:
		Estado.ESCONDIDA:
			_anotar()
			_falta -= delta
			if _falta <= 0.0:
				_falta = CADA_CUANTO
				_buscar_lugar()
		Estado.LISTA:
			tecla.visible = _enfrente()
			if tecla.visible and Input.is_action_just_pressed("ui_up"):
				_estado = Estado.USADA
				tecla.hide()
				princesa = _buscar_princesa()
				entraron.emit()

# --- Donde sale ---

# Volando llega a lugares a los que a pie no podria, asi que lo de antes ya no cuenta
func _anotar() -> void:
	if mago.escoba:
		_camino.clear()
		_pisos.clear()
		return
	_camino.append(mago.global_position)
	_pisos.append(mago.is_on_floor())
	if _camino.size() > PUNTOS_CAMINO:
		_camino.pop_front()
		_pisos.pop_front()

# Recorre el camino del mago hacia atras. Se detiene donde ya no podria regresar: porque despues bajo de ahi, o
# porque algo tapo el paso. De los pisos que quedan elige uno al azar en el que quepa
func _buscar_lugar() -> void:
	var lugares: Array[Vector2] = []
	var mas_bajo := -INF
	for i in range(_camino.size() - 1, -1, -1):
		var punto := _camino[i]
		if i % 2 == 0 and _tapado(punto):
			break
		if not _pisos[i]:
			continue
		if punto.y < mas_bajo - ESCALON:
			break
		mas_bajo = maxf(mas_bajo, punto.y)
		if lugares.is_empty() or lugares[-1].distance_to(punto) >= 6.0:
			lugares.append(punto)

	lugares.shuffle()
	for lugar in lugares.slice(0, PRUEBAS):
		var pie := _piso(lugar)
		if pie != Vector2.INF and cabe(pie):
			_aparecer(pie)
			return

func _tapado(punto: Vector2) -> bool:
	return _hay(Rect2(punto + Vector2(0, -0.5) - CUERPO_MAGO / 2.0, CUERPO_MAGO), CAPA_SOLIDO | CAPA_PLATAFORMA)

# El piso debajo de ese punto. Tiene que ser del nivel, parejo y tan ancho como la puerta: no un bloque que se
# rompe, se cae o se mueve
func _piso(punto: Vector2) -> Vector2:
	var alto := INF
	for lado: float in [-MEDIDA.x / 2.0, -4.0, 4.0, MEDIDA.x / 2.0]:
		var desde := Vector2(roundf(punto.x) + lado, punto.y)
		var choque := _rayo(desde, desde + Vector2.DOWN * 14.0)
		if not choque or not choque.collider is TileMapLayer:
			return Vector2.INF
		if alto != INF and absf(choque.position.y - alto) > 0.5:
			return Vector2.INF
		alto = choque.position.y
	return Vector2(roundf(punto.x), roundf(alto))

func cabe(pie: Vector2) -> bool:
	var caja := Rect2(pie - Vector2(MEDIDA.x / 2.0, MEDIDA.y), MEDIDA)
	if caja.position.x < _interior.x + lejos_de_la_orilla or caja.end.x > _interior.y - lejos_de_la_orilla:
		return false
	# Un pixel arriba del piso, para que el piso mismo no estorbe
	if _hay(Rect2(caja.position, caja.size - Vector2(0, 1)), CAPA_SOLIDO | CAPA_PLATAFORMA | CAPA_RECOLECTABLE):
		return false
	if _hay(caja.grow_individual(LEJOS_DE_PICOS, 0, LEJOS_DE_PICOS, 0), CAPA_DANO):
		return false
	return not _hay_alguien(caja.get_center()) and not _le_caeria_algo(caja) and not _tapa_antorcha(caja)

# Los puercos y las aliadas no cuentan: se mueven
func _hay(caja: Rect2, capas: int) -> bool:
	return _choques(caja, capas).any(func(choque): return not choque.collider is CharacterBody2D)

func _hay_alguien(centro: Vector2) -> bool:
	var alrededor := Vector2(LEJOS_DE_ENEMIGOS, LEJOS_DE_ENEMIGOS)
	return _choques(Rect2(centro - alrededor, alrededor * 2.0), CAPA_SOLIDO | CAPA_DANO).any(func(choque):
		return choque.collider is CharacterBody2D or choque.collider.get_parent() is CharacterBody2D)

func _choques(caja: Rect2, capas: int) -> Array[Dictionary]:
	var forma := RectangleShape2D.new()
	forma.size = caja.size
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma
	consulta.transform = Transform2D(0.0, caja.get_center())
	consulta.collision_mask = capas
	consulta.collide_with_areas = true
	return get_world_2d().direct_space_state.intersect_shape(consulta)

# Lo primero solido entre dos puntos, sin contar a los personajes ni al que se pide ignorar
func _rayo(desde: Vector2, hasta: Vector2, ignorar_a: CollisionObject2D = null) -> Dictionary:
	var ignorar: Array[RID] = []
	if ignorar_a:
		ignorar.append(ignorar_a.get_rid())
	while true:
		var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, CAPA_SOLIDO | CAPA_PLATAFORMA, ignorar)
		var choque := get_world_2d().direct_space_state.intersect_ray(consulta)
		if not choque or not choque.collider is CharacterBody2D or ignorar.has(choque.rid):
			return choque
		ignorar.append(choque.rid)
	return {}

# Los bloques trampa que le caerian encima, las plataformas que pasan por ahi, y las paredes moviles que se
# dispararian contra quien este en la puerta o que terminarian ahi
func _le_caeria_algo(caja: Rect2) -> bool:
	for cuerpo: RigidBody2D in get_parent().find_children("*", "RigidBody2D", true, false):
		var lugar := cuerpo.global_position
		if "_origen" in cuerpo:
			var paso := Rect2(cuerpo._origen, Vector2.ZERO).expand(cuerpo._destino)
			paso.position += lugar - cuerpo.position
			if paso.grow(10.0).intersects(caja):
				return true
		elif "direccion" in cuerpo:
			if not cuerpo.activada:
				var mira: Vector2 = cuerpo.raycast.target_position.rotated(cuerpo.global_rotation)
				var pared := _rayo(lugar, lugar + mira, cuerpo)
				var hasta: Vector2 = pared.position if pared else lugar + mira
				if Rect2(lugar, Vector2.ZERO).expand(hasta).grow(10.0).intersects(caja):
					return true
			# Vuela derecho hasta chocar con algo
			var choque := _rayo(lugar, lugar + cuerpo.direccion * 1000.0, cuerpo)
			if choque and Rect2(choque.position - cuerpo.direccion * 8.0, Vector2.ZERO).grow(10.0).intersects(caja):
				return true
		elif lugar.y < caja.position.y and absf(lugar.x - caja.get_center().x) < caja.size.x / 2.0 + 16.0:
			# Cae cuando el mago le pasa por debajo, si lo alcanza a ver, o cuando lo pisa
			var ve: Vector2 = cuerpo.raycast.target_position
			var lo_ve := ve.y < 0.0 or lugar.y + ve.y > caja.end.y - 20.0
			if lo_ve and not _rayo(lugar, Vector2(lugar.x, caja.position.y), cuerpo):
				return true
	return false

func _tapa_antorcha(caja: Rect2) -> bool:
	for nodo: Node2D in get_parent().find_children("*", "Node2D", true, false):
		if "encendida" in nodo and Rect2(nodo.global_position - Vector2(8, 40), Vector2(16, 40)).intersects(caja):
			return true
	return false

# Las paredes de los lados son las columnas llenas de los Bordes
func _medir_interior() -> Vector2:
	var bordes := get_parent().get_node_or_null("Bordes") as TileMapLayer
	if not bordes:
		return Vector2(-INF, INF)
	var zona := bordes.get_used_rect()
	var izquierda := zona.position.x
	var derecha := zona.end.x - 1
	while izquierda < derecha and _columna_llena(bordes, izquierda):
		izquierda += 1
	while derecha > izquierda and _columna_llena(bordes, derecha):
		derecha -= 1
	var medio := bordes.tile_set.tile_size.x / 2.0
	return Vector2(bordes.to_global(bordes.map_to_local(Vector2i(izquierda, 0))).x - medio, bordes.to_global(bordes.map_to_local(Vector2i(derecha, 0))).x + medio)

func _columna_llena(bordes: TileMapLayer, columna: int) -> bool:
	var zona := bordes.get_used_rect()
	for fila in range(zona.position.y, zona.end.y):
		if bordes.get_cell_source_id(Vector2i(columna, fila)) < 0:
			return false
	return true

# --- Entrar y salir ---

# Ya salio, o todavia va a salir
func sigue_ahi() -> bool:
	return _estado != Estado.USADA

func _buscar_princesa() -> Node2D:
	for otra: Node2D in get_tree().get_nodes_in_group("princesas"):
		if otra.acompana_a(mago):
			return otra
	return null

func _aparecer(pie: Vector2) -> void:
	global_position = pie
	_estado = Estado.APARECIENDO
	_camino.clear()
	_pisos.clear()
	show()
	dibujo.play(&"aparece")
	sonido.play()

func _al_terminar() -> void:
	if _estado == Estado.APARECIENDO:
		_estado = Estado.LISTA
		dibujo.play(&"brillo")
	elif dibujo.animation == &"aparece":
		queue_free() # Ya se hundio

func _enfrente() -> bool:
	var pies: Vector2 = mago.global_position + Vector2(0, 7)
	return mago.is_on_floor() and not mago.escoba and absf(pies.x - global_position.x) <= CERCA and absf(pies.y - global_position.y) <= ESCALON

# Se abre y el mago se pierde en la luz, y la princesa detras de el. El nivel ya esta en pausa, asi que nada los
# puede tocar. Ella ya no regresa
func tragar() -> void:
	dibujo.process_mode = Node.PROCESS_MODE_ALWAYS
	sonido.process_mode = Node.PROCESS_MODE_ALWAYS
	dibujo.play(&"abre")
	sonido.play()
	var paso := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_meter(mago, paso, 0.0)
	if princesa:
		princesa.entrar_a_la_tienda()
		_meter(princesa, paso, TIEMPO_ENTRAR / 2.0)
	await paso.finished
	if princesa:
		princesa.queue_free()

func _meter(quien: Node2D, paso: Tween, espera: float) -> void:
	# Si venia muy atras, se desvanece donde esta
	if quien.global_position.distance_to(global_position) <= LEJOS_PARA_CAMINAR:
		paso.tween_property(quien, "global_position", Vector2(global_position.x, quien.global_position.y), TIEMPO_ENTRAR / 2.0).set_delay(espera)
	paso.tween_property(quien.animacion, "scale", Vector2(0.75, 0.75), TIEMPO_ENTRAR).set_delay(espera)
	paso.tween_property(quien.animacion, "modulate:a", 0.0, TIEMPO_ENTRAR).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(espera)

# De vuelta en el mismo lugar. La puerta se cierra y se hunde cuando el nivel vuelve a moverse
func devolver() -> void:
	mago.animacion.scale = Vector2.ONE
	mago.animacion.modulate.a = 1.0
	dibujo.process_mode = Node.PROCESS_MODE_INHERIT
	sonido.process_mode = Node.PROCESS_MODE_INHERIT
	resplandor.hide()
	dibujo.play_backwards(&"aparece")
	sonido.play()
