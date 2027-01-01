extends Node2D

# El fondo del menu: los personajes actuan una partida en tres escenas, que se repiten.
# Son solo sus dibujos: no hay choques ni sonidos, y no tocan las teclas ni la partida guardada.
# Los dibujos salen de las escenas del juego, asi que si cambias uno alla, aqui tambien cambia.

signal _cuadro(delta: float) # Todo se mueve con esta senal: si el nodo se detiene, la partida tambien

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")
const ESCOBA = preload("res://NPCs/Aliadas/bruja_escoba.gd")
const MAGO = preload("res://escenas/Persoonaje/Sprite_frames_personsaje.tres")
const MONTADA = preload("res://NPCs/Aliadas/Dibujos/montada_fuego.tres")
const BRUJA = preload("res://NPCs/Aliadas/Dibujos/bruja_fuego.tres")
const PRINCESA = preload("res://NPCs/Aliadas/Dibujos/princesa.tres")
const BOLA = preload("res://escenas/Proyectil/bola_fuego.tscn")
const PUERCO = preload("res://NPCs/green_Pig/green_pig.tscn")
const MURCIELAGO = preload("res://NPCs/vampire_Bat/vampire_bat.tscn")
const JABALI = preload("res://NPCs/wild_Boar/wild_boar.tscn")
const MONEDA = preload("res://sprites/Menu/moneda.png")

const ANCHO = 384.0
const SUELO = 184.0
const FUERA = 45.0 # Pixeles afuera de la pantalla donde entran y salen
const GRAVEDAD = 980.0
const VELOCIDAD_BOLA = 260.0
const TIEMPO_VUELTA = 0.4 # Lo que dura esquivar

var _cuadros: Dictionary[PackedScene, SpriteFrames] = {}
var _reloj: float = 0.0

func _ready() -> void:
	for escena: PackedScene in [BOLA, PUERCO, MURCIELAGO, JABALI]:
		var original := escena.instantiate()
		_cuadros[escena] = original.get_node("AnimatedSprite2D").sprite_frames
		original.free()
	_actuar()

func _process(delta: float) -> void:
	_reloj += delta
	_cuadro.emit(delta)
	for llama in get_tree().get_nodes_in_group("llamas_del_menu"):
		_mover_llama(llama)

func _actuar() -> void:
	while true:
		for escena: Callable in [_cazar_al_puerco, _volar_en_escoba, _saltar_al_jabali]:
			await escena.call()
			await _esperar(0.8)
			for quien in get_children():
				quien.queue_free()

# --- Las escenas ---

# El mago le dispara dos veces a un puerco y se lleva la moneda que suelta
func _cazar_al_puerco() -> void:
	var puerco := _poner(_cuadros[PUERCO], &"pig_Run", ANCHO + FUERA, -1)
	var mago := _poner_mago(-FUERA)
	_caminar(puerco, 316.0, 45.0, &"pig_Run", &"pig_Idle")
	await _caminar(mago, 64.0, 90.0, &"run", &"idle")
	await _esperar(1.0)

	await _disparar(mago, puerco)
	await _animar(puerco, &"pig_Hit")
	_caminar(puerco, 278.0, 70.0, &"pig_Run", &"pig_Idle")
	await _esperar(0.45)
	await _disparar(mago, puerco)
	await _animar(puerco, &"pig_Dead")

	var moneda := Sprite2D.new()
	moneda.texture = MONEDA
	moneda.position = puerco.position
	add_child(moneda)
	_desvanecer(puerco)
	await _botar(moneda, Vector2(312.0, SUELO - 13.0))
	await _caminar(mago, 268.0, 130.0, &"run", &"run")
	_caminar(mago, ANCHO + FUERA, 130.0, &"jump", &"idle")
	_brincar(mago, 26.0, &"jump", &"jump", &"run")
	while mago.position.x < moneda.position.x:
		await _cuadro
	moneda.queue_free()
	while mago.position.x < ANCHO + FUERA:
		await _cuadro

