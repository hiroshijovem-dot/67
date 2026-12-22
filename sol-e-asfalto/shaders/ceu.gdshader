shader_type sky;
global uniform float noite;
uniform vec3 topo : source_color = vec3(0.1, 0.35, 0.7);
uniform vec3 horizonte : source_color = vec3(0.6, 0.8, 0.9);
uniform vec3 brilho_sol : source_color = vec3(1.0, 0.8, 0.5);
uniform float nuvens = 0.45;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float ns(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return ns(p) * 0.5 + ns(p * 2.03 + 3.1) * 0.27 + ns(p * 4.1 + 7.7) * 0.15 + ns(p * 8.3) * 0.08; }
void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(horizonte, topo, pow(y, 0.55));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += brilho_sol * (pow(s, 6.0) * 0.22 + pow(s, 60.0) * 0.35) * (1.0 - noite);
	if (!AT_CUBEMAP_PASS) {
		c += brilho_sol * smoothstep(0.9990, 0.9994, s) * 6.0 * (1.0 - noite);
		c += vec3(0.75, 0.82, 1.0) * smoothstep(0.9988, 0.9992, s) * 0.9 * noite;
		if (d.y > 0.0) {
			vec2 q = d.xz / (d.y + 0.12);
			vec2 g = floor(d.xz / (d.y + 0.6) * 420.0);
			c += vec3(step(0.9982, h1(g))) * noite * (0.4 + 0.6 * h1(g + 3.0)) * smoothstep(0.02, 0.3, d.y);
			float n = fbm(q * 1.1 + TIME * 0.006);
			float m = smoothstep(1.0 - nuvens, 1.18 - nuvens * 0.7, n + 0.16);
			float n2 = fbm(q * 1.1 + TIME * 0.006 + LIGHT0_DIRECTION.xz * 0.12);
			vec3 cn = mix(mix(horizonte, vec3(1.0), 0.6 * (1.0 - noite)), mix(topo, horizonte, 0.55), clamp((n2 - n) * 3.0 + 0.42, 0.0, 1.0));
			cn += brilho_sol * pow(s, 4.0) * 0.25 * (1.0 - noite);
			c = mix(c, cn, m * smoothstep(0.03, 0.22, d.y) * 0.88);
		}
	}
	if (d.y < 0.0) c = mix(horizonte, horizonte * 0.55, clamp(-d.y * 3.0, 0.0, 1.0));
	COLOR = c;
}
