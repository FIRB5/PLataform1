extends Control

# Antorcha de la esquina: la llama se encoge segun el tiempo que le queda al fuego del mago.
# Si lleva los dos, el que usa se ve grande y el otro chico debajo, con la tecla para cambiar.
# Al atacar, un filtro negro tapa la grande y baja hasta quitarse cuando ya se puede atacar otra vez.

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

var _reloj: float = 0.0

@onready var activa: Sprite2D = $Activa
@onready var otra: Control = $Otra
@onready var dibujo_otra: Sprite2D = $Otra/Dibujo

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

func _fila(queda: float) -> int:
	if queda <= 0.0:
		return FILA_APAGADA
	if queda <= FUEGO_MAGO.BRASAS:
		return FILA_BRASAS
	var parte := (queda - FUEGO_MAGO.BRASAS) / (1.0 - FUEGO_MAGO.BRASAS)
	return clampi(int((1.0 - parte) * LLAMAS), 0, LLAMAS - 1)
