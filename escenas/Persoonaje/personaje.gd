extends CharacterBody2D

signal personaje_muerto

@export var animacion: Node
@export var area_2d: Area2D
@export var material_personaje_rojo: ShaderMaterial
@export var recarga: float = 1.0 # Segundos entre un disparo y el siguiente
@export var tiempo_reinicio: float = 3.0 # Segundos que hay que mantener la tecla para morir y reiniciar
@export var margen_orilla: float = 0.1 # Segundos que todavia puede saltar despues de salirse de la orilla (coyote time)
@export var margen_salto: float = 0.1 # Segundos que se guarda el salto si lo pide antes de tocar el piso (jump buffer)
@export var tiempo_inmune: float = 1.5 # Segundos sin recibir dano despues de que se rompe el escudo de la princesa
@export var aceleracion_hielo: float = 500.0 # Que tan rapido agarra velocidad o da la vuelta sobre hielo. Normal es de inmediato
@export var freno_hielo: float = 350.0 # Que tan rapido se detiene solo sobre hielo. Mientras mas bajo, mas resbala
@export var margen_lanzado: float = 0.15 # Segundos antes o despues de que lo lance un jabali en los que saltar duplica la altura

var _muerto: bool
var _atacando: bool = false
var _bola_lanzada: bool = false
var _tiempo_recarga: float = 0.0
var _tiempo_reinicio: float = 0.0
var _tiempo_orilla: float = 0.0
var _tiempo_salto: float = 0.0
var _altura_lanzado: float = 0.0 # Pixeles que lo lanzo un jabali. En 0 no esta lanzado
var _meta_lanzado: float = 0.0 # Hasta que altura del nivel llega
var _ventana_lanzado: float = 0.0 # Segundos que le quedan para duplicarlo
var _desde_salto: float = INF # Segundos desde que pidio saltar
var _reinicio_listo: bool = false # Falso hasta que suelta la tecla, para no morir otra vez al reaparecer
var _fuego_ataque: FUEGO_MAGO.Tipo # Con cual empezo el ataque, aunque cambie a la mitad
var _inmune: float = 0.0 # Segundos que le quedan sin recibir dano
var salto: bool = false # Si pidio saltar desde la ultima vez que piso. Solo asi se sube a una escoba
var _en_hielo: bool = false # Si lo ultimo que piso resbala. Saltando sigue con ese impulso
var _topado: bool = false # Si en el cuadro anterior ya estaba chocando con una reja o un bloque rompible
var escoba: Node2D # La bruja que lo lleva volando
var escudo: Node2D # El que le puso la princesa o el que compro

const SPEED = 200.0
const JUMP_VELOCITY = -300.0
# Desnivel que sube caminando, sin saltar. Los bloques al caer quedan unos pixeles mas arriba o mas abajo
const ESCALON = 5.0
# Color al que llega poco a poco mientras mantiene la tecla de reiniciar
const ROJO_REINICIO = Color(3.5, 0.15, 0.15)

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")
const ESCUDO = preload("res://NPCs/Aliadas/escudo.tscn")

# Lo que lanza cada fuego: primero el rojo y luego el azul
# Capa 7: el lomo de los murcielagos. Solo lo pisa a pie
const CAPA_LOMO = 7

const BOLAS = [
	preload("res://escenas/Proyectil/bola_fuego.tscn"),
	preload("res://escenas/Proyectil/bola_azul.tscn"),
]
const ANIMACIONES_ATAQUE = [&"attack", &"attack_azul"]

# Cuadro de "attack" en el que el baston apunta al frente (el primero es el 0)
const CUADRO_DISPARO = 1
# Distancia del centro del mago a la punta del baston en ese cuadro
const PUNTA_BASTON = Vector2(7, -2)

