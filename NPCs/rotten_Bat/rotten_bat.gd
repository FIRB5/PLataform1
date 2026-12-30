extends "res://NPCs/Voladores/murcielago_suelto.gd"

# Murcielago podrido: no duerme, siempre anda volando. El puerco marron lo hace aparecer donde murio un
# murcielago o un jabali. Cuando este muere, ya no revive

const ALTO_DIBUJO = 28.0
const CUADRO_SIN_CUERPO = 3 # De pig_Regreso. En los anteriores se ve el cuerpo del murcielago chiquito

func _ready() -> void:
	super()
	_colgado = true # No busca un techo
	_suelto = true
	_quedarse_bajo()

func aparecer(suelo: Vector2, desde_chiquito: bool) -> void:
	global_position = suelo - Vector2(0, ALTO_DIBUJO / 2.0 * scale.y)
	_empezar_cambio(&"pig_Regreso")
	if not desde_chiquito:
		animacion.frame = CUADRO_SIN_CUERPO

func _dejar_tumba() -> void:
	pass
