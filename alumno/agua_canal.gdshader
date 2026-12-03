shader_type spatial;

uniform vec3 color_oscuro : source_color = vec3(0.05, 0.16, 0.28);
uniform vec3 color_claro : source_color = vec3(0.11, 0.36, 0.56);
uniform vec3 color_banda : source_color = vec3(0.45, 0.78, 0.95);
uniform float velocidad_onda : hint_range(0.1, 4.0) = 1.1;
uniform float escala_onda : hint_range(0.2, 5.0) = 1.4;
uniform int bandas : hint_range(2, 8) = 2;
uniform float brillo_banda : hint_range(0.0, 1.0) = 0.45;
uniform float rugosidad : hint_range(0.05, 1.0) = 0.25;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Ondulación suave del canal en el eje Y
	float ola = sin(pos_mundo.x * escala_onda + TIME * velocidad_onda) * cos(pos_mundo.z * escala_onda - TIME * velocidad_onda * 0.8);
	VERTEX.y += ola * 0.06;
}

void fragment() {
	// Ondulación orgánica para romper la línea recta rígida
	float onda_x = sin(pos_mundo.z * 0.55 + TIME * velocidad_onda * 0.7) * 0.65;
	float onda_z = cos(pos_mundo.x * 0.48 - TIME * velocidad_onda * 0.6) * 0.65;

	float coord_patron = (pos_mundo.x + onda_x) * 0.16 + (pos_mundo.z + onda_z) * 0.12 + TIME * velocidad_onda * 0.06;
	float fase = fract(coord_patron * float(bandas) * 0.5);

	// Banda suave y no demasiado gruesa para que no tape el agua
	float mascara_banda = smoothstep(0.62, 0.85, fase);

	float gradiente = clamp(0.5 + 0.5 * sin(pos_mundo.x * escala_onda * 1.1 + onda_x - TIME * velocidad_onda * 0.8), 0.0, 1.0);
	vec3 base_agua = mix(color_oscuro, color_claro, gradiente);
	vec3 final_color = mix(base_agua, color_banda, mascara_banda * brillo_banda);

	// Pequeña perturbación de normal para que las luces respondan con más movimiento
	NORMAL = normalize(NORMAL + vec3(
		cos(pos_mundo.x * 1.8 + TIME * velocidad_onda) * 0.08,
		0.0,
		sin(pos_mundo.z * 1.8 - TIME * velocidad_onda) * 0.08
	));

	ALBEDO = final_color;
	ROUGHNESS = rugosidad;
	METALLIC = 0.2;
}