extends Button

@export var escena_principal: PackedScene

# La llaman Nueva partida, Continuar y cada nivel
func jugar():
	get_tree().change_scene_to_packed(escena_principal)

# Los niveles que tiene la escena principal, sin tener que abrirla
func niveles() -> Array:
	var escena := escena_principal.get_state()
	for i in escena.get_node_property_count(0):
		if escena.get_node_property_name(0, i) == &"niveles":
			return escena.get_node_property_value(0, i)
	return []
