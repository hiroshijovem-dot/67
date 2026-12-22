shader_type spatial;
// Material das coisas "solidas": usa so a cor dos vertices.
// COLOR.a < 1 = parte que acende a noite. UV2.x = brilho. UV2.y = balanco do vento.
global uniform float noite;
uniform float acende = 3.2;
varying float brilho;
void vertex() {
	brilho = UV2.x;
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
	EMISSION = c * (1.0 - COLOR.a) * mix(0.25, acende, noite);
}
