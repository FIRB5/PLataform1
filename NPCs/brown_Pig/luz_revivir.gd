extends AnimatedSprite2D

# La luz sobre el enemigo que esta reviviendo el puerco marron. Se borra al terminar

func _ready() -> void:
	animation_finished.connect(queue_free)
	play(&"luz")
