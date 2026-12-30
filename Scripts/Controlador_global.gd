extends Node

signal muertes_actualizado

var muertes: int
var nivel: int

func sumar_muertes():
	muertes+= 1
	muertes_actualizado.emit()
