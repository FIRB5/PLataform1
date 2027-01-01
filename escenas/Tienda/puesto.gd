extends Node2D

# Una caja de la tienda, con lo que se vende encima y su precio

const ROJO = Color(0.91, 0.361, 0.314)
const AMARILLO = Color(1.0, 0.91, 0.541)
const VERDE = Color(0.56, 0.93, 0.54)

var articulo: Resource # Es null si la caja esta vacia
var vendido: bool = false
var gratis: bool = false # Cuando la princesa invita
var _reloj: float = 0.0

@onready var icono: Sprite2D = $Icono
@onready var resplandor: Sprite2D = $Resplandor
@onready var precio: HBoxContainer = $Precio
@onready var cuanto: Label = $Precio/Cuanto
@onready var moneda: TextureRect = $Precio/Moneda
@onready var tuyo: Label = $Tuyo
@onready var _alto: float = icono.position.y

func surtir(nuevo: Resource) -> void:
	articulo = nuevo
	vendido = false
	gratis = false
	_reloj = randf() * TAU
	if articulo:
		icono.texture = articulo.icono
	mostrar(false)

func se_vende() -> bool:
	return articulo != null and not vendido

func cuesta() -> int:
	return 0 if gratis else articulo.precio

# El precio da un brinco al cambiar
func regalar() -> void:
	gratis = true
	mostrar(false)
	precio.pivot_offset = precio.size / 2.0
	precio.scale = Vector2(1.0, 1.6)
	create_tween().tween_property(precio, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func mostrar(elegido: bool) -> void:
	icono.visible = se_vende()
	icono.frame = int(elegido)
	precio.visible = se_vende()
	resplandor.visible = se_vende() and elegido
	tuyo.visible = vendido
	if articulo:
		cuanto.text = "GRATIS" if gratis else str(articulo.precio)
		cuanto.add_theme_color_override("font_color", VERDE if gratis else AMARILLO if cuesta() <= ControladorGlobal.dinero() else ROJO)
		moneda.visible = not gratis

# Flota un poco
func _process(delta: float) -> void:
	_reloj += delta * 4.0
	icono.position.y = _alto + roundf(sin(_reloj))
