extends "res://NPCs/Aliadas/aliada.gd"

# Princesa: al unirse cubre al mago con un escudo que aguanta un golpe de lo que sea.
# - Darselo le cuesta la vida, a menos que en este intento haya una puerta de la tienda, aunque todavia no salga
# - Si entra con el a la tienda, todo es gratis y ella desaparece. Si la puerta se va sin ella, muere
# - Con la pluma de fenix revive solo si la mataron, no si murio por dar su escudo

const ESCUDO = preload("res://NPCs/Aliadas/escudo.tscn")

@export var escudos: int = 1 # Cuantos puede dar en cada intento
@export var alcance: float = 64.0 # Pixeles a los que se lo puede poner

const CUADRO_CUBRIR = 4 # Cuadro de "magia" en el que aparece el escudo

var _por_cubrir: bool = false

func _ready() -> void:
	super()
	add_to_group("princesas")

func _ayudar(_delta: float) -> void:
	if _por_cubrir:
		if animacion.animation != &"magia" or animacion.frame >= CUADRO_CUBRIR:
			_por_cubrir = false
			_mago.cubrir(ESCUDO.instantiate())
	elif escudos <= 0:
		if not _haciendo_magia() and not _hay_puerta():
			_morir()
	elif not _mago.escudo and _mago._inmune <= 0.0 and _a_la_vista(_mago, alcance) and not _otra_lo_cubre():
		escudos -= 1
		_por_cubrir = true
		_mirar(signf(_mago.global_position.x - global_position.x))
		animacion.play(&"magia")

# El mago solo puede llevar un escudo. Si otra princesa ya se lo esta poniendo, guarda el suyo para despues
func _otra_lo_cubre() -> bool:
	return get_tree().get_nodes_in_group("aliadas").any(func(otra):
		return otra != self and "_por_cubrir" in otra and otra._por_cubrir and otra._mago == _mago and otra._acompana())

func _hay_puerta() -> bool:
	return get_tree().get_nodes_in_group("puertas_tienda").any(func(puerta): return puerta.sigue_ahi())

# --- La tienda ---

# La usa la puerta: entra con el mago si ya lo acompana
func acompana_a(mago: Node2D) -> bool:
	return _mago == mago and _acompana()

func entrar_a_la_tienda() -> void:
	_exponerse(false)
	set_physics_process(false)

# Si revive, trae solo los escudos que le quedaban
func _morir() -> void:
	_inicio.ajustes.escudos = escudos
	if escudos <= 0 and not _hay_puerta():
		_inicio.escena = ""
	super()
