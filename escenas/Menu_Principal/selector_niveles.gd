extends VBoxContainer

@export var menu: Control # Los botones del menu, que se ocultan mientras se elige nivel
@export var boton_niveles: Button
@export var boton_jugar: Button
@export var controladorpartida: ControladorPartida

# Esta en la lista de niveles de la escena principal, pero no es un nivel para jugar
const ESCENA_FINAL = preload("res://escenas/escenaFinal/escena_final.tscn")

func _ready() -> void:
	boton_niveles.pressed.connect(_abrir)
	$Volver.pressed.connect(_cerrar)
	_crear_botones()

# Escape tambien regresa al menu
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_cerrar()

func _abrir() -> void:
	menu.hide()
	show()
	$Cuadricula.get_child(0).grab_focus()

func _cerrar() -> void:
	hide()
	menu.show()
	boton_niveles.grab_focus()

# Un boton por cada nivel de la escena principal: al agregar uno alla, aqui aparece solo
func _crear_botones() -> void:
	var niveles := _lista_niveles()
	for i in niveles.size():
		if niveles[i] == ESCENA_FINAL:
			continue
		var boton := Button.new()
		boton.text = str(i + 1)
		boton.theme = $Volver.theme
		boton.custom_minimum_size = Vector2(118, 118)
		boton.pressed.connect(_jugar_nivel.bind(i + 1))
		$Cuadricula.add_child(boton)

# Lee "niveles" de la escena principal sin tener que abrirla
func _lista_niveles() -> Array:
	var escena: SceneState = boton_jugar.escena_principal.get_state()
	for i in escena.get_node_property_count(0):
		if escena.get_node_property_name(0, i) == &"niveles":
			return escena.get_node_property_value(0, i)
	return []

func _jugar_nivel(numero: int) -> void:
	# Carga la partida para conservar el contador de muertes, y solo cambia el nivel
	controladorpartida.cargar_partida()
	ControladorGlobal.nivel = numero
	boton_jugar.jugar()
