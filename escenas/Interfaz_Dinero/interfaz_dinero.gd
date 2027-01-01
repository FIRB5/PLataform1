extends Control

# El dinero para la tienda: la bolsa es el total de los niveles anteriores, y la moneda las de este nivel.
# Abajo se ven la alforja y la pluma de fenix, si las lleva. Cuando pierde o gasta, sale cuantas fueron.

const TIEMPO_CAMBIO = 1.2

var _antes: int
var _tween: Tween

@onready var total: Label = $Fondo/Total
@onready var del_nivel: Label = $Fondo/DelNivel
@onready var alforja: TextureRect = $Alforja
@onready var pluma: TextureRect = $Pluma
@onready var cambio: Label = $Cambio

func _ready() -> void:
	ControladorGlobal.dinero_actualizado.connect(_actualizar)
	ControladorGlobal.compras_actualizadas.connect(_actualizar)
	_antes = ControladorGlobal.dinero()
	cambio.hide()
	_actualizar()

func _actualizar() -> void:
	total.text = str(ControladorGlobal.total)
	del_nivel.text = "+%d" % ControladorGlobal.valen_del_nivel()
	alforja.visible = ControladorGlobal.tiene(&"alforja")
	pluma.visible = ControladorGlobal.tiene(&"pluma")
	pluma.position.x = alforja.position.x - (18.0 if alforja.visible else 0.0)
	var ahora := ControladorGlobal.dinero()
	if ahora < _antes:
		_mostrar_cambio(ahora - _antes)
	_antes = ahora

func _mostrar_cambio(cuanto: int) -> void:
	cambio.text = str(cuanto)
	cambio.show()
	cambio.modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(cambio, "position:y", 26.0, TIEMPO_CAMBIO).from(16.0)
	_tween.tween_property(cambio, "modulate:a", 0.0, TIEMPO_CAMBIO / 2.0).set_delay(TIEMPO_CAMBIO / 2.0)
	_tween.chain().tween_callback(cambio.hide)