# Vuela con la bruja, esquiva la picada de un murcielago y le dispara hacia atras
func _volar_en_escoba() -> void:
	var escoba := _poner(MONTADA, &"gorro_vuelo", -FUERA, 1)
	escoba.position.y = 128.0
	_poner_llama(escoba)
	var murcielago := _poner(_cuadros[MURCIELAGO], &"pig_Run", ANCHO + FUERA, -1)
	murcielago.position.y = 90.0
	_volar(murcielago, Vector2(320.0, 116.0), 60.0, 7.0)
	await _volar(escoba, Vector2(56.0, 116.0), 80.0, 3.0)
	await _esperar(0.7)

	await _disparar_volando(escoba, murcielago, &"gorro", ESCOBA.Pose.GORRO, 1)
	await _animar(murcielago, &"pig_Hit")
	murcielago.play(&"pig_Aviso")
	await _esperar(0.5)
	murcielago.play(&"pig_Picada")
	_volar(murcielago, Vector2(22.0, 132.0), 300.0, 0.0)
	while murcielago.position.x > 132.0:
		await _cuadro
	await _esquivar(escoba, Vector2(108.0, 86.0))

	escoba.play(&"espalda_vuelo")
	await _esperar(0.25)
	murcielago.play(&"pig_Run")
	murcielago.flip_h = true
	await _volar(murcielago, Vector2(26.0, 80.0), 90.0, 0.0)
	await _disparar_volando(escoba, murcielago, &"espalda", ESCOBA.Pose.ESPALDA, -1)
	_volar(escoba, Vector2(ANCHO + FUERA, 74.0), 110.0, 5.0)
	murcielago.play(&"pig_Cae")
	await _caer(murcielago)
	await _animar(murcielago, &"pig_Dead")
	await _desvanecer(murcielago)
	while escoba.position.x < ANCHO + FUERA:
		await _cuadro

# Un jabali los embiste de ida y de vuelta, y los tres le saltan por encima
func _saltar_al_jabali() -> void:
	var grupo: Array[AnimatedSprite2D] = [_poner_mago(-FUERA), _poner(BRUJA, &"caminar", -FUERA - 18.0, 1), _poner(PRINCESA, &"caminar", -FUERA - 36.0, 1)]
	for i in range(1, 3):
		_caminar(grupo[i], 98.0 - 20.0 * i, 75.0, &"caminar", &"idle")
	await _caminar(grupo[0], 98.0, 75.0, &"run", &"idle")

	var jabali := _poner(_cuadros[JABALI], &"pig_Run", ANCHO + FUERA, -1)
	await _caminar(jabali, 322.0, 70.0, &"pig_Run", &"pig_Prepara")
	await _embestir(jabali, -FUERA, grupo)
	for quien in grupo:
		quien.flip_h = false
	await _esperar(0.9)
	await _embestir(jabali, ANCHO + FUERA, grupo)
	await _esperar(0.5)

	for quien in grupo:
		quien.flip_h = true
	await _animar(grupo[2], &"magia")
	for i in range(1, 3):
		_caminar(grupo[i], ANCHO + FUERA, 95.0, &"caminar", &"idle")
	await _caminar(grupo[0], ANCHO + FUERA, 95.0, &"run", &"idle")
	await _esperar(0.5)

func _embestir(jabali: AnimatedSprite2D, hasta: float, grupo: Array[AnimatedSprite2D]) -> void:
	const VELOCIDAD = 250.0
	jabali.flip_h = hasta > jabali.position.x
	jabali.play(&"pig_Prepara")
	await _esperar(0.7)
	for quien in grupo:
		var es_mago := quien.sprite_frames == MAGO
		_saltar_cuando_pase(quien, jabali, VELOCIDAD, &"jump" if es_mago else &"salto", &"jump" if es_mago else &"caida")
	await _caminar(jabali, hasta, VELOCIDAD, &"pig_Attack", &"pig_Run")

