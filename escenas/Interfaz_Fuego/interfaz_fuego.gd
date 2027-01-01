extends Control

# Antorcha de la esquina: la llama se encoge segun el tiempo que le queda al fuego del mago.
# Si lleva los dos, el que usa se ve grande y el otro chico debajo, con la tecla para cambiar.
# Al atacar, un filtro negro tapa la grande y baja hasta quitarse cuando ya se puede atacar otra vez.
# Volando en una escoba, abajo sale tambien la tecla de esquivar, con el mismo filtro, y la de la pose: su dibujo es
# como va el mago y hacia donde dispara, y el candado sale mientras no se voltean.

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")
const MEDIDORES = [
	preload("res://sprites/Antorchas/medidor_rojo (32x48).png"),
	preload("res://sprites/Antorchas/medidor_azul (32x48).png"),
]
# Filas de los dibujos: 8 llamas de mayor a menor, las brasas y apagada
const LLAMAS = 8
const FILA_BRASAS = 8
const FILA_APAGADA = 9
# Donde empieza cada fila dentro de su cuadro y donde termina el mango: lo que recorre el filtro
const PUNTAS = [11, 13, 15, 17, 19, 21, 23, 25, 20, 28]
const BASE = 45
const ALTO_EVASION = 20 # Del dibujo de esquivar
const LUGAR_EVASION = 285.0 # Debajo de la otra antorcha
const LUGAR_EVASION_ARRIBA = 170.0 # Si no lleva otra
const BAJO_EVASION = 120.0 # Lo que va la pose mas abajo que esquivar
const ANCHO_TECLA = 28.0

var _reloj: float = 0.0

@onready var activa: Sprite2D = $Activa
@onready var otra: Control = $Otra
@onready var dibujo_otra: Sprite2D = $Otra/Dibujo
@onready var evasion: Control = $Evasion
@onready var dibujo_evasion: Sprite2D = $Evasion/Dibujo
@onready var pose: Control = $Pose
@onready var dibujo_pose: Sprite2D = $Pose/Dibujo
@onready var candado: Sprite2D = $Pose/Candado

func _ready() -> void:
	Mando.cambio.connect(_poner_botones)
	_poner_botones()

func _process(delta: float) -> void:
	_reloj += delta
	var mago := _buscar_mago()
	visible = mago != null
	if not mago:
		return

	var fuego = mago.fuego
	_dibujar(activa, fuego, fuego.activo)
	_dibujar_recarga(mago)
	otra.visible = fuego.tiene(fuego.otro_tipo())
	_dibujar(dibujo_otra, fuego, fuego.otro_tipo())
	_dibujar_evasion(mago)
	_dibujar_pose(mago)

func _poner_botones() -> void:
	_poner_boton(otra, &"cambiar_fuego")
	_poner_boton(evasion, &"esquivar")
	_poner_boton(pose, &"cambiar_pose")

# La tecla o el boton de Xbox para esa accion, segun lo ultimo que se uso
func _poner_boton(en: Control, accion: StringName) -> void:
	var tecla: Panel = en.get_node("Tecla")
	var boton: TextureRect = en.get_node("Boton")
	var cual: Dictionary = Mando.botones(accion)[0]
	tecla.visible = not Mando.con_control
	boton.visible = Mando.con_control
	var letra: Label = tecla.get_node("Letra")
	letra.text = cual.letra
	# Las que llevan una palabra son mas anchas
	var palabra := letra.get_theme_font("font").get_string_size(cual.letra, HORIZONTAL_ALIGNMENT_LEFT, -1, letra.get_theme_font_size("font_size"))
	tecla.size.x = maxf(ANCHO_TECLA, ceilf(palabra.x) + 14.0)
	tecla.position.x = -tecla.size.x / 2.0
	letra.size.x = tecla.size.x
	boton.texture = cual.dibujo
	boton.get_node("Letra").text = cual.letra
	boton.get_node("Letra").add_theme_color_override("font_color", cual.color)

# Cada nivel trae su propio mago, y al cambiar de nivel el anterior tarda un momento en borrarse
func _buscar_mago() -> Node2D:
	for mago in get_tree().get_nodes_in_group("personajes"):
		if not mago.is_queued_for_deletion():
			return mago
	return null

func _dibujar(antorcha: Sprite2D, fuego: Node2D, tipo: FUEGO_MAGO.Tipo) -> void:
	antorcha.texture = MEDIDORES[tipo]
	antorcha.frame_coords = Vector2i(int(_reloj * 10.0) % antorcha.hframes, _fila(fuego.fraccion(tipo)))

# Sin fuego no hay ataque que esperar, asi que tampoco hay filtro
func _dibujar_recarga(mago: Node2D) -> void:
	var falta: float = mago.fraccion_recarga() if mago.fuego.tiene_alguno() else 0.0
	activa.material.set_shader_parameter("linea", lerpf(BASE, PUNTAS[activa.frame_coords.y], falta))

# Solo volando
func _dibujar_evasion(mago: Node2D) -> void:
	evasion.visible = mago.escoba != null
	if not evasion.visible:
		return
	evasion.position.y = LUGAR_EVASION if otra.visible else LUGAR_EVASION_ARRIBA
	dibujo_evasion.material.set_shader_parameter("linea", roundf(lerpf(ALTO_EVASION, 0.0, mago.escoba.fraccion_vuelta())))

func _dibujar_pose(mago: Node2D) -> void:
	pose.visible = mago.escoba != null
	if not pose.visible:
		return
	pose.position.y = evasion.position.y + BAJO_EVASION
	dibujo_pose.frame = mago.escoba.pose()
	dibujo_pose.flip_h = mago.escoba.lado_frente() > 0 # El dibujo mira a la izquierda
	candado.visible = mago.escoba.fija()

func _fila(queda: float) -> int:
	if queda <= 0.0:
		return FILA_APAGADA
	if queda <= FUEGO_MAGO.BRASAS:
		return FILA_BRASAS
	var parte := (queda - FUEGO_MAGO.BRASAS) / (1.0 - FUEGO_MAGO.BRASAS)
	return clampi(int((1.0 - parte) * LLAMAS), 0, LLAMAS - 1)
