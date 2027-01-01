extends "res://NPCs/green_Pig/green_pig.gd"

# Se comporta igual que el puerco verde, pero cualquier golpe lo desarma: queda tirado unos segundos y se
# vuelve a levantar con la vida que le quedaba. Si ya no le queda vida, muere. Ademas puede:
# - Empezar tirado, hecho huesos: al pasar el mago se levanta y empieza su ruta. Asi lo revive el
#   puerco marron
# - Volverse a armar tambien despues de morir, si se activa "Se Rearma". Esos huesos se eliminan con
#   fuego rojo o con un bloque, porque si no nunca moriria
# En los demas casos, mientras esta tirado nada le hace dano: las bolas y los bloques lo atraviesan

@export var empieza_tirado: bool = false
@export var alcance_despertar: float = 48.0 # Pixeles a cada lado en los que el mago lo levanta
@export var se_rearma: bool = false
@export var tiempo_huesos: float = 4.0 # Segundos que pasa desarmado
@export var tiempo_aviso: float = 1.0 # De esos segundos, los ultimos en los que tiembla

const ALTURA_DESPERTAR = 40.0 # Pixeles hacia arriba y hacia abajo
const MARGEN_CERCANOS = 8.0

var _en_huesos: bool = false
var _espera_al_mago: bool = false
var _inmune: bool = false # Desde que esta tirado hasta que termina de levantarse
var _bloques: Array = [] # Los que le cayeron encima estando tirado. No choca con ellos hasta salir
var _ignorados: Array = [] # El mago y los enemigos con los que no choca mientras es huesos
var _tiempo_huesos: float = 0.0
var _vida_completa: int

@onready var zona_bolas: Area2D = $ZonaBolas
@onready var sonido_huesos: AudioStreamPlayer2D = $SonidoHuesos

func _ready() -> void:
	super()
	_vida_completa = vida
	if empieza_tirado:
		_empezar_tirado()

func _empezar_tirado() -> void:
	_estado = Estado.MUERTO
	_en_huesos = true
	_espera_al_mago = true
	_inmune = true
	collision_layer = 0
	_animar(&"pig_Dead")
	animacion.pause()
	animacion.frame = animacion.sprite_frames.get_frame_count(&"pig_Dead") - 1

# Hecho huesos no choca con el mago ni con otros enemigos, solo con el suelo y las paredes. Sin capa ya
# ninguno choca con el; aqui se evita que el choque con ellos
func _physics_process(delta: float) -> void:
	if _en_huesos:
		_ignorar_cercanos()
	else:
		_soltar_bloques()
	super(delta)

func _ignorar_cercanos() -> void:
	var caja := PhysicsShapeQueryParameters2D.new()
	caja.shape = RectangleShape2D.new()
	caja.shape.size = _rectangulo(cuerpo).size + Vector2.ONE * MARGEN_CERCANOS * 2.0
	caja.transform = Transform2D(0.0, cuerpo.global_position)
	caja.collision_mask = collision_mask
	caja.exclude = [get_rid()]
	for choque in get_world_2d().direct_space_state.intersect_shape(caja):
		if choque.collider is CharacterBody2D and not choque.collider in _ignorados:
			_ignorados.append(choque.collider)
			add_collision_exception_with(choque.collider)

# Al levantarse debajo de un bloque sale caminando de el. Ya afuera vuelve a ser solido como los demas
func _soltar_bloques() -> void:
	for bloque in _bloques.duplicate():
		if is_instance_valid(bloque):
			if _rectangulo(cuerpo).grow(1.0).intersects(_rectangulo(bloque.get_node("CollisionShape2D"))):
				continue
			remove_collision_exception_with(bloque)
		_bloques.erase(bloque)

func recibir_golpe(dano: int, _direccion_bola: int = 0) -> void:
	if _inmune:
		return
	if _en_huesos:
		_quemar()
		return
	if _estado == Estado.MUERTO:
		return
	vida -= dano
	if vida > 0:
		_desarmarse()
	else:
		_empezar_muerte()

