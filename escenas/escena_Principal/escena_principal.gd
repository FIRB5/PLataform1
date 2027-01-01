extends Node2D

@export var niveles: Array [PackedScene]
@export var nombres: Array[String] # El de cada nivel, en el mismo orden. Sale en su presentacion
@export var controladorpartida: ControladorPartida
@export_range(0.0, 1.0, 0.005) var probabilidad_tienda: float = 0.125 # De que salga la tienda cada vez que empieza o reinicia un nivel. 0.125 es 1 de cada 8

const PUERTA_TIENDA = preload("res://escenas/Tienda/puerta_tienda.tscn")

@onready var presentacion: CanvasLayer = $Presentacion
@onready var tienda: CanvasLayer = $Tienda

var _nivel_actual: int = 1
var _nivel_instanciado: Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	presentacion.visibility_changed.connect(_al_presentar)
	tienda.visibility_changed.connect(_al_presentar)
	ControladorGlobal.compras_actualizadas.connect(controladorpartida.guardar_partida)
	if ControladorGlobal.nivel > 1:
		_cargar_nivel()
	else:
		_crear_nivel(_nivel_actual)
	


func _presentar(numero_nivel: int, contenedor: ContenedorMonedas) -> void:
	var nombre := nombres[numero_nivel - 1] if numero_nivel <= nombres.size() else ""
	presentacion.mostrar(numero_nivel, nombre, contenedor.total())


# Mientras el nivel espera, la musica sigue y la interfaz ya muestra el fuego del mago nuevo
func _al_presentar() -> void:
	for nodo: Node in [$AudioStreamPlayer2D, $CanvasLayer/InterfazFuego]:
		nodo.process_mode = Node.PROCESS_MODE_ALWAYS if presentacion.visible or tienda.visible else Node.PROCESS_MODE_INHERIT


# En un nivel que ya habia pasado, la puerta no puede salir en el primer intento. Y si compro algo y murio,
# en ese nivel ya no vuelve a salir
func _toca_tienda(numero_nivel: int, primer_intento: bool) -> bool:
	if ControladorGlobal.nivel_de_compra == numero_nivel:
		return false
	if primer_intento and numero_nivel < controladorpartida.partida.nivel:
		return false
	return randf() < probabilidad_tienda


func _poner_tienda(mago: Node2D) -> void:
	var puerta := PUERTA_TIENDA.instantiate()
	puerta.mago = mago
	puerta.entraron.connect(tienda.visitar.bind(puerta))
	_nivel_instanciado.add_child(puerta)


# Al reiniciar por morir no se vuelve a presentar
func _crear_nivel(numero_nivel: int, presentar: bool = true):
	if numero_nivel > niveles.size():
		print("Juego Terminado (No hay más escenas en el array)")
		return
	
	ControladorGlobal.empezar_nivel(numero_nivel)
	controladorpartida.guardar_partida()
	_nivel_instanciado = niveles[numero_nivel - 1].instantiate()
	add_child(_nivel_instanciado)
	
	var mago: Node2D
	var hijos = _nivel_instanciado.get_children()
	for i in hijos.size():
		if hijos [i].is_in_group ("personajes"):
			mago = hijos [i]
			mago.personaje_muerto.connect(_reiniciar_nivel)
			break

	var contenedor = _nivel_instanciado.find_child("ContenedorMonedas", true, false)
	$CanvasLayer/InterfazDinero.visible = contenedor != null
	if contenedor:
		contenedor.nivel_superado.connect(siguiente_nivel)
		print("Conectado con éxito al contenedor de monedas")
		if presentar:
			# Un momento despues, porque los bloques agregan su moneda al terminar de cargar
			_presentar.call_deferred(numero_nivel, contenedor)
		if mago and _toca_tienda(numero_nivel, presentar):
			_poner_tienda(mago)
	else:
		print("Game Over")

func _eliminar_nivel():
	_nivel_instanciado.queue_free()
	
func _reiniciar_nivel ():
	# Si ya se pidio cambiar de nivel no se crea otro
	if _nivel_instanciado.is_queued_for_deletion():
		return

	var tenia := ControladorGlobal.dinero()
	ControladorGlobal.perder_dinero()
	if ControladorGlobal.dinero() < tenia:
		$SonidoPerder.play()
	_eliminar_nivel()
	_crear_nivel.call_deferred(_nivel_actual, false)
	



func  siguiente_nivel():
	# Si ya se pidio cambiar de nivel no se crea otro
	if _nivel_instanciado.is_queued_for_deletion():
		return

	ControladorGlobal.ganar_nivel()
	_nivel_actual += 1
	_eliminar_nivel()
	_crear_nivel.call_deferred(_nivel_actual)

func _cargar_nivel():
	_nivel_actual = ControladorGlobal.nivel
	_crear_nivel.call_deferred(_nivel_actual)
