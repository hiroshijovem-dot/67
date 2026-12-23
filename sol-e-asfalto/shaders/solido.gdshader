shader_type spatial;
// Material das coisas "solidas": usa so a cor dos vertices.
// COLOR.a < 1 = parte que acende a noite. UV2.x = brilho. UV2.y = balanco do vento.
global uniform float noite;
uniform float acende = 3.2;
varying float brilho;
// roupa molhada: quanto (0..1) e ate que altura a agua chegou
uniform float agua = 0.0;
uniform float agua_y = 2.0;
uniform float interno = 0.0; // luz rebatida, so nos moveis de dentro
varying float alt;
varying vec3 loc;
void vertex() {
	brilho = UV2.x;
	alt = VERTEX.y;
	loc = VERTEX;
	if (UV2.y > 0.0) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.x += sin(TIME * 1.4 + p.x * 0.13 + p.z * 0.09) * UV2.y * 0.28;
		VERTEX.z += cos(TIME * 1.1 + p.z * 0.17) * UV2.y * 0.18;
	}
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.18, brilho);
	SPECULAR = mix(0.25, 0.6, brilho);
	if (agua > 0.0) {
		// a borda molhada sobe irregular pelo tecido; escorridos verticais secam por ultimo
		float borda = sin(loc.x * 31.0) * 0.03 + sin(loc.z * 27.0 + loc.x * 11.0) * 0.03;
		float fio = 0.5 + 0.5 * sin(loc.x * 70.0 + sin(loc.y * 9.0) * 2.0) * sin(loc.z * 64.0);
		float w = (1.0 - smoothstep(agua_y - 0.08, agua_y + 0.08, alt + borda)) * smoothstep(0.0, 0.55, agua + (fio - 0.5) * 0.35);
		ALBEDO = c * mix(1.0, 0.42, w);
		ROUGHNESS = mix(ROUGHNESS, 0.13, w);
		SPECULAR = mix(SPECULAR, 0.75, w);
	}
	EMISSION = c * (1.0 - COLOR.a) * mix(0.25, acende, noite) + c * interno;
}
