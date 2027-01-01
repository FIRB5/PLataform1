extends TextureRect

# La tecla que hay que presionar, o su boton si se juega con un control de Xbox

@export var accion: StringName = &"ui_up"

@onready var letra: Label = $Letra

func _ready() -> void:
	Mando.cambio.connect(_dibujar)
	_dibujar()

func _dibujar() -> void:
	var boton: Dictionary = Mando.botones(accion)[0]
	texture = boton.dibujo
	letra.text = boton.letra
	letra.add_theme_color_override("font_color", boton.color)
