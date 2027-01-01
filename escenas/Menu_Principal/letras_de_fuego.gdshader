shader_type canvas_item;

// Pinta las letras blancas de amarillo a rojo, de arriba a abajo. La sombra, que es oscura, se queda igual
uniform float alto = 28.0; // Pixeles que miden las letras
uniform float desde = 12.0; // Donde empiezan, contando el espacio de los acentos

const vec3 COLORES[6] = {
	vec3(1.0, 0.925, 0.667), vec3(1.0, 0.839, 0.431), vec3(0.98, 0.667, 0.275),
	vec3(0.91, 0.455, 0.204), vec3(0.784, 0.275, 0.157), vec3(0.588, 0.165, 0.133)
};

varying float altura;

void vertex() {
	altura = VERTEX.y;
}

void fragment() {
	if (COLOR.r > 0.8) {
		COLOR.rgb = COLORES[clamp(int((altura - desde) / alto * 6.0), 0, 5)];
	}
}