# El hielo tambien lo desarma, asi que no queda congelado. A los huesos no les hace nada
func recibir_hielo(dano: int, _segundos: float, _direccion_bola: int = 0) -> void:
	if not _en_huesos:
		recibir_golpe(dano)

# Aunque estuviera atacando. Suelta la moneda y deja de ser solido, igual que al morir
func _desarmarse() -> void:
	super._empezar_muerte()
	sonido_huesos.play()
	_en_huesos = true
	_inmune = true
	_tiempo_huesos = tiempo_huesos

func _on_zona_aplaste_body_entered(peligro: Node2D) -> void:
	if _en_huesos and peligro.get_parent() is BLOQUE_TRAMPA:
		add_collision_exception_with(peligro.get_parent())
		if _inmune:
			_bloques.append(peligro.get_parent())
		else:
			_quemar()
	else:
		super(peligro)

func _empezar_muerte(bloque: Node2D = null) -> void:
	# Suelta la moneda y deja de ser solido, igual que al morir los demas
	super(bloque)
	sonido_huesos.play()
	if bloque or not se_rearma:
		return
	_en_huesos = true
	_tiempo_huesos = tiempo_huesos
	zona_bolas.set_deferred("monitoring", true)

func _morir() -> void:
	if not _en_huesos:
		super()
		return

	velocity.x = 0.0
	if animacion.animation == &"pig_Rearmar":
		if not animacion.is_playing() and not _alguien_encima():
			_levantarse()
		return

	if _espera_al_mago:
		if _mago_cerca():
			_espera_al_mago = false
			_armarse()
		return

	_tiempo_huesos -= get_physics_process_delta_time()
	if _tiempo_huesos <= 0.0:
		animacion.offset.x = 0.0
		_armarse()
	elif _tiempo_huesos <= tiempo_aviso:
		# Cambia de lado cada 3 cuadros
		animacion.offset.x = 1.0 if Engine.get_physics_frames() % 6 < 3 else 0.0

func _mago_cerca() -> bool:
	for mago: Node2D in _victimas():
		var distancia := (mago.global_position - cuerpo.global_position).abs()
		if distancia.x <= alcance_despertar and distancia.y <= ALTURA_DESPERTAR:
			return true
	return false

func _armarse() -> void:
	_animar(&"pig_Rearmar")
	sonido_huesos.play()

func _levantarse() -> void:
	_en_huesos = false
	_inmune = false
	if vida <= 0:
		vida = _vida_completa
	zona_bolas.set_deferred("monitoring", false)
	collision_layer = 1
	for otro in _ignorados:
		if is_instance_valid(otro):
			remove_collision_exception_with(otro)
	_ignorados.clear()
	_fallo = false
	_estado = Estado.CAMINAR

# Si se hiciera solido con alguien encima lo empujaria, asi que espera a que se quite
func _alguien_encima() -> bool:
	var caja := _rectangulo(cuerpo)
	for otro: Node in get_tree().get_nodes_in_group("personajes") + get_parent().get_children():
		# Con las aliadas nadie choca, asi que no estorban
		if otro != self and otro is CharacterBody2D and otro.collision_layer != 0 and not otro.is_in_group("aliadas"):
			var forma: CollisionShape2D = otro.get_node("CollisionShape2D")
			if caja.intersects(_rectangulo(forma)):
				return true
	return false

func _quemar() -> void:
	_en_huesos = false
	animacion.offset.x = 0.0
	zona_bolas.set_deferred("monitoring", false)
	_animar(&"pig_Quemado")

# Ya habia revivido: no vuelve otra vez
func _dejar_tumba() -> void:
	pass

func se_le_puede_pegar(con_hielo: bool) -> bool:
	return not _inmune and super(con_hielo)
