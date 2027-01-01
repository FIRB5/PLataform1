extends Button

# La puerta de un nivel, con su antorcha encima. Cerrada tiene candado y la antorcha apagada

const ABIERTA = preload("res://sprites/Menu/puerta_abierta.png")

func preparar(numero: int, monedas: int, cerrada: bool) -> void:
	disabled = cerrada
	focus_mode = Control.FOCUS_NONE if cerrada else Control.FOCUS_ALL
	$Numero.text = str(numero)
	$Monedas/Cuantas.text = str(monedas)
	$Monedas.visible = not cerrada
	$Candado.visible = cerrada
	$Antorcha.encendida = not cerrada
	if cerrada:
		$Numero.material = null
		$Numero.modulate = Color(0.35, 0.32, 0.42)

# Cuando el mago va a entrar
func abrir() -> void:
	var hueco := StyleBoxTexture.new()
	hueco.texture = ABIERTA
	for estado in [&"normal", &"hover", &"pressed", &"focus"]:
		add_theme_stylebox_override(estado, hueco)
	$Numero.hide()
	$Monedas.hide()
