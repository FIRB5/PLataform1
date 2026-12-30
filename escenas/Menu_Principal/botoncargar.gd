extends Button
@export var controladorpartida: ControladorPartida
@export var boton_jugar: Button

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pressed.connect(_cargar) # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _cargar():
	controladorpartida.cargar_partida()
	boton_jugar.jugar()
