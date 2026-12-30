extends Area2D

# Para enemigos que no son solidos: las bolas solo chocan con cuerpos solidos, asi que esta zona
# les avisa que tocaron a su enemigo, y explotan como si hubieran chocado con el

func _ready() -> void:
	area_entered.connect(_on_area_entered)

# En la capa Ataque solo estan las bolas del mago
func _on_area_entered(bola: Area2D) -> void:
	var enemigo: CollisionObject2D = get_parent()
	bola.body_shape_entered.emit(enemigo.get_rid(), enemigo, 0, 0)
