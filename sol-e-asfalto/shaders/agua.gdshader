shader_type spatial;
render_mode cull_disabled;
// Mar: COLOR.r = profundidade (0.2 linha d'agua, 1 fundo; menos de 0.2 = embaixo da areia)
global uniform float noite;
varying vec3 wp;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float ns(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float onda(vec2 p) { return ns(p * 0.12 + TIME * vec2(0.12, 0.2)) + 0.5 * ns(p * 0.35 - TIME * vec2(0.25, 0.1)) + 0.22 * ns(p * 1.1 + TIME * 0.5); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float raso = smoothstep(0.15, 0.4, COLOR.r);
	VERTEX.y += (sin(wp.x * 0.05 + TIME) + cos(wp.z * 0.07 + TIME * 0.8)) * mix(0.035, 0.09, raso);
}
void fragment() {
	vec2 p = wp.xz;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float k = 1.0 / (1.0 + dist * 0.012);
	float a = onda(p); float dx = onda(p + vec2(0.4, 0.0)) - a; float dz = onda(p + vec2(0.0, 0.4)) - a;
	vec3 nw = normalize(vec3(-dx * 1.6 * k, 1.0, -dz * 1.6 * k));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float d = max(0.0, (COLOR.r - 0.2) / 0.8);
	vec3 raso = vec3(0.09, 0.5, 0.45); vec3 meio = vec3(0.01, 0.2, 0.26); vec3 fundo = vec3(0.005, 0.06, 0.12);
	vec3 c = mix(raso, meio, smoothstep(0.02, 0.3, d)); c = mix(c, fundo, smoothstep(0.3, 1.0, d));
	// fiapos de espuma que chegam na praia em faixas, quebrados por ruido
	float rq = ns(p * 0.09 + 3.0) * 5.0 + ns(p * 0.33) * 1.6;
	float faixa = 0.5 + 0.5 * sin(d * 75.0 + TIME * 0.9 + rq);
	float renda = ns(p * 1.5 + vec2(TIME * 0.12, 0.0)) * 0.6 + ns(p * 4.1 - TIME * 0.2) * 0.4;
	float esp = smoothstep(0.86, 0.98, faixa) * smoothstep(0.34, 0.6, renda) * smoothstep(0.13, 0.03, d);
	esp = max(esp, smoothstep(0.022 + 0.012 * sin(TIME * 0.7 + rq), 0.0, d) * smoothstep(0.25, 0.55, renda));
	ALBEDO = mix(c, vec3(0.9), esp);
	ROUGHNESS = mix(0.07, 0.8, esp);
	SPECULAR = 0.6;
}
