extends Control

# Muestra las teclas o los botones de Xbox, segun lo ultimo que se uso. Mando los lee de la configuracion del
# proyecto: si los cambias alla, aqui tambien cambian

const A_PIE = [
	[["ui_left", "ui_right"], "CAMINAR"],
	[["saltar"], "SALTAR"],
	[["atacar"], "ATACAR"],
	[["cambiar_fuego"], "CAMBIAR FUEGO"],
	[["ui_up"], "ENTRAR Y COMPRAR"],
	[["pausar"], "PAUSA"],
	[["reiniciar"], "REINICIAR: MANTENER"],
]
const EN_ESCOBA = [
	[["saltar"], "SALTA A LA ESCOBA"],
	[["ui_left", "ui_right", "ui_up", "ui_down"], "VOLAR"],
	[["cambiar_pose"], "POSE: TOCAR"],
	[["cambiar_pose"], "LADO FIJO: MANTENER"],
	[["esquivar"], "ESQUIVAR"],
	[["ui_down", "+", "saltar"], "SOLTARSE"],
	[["ui_up", "+", "saltar"], "SALIR DE UN SALTO"],
]

func _ready() -> void:
	Mando.cambio.connect(_llenar_todo)
	_llenar_todo()

func primer_boton() -> Button:
	return $Volver

func _llenar_todo() -> void:
	_llenar($APie, A_PIE)
	_llenar($EnEscoba, EN_ESCOBA)

func _llenar(tabla: GridContainer, filas: Array) -> void:
	for anterior in tabla.get_children():
		anterior.free()
	for fila in filas:
		var teclas := HBoxContainer.new()
		teclas.add_theme_constant_override("separation", 2)
		for accion: String in fila[0]:
			if accion == "+":
				teclas.add_child(_letrero(accion))
				continue
			for boton in Mando.botones(accion):
				teclas.add_child(_tecla(boton))
		tabla.add_child(teclas)
		tabla.add_child(_letrero(fila[1]))

func _letrero(texto: String) -> Label:
	var letrero := Label.new()
	letrero.text = texto
	letrero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return letrero

func _tecla(boton: Dictionary) -> PanelContainer:
	var fondo := StyleBoxTexture.new()
	fondo.texture = boton.dibujo
	fondo.set_texture_margin_all(3)
	fondo.content_margin_left = 4
	fondo.content_margin_right = 3
	fondo.content_margin_top = 0
	fondo.content_margin_bottom = 4
	var tecla := PanelContainer.new()
	tecla.custom_minimum_size = Vector2(15, 15)
	tecla.add_theme_stylebox_override("panel", fondo)
	var letra := _letrero(boton.letra)
	letra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letra.add_theme_color_override("font_color", boton.color)
	letra.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	tecla.add_child(letra)
	return tecla
