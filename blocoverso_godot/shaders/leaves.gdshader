shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Folhagem: recorte alfa (furos da textura) e balanco com o vento.
// O deslocamento depende da posicao no mundo, nao do bloco: folhas vizinhas se movem juntas,
// e as bordas dos blocos continuam encaixadas. O tronco nao se mexe (esta em outra malha).
uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform float time = 0.0;
uniform float roughness_v = 0.9;
// amplitude do balanco em blocos, e velocidade
uniform float sway_amp = 0.13;
uniform float sway_speed = 0.9;
// tremor rapido, bem pequeno, para a copa nao parecer de pedra
uniform float flutter_amp = 0.018;

void vertex() {
	vec3 wp = VERTEX;
	float t = time * sway_speed;
	// rajada lenta que passa pela floresta, em diagonal
	float gust = 0.6 + 0.4 * sin(t * 0.7 + wp.x * 0.09 + wp.z * 0.07);
	float sx = sin(t + wp.x * 0.35 + wp.z * 0.12);
	float sz = sin(t * 0.8 + wp.z * 0.3 - wp.x * 0.1 + 1.3);
	// tremor: cada regiao da copa treme na sua fase
	float fl = sin(time * 4.0 + wp.x * 2.1 + wp.y * 1.7 + wp.z * 1.9);
	VERTEX.x += sway_amp * gust * sx + flutter_amp * fl;
	VERTEX.z += sway_amp * 0.6 * gust * sz;
	VERTEX.y += flutter_amp * 0.5 * fl;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb * COLOR.rgb;
	ROUGHNESS = roughness_v;
}
