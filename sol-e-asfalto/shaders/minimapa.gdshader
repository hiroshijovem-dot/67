shader_type canvas_item;
uniform sampler2D mapa : repeat_disable, filter_linear;
uniform vec2 centro = vec2(0.5);
uniform vec2 escala = vec2(0.1);
uniform float giro = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float c = cos(giro), s = sin(giro);
	vec2 w = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec3 col = texture(mapa, clamp(centro + w * escala, vec2(0.001), vec2(0.999))).rgb;
	col *= mix(1.0, 0.72, smoothstep(0.72, 1.0, d));
	COLOR = vec4(col, 1.0 - smoothstep(0.975, 1.0, d));
}
