class_name ContenedorMonedas
extends Node

signal nivel_superado # <--- Declaramos la señal

var _monedas: Array[Node2D] = []
var _total_monedas: int
var _monedas_recogidas: int

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Cuenta todas las del nivel, aunque esten sueltas y no adentro de este nodo
	var nivel := owner if owner else get_parent()
	for nodo in nivel.find_children("*", "Node2D", true, false):
		if "contenedor_monedas" in nodo and not nodo.contenedor_monedas:
			_contar(nodo)


func _contar(moneda: Node2D) -> void:
	moneda.contenedor_monedas = self
	_monedas.append(moneda)
	_total_monedas += 1


func moneda_recogida():
	_monedas_recogidas += 1
	ControladorGlobal.juntar_moneda()
	
	if _monedas_recogidas == _total_monedas:
		print ("nivel superado")
		nivel_superado.emit() # <--- Solo avisamos


# La moneda de un puerco que empieza con una: cuenta para ganar el nivel como las demas
func agregar_moneda(moneda: Node2D) -> void:
	add_child(moneda)
	_contar(moneda)


# Las que un puerco puede agarrar en este momento
func monedas_libres() -> Array:
	return _monedas.filter(func(moneda): return is_instance_valid(moneda) and moneda.libre())


# Las que hay que juntar para ganar el nivel
func total() -> int:
	return _total_monedas
