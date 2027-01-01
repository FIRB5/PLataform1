extends Control

signal nivel_elegido(puerta: Button, numero: int)

# Una puerta por cada nivel de la escena principal: al agregar uno alla, aqui aparece solo

@export var boton_jugar: Button
@export var controladorpartida: ControladorPartida
@export var candados: bool = true # Cierra los niveles a los que todavia no se ha llegado

# Esta en la lista de niveles de la escena principal, pero no es un nivel para jugar
const ESCENA_FINAL = preload("res://escenas/escenaFinal/escena_final.tscn")
const PUERTA = preload("res://escenas/Menu_Principal/puerta.tscn")

@onready var puertas: HBoxContainer = $Pasillo/Puertas

func _ready() -> void:
	var partida := controladorpartida.leer_partida()
	var avance: int = partida.nivel if partida else 1
	var lista := _jugables()
	for i in lista.size():
		var puerta := PUERTA.instantiate()
		puerta.preparar(i + 1, _monedas(lista[i]), candados and i + 1 > avance)
		puerta.pressed.connect(nivel_elegido.emit.bind(puerta, i + 1))
		puertas.add_child(puerta)

func cuantos() -> int:
	return _jugables().size()

# La ultima puerta abierta es a la que mas probablemente quiere entrar
func primer_boton() -> Button:
	var abiertas := puertas.get_children().filter(func(puerta): return not puerta.disabled)
	return abiertas[-1]

func _jugables() -> Array:
	return boton_jugar.niveles().filter(func(nivel): return nivel != ESCENA_FINAL)

# Las que hay que juntar para ganarlo: las sueltas y las que guardan los puercos y los bloques
func _monedas(escena: PackedScene) -> int:
	var nivel := escena.instantiate()
	var total := 0
	for nodo in nivel.find_children("*", "Node2D", true, false):
		if "contenedor_monedas" in nodo or nodo.get("lleva_moneda") == true:
			total += 1
	nivel.free()
	return total

func jugar_nivel(numero: int) -> void:
	# Carga la partida para conservar el contador de muertes, y solo cambia el nivel
	controladorpartida.cargar_partida()
	ControladorGlobal.nivel = numero
	boton_jugar.jugar()
