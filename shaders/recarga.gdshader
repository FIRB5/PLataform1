shader_type canvas_item;

// Filtro negro de la recarga: oscurece la antorcha desde "linea" hasta su base
uniform float linea = 48.0; // Fila del cuadro donde empieza lo oscuro. En 48 no se ve
uniform float alto_cuadro = 48.0;
uniform float fuerza : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float fila = mod(floor(UV.y / TEXTURE_PIXEL_SIZE.y), alto_cuadro);
	if (fila >= linea) {
		COLOR.rgb *= 1.0 - fuerza;
	}
}