# Salta justo para que el jabali le pase por abajo cuando esta en lo mas alto
func _saltar_cuando_pase(quien: AnimatedSprite2D, jabali: AnimatedSprite2D, velocidad: float, sube: StringName, baja: StringName) -> void:
	const ALTO = 62.0
	var antes := velocidad * sqrt(2.0 * ALTO / GRAVEDAD)
	while absf(jabali.position.x - quien.position.x) > antes:
		await _cuadro
	await _brincar(quien, ALTO, sube, baja, &"idle")

# --- Lo que saben hacer ---

func _poner(cuadros: SpriteFrames, animacion: StringName, x: float, mira: int) -> AnimatedSprite2D:
	var quien := AnimatedSprite2D.new()
	quien.sprite_frames = cuadros
	quien.flip_h = mira > 0 # Todos los dibujos miran a la izquierda
	quien.play(animacion)
	quien.position = Vector2(x, SUELO - cuadros.get_frame_texture(animacion, 0).get_height() / 2.0)
	add_child(quien)
	return quien

func _poner_mago(x: float) -> AnimatedSprite2D:
	var mago := _poner(MAGO, &"run", x, 1)
	_poner_llama(mago)
	return mago

func _poner_llama(quien: AnimatedSprite2D) -> void:
	var llama := Sprite2D.new()
	llama.texture = FUEGO_MAGO.LLAMAS[FUEGO_MAGO.Tipo.ROJO]
	llama.hframes = 6
	llama.vframes = 4
	llama.add_to_group("llamas_del_menu")
	quien.add_child(llama)
	_mover_llama(llama)

# En la punta del baston. Al disparar ya esta dibujada, asi que se esconde
func _mover_llama(llama: Sprite2D) -> void:
	var quien: AnimatedSprite2D = llama.get_parent()
	var punta := Vector2.INF
	if quien.sprite_frames == MONTADA:
		var pose := [&"espalda_vuelo", &"gorro_vuelo", &"colgado_vuelo"].find(quien.animation)
		if pose >= 0:
			punta = ESCOBA.PUNTAS[pose][quien.frame] - ESCOBA.CENTRO_DIBUJO
	elif quien.animation != &"attack" or quien.frame != FUEGO_MAGO.CUADRO_EN_LLAMAS:
		punta = FUEGO_MAGO.PUNTAS[quien.animation][quien.frame]
	llama.visible = punta != Vector2.INF
	if llama.visible:
		llama.position = Vector2(-punta.x if quien.flip_h else punta.x, punta.y - 5.5)
		llama.frame = int(_reloj * 10.0) % llama.hframes

func _esperar(segundos: float) -> void:
	while segundos > 0.0:
		segundos -= await _cuadro

func _animar(quien: AnimatedSprite2D, animacion: StringName) -> void:
	quien.play(animacion)
	await quien.animation_finished

func _caminar(quien: AnimatedSprite2D, x: float, velocidad: float, anda: StringName, quieto: StringName) -> void:
	quien.flip_h = x > quien.position.x
	quien.play(anda)
	while quien.position.x != x:
		quien.position.x = move_toward(quien.position.x, x, velocidad * await _cuadro)
	quien.play(quieto)

func _brincar(quien: AnimatedSprite2D, alto: float, sube: StringName, baja: StringName, luego: StringName) -> void:
	var piso := quien.position.y
	var velocidad := -sqrt(2.0 * GRAVEDAD * alto)
	quien.play(sube)
	while velocidad < 0.0 or quien.position.y < piso:
		var delta: float = await _cuadro
		velocidad += GRAVEDAD * delta
		quien.position.y += velocidad * delta
		if velocidad > 0.0 and quien.animation != baja:
			quien.play(baja)
	quien.position.y = piso
	quien.play(luego)

