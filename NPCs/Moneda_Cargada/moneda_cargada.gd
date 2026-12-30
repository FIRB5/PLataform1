extends AnimatedSprite2D

# La moneda que un puerco lleva bajo el brazo. Es hija de su AnimatedSprite2D
# y copia su animacion, su cuadro y hacia donde mira

@export var tiempo_brillo: float = 2.2 # Segundos entre un destello y el siguiente

# Centro de la moneda en cada cuadro, medido desde el centro del dibujo
const CENTROS = {
	&"pig_Attack": [Vector2(12.5, 9.5), Vector2(12.5, 9.5), Vector2(11.5, 3.5), Vector2(11.5, 3.5), Vector2(12.5, 9.5)],
	&"pig_Attack_Up": [Vector2(12.5, 9.5), Vector2(12.5, 9.5), Vector2(11.5, 2.5), Vector2(11.5, 2.5), Vector2(12.5, 9.5)],
	&"pig_Block": [Vector2(11.5, 6.5)],
	&"pig_Fall": [Vector2(11.5, 7.5)],
	&"pig_Ground": [Vector2(12.5, 9.5)],
	&"pig_Hit": [Vector2(11.5, 5.5), Vector2(11.5, 6.5)],
	&"pig_Idle": [Vector2(11.5, 9.5), Vector2(11.5, 9.5), Vector2(11.5, 9.5), Vector2(11.5, 9.5), Vector2(11.5, 9.5), Vector2(11.5, 9.5), Vector2(11.5, 8.5), Vector2(11.5, 7.5), Vector2(11.5, 6.5), Vector2(11.5, 8.5), Vector2(11.5, 9.5)],
	&"pig_Jump": [Vector2(11.5, 7.5)],
	&"pig_Run": [Vector2(11.5, 7.5), Vector2(11.5, 8.5), Vector2(11.5, 9.5), Vector2(11.5, 7.5), Vector2(11.5, 8.5), Vector2(11.5, 9.5)],
}

var _espera: float = 0.0

@onready var brillo: AnimatedSprite2D = $Brillo
@onready var puerco: AnimatedSprite2D = get_parent()

func _ready() -> void:
	# Cada puerco brilla a su propio ritmo
	_espera = randf_range(0.3, tiempo_brillo)
	brillo.animation_finished.connect(brillo.hide)
	_copiar_puerco()

func _process(delta: float) -> void:
	_copiar_puerco()

	_espera -= delta
	if _espera <= 0.0:
		_espera = tiempo_brillo
		brillo.show()
		brillo.play("brillo")

# Donde esta la moneda en el nivel, para soltarla desde ahi
func centro() -> Vector2:
	return brillo.global_position

func _copiar_puerco() -> void:
	# Al morir ya no la lleva, asi que esa animacion no tiene dibujo
	if not CENTROS.has(puerco.animation):
		return

	animation = puerco.animation
	frame = puerco.frame
	flip_h = puerco.flip_h

	var lugar: Vector2 = CENTROS[animation][frame]
	brillo.position = Vector2(-lugar.x if flip_h else lugar.x, lugar.y)
	brillo.flip_h = flip_h
	# En el destello blanco de un golpe el brillo no se nota
	brillo.self_modulate.a = 0.0 if animation == &"pig_Hit" and frame == 0 else 1.0
