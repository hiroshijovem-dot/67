shader_type spatial;
// Lataria: UV.x = parte. 0 acabamento, 1 pintura, 2 vidro, 3 farol, 4 lanterna, 5 cromado, 6 giroflex vermelho, 7 giroflex azul, 8 pintura 2
global uniform float noite;
global uniform vec3 cor_ceu;
uniform vec3 pintura : source_color = vec3(0.8, 0.2, 0.1);
uniform vec3 pintura2 : source_color = vec3(0.95);
uniform float dano = 0.0;
uniform float freio = 0.0;
uniform float farol = 0.0;
uniform float sirene = 0.0;
varying float parte;
varying vec3 lp;
float h3(vec3 p) { return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }
void vertex() {
	parte = UV.x; lp = VERTEX;
	if (dano > 0.0) {
		vec3 q = floor(VERTEX * 1.6 + 0.5);
		VERTEX += (vec3(h3(q), h3(q + 5.0), h3(q + 9.0)) - 0.5) * 0.26 * dano;
	}
}
void fragment() {
	int t = int(parte + 0.5);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float fr = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	ROUGHNESS = 0.75; METALLIC = 0.0; SPECULAR = 0.3;
	vec3 em = vec3(0.0);
	vec3 ceu = pow(cor_ceu, vec3(2.2));
	if (t == 1 || t == 8) {
		c = (t == 1) ? pintura : pintura2;
		float suj = h3(floor(lp * 7.0)) * dano;
		c = mix(c, vec3(0.06, 0.05, 0.045), clamp(dano * 0.35 + suj * 0.4, 0.0, 0.8));
		ROUGHNESS = mix(0.22, 0.8, dano); SPECULAR = 0.6;
		em = ceu * fr * 0.16 * (1.0 - dano) * (1.0 - noite * 0.7);
	} else if (t == 2) { c = vec3(0.012, 0.018, 0.022); ROUGHNESS = 0.06; SPECULAR = 0.9; em = ceu * (fr * 0.5 + 0.035) * (1.0 - noite * 0.7); }
	else if (t == 3) { ROUGHNESS = 0.1; c = vec3(0.7, 0.72, 0.7); em = vec3(1.0, 0.9, 0.7) * farol * 4.0; }
	else if (t == 4) { ROUGHNESS = 0.2; c = vec3(0.35, 0.01, 0.01); em = vec3(1.0, 0.04, 0.02) * (farol * 0.7 + freio * 3.0); }
	else if (t == 5) { c = vec3(0.6); ROUGHNESS = 0.2; METALLIC = 0.7; em = ceu * 0.08; }
	else if (t == 6) { float s = step(0.5, fract(TIME * 2.6)); c = vec3(0.4, 0.02, 0.02); em = vec3(1.0, 0.05, 0.03) * s * sirene * 6.0; }
	else if (t == 7) { float s = step(0.5, fract(TIME * 2.6 + 0.5)); c = vec3(0.02, 0.06, 0.4); em = vec3(0.05, 0.2, 1.0) * s * sirene * 6.0; }
	ALBEDO = c; EMISSION = em;
}
