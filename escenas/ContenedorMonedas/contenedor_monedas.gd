class_name ContenedorMonedas
extends Node

signal nivel_superado # <--- Declaramos la señal

var _total_monedas: int
var _monedas_recogidas: int

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var monedas := get_children()
	_total_monedas = monedas.size()
	
	for moneda in monedas:
		moneda.contenedor_monedas = self


func moneda_recogida():
	_monedas_recogidas += 1
	
	if _monedas_recogidas == _total_monedas:
		print ("nivel superado")
		nivel_superado.emit() # <--- Solo avisamos


# La moneda de un puerco que empieza con una: cuenta para ganar el nivel como las demas
func agregar_moneda(moneda: Node2D) -> void:
	add_child(moneda)
	moneda.contenedor_monedas = self
	_total_monedas += 1


# Las que un puerco puede agarrar en este momento
func monedas_libres() -> Array:
	return get_children().filter(func(hijo): return hijo.has_method("libre") and hijo.libre())
