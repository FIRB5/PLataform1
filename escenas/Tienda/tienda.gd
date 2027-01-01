extends CanvasLayer

# La tienda. Mientras el mago esta aqui, el nivel espera en pausa y se queda tal como estaba.
# Camina hasta lo que quiere y lo compra con flecha arriba. En la puerta, con la misma tecla, sale; tambien con ESC o B.
# Si entra con la princesa, ella invita: todo es gratis en esa visita, y desaparece.
# Para vender algo mas, haz un archivo como los de la carpeta Articulos y agregalo a la lista Articulos.

signal _pidio_salir

const MEDIDA = Vector2(384, 216) # Tamano al que esta dibujada. Se agranda un numero entero de veces
const CERCA = 15.0 # Pixeles a los que ya se puede comprar o salir
const TIEMPO_TELON = 0.2
const TIEMPO_AVISO = 1.8
const TIEMPO_INMUNE = 1.5 # Segundos sin recibir dano al regresar al nivel
const PASO_PRINCESA = Vector2(84, 112) # Desde donde camina la princesa, y hasta donde
const VELOCIDAD_PRINCESA = 55.0
const CUADRO_INVITAR = 4 # Cuadro de "magia" en el que los precios cambian

@export var articulos: Array[Resource] # Todo lo que puede vender. En cada visita ofrece tres al azar

var _mago: Node2D # El del nivel
var _atiende: bool = false # Falso mientras entra o sale
var _aviso: float = 0.0
var _gratis: bool = false

@onready var todo: Control = $Todo
@onready var lienzo: Control = $Todo/Cuarto/Lienzo
@onready var cuarto: Control = $Todo/Cuarto
@onready var telon: ColorRect = $Todo/Telon
@onready var caminante: AnimatedSprite2D = $Todo/Cuarto/Lienzo/Mago
@onready var princesa: AnimatedSprite2D = $Todo/Cuarto/Lienzo/Princesa
@onready var salida: Node2D = $Todo/Cuarto/Lienzo/Salida
@onready var puestos: Array[Node] = $Todo/Cuarto/Lienzo/Puestos.get_children()
@onready var vendedor: Sprite2D = $Todo/Cuarto/Lienzo/Vendedor
@onready var tecla: Control = $Todo/Cuarto/Lienzo/Tecla
@onready var nombre: Label = $Todo/Cuarto/Lienzo/Letrero/Nombre
@onready var clase: Label = $Todo/Cuarto/Lienzo/Letrero/Clase
@onready var detalle: Label = $Todo/Cuarto/Lienzo/Letrero/Detalle
@onready var titulo: Label = $Todo/Cuarto/Lienzo/Letrero/Titulo
@onready var mensaje: Label = $Todo/Cuarto/Lienzo/Letrero/Mensaje

func _ready() -> void:
	hide()
	todo.resized.connect(_ajustar)
	_ajustar()

# --- Entrar y salir ---

func visitar(puerta: Node2D) -> void:
	_mago = puerta.mago
	var con_princesa: bool = puerta.princesa != null # Al entrar, la del nivel se borra
	get_tree().paused = true
	cuarto.hide()
	telon.modulate.a = 0.0
	show()
	await puerta.tragar()
	await _correr_telon(1.0)

	_surtir()
	caminante.colocar(salida.position.x)
	princesa.visible = con_princesa
	princesa.position.x = PASO_PRINCESA.x
	princesa.play(&"idle")
	cuarto.show()
	_mirar()
	await _correr_telon(0.0)
	if con_princesa:
		await _invitar()
	_atender(true)
	await _pidio_salir

	_atender(false)
	$SonidoPuerta.play()
	await _correr_telon(1.0)
	cuarto.hide()
	puerta.devolver()
	await _correr_telon(0.0)
	_mago.hacer_inmune(TIEMPO_INMUNE)
	_cerrar()

# Camina hacia las cajas, levanta su estrella, los precios cambian y ella se deshace en luces
func _invitar() -> void:
	princesa.play(&"caminar")
	var paso := create_tween()
	paso.tween_property(princesa, "position:x", PASO_PRINCESA.y, (PASO_PRINCESA.y - PASO_PRINCESA.x) / VELOCIDAD_PRINCESA)
	await paso.finished
	princesa.play(&"magia")
	while princesa.frame < CUADRO_INVITAR:
		await princesa.frame_changed
	_gratis = true
	for puesto in puestos:
		puesto.regalar()
	_avisar("¡LA PRINCESA INVITA!", "HOY TODO ES GRATIS PARA TI")
	_mirar()
	$SonidoGratis.play()
	await princesa.animation_finished
	princesa.play(&"muerte")
	await princesa.animation_finished
	princesa.hide()

