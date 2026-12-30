extends Node2D

@export var niveles: Array [PackedScene]
@export var controladorpartida: ControladorPartida

var _nivel_actual: int = 1
var _nivel_instanciado: Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if ControladorGlobal.nivel > 1:
		_cargar_nivel()
	else:
		_crear_nivel(_nivel_actual)
	


func _crear_nivel(numero_nivel: int):
	if numero_nivel > niveles.size():
		print("Juego Terminado (No hay más escenas en el array)")
		return
	
	_nivel_instanciado = niveles[numero_nivel - 1].instantiate()
	add_child(_nivel_instanciado)
	
	var hijos = _nivel_instanciado.get_children()
	for i in hijos.size():
		if hijos [i].is_in_group ("personajes"):
			hijos [i].personaje_muerto.connect(_reiniciar_nivel)
			break

	var contenedor = _nivel_instanciado.find_child("ContenedorMonedas", true, false)
	if contenedor:
		contenedor.nivel_superado.connect(siguiente_nivel)
		print("Conectado con éxito al contenedor de monedas")
	else:
		print("Game Over")
		
	ControladorGlobal.nivel = numero_nivel
	controladorpartida.guardar_partida()

func _eliminar_nivel():
	_nivel_instanciado.queue_free()
	
func _reiniciar_nivel ():
	# Si ya se pidio cambiar de nivel no se crea otro
	if _nivel_instanciado.is_queued_for_deletion():
		return

	_eliminar_nivel()
	_crear_nivel.call_deferred(_nivel_actual)
	



func  siguiente_nivel():
	# Si ya se pidio cambiar de nivel no se crea otro
	if _nivel_instanciado.is_queued_for_deletion():
		return

	_nivel_actual += 1
	_eliminar_nivel()
	_crear_nivel.call_deferred(_nivel_actual)

func _cargar_nivel():
	_nivel_actual = ControladorGlobal.nivel
	_crear_nivel.call_deferred(_nivel_actual)
