extends Area2D

@export var velocidad: float = 300.0 # Pixeles por segundo. El mago corre a 200
@export var dano_minimo: int = 5
@export var dano_maximo: int = 6
@export var congela: float = 0.0 # Segundos que congela al enemigo. En 0 es fuego normal
@export var tiempo_vida: float = 2.0 # Segundos antes de desaparecer si no choca con nada

# Capa 6: las plataformas delgadas, fijas o moviles. Las bolas las atraviesan
const CAPA_PLATAFORMA = 1 << 5
const CAPA_MONEDA = 4

var direccion: int = -1 # -1 izquierda, 1 derecha. El sprite original mira a la izquierda
var _exploto: bool = false

@onready var animacion: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	body_shape_entered.connect(_on_body_shape_entered)
	if congela > 0.0:
		set_collision_mask_value(CAPA_MONEDA, true)
		area_entered.connect(_on_area_entered)
	animacion.flip_h = direccion > 0
	animacion.play("vuelo")

func _physics_process(delta: float) -> void:
	if _exploto:
		return

	position.x += direccion * velocidad * delta
	tiempo_vida -= delta
	if tiempo_vida <= 0.0:
		queue_free()

# Con el RID se distinguen las plataformas fijas de los muros, que son del mismo mapa
func _on_body_shape_entered(rid: RID, cuerpo: Node2D, _forma_cuerpo: int, _forma_bola: int) -> void:
	# Si toca dos cosas a la vez, solo cuenta la primera
	if _exploto or PhysicsServer2D.body_get_collision_layer(rid) & CAPA_PLATAFORMA:
		return
	_explotar()

	var dano := randi_range(dano_minimo, dano_maximo)
	if congela > 0.0:
		if cuerpo.has_method("recibir_hielo"):
			cuerpo.recibir_hielo(dano, congela, direccion)
	elif cuerpo.has_method("recibir_golpe"):
		cuerpo.recibir_golpe(dano, direccion)

# La azul congela las monedas que toca. La roja las atraviesa
func _on_area_entered(area: Area2D) -> void:
	var moneda := area.get_parent()
	if not _exploto and moneda.has_method("congelar") and moneda.congelar():
		_explotar()

func _explotar() -> void:
	_exploto = true
	animacion.play("impacto")
	animacion.animation_finished.connect(queue_free)
