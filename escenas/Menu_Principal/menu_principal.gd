extends Control

# El menu de inicio. Todas las pantallas comparten el fondo, y se usan con teclado o con raton

const MEDIDA = Vector2(384, 216) # Tamano al que esta dibujado. Se agranda un numero entero de veces
const AYUDA = ["FLECHAS: ELEGIR   ENTER: ACEPTAR", "PALANCA: ELEGIR   A: ACEPTAR"] # Con teclado y con control
const AYUDA_VOLVER = ["   ESC: VOLVER", "   B: VOLVER"]
const TIEMPO_TELON = 0.25

@onready var lienzo: Control = $Lienzo
@onready var principal: Control = $Lienzo/Principal
@onready var selector_niveles: Control = $Lienzo/SelectorNiveles
@onready var controles: Control = $Lienzo/Controles
@onready var confirmar: Control = $Lienzo/Confirmar
@onready var continuar: Button = $Lienzo/Principal/Botones/Cargar
@onready var nueva_partida: Button = $Lienzo/Principal/Botones/Jugar
@onready var controladorpartida: ControladorPartida = $ControladorPartida
@onready var bolas: Node2D = $Lienzo/Bolas
@onready var mago: AnimatedSprite2D = $Lienzo/Mago # El que camina entre las puertas
@onready var partida: Node2D = $Lienzo/Partida
@onready var pie: Label = $Lienzo/Pie
@onready var telon: ColorRect = $Telon

var _anterior: Button # Desde donde se abrio la pantalla de ahora
var _callado: bool = false # Al cambiar de pantalla suena el boton, no el movimiento
var _entrando: bool = false # El mago ya va hacia adentro de una puerta

func _ready() -> void:
	resized.connect(_ajustar)
	_ajustar()
	nueva_partida.pressed.connect(_pedir_nueva)
	$Lienzo/Principal/Botones/Niveles.pressed.connect(_abrir.bind(selector_niveles))
	$Lienzo/Principal/Botones/Controles.pressed.connect(_abrir.bind(controles))
	$Lienzo/Confirmar/Botones/Si.pressed.connect(_empezar_de_nuevo)
	for boton: Button in [$Lienzo/SelectorNiveles/Volver, $Lienzo/Controles/Volver, $Lienzo/Confirmar/Botones/No]:
		boton.pressed.connect(_volver)
	for boton: Button in find_children("*", "Button", true, false):
		boton.gui_input.connect(_apuntar.bind(boton))
		if boton.pressed.is_connected(_volver):
			boton.pressed.connect(_sonar.bind($SonidoVolver))
		else:
			boton.pressed.connect(_sonar.bind($SonidoAceptar))
	selector_niveles.nivel_elegido.connect(_entrar)
	Mando.cambio.connect(_poner_ayuda)
	get_viewport().gui_focus_changed.connect(_al_elegir)
	_mostrar(principal, continuar if continuar.visible else nueva_partida)

# Mientras el mago entra ya no se puede elegir otra cosa
func _input(_event: InputEvent) -> void:
	if _entrando:
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not principal.visible:
		_sonar($SonidoVolver)
		_volver()

# Al centro, y del tamano mas grande que quepa
func _ajustar() -> void:
	var veces := maxf(floorf(minf(size.x / MEDIDA.x, size.y / MEDIDA.y)), 1.0)
	lienzo.scale = Vector2(veces, veces)
	lienzo.position = ((size - MEDIDA * veces) / 2.0).floor()

# --- Pantallas ---

func _abrir(pantalla: Control) -> void:
	_anterior = get_viewport().gui_get_focus_owner()
	_mostrar(pantalla, pantalla.primer_boton())

func _volver() -> void:
	_mostrar(principal, _anterior)

func _mostrar(pantalla: Control, boton: Button) -> void:
	for otra: Control in [principal, selector_niveles, controles, confirmar]:
		otra.visible = otra == pantalla
	var es_portada := pantalla == principal or pantalla == confirmar
	$Lienzo/Portada.visible = es_portada
	# En las otras pantallas la partida del fondo se detiene, y al volver sigue donde iba
	partida.visible = es_portada
	partida.process_mode = Node.PROCESS_MODE_INHERIT if es_portada else Node.PROCESS_MODE_DISABLED
	$Lienzo/Bruja.visible = pantalla == controles
	mago.visible = pantalla == selector_niveles
	mago.salir()
	_poner_ayuda()
	_callado = true
	boton.grab_focus()
	_acomodar.call_deferred(boton)
	_callado = false

func _poner_ayuda() -> void:
	var cual := int(Mando.con_control)
	pie.text = AYUDA[cual] if principal.visible else AYUDA[cual] + AYUDA_VOLVER[cual]

# El mago entra por la puerta, todo se pone negro y empieza el nivel
func _entrar(puerta: Button, numero: int) -> void:
	_entrando = true
	await mago.entrar(puerta)
	telon.show()
	var oscurece := create_tween()
	oscurece.tween_property(telon, "modulate:a", 1.0, TIEMPO_TELON).from(0.0)
	await oscurece.finished
	selector_niveles.jugar_nivel(numero)

# --- Nueva partida ---

# Solo pregunta si hay algo que perder
func _pedir_nueva() -> void:
	if not continuar.visible:
		_empezar_de_nuevo()
		return
	$Lienzo/Confirmar/Detalle.text = continuar.detalle.text
	_anterior = nueva_partida
	_mostrar(confirmar, $Lienzo/Confirmar/Botones/No)

func _empezar_de_nuevo() -> void:
	controladorpartida.nueva_partida()
	nueva_partida.jugar()

# --- Elegir ---

# Solo si el raton se mueve: quieto encima de un boton no le quita la seleccion al teclado
func _apuntar(evento: InputEvent, boton: Button) -> void:
	if evento is InputEventMouseMotion and evento.relative != Vector2.ZERO and not boton.disabled and not boton.has_focus():
		boton.grab_focus()

func _al_elegir(elegido: Control) -> void:
	if not _callado:
		_sonar($SonidoMover)
		_acomodar(elegido)

# Dos bolas de fuego senalan el boton. En las puertas, el mago camina hasta la elegida
func _acomodar(elegido: Control) -> void:
	if not is_instance_valid(elegido) or not elegido.is_visible_in_tree():
		return
	var caja := lienzo.get_global_transform().affine_inverse() * elegido.get_global_rect()
	var es_puerta: bool = elegido.get_parent() == selector_niveles.puertas
	bolas.visible = not es_puerta
	bolas.position = caja.get_center().round()
	bolas.get_node("Izquierda").position.x = -caja.size.x / 2.0 - 10.0
	bolas.get_node("Derecha").position.x = caja.size.x / 2.0 + 10.0
	if es_puerta:
		mago.ir_a(elegido)

# Suena aparte del menu, para que no se corte al cambiar de escena. Al empezar a jugar el menu ya salio del arbol,
# por eso la raiz no se pide con get_tree()
func _sonar(sonido: AudioStreamPlayer) -> void:
	var copia: AudioStreamPlayer = sonido.duplicate()
	(Engine.get_main_loop() as SceneTree).root.add_child(copia)
	copia.finished.connect(copia.queue_free)
	copia.play()
