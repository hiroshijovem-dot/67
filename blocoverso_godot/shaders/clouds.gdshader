shader_type spatial;
// Nuvens em blocos: um plano grande acima do mundo, com celulas quadradas.
// O padrao e calculado em coordenadas do mundo (nao do plano), entao o plano pode seguir o jogador
// sem as nuvens deslizarem. O vento empurra o padrao com o tempo.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float time = 0.0;
uniform float wind = 1.6;          // blocos por segundo
uniform float cell = 11.0;         // tamanho de cada bloco de nuvem, em blocos do mundo
uniform float cover = 0.58;        // quanto mais alto, menos nuvem
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.9, 0.94, 0.98, 1.0);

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

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz + vec2(time * wind, time * wind * 0.35);
	vec2 c = floor(p / cell);
	// densidade por celula: ruido suave entre celulas vizinhas (as nuvens formam manchas)
	float n = vnoise(c * 0.22) * 0.65 + vnoise(c * 0.61 + 5.0) * 0.35;
	// bordas da nuvem macias na densidade, mas o corte entre celulas continua em blocos
	float on = smoothstep(cover - 0.03, cover + 0.03, n);
	if (on < 0.02) {
		discard;
	}
	// cada bloco tem um brilho proprio (sutil) e uma borda levemente mais escura, sem linhas fortes
	vec2 fr = fract(p / cell);
	float edge = min(min(fr.x, 1.0 - fr.x), min(fr.y, 1.0 - fr.y));
	float grid = smoothstep(0.0, 0.03, edge);
	vec3 base = mix(shade_color.rgb, cloud_color.rgb, grid);
	ALBEDO = base * (0.94 + 0.06 * hash(c));
	ALPHA = on * 0.9;
}
