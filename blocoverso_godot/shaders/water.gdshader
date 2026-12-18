shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// COLOR.rgb = cor do mar (bioma e profundidade), COLOR.a = profundidade (0 raso, 1 fundo)
// UV2.x = espuma (perto de areia e pedra), UV2.y = rugosidade do bioma
uniform float time = 0.0;
uniform float wind = 0.0;
uniform vec3 sky_color : source_color = vec3(0.6, 0.8, 1.0);

varying vec3 w_pos;

void vertex() {
	float deep = 0.25 + 0.75 * COLOR.a;
	float amp = (0.03 + 0.09 * deep) * UV2.y * (1.0 + 0.6 * wind);
	w_pos = VERTEX;
	if (NORMAL.y > 0.5) {
		vec2 p = VERTEX.xz;
		float a1 = p.x * 0.9 + p.y * 0.35 + time * 1.3;
		float a2 = p.x * 0.4 - p.y * 0.8 + time * 0.9;
		float a3 = p.x * 2.1 + p.y * 1.7 + time * 2.4;
		float h = 0.6 * sin(a1) + 0.4 * sin(a2) + 0.25 * sin(a3);
		VERTEX.y += amp * h;
		vec2 g = vec2(
			0.6 * 0.9 * cos(a1) + 0.4 * 0.4 * cos(a2) + 0.25 * 2.1 * cos(a3),
			0.6 * 0.35 * cos(a1) - 0.4 * 0.8 * cos(a2) + 0.25 * 1.7 * cos(a3));
		NORMAL = normalize(vec3(-amp * g.x, 1.0, -amp * g.y));
		w_pos = VERTEX;
	}
}

void fragment() {
	float pulse = 0.7 + 0.3 * sin(time * 1.8 + w_pos.x * 0.8 + w_pos.z * 0.5);
	float foam = clamp(UV2.x, 0.0, 1.0) * pulse;
	vec3 col = mix(COLOR.rgb, vec3(0.96, 0.99, 1.0), foam);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(col, sky_color, fres * 0.5);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	METALLIC = 0.0;
	ALPHA = mix(0.55, 0.9, clamp(COLOR.a, 0.0, 1.0));
	ALPHA = mix(ALPHA, 0.92, foam);
}
