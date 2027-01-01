extends CanvasLayer

# La pantalla que presenta cada nivel: su numero, su nombre y las monedas que hay que juntar.
# Mientras se ve, el nivel espera en pausa. Se puede saltar con las teclas de aceptar, saltar o atacar.

const MEDIDA = Vector2(384, 216) # Tamano al que esta dibujada. Se agranda un numero entero de veces
const LA_QUITAN = [&"ui_accept", &"saltar", &"atacar", &"pausar"]

@export var duracion: float = 1.8 # Segundos que se ve completa
@export var desvanecer: float = 0.35 # Segundos que tarda en quitarse

var _queda: float = 0.0

@onready var todo: Control = $Todo
@onready var lienzo: Control = $Todo/Lienzo

func _ready() -> void:
	hide()
	todo.resized.connect(_ajustar)
	_ajustar()

func mostrar(numero: int, nombre: String, monedas: int) -> void:
	$Todo/Lienzo/Numero.text = "NIVEL %d" % numero
	$Todo/Lienzo/Nombre.text = nombre
	$Todo/Lienzo/Monedas/Cuantas.text = str(monedas)
	todo.modulate.a = 1.0
	_queda = duracion
	show()
	get_tree().paused = true

func _process(delta: float) -> void:
	if not visible:
		return
	delta = minf(delta, 0.05) # Abrir el nivel puede trabar un cuadro, y no debe gastarse el tiempo ahi
	if _queda > 0.0:
		_queda -= delta
		return
	todo.modulate.a -= delta / desvanecer
	if todo.modulate.a <= 0.0:
		_terminar()

# Se queda con esas teclas para que la pausa no despierte al nivel antes de tiempo
func _input(event: InputEvent) -> void:
	if visible and LA_QUITAN.any(func(accion): return event.is_action_pressed(accion)):
		_queda = 0.0
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if visible:
		_terminar()

func _terminar() -> void:
	hide()
	get_tree().paused = false

func _ajustar() -> void:
	var veces := maxf(floorf(minf(todo.size.x / MEDIDA.x, todo.size.y / MEDIDA.y)), 1.0)
	lienzo.scale = Vector2(veces, veces)
	lienzo.position = ((todo.size - MEDIDA * veces) / 2.0).floor()
