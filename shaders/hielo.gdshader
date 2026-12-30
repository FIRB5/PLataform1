shader_type canvas_item;

// Filtro azul de los enemigos congelados: cambia el color y conserva las luces y sombras
uniform vec3 color_hielo : source_color = vec3(0.42, 0.78, 1.0);
uniform float fuerza : hint_range(0.0, 1.0) = 0.85;

void fragment() {
	float luz = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, color_hielo * (luz * 1.1 + 0.22), fuerza);
}
