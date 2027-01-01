extends Node

# Sabe si se juega con el teclado o con un control de Xbox, segun lo ultimo que se uso.
# Los letreros le preguntan que boton dibujar, y los golpes le piden que vibre.
# Los botones se leen del Mapa de Entrada del proyecto: si los cambias alla, los letreros tambien cambian.

signal cambio

# Los dibujos estan en sprites/Menu, y se cargan hasta que hacen falta
const TECLA = "tecla"
const REDONDO = "control_redondo"
const GATILLO = "control_gatillo"
const OSCURO = Color(0.196, 0.118, 0.235)
const FLECHAS = {&"ui_left": "←", &"ui_right": "→", &"ui_up": "↑", &"ui_down": "↓"}
const BOTONES = {
	JOY_BUTTON_A: ["A", "control_a"],
	JOY_BUTTON_B: ["B", "control_b"],
	JOY_BUTTON_X: ["X", "control_x"],
	JOY_BUTTON_Y: ["Y", "control_y"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", GATILLO],
	JOY_BUTTON_RIGHT_SHOULDER: ["RB", GATILLO],
	JOY_BUTTON_START: ["☰", REDONDO],
	JOY_BUTTON_BACK: ["⧉", REDONDO],
}
const GATILLOS = {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}
const CLAROS = [TECLA, "control_y"] # Los que llevan la letra oscura

var con_control: bool = false
var _aparato: int = 0 # Cual control, si hay varios conectados

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_al_conectar)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_aparato = event.device
		_usar(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		_usar(false)

func _al_conectar(aparato: int, conectado: bool) -> void:
	if aparato == _aparato and not conectado:
		_usar(false)

func _usar(control: bool) -> void:
	if control != con_control:
		con_control = control
		cambio.emit()

# Lo que hay que presionar para esa accion en lo que se esta usando: su letra, su dibujo y el color de la letra
func botones(accion: StringName) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if FLECHAS.has(accion):
		lista.append(_letrero(FLECHAS[accion], REDONDO if con_control else TECLA))
		return lista
	for evento in InputMap.action_get_events(accion):
		if not con_control:
			if evento is InputEventKey:
				lista.append(_letrero(_nombre(evento), TECLA))
		elif evento is InputEventJoypadButton and BOTONES.has(evento.button_index):
			lista.append(_letrero(BOTONES[evento.button_index][0], BOTONES[evento.button_index][1]))
		elif evento is InputEventJoypadMotion and GATILLOS.has(evento.axis):
			lista.append(_letrero(GATILLOS[evento.axis], GATILLO))
	if lista.is_empty():
		lista.append(_letrero("?", REDONDO))
	return lista

func vibrar(fuerza: float, segundos: float) -> void:
	if con_control:
		Input.start_joy_vibration(_aparato, fuerza, fuerza, segundos)

func _letrero(letra: String, dibujo: String) -> Dictionary:
	return {
		letra = letra,
		dibujo = load("res://sprites/Menu/%s.png" % dibujo),
		color = OSCURO if dibujo in CLAROS else Color.WHITE,
	}

func _nombre(evento: InputEventKey) -> String:
	var tecla: Key = evento.physical_keycode if evento.physical_keycode else evento.keycode
	return "ESPACIO" if tecla == KEY_SPACE else OS.get_keycode_string(tecla).to_upper()
