extends Sprite2D

# Repite unos cuadros de una tira. Para los adornos del menu

@export var desde: int = 0
@export var cuantos: int = 1
@export var velocidad: float = 10.0 # Cuadros por segundo

var _tiempo: float = 0.0

func _process(delta: float) -> void:
	_tiempo += delta
	frame = desde + int(_tiempo * velocidad) % cuantos
