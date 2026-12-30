extends CharacterBody2D

signal personaje_muerto

@export var animacion: Node
@export var area_2d: Area2D
@export var material_personaje_rojo: ShaderMaterial
@export var recarga: float = 1.0 # Segundos entre un disparo y el siguiente
@export var tiempo_reinicio: float = 3.0 # Segundos que hay que mantener la tecla para morir y reiniciar
@export var margen_orilla: float = 0.1 # Segundos que todavia puede saltar despues de salirse de la orilla (coyote time)
@export var margen_salto: float = 0.1 # Segundos que se guarda el salto si lo pide antes de tocar el piso (jump buffer)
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

const SPEED = 200.0
const JUMP_VELOCITY = -300.0
# Desnivel que sube caminando, sin saltar. Los bloques al caer quedan unos pixeles mas arriba o mas abajo
const ESCALON = 5.0
# Color al que llega poco a poco mientras mantiene la tecla de reiniciar
const ROJO_REINICIO = Color(3.5, 0.15, 0.15)

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")

# Lo que lanza cada fuego: primero el rojo y luego el azul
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
@onready var sonido_bola: AudioStreamPlayer2D = $SonidoBola
@onready var barra_reinicio: ColorRect = $BarraReinicio
@onready var relleno_reinicio: ColorRect = $BarraReinicio/Relleno

func _ready():
	add_to_group("personajes")
	area_2d.body_entered.connect(_on_area_2d_body_entered)

func _physics_process(delta: float) -> void:
	
	if _muerto:
		return
	
	if _pidio_reiniciar(delta):
		_morir()
		return
	_mostrar_reinicio()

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
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		
	if velocity.x != 0:
		animacion.flip_h = (velocity.x > 0)

	_subir_escalon(delta)
	move_and_slide()
	
	_tiempo_recarga = maxf(_tiempo_recarga - delta, 0.0)
	if Input.is_action_just_pressed("cambiar_fuego"):
		fuego.cambiar()

	if Input.is_action_just_pressed("atacar") and not _atacando and _tiempo_recarga <= 0.0:
		if fuego.tiene_alguno():
			_atacando = true
			_tiempo_recarga = recarga
			_bola_lanzada = false
			_fuego_ataque = fuego.activo
			animacion.play(ANIMACIONES_ATAQUE[_fuego_ataque])
		else:
			fuego.humear()

	#animacion
	if _atacando:
		_atacar()
	elif !is_on_floor():
		animacion.play("jump")
	elif velocity.x !=0:
		animacion.play ("run")
	else:
		animacion.play("idle")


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
	var bola: Node2D = BOLAS[_fuego_ataque].instantiate()
	bola.direccion = lado
	bola.position = position + Vector2(PUNTA_BASTON.x * lado, PUNTA_BASTON.y)
	# Se agrega al nivel y no al mago, para que no se mueva con el y se borre al reiniciar
	get_parent().add_child(bola)
	sonido_bola.play()


# Perdona saltar un poco tarde, recien salido de la orilla, o un poco antes de pisar
func _saltar(delta: float) -> void:
	var lo_pide := Input.is_action_just_pressed("saltar")
	if lo_pide:
		_tiempo_salto = margen_salto
	if is_on_floor():
		_tiempo_orilla = margen_orilla

	if (lo_pide or _tiempo_salto > 0.0) and (is_on_floor() or _tiempo_orilla > 0.0):
		# Si solto la tecla antes de pisar, sale corto como cualquier toque
		velocity.y = JUMP_VELOCITY if Input.is_action_pressed("saltar") else JUMP_VELOCITY / 2.0
		# Los dos se gastan al saltar, para que no pueda volver a hacerlo en el aire
		_tiempo_salto = 0.0
		_tiempo_orilla = 0.0

	_tiempo_salto = maxf(_tiempo_salto - delta, 0.0)
	if not is_on_floor():
		_tiempo_orilla = maxf(_tiempo_orilla - delta, 0.0)

# La llama un jabali para sacarlo volando de su lomo. Sube a la misma velocidad que un salto, pero durante
# mas tiempo. Si salta a la vez, sube el doble. En ya_subio va lo que se despego del lomo con ese salto
func lanzar(altura: float, ya_subio: float = 0.0) -> void:
	if _muerto:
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
	_morir()


func _morir() -> void:
	# Si dos peligros lo tocan a la vez solo muere una vez; si no, se crearian dos niveles
	if _muerto:
		return

	print ("muerto")
	animacion.material = material_personaje_rojo
	animacion.modulate = Color.WHITE
	barra_reinicio.visible = false
	_muerto = true
	fuego.apagar()
	animacion.stop()
	
	await get_tree().create_timer(0.5).timeout
	personaje_muerto.emit()
	
	ControladorGlobal.sumar_muertes()
