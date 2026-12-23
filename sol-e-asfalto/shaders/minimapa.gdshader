shader_type canvas_item;
// Recorta a maquete 3D num circulo, com borda sombreada e um brilho leve de lente.
uniform sampler2D mapa : repeat_disable, filter_linear;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec3 col = texture(mapa, UV).rgb;
	col *= mix(1.0, 0.6, smoothstep(0.7, 1.0, d));
	col += vec3(0.1, 0.11, 0.1) * smoothstep(0.35, 1.0, d) * smoothstep(0.1, -0.9, p.y) * smoothstep(1.0, 0.9, d);
	COLOR = vec4(col, 1.0 - smoothstep(0.975, 1.0, d));
}
