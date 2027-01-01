extends Button


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pressed.connect(_salir)

func _salir():
	# Lo que tarda en oirse el sonido del boton
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()
