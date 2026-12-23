shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Maquete do minimapa. UV2.x = 1 nas paredes (UV em metros), 0 em telhados e chao.
global uniform float noite;
uniform sampler2D mapa : source_color, repeat_disable, filter_linear;
uniform bool chao = false;
uniform vec3 jogadora = vec3(0.0);
uniform float furo = 16.0;
varying vec3 wp;
varying vec3 wn;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() { wp = VERTEX; wn = NORMAL; }
void fragment() {
	vec3 c;
	float acesa = 0.0;
	if (chao) {
		// quatro amostras: a textura nao tem mipmap
		vec2 dx = dFdx(UV) * 0.3; vec2 dy = dFdy(UV) * 0.3;
		c = (texture(mapa, UV + dx + dy).rgb + texture(mapa, UV + dx - dy).rgb + texture(mapa, UV - dx + dy).rgb + texture(mapa, UV - dx - dy).rgb) * 0.25;
		c *= 0.62 + 0.42 * clamp(dot(wn, normalize(vec3(-0.5, 0.8, 0.35))), 0.0, 1.0);
	} else {
		// abre um buraco pontilhado nos predios que tampam a jogadora
		vec3 o = CAMERA_POSITION_WORLD;
		vec3 d = jogadora - o;
		float k = dot(wp - o, d) / dot(d, d);
		if (k < 0.985 && wp.y > jogadora.y + 1.0) {
			float r = length(wp - o - d * k);
			float alfa = smoothstep(furo * 0.55, furo, r);
			if (alfa < 0.99 && alfa < h1(floor(FRAGCOORD.xy)) + 0.02) discard;
		}
		c = pow(COLOR.rgb, vec3(2.2));
		float l = clamp(dot(wn, normalize(vec3(-0.5, 0.8, 0.35))), 0.0, 1.0);
		c *= 0.62 + 0.62 * l;
		if (UV2.x > 0.5) {
			// andares e janelas, sumindo quando ficam menores que um pixel
			vec2 q = UV / vec2(4.0, 3.1);
			float e = clamp(max(fwidth(q.x), fwidth(q.y)), 0.0, 1.0);
			vec2 f = fract(q);
			float jan = step(0.2, f.x) * step(f.x, 0.8) * step(0.3, f.y) * step(f.y, 0.85) * step(0.0, UV.y) * (1.0 - smoothstep(0.35, 0.8, e));
			c *= 1.0 - 0.45 * jan;
			c *= mix(0.7, 1.0, smoothstep(-1.0, 7.0, UV.y));
			acesa = jan * step(0.55, h1(floor(q) + 3.0)) * noite;
		}
	}
	c *= mix(vec3(1.0), vec3(0.4, 0.48, 0.72), noite);
	ALBEDO = mix(c, vec3(1.0, 0.68, 0.25), acesa);
}
