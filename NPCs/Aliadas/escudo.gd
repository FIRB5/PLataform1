extends AnimatedSprite2D

# El escudo de luz de la princesa, que tambien se vende en la tienda. El mago lo lleva hasta que algo lo golpea

var comprado: bool = false # El de la tienda no se pierde al morir: solo se gasta cuando se rompe

@onready var sonido_aparece: AudioStreamPlayer2D = $SonidoAparece
@onready var sonido_roto: AudioStreamPlayer2D = $SonidoRoto

func _ready() -> void:
	animation_finished.connect(_al_terminar)
	play(&"aparece")
	sonido_aparece.play()

# Se queda donde se rompio, en vez de seguir al mago
func romper() -> void:
	if comprado:
		ControladorGlobal.gastar(&"escudo")
	reparent(get_parent().get_parent())
	play(&"roto")
	sonido_roto.play()
	create_tween().tween_callback(queue_free).set_delay(sonido_roto.stream.get_length() + 0.1)

func _al_terminar() -> void:
	if animation == &"aparece":
		play(&"gira")
	else:
		hide()
