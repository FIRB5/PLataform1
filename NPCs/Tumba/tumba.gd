extends Node2D

# Marca invisible que deja un enemigo al morir. Cuando el puerco marron pasa por ella, lo revive.
# Cuelga del nivel, asi que al reiniciarlo se borra

enum Tipo {
	PUERCO, # Verde, rojo o de ballesta, en el lugar donde empezo. Revive como esqueleto o fantasma
	VOLADOR, # Murcielago, donde murio. Revive como murcielago podrido
	CHIQUITO, # Igual, pero el podrido sale del cuerpo del murcielago chiquito
	JABALI, # Donde murio. Reviven dos murcielagos podridos
}

var tipo: Tipo = Tipo.PUERCO
var ocupada: bool = false # Ya hay un puerco marron reviviendolo

func _ready() -> void:
	add_to_group(&"tumbas")
