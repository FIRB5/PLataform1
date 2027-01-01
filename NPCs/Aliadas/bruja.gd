extends "res://NPCs/Aliadas/aliada.gd"

# Bruja: mientras acompana al mago le lanza su fuego cada cierto tiempo, y se lo deja completo.
# Solo lo hace si le hace falta, y no le cambia el fuego que esta usando.
# Si el mago usa el mismo fuego que ella, pelea a su lado:
# - Cada vez que el ataca, ella lanza una bola igual hacia el mismo lado
# - Si un enemigo se le acerca al mago por la espalda, ella le dispara sin que se lo pidan

const FUEGO_MAGO = preload("res://escenas/Fuego_Mago/fuego_mago.gd")
const CHISPA = preload("res://NPCs/Aliadas/chispa_bruja.tscn")

@export var fuego: FUEGO_MAGO.Tipo = FUEGO_MAGO.Tipo.ROJO
@export var descanso: float = 20.0 # Segundos entre una recarga y la siguiente
@export var alcance: float = 64.0 # Pixeles a los que se lo puede lanzar. Son 4 bloques
@export var cuida_espalda: float = 48.0 # A cuantos pixeles detras del mago les dispara a los enemigos. Son 3 bloques
@export var descanso_espalda: float = 1.0 # Segundos entre un disparo y otro al cuidarle la espalda

const CUADRO_LANZAR = 4 # Cuadro de "magia" en el que suelta el fuego
const LLENO = 0.9 # Si le queda mas que esta parte, no le hace falta
const MANO = Vector2(9, 0)
const LEJOS_PARA_ATACAR = 96.0 # Si se quedo mas atras que esto, no ataca
const ALTO_BOLA = 8.0

var _tiempo_descanso: float = 0.0
var _por_lanzar: bool = false
var _tiempo_espalda: float = 0.0

@onready var sonido_magia: AudioStreamPlayer2D = $SonidoMagia

func _ready() -> void:
	super()
	add_to_group("brujas")

func _ayudar(delta: float) -> void:
	_cuidar_espalda(delta)
	_tiempo_descanso = maxf(_tiempo_descanso - delta, 0.0)
	if _por_lanzar:
		if animacion.animation != &"magia" or animacion.frame >= CUADRO_LANZAR:
			_por_lanzar = false
			_lanzar_fuego()
	elif _tiempo_descanso <= 0.0 and _le_hace_falta():
		_tiempo_descanso = descanso
		_por_lanzar = true
		_empezar_magia()

func _le_hace_falta() -> bool:
	return _mago.fuego.fraccion(fuego) < LLENO and _a_la_vista(_mago, alcance)

func _empezar_magia() -> void:
	_mirar(signf(_mago.global_position.x - global_position.x))
	animacion.play(&"magia")

func _lanzar_fuego() -> void:
	var chispa := CHISPA.instantiate()
	chispa.preparar(_mago, fuego)
	get_parent().add_child(chispa)
	chispa.global_position = global_position + Vector2(MANO.x * _lado(), MANO.y)
	sonido_magia.play()

# --- Pelear junto al mago ---

# La llama el mago cuando sale su bola
func atacar_con_el(tipo: FUEGO_MAGO.Tipo, lado: int) -> void:
	if tipo == fuego and _puede_pelear():
		_lanzar_bola(lado)

func _cuidar_espalda(delta: float) -> void:
	_tiempo_espalda = maxf(_tiempo_espalda - delta, 0.0)
	if _tiempo_espalda > 0.0 or _mago.fuego.activo != fuego or not _mago.fuego.tiene(fuego) or not _puede_pelear():
		return
	var enemigo := _enemigo_detras()
	if enemigo:
		_tiempo_espalda = descanso_espalda
		_lanzar_bola(1 if enemigo.global_position.x > global_position.x else -1)

# Solo si va con el, a pie y cerca
func _puede_pelear() -> bool:
	return _acompana() and _estado != Estado.REUNIRSE and not _mago.escoba and _a_la_vista(_mago, LEJOS_PARA_ATACAR)

# El mas cercano a la espalda del mago, a la altura a la que sale la bola de ella y sin una pared en medio
func _enemigo_detras() -> Node2D:
	var atras := -1.0 if _mago.animacion.flip_h else 1.0
	var mano := global_position.y + MANO.y
	var zona_atras := Rect2(_mago.global_position.x, mano - ALTO_BOLA / 2.0, atras * cuida_espalda, ALTO_BOLA).abs()
	var elegido: Node2D = null
	var cerca := INF
	for enemigo: Node2D in get_tree().get_nodes_in_group("enemigos"):
		var caja: Rect2 = enemigo.caja_cuerpo()
		var lejos := absf(caja.get_center().x - _mago.global_position.x)
		if lejos < cerca and caja.intersects(zona_atras) and enemigo.se_le_puede_pegar(fuego == FUEGO_MAGO.Tipo.AZUL) and _despejado(global_position, Vector2(caja.get_center().x, mano)):
			elegido = enemigo
			cerca = lejos
	return elegido

# La misma bola que lanza el mago con ese fuego
func _lanzar_bola(lado: int) -> void:
	_mirar(lado)
	animacion.play(&"magia")
	animacion.frame = CUADRO_LANZAR
	_mago.agregar_bola(fuego, lado, global_position + Vector2(MANO.x * lado, MANO.y))
	sonido_magia.play()
