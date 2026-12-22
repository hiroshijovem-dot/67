shader_type spatial;
// Fachadas: UV em "celulas" (1 = uma janela x um andar). UV2 = (semente, estilo).
global uniform float noite;
global uniform vec3 cor_ceu;
varying vec3 wp;
varying flat vec2 fixo; // semente e estilo: precisam ser constantes na face, senao o sorteio vira chiado
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; fixo = UV2; }
float faixa(float x, float a, float b, float e) { return smoothstep(a - e, a + e, x) * (1.0 - smoothstep(b - e, b + e, x)); }
void fragment() {
	vec3 tinta = pow(COLOR.rgb, vec3(2.2));
	vec2 id = floor(UV);
	vec2 f = fract(UV);
	float sem = floor(fixo.x * 8.0) / 8.0;
	int est = int(fixo.y + 0.5);
	vec2 fw = fwidth(UV);
	float e = clamp(max(fw.x, fw.y), 0.004, 0.3);
	float det = 1.0 - smoothstep(0.35, 0.9, max(fw.x, fw.y));
	float r = h1(id + sem * 7.13);
	float r2 = h1(id.yx + sem * 3.7 + 11.0);
	float rb = h1(vec2(sem, 3.1));
	vec3 parede = tinta;
	float vid = 0.0;      // mascara do vidro
	float som = 0.0;      // sombra do recuo
	vec2 g0 = vec2(0.2, 0.3); vec2 g1 = vec2(0.8, 0.82);
	float limiar = 0.42;
	vec3 moldura = mix(tinta, vec3(0.9), 0.55);
	if (est == 1) { g0 = vec2(-0.1, 0.34); g1 = vec2(1.1, 0.86); limiar = 0.5; }
	else if (est == 2) { g0 = vec2(0.03, 0.05); g1 = vec2(0.97, 0.97); limiar = 0.55; }
	else if (est == 3) { g0 = vec2(0.1, 0.04); g1 = vec2(0.9, 0.8); limiar = 0.4; }
	else if (est == 4) { g0 = vec2(0.12, 0.72); g1 = vec2(0.88, 0.9); limiar = 0.2; }
	else if (est == 5) { g0 = vec2(0.3, 0.36); g1 = vec2(0.7, 0.78); limiar = 0.5; }
	else if (est == 7 || est == 8) { g0 = vec2(2.0); g1 = vec2(3.0); }
	vid = faixa(f.x, g0.x, g1.x, e) * faixa(f.y, g0.y, g1.y, e);
	float mol = faixa(f.x, g0.x - 0.05, g1.x + 0.05, e) * faixa(f.y, g0.y - 0.05, g1.y + 0.04, e) - vid;
	vec3 vidro = vec3(0.035, 0.06, 0.075);
	float aceso = step(r, limiar) * noite;
	vec3 luz = mix(vec3(1.0, 0.66, 0.3), vec3(0.75, 0.9, 1.0), step(0.78, r2)) * (0.5 + 0.7 * r2);
	vec3 emi = vec3(0.0);
	if (est == 0 || est == 5) {
		// caixilho no meio, persiana parcialmente fechada
		float cx = faixa(f.x, 0.485, 0.515, e);
		float pers = step(1.0 - r2 * 0.55, (f.y - g0.y) / (g1.y - g0.y));
		vidro = mix(vidro, moldura * 0.6, max(cx, pers * 0.85));
		luz *= (1.0 - pers * 0.6);
		if (est == 0 && rb > 0.55) { // venezianas coloridas
			float ven = (faixa(f.x, g0.x - 0.16, g0.x - 0.03, e) + faixa(f.x, g1.x + 0.03, g1.x + 0.16, e)) * faixa(f.y, g0.y, g1.y, e);
			vec3 cv = 0.45 * mix(vec3(0.05, 0.3, 0.3), vec3(0.4, 0.16, 0.05), step(0.78, rb));
			parede = mix(parede, cv * (0.8 + 0.2 * step(0.5, fract(f.y * 14.0))), ven);
		}
	}
	if (est == 1) {
		float mx = faixa(fract(f.x * 2.0), 0.0, 0.05, e * 2.0);
		vidro = mix(vidro, vec3(0.25), mx * 0.7);
		mol = faixa(f.y, 0.3, 0.34, e) + faixa(f.y, 0.86, 0.9, e);
	}
	if (est == 2) {
		parede = mix(vec3(0.2), tinta, 0.4);
		vidro = tinta * 0.16 + vec3(0.01, 0.02, 0.03);
		vidro = mix(vidro, tinta * 0.35, faixa(f.y, 0.0, 0.22, e));
		mol = 0.0;
	}
	if (est == 3) {
		float cx = faixa(fract(f.x * 3.0), 0.0, 0.05, e * 3.0);
		vidro = mix(vidro, vec3(0.7), cx * 0.6);
		vidro = mix(vidro, vec3(0.55, 0.5, 0.42), step(r2, 0.4) * step(f.x, 0.42) * 0.8);
	}
	if (est == 4) {
		float on = 0.5 + 0.5 * sin(UV.x * 6.2831 * 14.0);
		parede = tinta * mix(0.86, 0.72 + 0.32 * on, det);
		parede *= 1.0 - 0.25 * smoothstep(0.35, 0.0, UV.y) - 0.12 * h1(vec2(floor(UV.x * 7.0), sem));
	}
	if (est == 8) {
		float on = smoothstep(0.2, 0.8, 0.5 + 0.5 * sin(UV.x * 6.2831 * 9.0));
		parede = tinta * mix(0.88, 0.7 + 0.36 * on, det);
	}
	if (est == 5) {
		vec2 b = vec2(UV.x * 11.0, UV.y * 17.0); b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 bf = fract(b);
		float rej = 1.0 - faixa(bf.x, 0.06, 0.94, 0.06) * faixa(bf.y, 0.1, 0.9, 0.1);
		vec3 tj = tinta * (0.8 + 0.35 * h1(floor(b)));
		parede = mix(tinta * 0.95, mix(tj, vec3(0.42, 0.38, 0.33), rej * 0.6), det);
		moldura = vec3(0.35);
	}
	if (est == 6) {
		// loja: porta de aco ou vitrine, com letreiro
		float lj = floor(UV.x);
		float tp = h1(vec2(lj, sem));
		vec3 cl = 0.55 + 0.45 * cos(6.2831 * (h1(vec2(lj + 5.0, sem)) + vec3(0.0, 0.33, 0.67)));
		cl = pow(cl, vec3(1.6)) * 0.8;
		vid = faixa(f.x, 0.07, 0.93, e) * faixa(f.y, 0.04, 0.68, e);
		if (tp < 0.38) {
			vidro = mix(vec3(0.32), cl, 0.25) * (0.75 + 0.25 * step(0.5, fract(f.y * 22.0)));
			aceso = 0.0; som = 1.0;
		} else {
			vidro = mix(vec3(0.05, 0.07, 0.08), vec3(0.28, 0.24, 0.18), 0.5 * step(f.y, 0.22 + 0.16 * h1(vec2(floor(UV.x * 9.0), sem))));
			vidro = mix(vidro, vec3(0.12), faixa(f.x, 0.49, 0.51, e));
			aceso = noite * step(0.5, tp); luz = vec3(1.0, 0.82, 0.55) * 0.9;
		}
		float let = faixa(f.x, 0.05, 0.95, e) * faixa(f.y, 0.74, 0.95, e);
		float gl = step(0.35, h1(vec2(floor(UV.x * 13.0), lj + sem))) * faixa(f.x, 0.2, 0.8, e) * faixa(f.y, 0.8, 0.89, e) * faixa(fract(UV.x * 13.0), 0.12, 0.88, 0.05);
		vec3 cs = mix(cl, vec3(0.95), gl * det);
		parede = mix(parede, cs, let);
		emi += cs * let * noite * step(0.3, tp) * 1.3;
		mol = 0.0;
	}
	if (est != 6 && est != 4 && est != 8) parede *= 0.93 + 0.1 * h1(floor(wp.xz * 0.7) + floor(wp.y * 0.6));
	parede *= 1.0 - 0.18 * smoothstep(1.2, 0.0, UV.y) * float(est != 2);
	// sombra falsa no topo e na lateral da janela: da profundidade
	float rec = vid * (1.0 - faixa(f.x, g0.x + 0.05, 2.0, 0.03) * faixa(f.y, -1.0, g1.y - 0.07, 0.03));
	vec3 v = normalize(VIEW);
	float fr = pow(1.0 - clamp(dot(v, NORMAL), 0.0, 1.0), 3.0);
	vec3 refl = pow(cor_ceu, vec3(2.2)) * (0.35 + 0.5 * r) * (0.35 + 0.65 * f.y);
	if (est == 6) refl *= 0.35;
	vidro = mix(vidro, refl, (0.22 + 0.6 * fr) * (1.0 - som));
	vidro *= 1.0 - 0.55 * rec * float(est != 2);
	vec3 col = mix(parede, moldura, clamp(mol, 0.0, 1.0) * 0.75);
	col = mix(col, vidro, vid);
	float area = (min(g1.x, 1.0) - max(g0.x, 0.0)) * (g1.y - g0.y);
	if (est == 6) area = 0.5;
	if (est >= 7) area = 0.0;
	vec3 media = mix(tinta * 0.92, vidro, area * 0.85);
	ALBEDO = mix(media, col, det);
	emi += luz * aceso * vid * (1.0 - 0.4 * rec) * 1.15;
	EMISSION = mix(luz * noite * limiar * area * 0.6, emi, det);
	ROUGHNESS = mix(0.9, 0.12, vid * det * (1.0 - som));
	SPECULAR = mix(0.2, 0.7, vid * det * (1.0 - som));
}
