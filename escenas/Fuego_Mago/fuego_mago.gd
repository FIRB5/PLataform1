extends Node2D

# El fuego que lleva el mago: cuanto le queda de cada color, cual usa y la llama de su baston.
# Vive dentro del mago, asi que al morir o cambiar de nivel se pierde solo.

enum Tipo { ROJO, AZUL }

@export var duracion_rojo: float = 60.0 # Segundos
@export var duracion_azul: float = 45.0
@export var duracion_azul_con_rojo: float = 30.0 # Lo que dura el azul si tambien lleva el rojo

# Con esta parte del tiempo o menos ya solo quedan brasas
const BRASAS = 0.1

const LLAMAS = [
	preload("res://sprites/Antorchas/baston_rojo (11x13).png"),
	preload("res://sprites/Antorchas/baston_azul (11x13).png"),
]
# Punta del baston en cada cuadro, desde el centro del mago y mirando a la izquierda
const PUNTAS = {
	&"idle": [Vector2(-1.5, -7)],
	&"run": [Vector2(-1.5, -7), Vector2(-2.5, -8), Vector2(-3.5, -8), Vector2(-4.5, -7), Vector2(-3.5, -6)],
	&"jump": [Vector2(-0.5, -10), Vector2(-0.5, -10)],
	&"attack": [Vector2(3, -10), Vector2(-7, -2), Vector2(-5.5, -6)],
	&"attack_azul": [Vector2(3, -10), Vector2(-7, -2), Vector2(-5.5, -6)],
}
# En este cuadro del ataque la punta ya esta dibujada en llamas
const CUADRO_EN_LLAMAS = 1

var activo: Tipo = Tipo.ROJO # El que lanza al atacar
var _tiempo: Array[float] = [0.0, 0.0] # Segundos que le quedan al rojo y al azul
var _reloj: float = 0.0
# Donde esta la punta del baston cuando vuela con una bruja, desde el centro de los dos. En INF no vuela
var punta_volando: Vector2 = Vector2.INF

@onready var llama: Sprite2D = $Llama
@onready var humo: AnimatedSprite2D = $Humo
@onready var animacion: AnimatedSprite2D = get_parent().get_node("Animacion")

func _ready() -> void:
	humo.animation_finished.connect(humo.hide)

func _physics_process(delta: float) -> void:
	var ritmo_azul := duracion_azul / duracion_azul_con_rojo if tiene(Tipo.ROJO) else 1.0
	_tiempo[Tipo.ROJO] = maxf(_tiempo[Tipo.ROJO] - delta, 0.0)
	_tiempo[Tipo.AZUL] = maxf(_tiempo[Tipo.AZUL] - delta * ritmo_azul, 0.0)
	# Si se acabo el que usaba y le queda el otro, pasa a ese
	if not tiene(activo):
		cambiar()

func _process(delta: float) -> void:
	_reloj += delta
	_dibujar()

func tiene(tipo: Tipo) -> bool:
	return _tiempo[tipo] > 0.0

func tiene_alguno() -> bool:
	return tiene(Tipo.ROJO) or tiene(Tipo.AZUL)

# De 1 (recien tomado) a 0 (apagado)
func fraccion(tipo: Tipo) -> float:
	return _tiempo[tipo] / _duracion(tipo)

# Lo llena por completo. Si no llevaba ese color, empieza a usarlo
func tomar(tipo: Tipo) -> void:
	if not tiene(tipo):
		activo = tipo
	_tiempo[tipo] = _duracion(tipo)

# Tambien lo llena, pero si ya usaba otro fuego no se lo cambia
func recargar(tipo: Tipo) -> void:
	var usaba := activo
	tomar(tipo)
	if tiene(usaba):
		activo = usaba

# Pasa al otro fuego, solo si lo lleva
func cambiar() -> void:
	var otro := otro_tipo()
	if tiene(otro):
		activo = otro

func otro_tipo() -> Tipo:
	return Tipo.AZUL if activo == Tipo.ROJO else Tipo.ROJO

func apagar() -> void:
	_tiempo = [0.0, 0.0]

# Al intentar atacar sin fuego
func humear() -> void:
	if not humo.visible:
		humo.show()
		humo.play("humo")

# Donde esta la punta del baston en el nivel
func punta_baston() -> Vector2:
	return to_global(_punta())

func _duracion(tipo: Tipo) -> float:
	return duracion_rojo if tipo == Tipo.ROJO else duracion_azul

func _punta() -> Vector2:
	if punta_volando != Vector2.INF:
		return punta_volando
	if not PUNTAS.has(animacion.animation):
		return Vector2.ZERO
	var punta: Vector2 = PUNTAS[animacion.animation][animacion.frame]
	return Vector2(-punta.x, punta.y) if animacion.flip_h else punta

func _dibujar() -> void:
	# El dibujo se apoya en la punta, y crece hacia arriba
	llama.position = _punta() + Vector2(0.0, -5.5)
	humo.position = llama.position
	llama.flip_h = animacion.flip_h

	var en_llamas := String(animacion.animation).begins_with("attack") and animacion.frame == CUADRO_EN_LLAMAS
	llama.visible = tiene(activo) and not en_llamas
	if not llama.visible:
		return
	llama.texture = LLAMAS[activo]
	llama.frame_coords = Vector2i(int(_reloj * 10.0) % llama.hframes, _tamano())

# 0 grande, 1 mediana, 2 chica y 3 brasa
func _tamano() -> int:
	var queda := fraccion(activo)
	if queda <= BRASAS:
		return 3
	return 0 if queda > 0.66 else 1 if queda > 0.33 else 2