func _volar(quien: AnimatedSprite2D, hasta: Vector2, velocidad: float, ola: float) -> void:
	var lugar := quien.position
	while lugar != hasta:
		lugar = lugar.move_toward(hasta, velocidad * await _cuadro)
		quien.position = lugar + Vector2(0.0, sin(_reloj * 5.0) * ola * minf(lugar.distance_to(hasta) / 20.0, 1.0))

func _caer(quien: AnimatedSprite2D) -> void:
	var piso := SUELO - 12.0
	var velocidad := 0.0
	while quien.position.y < piso:
		var delta: float = await _cuadro
		velocidad += GRAVEDAD * delta
		quien.position.y = minf(quien.position.y + velocidad * delta, piso)

func _botar(cosa: Node2D, hasta: Vector2) -> void:
	var desde := cosa.position
	var avance := 0.0
	while avance < 1.0:
		avance = minf(avance + 2.0 * await _cuadro, 1.0)
		cosa.position = desde.lerp(hasta, avance) + Vector2.UP * 72.0 * avance * (1.0 - avance)

func _desvanecer(quien: Node2D) -> void:
	while quien.modulate.a > 0.0:
		quien.modulate.a -= 2.5 * await _cuadro

# La vuelta alrededor del palo, dejando siluetas
func _esquivar(escoba: AnimatedSprite2D, hasta: Vector2) -> void:
	var desde := escoba.position
	var tiempo := 0.0
	var estela := 0.0
	while tiempo < TIEMPO_VUELTA:
		var delta: float = await _cuadro
		tiempo = minf(tiempo + delta, TIEMPO_VUELTA)
		estela -= delta
		if estela <= 0.0:
			estela = 0.05
			_dejar_silueta(escoba)
		escoba.scale.y = cos(TAU * tiempo / TIEMPO_VUELTA)
		var eje: float = ESCOBA.EJE_PALO - ESCOBA.CENTRO_DIBUJO.y
		escoba.position = desde.lerp(hasta, tiempo / TIEMPO_VUELTA) + Vector2(0.0, eje * (1.0 - escoba.scale.y))

func _dejar_silueta(quien: AnimatedSprite2D) -> void:
	var silueta := Sprite2D.new()
	silueta.texture = quien.sprite_frames.get_frame_texture(quien.animation, quien.frame)
	silueta.flip_h = quien.flip_h
	silueta.scale = quien.scale
	silueta.position = quien.position
	silueta.modulate = Color(1.0, 0.55, 0.3, 0.45)
	add_child(silueta)
	move_child(silueta, 0)
	_desvanecer(silueta)

func _disparar(mago: AnimatedSprite2D, blanco: AnimatedSprite2D) -> void:
	mago.play(&"attack")
	await _esperar(1.0 / MAGO.get_animation_speed(&"attack"))
	mago.animation_finished.connect(mago.play.bind(&"idle"), CONNECT_ONE_SHOT)
	await _lanzar(mago.position + Vector2(7.0, -2.0), 1, blanco)

func _disparar_volando(escoba: AnimatedSprite2D, blanco: AnimatedSprite2D, nombre: String, pose: int, lado: int) -> void:
	escoba.play(nombre + "_ataque_rojo")
	await _esperar(1.0 / MONTADA.get_animation_speed(nombre + "_ataque_rojo"))
	escoba.animation_finished.connect(escoba.play.bind(nombre + "_vuelo"), CONNECT_ONE_SHOT)
	var boca: Vector2 = ESCOBA.BOLA[pose] - ESCOBA.CENTRO_DIBUJO
	await _lanzar(escoba.position + Vector2(-boca.x, boca.y), lado, blanco)

# Termina cuando le pega
func _lanzar(desde: Vector2, lado: int, blanco: AnimatedSprite2D) -> void:
	var bola := _poner(_cuadros[BOLA], &"vuelo", desde.x, lado)
	bola.position.y = desde.y
	while (blanco.position.x - bola.position.x) * lado > 8.0:
		bola.position.x += lado * VELOCIDAD_BOLA * await _cuadro
	bola.play(&"impacto")
	bola.animation_finished.connect(bola.queue_free)
