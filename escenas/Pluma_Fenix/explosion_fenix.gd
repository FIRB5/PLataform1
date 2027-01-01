extends Node2D

# La explosion de la pluma de fenix. Acompana al mago y quema a los enemigos que tenga cerca.
# - El dano se reparte en varias quemaduras: solo recibe todo el que se queda cerca hasta el final
# - El escudo del puerco rojo no la detiene. El esqueleto tirado no la siente, y al fantasma revivido solo lo empuja
# - No atraviesa paredes
# En "Diseno" se elige cual de las tres se ve

enum Diseno { AVE, ANILLO, TORBELLINO }

@export var diseno: Diseno = Diseno.AVE
@export var dano: int = 10 # En total
@export var duracion: float = 2.0 # Segundos
@export var quemaduras: int = 5 # En cuantas se reparte
@export var alcance: Vector2 = Vector2(32, 32) # Pixeles a cada lado del mago. 32 son 2 bloques
@export var sigue_al_mago: bool = true # Si no, se queda donde revivio

const CAPA_SOLIDO = 1
# Lo que va detras del mago y lo que va delante
const DIBUJOS = [
	[preload("res://sprites/Pluma_Fenix/Ave_atras (80x64).png"), preload("res://sprites/Pluma_Fenix/Ave_frente (80x64).png")],
	[preload("res://sprites/Pluma_Fenix/Anillo_atras (80x64).png"), preload("res://sprites/Pluma_Fenix/Anillo_frente (80x64).png")],
	[preload("res://sprites/Pluma_Fenix/Torbellino_atras (80x64).png"), preload("res://sprites/Pluma_Fenix/Torbellino_frente (80x64).png")],
]

var mago: Node2D
var _tiempo: float = 0.0
var _quemadas: int = 0

@onready var atras: Sprite2D = $Atras
@onready var frente: Sprite2D = $Frente
@onready var sonido: AudioStreamPlayer2D = $Sonido

func _ready() -> void:
	atras.texture = DIBUJOS[diseno][0]
	frente.texture = DIBUJOS[diseno][1]
	global_position = mago.global_position
	sonido.play()

func _physics_process(delta: float) -> void:
	if sigue_al_mago and is_instance_valid(mago) and not mago._muerto:
		global_position = mago.global_position
	while _quemadas < quemaduras and _tiempo >= _quemadas * duracion / quemaduras:
		_quemar()
		_quemadas += 1
	_tiempo += delta

	var cuadro := int(_tiempo / duracion * atras.hframes)
	visible = cuadro < atras.hframes
	if visible:
		atras.frame = cuadro
		frente.frame = cuadro
	elif not sonido.playing:
		queue_free()

func _quemar() -> void:
	# Repartido en enteros, para que al final sume justo el total
	var esta := roundi(float(dano) * (_quemadas + 1) / quemaduras) - roundi(float(dano) * _quemadas / quemaduras)
	var zona := Rect2(global_position - alcance, alcance * 2.0)
	for enemigo: Node2D in get_tree().get_nodes_in_group("enemigos"):
		var cuerpo: Rect2 = enemigo.caja_cuerpo()
		if not enemigo.se_le_puede_pegar(false) or not zona.intersects(cuerpo) or _hay_pared(cuerpo.get_center()):
			continue
		# El fantasma revivido es inmune, y hay que decirle hacia donde sale empujado. Para los demas, el fuego no
		# viene de ningun lado: asi el puerco rojo no lo puede tapar con su escudo
		var lado := 0
		if "inmune" in enemigo and enemigo.inmune:
			lado = 1 if cuerpo.get_center().x >= global_position.x else -1
		enemigo.recibir_golpe(esta, lado)

func _hay_pared(hasta: Vector2) -> bool:
	var ignorar: Array[RID] = []
	while true:
		var choque := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, hasta, CAPA_SOLIDO, ignorar))
		if not choque:
			return false
		if not choque.collider is CharacterBody2D:
			return true
		if ignorar.has(choque.rid):
			return false
		ignorar.append(choque.rid)
	return false