func _cerrar() -> void:
	hide()
	get_tree().paused = false

func _exit_tree() -> void:
	if visible:
		_cerrar()

func _atender(si: bool) -> void:
	_atiende = si
	caminante.quieto = not si

func _correr_telon(hasta: float) -> void:
	var tween := create_tween()
	tween.tween_property(telon, "modulate:a", hasta, TIEMPO_TELON)
	await tween.finished

# La pausa ya esta puesta: si se quitara aqui, el nivel despertaria sin el mago
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pausar"):
		get_viewport().set_input_as_handled()

func _ajustar() -> void:
	var veces := maxf(floorf(minf(todo.size.x / MEDIDA.x, todo.size.y / MEDIDA.y)), 1.0)
	lienzo.scale = Vector2(veces, veces)
	lienzo.position = ((todo.size - MEDIDA * veces) / 2.0).floor()

# --- Comprar ---

# Tres al azar, en cajas al azar. Lo que se compra una sola vez y ya tiene, no sale
func _surtir() -> void:
	var oferta := articulos.filter(func(articulo): return not (articulo.para_siempre and ControladorGlobal.tiene(articulo.clave)))
	oferta.shuffle()
	oferta.resize(puestos.size())
	oferta.shuffle()
	for i in puestos.size():
		puestos[i].surtir(oferta[i])
	_aviso = 0.0
	_gratis = false

func _process(delta: float) -> void:
	if not _atiende:
		return
	_aviso = maxf(_aviso - delta, 0.0)
	_mirar()
	if Input.is_action_just_pressed("ui_cancel"):
		_pidio_salir.emit()
	elif Input.is_action_just_pressed("ui_up"):
		var puesto := _enfrente()
		if puesto:
			_comprar(puesto)
		elif _en_la_salida():
			_pidio_salir.emit()

func _enfrente() -> Node2D:
	for puesto in puestos:
		if puesto.se_vende() and absf(puesto.position.x - caminante.position.x) <= CERCA:
			return puesto
	return null

func _en_la_salida() -> bool:
	return absf(salida.position.x - caminante.position.x) <= CERCA

func _comprar(puesto: Node2D) -> void:
	var articulo: Resource = puesto.articulo
	if _mago.ya_lleva(articulo.clave):
		_avisar("YA LLEVAS UNO", "SOLO PUEDES LLEVAR UNO A LA VEZ")
		$SonidoNoAlcanza.play()
	elif not ControladorGlobal.comprar(articulo.clave, puesto.cuesta()):
		var faltan: int = articulo.precio - ControladorGlobal.dinero()
		_avisar("NO TE ALCANZA", "TE FALTA 1 MONEDA" if faltan == 1 else "TE FALTAN %d MONEDAS" % faltan)
		$SonidoNoAlcanza.play()
	else:
		puesto.vendido = true
		_mago.equipar()
		_avisar("¡GRACIAS!", articulo.gracias)
		$SonidoComprar.play()
	_mirar()

# --- Lo que se ve ---

func _avisar(arriba: String, abajo: String) -> void:
	_aviso = TIEMPO_AVISO
	titulo.text = arriba
	mensaje.text = abajo

func _mirar() -> void:
	var enfrente := _enfrente()
	for puesto in puestos:
		puesto.mostrar(puesto == enfrente)
	var saliendo := _atiende and not enfrente and _en_la_salida()
	tecla.visible = enfrente != null or saliendo
	if tecla.visible:
		tecla.position.x = (enfrente if enfrente else salida).position.x - 7.0
		tecla.position.y = 79.0 if enfrente else 96.0
	vendedor.desde = 8 if _aviso > 0.0 else 0

	var ficha := enfrente != null and _aviso <= 0.0
	for letrero: Label in [nombre, clase, detalle]:
		letrero.visible = ficha
	for letrero: Label in [titulo, mensaje]:
		letrero.visible = not ficha
	if ficha:
		nombre.text = enfrente.articulo.nombre
		clase.text = "YA LLEVAS UNO" if _mago.ya_lleva(enfrente.articulo.clave) else enfrente.articulo.clase
		detalle.text = enfrente.articulo.detalle
	elif _aviso <= 0.0:
		titulo.text = "SALIR" if saliendo else ""
		if saliendo:
			mensaje.text = "VUELVES AL NIVEL TAL COMO LO DEJASTE"
		elif puestos.any(func(puesto): return puesto.se_vende()):
			mensaje.text = "TODO ES GRATIS: TOMA LO QUE QUIERAS" if _gratis else "CAMINA HASTA UN ARTÍCULO PARA VERLO"
		else:
			mensaje.text = "YA TIENES TODO LO QUE VENDO"
