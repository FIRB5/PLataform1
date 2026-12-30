@tool
extends Node2D

# Fuego del escenario. Al pasar, el mago toma el fuego de una encendida,
# y enciende una apagada si todavia lleva fuego. Una encendida nunca se apaga.
# El origen es el centro de la base: se coloca justo donde empieza el suelo.

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")

enum Diseno { PARED, BRASERO, NICHO, CABEZA_DE_PUERCO }

@export var diseno: Diseno = Diseno.PARED:
	set(valor):
		diseno = valor
		_mostrar()
@export var color: FUEGO_MAGO.Tipo = FUEGO_MAGO.Tipo.ROJO: # Si empieza apagada tomara el color del mago
	set(valor):
		color = valor
		_mostrar()
@export var encendida: bool = true:
	set(valor):
		encendida = valor
		_mostrar()

# Un dibujo por diseno: primero el rojo y luego el azul
const DIBUJOS = [
	[preload("res://escenas/Antorcha/Dibujos/pared_rojo.tres"), preload("res://escenas/Antorcha/Dibujos/pared_azul.tres")],
	[preload("res://escenas/Antorcha/Dibujos/brasero_rojo.tres"), preload("res://escenas/Antorcha/Dibujos/brasero_azul.tres")],
	[preload("res://escenas/Antorcha/Dibujos/nicho_rojo.tres"), preload("res://escenas/Antorcha/Dibujos/nicho_azul.tres")],
	[preload("res://escenas/Antorcha/Dibujos/puerco_rojo.tres"), preload("res://escenas/Antorcha/Dibujos/puerco_azul.tres")],
]
const RESPLANDORES = [
	preload("res://sprites/Antorchas/resplandor_rojo (48x48).png"),
	preload("res://sprites/Antorchas/resplandor_azul (48x48).png"),
]
const CHISPAS = [preload("res://sprites/bola_fuego.png"), preload("res://sprites/bola_azul.png")]
# Centro de la llama de cada diseno, medido desde la base
const ALTURA_LLAMA = [-26.0, -23.0, -14.0, -25.0]

const VIAJE_CHISPA = 0.25 # Segundos que tarda la chispa en llegar al baston

var _mago: Node2D # El que esta pasando por aqui
var _destino_chispa: Node2D
var _viaje: float = 1.0 # De 0 a 1. En 1 la chispa ya llego
var _tiempo: float = 0.0

@onready var dibujo: AnimatedSprite2D = $Dibujo
@onready var resplandor: Sprite2D = $Resplandor
@onready var chispa: Sprite2D = $Chispa

func _ready() -> void:
	_mostrar()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	# Para que varias juntas no se muevan igual
	_tiempo = randf()
	dibujo.frame = randi_range(0, 7) if encendida else 0
	dibujo.animation_finished.connect(dibujo.play.bind("encendida"))
	$Zona.body_entered.connect(_on_zona_body_entered)
	$Zona.body_exited.connect(_on_zona_body_exited)

func _process(delta: float) -> void:
	_tiempo += delta
	resplandor.frame = int(_tiempo * 10.0) % resplandor.hframes
	_mover_chispa(delta)

# Mientras el mago este aqui, su fuego sigue completo
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_mago) or _mago._muerto:
		return
	if encendida:
		_mago.fuego.tomar(color)
	elif _mago.fuego.tiene_alguno():
		color = _mago.fuego.activo
		encendida = true
		dibujo.play("encender")

func _on_zona_body_entered(cuerpo: Node2D) -> void:
	if not cuerpo.is_in_group("personajes"):
		return
	_mago = cuerpo
	if encendida and not cuerpo._muerto:
		dibujo.play("dar")
		_lanzar_chispa(cuerpo)

func _on_zona_body_exited(cuerpo: Node2D) -> void:
	if cuerpo == _mago:
		_mago = null

# Tambien se usa en el editor, para ver la antorcha tal como quedara
func _mostrar() -> void:
	if not is_node_ready():
		return
	var llama := Vector2(0.0, ALTURA_LLAMA[diseno])
	dibujo.sprite_frames = DIBUJOS[diseno][color]
	dibujo.play("encendida" if encendida else "apagada")
	resplandor.texture = RESPLANDORES[color]
	resplandor.position = llama
	resplandor.visible = encendida
	chispa.texture = CHISPAS[color]

# --- La chispa que salta al baston. Es solo un adorno: el fuego ya se tomo ---

func _lanzar_chispa(mago: Node2D) -> void:
	_destino_chispa = mago
	_viaje = 0.0

func _mover_chispa(delta: float) -> void:
	if _viaje >= 1.0 or not is_instance_valid(_destino_chispa):
		chispa.hide()
		return
	_viaje = minf(_viaje + delta / VIAJE_CHISPA, 1.0)
	var desde := to_global(resplandor.position)
	chispa.global_position = desde.lerp(_destino_chispa.fuego.punta_baston(), _viaje) + Vector2(0.0, -40.0 * _viaje * (1.0 - _viaje))
	chispa.frame = int(_tiempo * 12.0) % 3
	chispa.show()
