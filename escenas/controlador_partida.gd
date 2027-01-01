class_name ControladorPartida
extends Node

@export var partida: DatosPartida

var _ruta: String = "user://partida.tres"


func guardar_partida():
	# Repetir un nivel de antes no hace perder el avance
	var guardada := leer_partida()
	partida.nivel = maxi(ControladorGlobal.nivel, guardada.nivel if guardada else 1)
	partida.muertes = ControladorGlobal.muertes
	partida.total = ControladorGlobal.total
	partida.gastado = ControladorGlobal.gastado
	partida.nivel_de_compra = ControladorGlobal.nivel_de_compra
	partida.compras = ControladorGlobal.compras.duplicate()
	
	ResourceSaver.save(partida, _ruta)
	
	
func cargar_partida():
	var guardada := leer_partida()
	if guardada:
		partida = guardada
		
		ControladorGlobal.nivel = partida.nivel
		ControladorGlobal.muertes = partida.muertes
		ControladorGlobal.total = partida.total
		ControladorGlobal.gastado = partida.gastado
		ControladorGlobal.nivel_de_compra = partida.nivel_de_compra
		ControladorGlobal.compras = partida.compras.duplicate()


# La que esta guardada, sin cargarla. Es null si todavia no hay
func leer_partida() -> DatosPartida:
	if not ResourceLoader.exists(_ruta):
		return null
	return ResourceLoader.load(_ruta, "", ResourceLoader.CACHE_MODE_IGNORE) as DatosPartida


# Empieza de cero, y borra el avance guardado
func nueva_partida() -> void:
	ControladorGlobal.nivel = 1
	ControladorGlobal.muertes = 0
	ControladorGlobal.total = 0
	ControladorGlobal.gastado = 0
	ControladorGlobal.nivel_de_compra = 0
	ControladorGlobal.compras = {}
	partida = DatosPartida.new()
	partida.nivel = 1
	ResourceSaver.save(partida, _ruta)
