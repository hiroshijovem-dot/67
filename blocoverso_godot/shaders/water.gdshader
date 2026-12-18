shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// COLOR.rgb = cor do mar (bioma e profundidade), COLOR.a = profundidade (0 raso, 1 fundo)
// UV2.x = espuma (perto de areia e pedra), UV2.y = rugosidade do bioma
uniform float time = 0.0;
uniform float wind = 0.0;
uniform vec3 sky_color : source_color = vec3(0.53, 0.77, 1.0);

varying vec3 w_pos;

// ondas: soma de senos em direcoes diferentes; devolve altura e gradiente
void wave(vec2 p, float t, out float h, out vec2 g) {
	float a1 = p.x * 0.9 + p.y * 0.35 + t * 1.3;
	float a2 = p.x * 0.4 - p.y * 0.8 + t * 0.9;
	float a3 = p.x * 2.1 + p.y * 1.7 + t * 2.4;
	float a4 = p.x * 3.7 - p.y * 2.9 + t * 3.1;
	h = 0.55 * sin(a1) + 0.35 * sin(a2) + 0.25 * sin(a3) + 0.12 * sin(a4);
	g = vec2(
		0.55 * 0.9 * cos(a1) + 0.35 * 0.4 * cos(a2) + 0.25 * 2.1 * cos(a3) + 0.12 * 3.7 * cos(a4),
		0.55 * 0.35 * cos(a1) - 0.35 * 0.8 * cos(a2) + 0.25 * 1.7 * cos(a3) - 0.12 * 2.9 * cos(a4));
}

void vertex() {
	float deep = 0.25 + 0.75 * COLOR.a;
	float amp = (0.05 + 0.12 * deep) * UV2.y * (1.0 + 0.6 * wind);
	w_pos = VERTEX;
	if (NORMAL.y > 0.5) {
		float h;
		vec2 g;
		// frequencia mais baixa que o bloco: ondas longas, sem o padrao de grade
		wave(VERTEX.xz * 0.45, time, h, g);
		VERTEX.y += amp * h;
		NORMAL = normalize(vec3(-amp * 0.45 * g.x, 1.0, -amp * 0.45 * g.y));
		w_pos = VERTEX;
	}
}

void fragment() {
	// espuma: faixa branca na praia, pulsando e correndo
	float pulse = 0.65 + 0.35 * sin(time * 2.0 + w_pos.x * 3.0 + w_pos.z * 2.0);
	float foam = clamp(UV2.x, 0.0, 1.0) * pulse;
	// brilho que oscila: pequenas variacoes de cor em cima da superficie
	float shim = 0.5 + 0.5 * sin(w_pos.x * 1.6 + time * 1.7) * sin(w_pos.z * 1.3 - time * 1.3);
	vec3 col = COLOR.rgb * (0.9 + 0.2 * shim);
	col = mix(col, vec3(0.96, 0.99, 1.0), foam);
	// reflexo do ceu: mais forte de longe (angulo rasante)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(col, sky_color, clamp(fres * 0.7 + 0.08, 0.0, 1.0));
	ROUGHNESS = 0.06 + 0.1 * UV2.y * (1.0 - COLOR.a * 0.5);
	SPECULAR = 0.7;
	METALLIC = 0.0;
	// raso: quase transparente (mostra a areia); fundo: mais opaco
	ALPHA = mix(0.5, 0.88, clamp(COLOR.a, 0.0, 1.0));
	ALPHA = mix(ALPHA, 0.94, foam);
}
