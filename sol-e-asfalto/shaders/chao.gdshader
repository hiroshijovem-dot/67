shader_type spatial;
// Chao: UV2.x = tipo. 0 calcada, 1 calcadao, 2 grama, 3 areia, 4 terra, 5 cimento, 6 rocha,
// 7 asfalto liso, 8 rua com faixas (UV = metros transversal/longitudinal, COLOR.r > 0.5 = avenida, UV2.y = comprimento)
global uniform float noite;
global uniform float molhado;
varying vec3 wp;
// sala aberta agora: o terreno nao aparece dentro dela
uniform mat4 sala_inv;
uniform vec3 sala_c;
uniform vec3 sala_meia = vec3(0.0);
varying flat vec3 fixo;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float ns(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fx(float x, float a, float b, float e) { return smoothstep(a - e, a + e, x) * (1.0 - smoothstep(b - e, b + e, x)); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; fixo = vec3(UV2, COLOR.r); }
void fragment() {
	if (sala_meia.x > 0.0) {
		vec3 qs = abs((sala_inv * vec4(wp, 1.0)).xyz - sala_c);
		if (all(lessThan(qs, sala_meia))) discard;
	}
	int t = int(fixo.x + 0.5);
	vec2 p = wp.xz;
	float e = clamp(fwidth(p.x) + fwidth(p.y), 0.01, 1.0);
	float det = 1.0 - smoothstep(0.25, 0.9, e);
	float n = ns(p * 0.35) * 0.6 + ns(p * 1.7) * 0.4;
	float fino = mix(0.5, ns(p * 7.0) * 0.55 + ns(p * 19.0) * 0.45, 1.0 - smoothstep(0.03, 0.2, e));
	vec3 c = vec3(0.4);
	float rug = 0.95;
	if (t == 0) {
		vec2 q = fract(p / 1.4);
		float j = 1.0 - fx(q.x, 0.02, 0.98, e * 0.5) * fx(q.y, 0.02, 0.98, e * 0.5);
		c = vec3(0.36, 0.33, 0.29) * (0.86 + 0.16 * n + 0.1 * h1(floor(p / 1.4)));
		c = mix(c, c * 0.62, j * det);
	} else if (t == 1) {
		// calcadao: escamas em arco, preto/areia/terracota
		vec2 q = UV * vec2(0.42, 0.42);
		float li = floor(q.y * 2.0);
		vec2 s = vec2(fract(q.x + 0.5 * mod(li, 2.0)) - 0.5, fract(q.y * 2.0));
		float d = length(vec2(s.x, s.y * 0.5));
		float ed = clamp(fwidth(UV.x) * 0.42, 0.01, 0.4);
		float a = fx(d, 0.34, 0.48, ed) + fx(d, 0.0, 0.18, ed);
		vec3 b = mix(vec3(0.72, 0.66, 0.54), vec3(0.1, 0.1, 0.11), a);
		b = mix(b, vec3(0.55, 0.2, 0.1), fx(d, 0.0, 0.09, ed));
		c = mix(vec3(0.42, 0.38, 0.31), b, 1.0 - smoothstep(0.25, 0.9, ed * 2.0)) * (0.88 + 0.2 * fino);
	} else if (t == 2) {
		c = mix(vec3(0.12, 0.215, 0.055), vec3(0.24, 0.31, 0.085), n) * (0.75 + 0.5 * fino);
		c = mix(c, vec3(0.3, 0.22, 0.11), smoothstep(0.72, 0.9, ns(p * 0.12)) * 0.5);
	} else if (t == 3) {
		c = mix(vec3(0.72, 0.56, 0.35), vec3(0.83, 0.69, 0.46), n) * (0.92 + 0.12 * fino);
		float um = smoothstep(-0.1, -1.0, wp.y);
		c = mix(c, c * vec3(0.5, 0.48, 0.5), um); rug = mix(0.95, 0.35, um);
	} else if (t == 4) {
		c = mix(vec3(0.33, 0.19, 0.1), vec3(0.45, 0.29, 0.16), n) * (0.8 + 0.35 * fino);
	} else if (t == 5) {
		vec2 q = fract(p / 5.0);
		float j = 1.0 - fx(q.x, 0.008, 0.992, e * 0.2) * fx(q.y, 0.008, 0.992, e * 0.2);
		c = vec3(0.33, 0.315, 0.29) * (0.75 + 0.35 * n); c = mix(c, c * 0.6, j * det);
	} else if (t == 6) {
		c = mix(vec3(0.2, 0.17, 0.14), vec3(0.36, 0.31, 0.25), n) * (0.7 + 0.5 * ns(p * 0.9 + wp.y));
	} else {
		c = vec3(0.135, 0.132, 0.138) * (0.8 + 0.45 * n) * (0.85 + 0.3 * fino);
		c = mix(c, vec3(0.085), smoothstep(0.62, 0.72, ns(p * 0.21 + 7.0)) * 0.55); // remendos
		rug = 0.85;
		if (t == 8) {
			float larg = fixo.z > 0.5 ? 17.0 : 11.0; float comp = fixo.y;
			float x = UV.x; float y = UV.y; float ax = abs(x);
			float ee = clamp(fwidth(UV.x), 0.01, 0.5); float ey = clamp(fwidth(UV.y), 0.01, 1.0);
			float fim = min(y, comp - y);
			float m = 0.0; float am = 0.0;
			float corpo = step(6.6, fim);
			// eixo amarelo
			if (larg > 14.0) am = (fx(ax, 0.1, 0.24, ee)) * corpo;
			else am = fx(x, -0.07, 0.07, ee) * corpo * fx(fract(y / 6.0), 0.2, 0.7, ey / 6.0);
			// divisoria de faixas nas avenidas
			if (larg > 14.0) m = fx(ax, larg * 0.25 - 0.4, larg * 0.25 - 0.26, ee) * corpo * fx(fract(y / 6.0), 0.2, 0.65, ey / 6.0);
			m = max(m, fx(ax, larg * 0.5 - 0.5, larg * 0.5 - 0.38, ee) * corpo * 0.8);
			// faixa de pedestre e linha de retencao
			float zb = fx(fim, 1.2, 4.2, ey) * fx(fract(x / 1.1), 0.25, 0.78, ee / 1.1) * step(ax, larg * 0.5 - 0.5);
			m = max(m, zb);
			float lado = (y < comp * 0.5) ? step(0.2, -x) : step(0.2, x);
			m = max(m, fx(fim, 5.4, 5.85, ey) * lado * step(ax, larg * 0.5 - 0.5));
			float gasto = 0.55 + 0.45 * smoothstep(0.25, 0.6, ns(p * 2.3));
			c = mix(c, vec3(0.68), m * gasto);
			c = mix(c, vec3(0.75, 0.42, 0.04), am * gasto);
			// trilho escuro dos pneus
			c *= 1.0 - 0.14 * fx(abs(fract(ax / (larg > 14.0 ? larg * 0.25 : larg * 0.5)) - 0.5), 0.18, 0.32, 0.06) * det;
		}
	}
	float poca = molhado * smoothstep(0.35, 0.7, ns(p * 0.3 + 3.0)) * float(t != 2 && t != 3);
	c *= 1.0 - 0.35 * molhado;
	ALBEDO = c;
	ROUGHNESS = mix(rug, 0.08, max(poca, molhado * 0.35 * float(t >= 7)));
	SPECULAR = mix(0.2, 0.7, max(poca, molhado * 0.4));
}
