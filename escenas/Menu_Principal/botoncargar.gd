extends Button
@export var controladorpartida: ControladorPartida
@export var boton_jugar: Button
@export var selector_niveles: Control

@onready var detalle: Label = $Detalle

# Sin partida guardada no hay nada que continuar
func _ready() -> void:
	pressed.connect(_cargar)
	var partida := controladorpartida.leer_partida()
	visible = partida != null
	if partida:
		detalle.text = "NIVEL %d - %s" % [_nivel(partida), texto_muertes(partida.muertes)]

func _cargar():
	controladorpartida.cargar_partida()
	ControladorGlobal.nivel = _nivel(controladorpartida.partida)
	boton_jugar.jugar()

# Si ya termino el juego, vuelve al ultimo nivel
func _nivel(partida: DatosPartida) -> int:
	return clampi(partida.nivel, 1, selector_niveles.cuantos())

func texto_muertes(muertes: int) -> String:
	return "1 MUERTE" if muertes == 1 else "%d MUERTES" % muertes
