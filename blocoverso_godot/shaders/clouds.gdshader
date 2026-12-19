shader_type spatial;
// Nuvens macias, tipo fumaca: ruido fractal deformado por ele mesmo (domain warp), que forma fiapos
// e bordas irregulares. Sombra falsa: o lado voltado para o sol fica mais claro.
// O padrao vem das coordenadas do mundo (nao do plano), entao o plano pode seguir o jogador
// sem as nuvens deslizarem. O vento empurra o padrao com o tempo.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float time = 0.0;
uniform float wind = 2.0;          // blocos por segundo
uniform float scale = 0.022;       // tamanho das nuvens (menor = nuvens maiores)
uniform float cover = 0.55;        // quanto mais alto, menos ceu coberto
uniform float softness = 0.28;     // largura da borda macia
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.68, 0.76, 0.86, 1.0);

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (wpos.xz + vec2(time * wind, time * wind * 0.4)) * scale;
	// densidade da nuvem: o ruido empurra a si mesmo (domain warp), o que faz os fiapos de fumaca
	vec2 q = vec2(fbm(p), fbm(p + vec2(5.2, 1.3)));
	float d = fbm(p + 1.8 * q);
	float a = smoothstep(cover - softness * 0.5, cover + softness * 0.5, d);
	// ceu limpo: descarta antes da sombra, que e a segunda densidade (metade do custo do pixel)
	if (a < 0.01) {
		discard;
	}
	// sombra falsa: onde a densidade sobe na direcao do sol, a nuvem fica mais escura.
	// Reusa o deslocamento q ja calculado (a sombra so precisa ser parecida, e poupa dois ruidos por pixel)
	float d_sun = fbm(p + vec2(-0.05, 0.08) + 1.8 * q);
	float lit = clamp((d - d_sun) * 3.0 + 0.6, 0.0, 1.0);
	ALBEDO = mix(shade_color.rgb, cloud_color.rgb, lit);
	ALPHA = a * 0.9;
}