@onready var fuego: Node2D = $Fuego
@onready var pluma: Node2D = $PlumaFenix
# Con la que choca y con la que recibe golpes
@onready var _formas: Array[CollisionShape2D] = [$CollisionShape2D, $Area2D/CollisionShape2D]
@onready var _cuerpos: Array[Shape2D] = [_formas[0].shape, _formas[1].shape]
@onready var _lugares: Array[Vector2] = [_formas[0].position, _formas[1].position]
var _formas_escoba: Array[CollisionShape2D] = [] # Las que se agregan volando, para la bruja y el palo
@onready var sonido_bola: AudioStreamPlayer2D = $SonidoBola
@onready var barra_reinicio: ColorRect = $BarraReinicio
@onready var relleno_reinicio: ColorRect = $BarraReinicio/Relleno
@onready var _lugar_barra: Vector2 = barra_reinicio.position

func _ready():
	add_to_group("personajes")
	add_to_group("victimas") # A quienes atacan los enemigos. Las aliadas tambien estan aqui
	area_2d.body_entered.connect(_on_area_2d_body_entered)
	equipar()

func _physics_process(delta: float) -> void:
	
	if _muerto:
		return
	
	if _pidio_reiniciar(delta):
		_morir(false)
		return
	_mostrar_reinicio()
	_gastar_inmunidad(delta)

	# Volando con una bruja, ella lo mueve
	if escoba:
		escoba.volar(delta)
		_topar()
		_usar_fuego(delta)
		if _atacando:
			_atacar()
		return

	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	_saltar(delta)

	# Soltar antes acorta el salto. Solo frena: si ya sube mas lento que eso no lo vuelve a impulsar
	if Input.is_action_just_released("saltar") and _altura_lanzado <= 0.0:
		velocity.y = maxf(velocity.y, JUMP_VELOCITY / 2.0)
	_subir_lanzado(delta)

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	# Con la palanca a medias tambien camina a velocidad completa
	var direction := signf(Input.get_axis("ui_left", "ui_right"))
	if is_on_floor():
		_en_hielo = _pisa_hielo()
	if _en_hielo and is_on_floor() and direction:
		velocity.x = move_toward(velocity.x, direction * SPEED, aceleracion_hielo * delta)
	elif direction:
		velocity.x = direction * SPEED
	elif _en_hielo:
		velocity.x = move_toward(velocity.x, 0, freno_hielo * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		
	if direction:
		animacion.flip_h = (direction > 0)

	_subir_escalon(delta)
	move_and_slide()
	_topar()
	_usar_fuego(delta)

	#animacion
	if _atacando:
		_atacar()
	elif !is_on_floor():
		animacion.play("jump")
	elif velocity.x !=0 and (direction or not _en_hielo):
		animacion.play ("run")
	else:
		animacion.play("idle")


func _usar_fuego(delta: float) -> void:
	# En la escoba ataca mas rapido
	_tiempo_recarga = maxf(_tiempo_recarga - delta * animacion.speed_scale, 0.0)
	if Input.is_action_just_pressed("cambiar_fuego"):
		fuego.cambiar()

	var esquivando: bool = escoba and escoba.esquivando()
	if Input.is_action_just_pressed("atacar") and not _atacando and not esquivando and _tiempo_recarga <= 0.0:
		if fuego.tiene_alguno():
			_atacando = true
			_tiempo_recarga = recarga
			_bola_lanzada = false
			_fuego_ataque = fuego.activo
			animacion.play(ANIMACIONES_ATAQUE[_fuego_ataque])
		else:
			fuego.humear()


func _atacar() -> void:
	if not _bola_lanzada and animacion.frame >= CUADRO_DISPARO:
		_bola_lanzada = true
		_lanzar_bola()

	if not animacion.is_playing():
		_atacando = false


# De 1 (acaba de atacar) a 0 (ya puede atacar otra vez). La usa la interfaz
func fraccion_recarga() -> float:
	return _tiempo_recarga / recarga if recarga > 0.0 else 0.0


func _lanzar_bola() -> void:
	# El sprite original mira a la izquierda
	var lado := 1 if animacion.flip_h else -1
	agregar_bola(_fuego_ataque, lado, global_position + (escoba.punta_disparo() if escoba else Vector2(PUNTA_BASTON.x * lado, PUNTA_BASTON.y)))
	# Volando, la bruja ataca a la vez por enfrente de la escoba, con su propio fuego
	if escoba and escoba.puede_atacar():
		agregar_bola(escoba.fuego, escoba.lado_frente(), global_position + escoba.punta_escoba())
	# Y las brujas que lo siguen, si su fuego es el mismo
	get_tree().call_group("brujas", "atacar_con_el", _fuego_ataque, lado)
	sonido_bola.play()


func agregar_bola(tipo: FUEGO_MAGO.Tipo, lado: int, desde: Vector2) -> void:
	var bola: Node2D = BOLAS[tipo].instantiate()
	bola.direccion = lado
	# Se agrega al nivel y no al mago, para que no se mueva con el y se borre al reiniciar
	get_parent().add_child(bola)
	bola.global_position = desde


# Perdona saltar un poco tarde, recien salido de la orilla, o un poco antes de pisar
func _saltar(delta: float) -> void:
	var lo_pide := Input.is_action_just_pressed("saltar")
	if lo_pide:
		_tiempo_salto = margen_salto
	if is_on_floor():
		_tiempo_orilla = margen_orilla
		salto = false
	salto = salto or lo_pide

	if (lo_pide or _tiempo_salto > 0.0) and (is_on_floor() or _tiempo_orilla > 0.0):
		# Si solto la tecla antes de pisar, sale corto como cualquier toque
		velocity.y = JUMP_VELOCITY if Input.is_action_pressed("saltar") else JUMP_VELOCITY / 2.0
		salto = true
		# Los dos se gastan al saltar, para que no pueda volver a hacerlo en el aire
		_tiempo_salto = 0.0
		_tiempo_orilla = 0.0

	_tiempo_salto = maxf(_tiempo_salto - delta, 0.0)
	if not is_on_floor():
		_tiempo_orilla = maxf(_tiempo_orilla - delta, 0.0)

# La llama un jabali para sacarlo volando de su lomo. Sube a la misma velocidad que un salto, pero durante
# mas tiempo. Si salta a la vez, sube el doble. En ya_subio va lo que se despego del lomo con ese salto
func lanzar(altura: float, ya_subio: float = 0.0) -> void:
	if _muerto or escoba:
		return
	_altura_lanzado = altura
	_meta_lanzado = global_position.y + ya_subio - altura
	_ventana_lanzado = margen_lanzado
	if acaba_de_saltar():
		_duplicar_lanzado()

func acaba_de_saltar() -> bool:
	return _desde_salto <= margen_lanzado

func _duplicar_lanzado() -> void:
	_meta_lanzado -= _altura_lanzado
	_ventana_lanzado = 0.0

func _subir_lanzado(delta: float) -> void:
	_desde_salto += delta
	if Input.is_action_just_pressed("saltar"):
		_desde_salto = 0.0
	if _altura_lanzado <= 0.0:
		return

	if _ventana_lanzado > 0.0 and _desde_salto == 0.0:
		_duplicar_lanzado()
	_ventana_lanzado = maxf(_ventana_lanzado - delta, 0.0)

	# Lo ultimo lo sube frenando, igual que un salto. Antes de eso no pierde velocidad
	var frenando := JUMP_VELOCITY * JUMP_VELOCITY / (2.0 * get_gravity().y) + JUMP_VELOCITY * delta / 2.0
	if is_on_ceiling():
		_altura_lanzado = 0.0
	elif global_position.y - _meta_lanzado > frenando:
		velocity.y = JUMP_VELOCITY
	elif velocity.y >= 0.0:
		_altura_lanzado = 0.0

# Si el piso siguiente es mas alto pero menos que ESCALON, lo pone a esa altura para que siga de largo
func _subir_escalon(delta: float) -> void:
	if not is_on_floor() or velocity.y < 0.0 or velocity.x == 0.0:
		return

	var paso := Vector2(velocity.x * delta, 0.0)
	var estorba := test_move(global_transform, paso)

	# Si hay techo solo prueba hasta donde cabe
	var choque := KinematicCollision2D.new()
	var subida := Vector2.UP * ESCALON
	if test_move(global_transform, subida, choque):
		subida = choque.get_travel()
	var arriba := global_transform.translated(subida)
	if test_move(arriba, paso):
		return # Es una pared o un escalon mas alto

	# Baja desde ahi hasta tocar el piso siguiente, para subir solo lo necesario
	if not test_move(arriba.translated(paso), -subida, choque):
		return
	var sube := subida + choque.get_travel()
	# Las tablas no estorban de lado porque solo son solidas por arriba, pero sin subir se hundiria en ellas
	if estorba or sube.y < -0.1:
		global_position += sube


# Cuenta lo que tiene bajo el centro de los pies, o bajo una orilla si el centro le queda en el aire
func _pisa_hielo() -> bool:
	for x: float in [0.0, -5.0, 5.0]:
		var desde := global_position + Vector2(x, 0.0)
		var consulta := PhysicsRayQueryParameters2D.create(desde, desde + Vector2(0.0, 11.0), 1, [get_rid()])
		var piso := get_world_2d().direct_space_state.intersect_ray(consulta)
		if piso:
			return "resbala" in piso.collider and piso.collider.resbala
	return false


# Al chocar de lado con una reja o un bloque rompible hace ruido, y los jabalies lo oyen. Empujandola no se repite
func _topar() -> void:
	var topado: Object = null
	for i in get_slide_collision_count():
		var choque := get_slide_collision(i)
		if absf(choque.get_normal().x) > 0.7 and choque.get_collider() and choque.get_collider().has_method("recibir_choque"):
			topado = choque.get_collider()
	if topado and not _topado:
		topado.recibir_choque()
	_topado = topado != null


# Para cuando se queda trabado. Si suelta la tecla, la cuenta empieza de nuevo
func _pidio_reiniciar(delta: float) -> bool:
	if not Input.is_action_pressed("reiniciar"):
		_tiempo_reinicio = 0.0
		_reinicio_listo = true
	elif _reinicio_listo:
		_tiempo_reinicio += delta
	return _tiempo_reinicio >= tiempo_reinicio


# La barra se llena y el mago enrojece conforme avanza la cuenta
func _mostrar_reinicio() -> void:
	var avance := _tiempo_reinicio / tiempo_reinicio
	barra_reinicio.visible = avance > 0.0
	relleno_reinicio.scale.x = avance
	animacion.modulate = Color.WHITE.lerp(ROJO_REINICIO, avance)


func _on_area_2d_body_entered(_body: Node2D) -> void:
	_recibir_golpe()


# Volando, el golpe lo recibe la bruja. A pie, primero se rompe el escudo de la princesa
func _recibir_golpe() -> void:
	if _muerto or _inmune > 0.0:
		return
	if escoba:
		escoba.recibir_golpe()
	elif escudo:
		escudo.romper()
		escudo = null
		Mando.vibrar(0.4, 0.25)
		hacer_inmune(tiempo_inmune)
	else:
		_morir()


func hacer_inmune(segundos: float) -> void:
	_inmune = maxf(_inmune, segundos)


# Parpadea mientras dura. Si al terminar sigue tocando algo que hace dano, lo recibe
func _gastar_inmunidad(delta: float) -> void:
	if _inmune <= 0.0:
		return
	_inmune = maxf(_inmune - delta, 0.0)
	animacion.self_modulate.a = 0.35 if _inmune > 0.0 and int(_inmune * 12.0) % 2 == 1 else 1.0
	if _inmune <= 0.0 and area_2d.has_overlapping_bodies():
		_recibir_golpe()


# Solo puede llevar un escudo a la vez
func cubrir(nuevo: Node2D) -> void:
	if escudo:
		nuevo.free()
		return
	escudo = nuevo
	add_child(escudo)


# Se pone lo que compro en la tienda y todavia no gasta
func equipar() -> void:
	if ControladorGlobal.tiene(&"escudo") and not escudo:
		cubrir(ESCUDO.instantiate())
		escudo.comprado = true


# La tienda no le vende lo que no puede llevar dos veces
func ya_lleva(clave: StringName) -> bool:
	return clave == &"escudo" and escudo != null or clave == &"pluma" and pluma.la_lleva()


# La llama la bruja. Mientras vuelan ocupa el lugar de los dos, y el dibujo lo pone ella
func subir_a_escoba(bruja: Node2D, lugar: Vector2, cajas: Array[Rect2]) -> void:
	escoba = bruja
	_en_hielo = false
	global_position = lugar
	velocity = Vector2.ZERO
	_altura_lanzado = 0.0
	animacion.speed_scale = bruja.rapidez_ataque
	animacion.hide()
	z_index += 1 # Para que la llama del baston se vea delante de la bruja
	set_collision_mask_value(CAPA_LOMO, false)
	ocupar(cajas)


# Lo que ocupan los dos en esa pose: una caja para el mago, otra para la bruja y otra para el palo
func ocupar(cajas: Array[Rect2]) -> void:
	while _formas_escoba.size() < (cajas.size() - 1) * _formas.size():
		var nueva := CollisionShape2D.new()
		_formas[_formas_escoba.size() % _formas.size()].add_sibling(nueva)
		_formas_escoba.append(nueva)

	var todas := _formas + _formas_escoba
	for i in todas.size():
		var caja := cajas[floori(float(i) / _formas.size())]
		var cuerpo := RectangleShape2D.new()
		cuerpo.size = caja.size
		todas[i].shape = cuerpo
		todas[i].position = caja.get_center()
		todas[i].disabled = false


# Al esquivar, solo le pueden pegar al palo. Con las paredes siguen chocando igual
func exponer_solo_el_palo(solo: bool) -> void:
	if escoba:
		_formas[1].disabled = solo # El mago
		_formas_escoba[1].disabled = solo # La bruja


func bajar_de_escoba(lugar: Vector2, impulso: Vector2) -> void:
	escoba = null
	global_position = lugar
	velocity = impulso
	salto = false
	_tiempo_salto = 0.0
	_tiempo_orilla = 0.0
	fuego.punta_volando = Vector2.INF
	animacion.speed_scale = 1.0
	animacion.show()
	z_index -= 1
	set_collision_mask_value(CAPA_LOMO, true)
	for i in _formas.size():
		_formas[i].shape = _cuerpos[i]
		_formas[i].position = _lugares[i]
		_formas[i].disabled = false
	for forma in _formas_escoba:
		forma.disabled = true
	barra_reinicio.position = _lugar_barra
	if escudo:
		escudo.position = Vector2.ZERO


# Si lleva la pluma de fenix, revive. Al reiniciar con la tecla no la usa
func _morir(con_pluma: bool = true) -> void:
	# Si dos peligros lo tocan a la vez solo muere una vez; si no, se crearian dos niveles
	if _muerto:
		return

	print ("muerto")
	if escoba:
		escoba.soltar()
	if escudo:
		escudo.hide()
	animacion.self_modulate = Color.WHITE
	animacion.material = material_personaje_rojo
	animacion.modulate = Color.WHITE
	barra_reinicio.visible = false
	_muerto = true
	Mando.vibrar(0.8, 0.4)
	animacion.stop()
	var revive: bool = con_pluma and pluma.la_lleva()
	if revive:
		pluma.caer()
	else:
		fuego.apagar()
	
	await get_tree().create_timer(0.5, not revive).timeout
	if revive:
		pluma.revivir()
		return
	personaje_muerto.emit()
	
	ControladorGlobal.sumar_muertes()


# La llama la pluma de fenix, medio segundo despues de morir. Conserva el fuego que traia
func renacer(lugar: Vector2, segundos: float) -> void:
	_muerto = false
	global_position = lugar
	velocity = Vector2.ZERO
	_atacando = false
	_tiempo_recarga = 0.0
	_tiempo_reinicio = 0.0
	_reinicio_listo = false
	_altura_lanzado = 0.0
	_tiempo_salto = 0.0
	_tiempo_orilla = 0.0
	salto = false
	_en_hielo = false
	animacion.material = null
	animacion.play("idle")
	hacer_inmune(segundos)
	Mando.vibrar(0.5, 0.6)
