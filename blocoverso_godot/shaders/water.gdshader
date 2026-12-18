shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// COLOR.rgb = cor do mar (bioma e profundidade), COLOR.a = profundidade (0 raso, 1 fundo)
// UV2.x = espuma (perto de areia e pedra), UV2.y = rugosidade do bioma
//
// Duas escalas de onda:
//  - trem de ondas de arrebentacao, no vertice: frentes paralelas, cristas finas e vales largos
//    (como as ondas que chegam na praia). Frequencia baixa para nao aliasar na grade de blocos;
//  - ondulacao fina, por pixel no fragmento: so mexe na normal, some de longe.
uniform float time = 0.0;
uniform float wind = 0.0;
uniform vec3 sky_color : source_color = vec3(0.53, 0.77, 1.0);

varying vec3 w_pos;
varying vec3 w_n;
varying float w_top;
varying float w_amp;

// trem de ondas de arrebentacao: uma frente dominante e uma secundaria mais fraca.
// A altura de cada frente e u^3 (u = 0..1): a crista sai fina e o vale fica largo.
// h ja sai multiplicada pela amplitude; g e o gradiente de h em x,z (para a normal).
// info.x = u da frente principal (1 no topo da crista), info.y = fase da frente principal.
void swell(vec2 p, float t, float amp, out float h, out vec2 g, out vec2 info) {
	vec2 d1 = vec2(0.94, 0.34);
	vec2 d2 = vec2(0.45, -0.89);
	float k1 = 0.55;
	float k2 = 0.75;
	float ph1 = dot(p, d1) * k1 - t * 0.9;
	float ph2 = dot(p, d2) * k2 - t * 1.25;
	float u1 = 0.5 + 0.5 * sin(ph1);
	float u2 = 0.5 + 0.5 * sin(ph2);
	h = amp * ((u1 * u1 * u1 - 0.25) + 0.4 * (u2 * u2 * u2 - 0.25));
	// dh/dph = 1.5 u^2 cos(ph); como a fase cresce com k*p, dh/dp = dh/dph * k * direcao
	float c1 = 1.5 * u1 * u1 * cos(ph1) * k1;
	float c2 = 1.5 * u2 * u2 * cos(ph2) * k2;
	g = amp * (c1 * d1 + 0.4 * c2 * d2);
	info = vec2(u1, ph1);
}

// ondulacao fina (so gradiente, usada na normal de cada pixel)
// frequencias baixas (comprimento de 4 a 7 blocos): acima disso vira moire com a grade
void ripple(vec2 p, float t, out vec2 g) {
	float a1 = p.x * 0.9 + p.y * 0.4 + t * 2.2;
	float a2 = p.x * 0.5 - p.y * 1.1 + t * 1.7;
	float a3 = p.x * 1.5 + p.y * 1.2 + t * 3.3;
	g = vec2(
		0.5 * 0.9 * cos(a1) + 0.3 * 0.5 * cos(a2) + 0.12 * 1.5 * cos(a3),
		0.5 * 0.4 * cos(a1) - 0.3 * 1.1 * cos(a2) + 0.12 * 1.2 * cos(a3));
}

// ruido de valor (suave, sem a grade de um seno-produto): manchas irregulares de espuma
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// ruido de varias oitavas: bolhas e manchas irregulares de arrebentacao
float fbm2(vec2 p) {
	return 0.55 * vnoise2(p) + 0.3 * vnoise2(p * 2.03 + vec2(7.1, 3.7)) + 0.15 * vnoise2(p * 4.01 - vec2(3.3, 9.2));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_top = step(0.5, NORMAL.y);
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_amp = 0.0;
	if (w_top > 0.5) {
		// mar aberto: ondas altas; perto da praia: menores (a onda diminui na raso)
		float deep = 0.25 + 0.75 * COLOR.a;
		w_amp = (0.45 + 0.55 * deep) * UV2.y * (1.0 + 0.6 * wind);
		float h;
		vec2 g;
		vec2 info;
		// so a altura vai no vertice (silhueta); a normal de cada pixel e calculada no fragmento
		swell(wp.xz, time, w_amp, h, g, info);
		VERTEX.y += h;
		wp.y += h;
	}
	w_pos = wp;
}

void fragment() {
	// normal por pixel: sem ela, a normal interpolada entre os cantos de cada bloco faz faixas (xadrez)
	vec3 nw = w_n;
	float open_foam = 0.0;
	float brk = 0.0;
	if (w_top > 0.5) {
		float h;
		vec2 g;
		vec2 info;
		swell(w_pos.xz, time, w_amp, h, g, info);
		vec3 nl = vec3(-g.x, 1.0, -g.y);
		// espuma de crista: so no topo fino da frente de onda, em faixas paralelas a crista
		float lip = smoothstep(0.93, 0.995, info.x);
		float along = dot(w_pos.xz, vec2(-0.34, 0.94));
		float streak = vnoise2(vec2(along * 0.9, info.y * 0.45));
		open_foam = clamp(lip * (0.3 + 1.1 * streak) - 0.15, 0.0, 1.0);
		// quanto mais alta a crista, mais ela quebra (usado na arrebentacao da praia)
		brk = smoothstep(0.5, 0.95, info.x);
		// ondulacao fina, so perto (de longe vira media e some)
		vec2 gr;
		ripple(w_pos.xz, time, gr);
		float dist = length(VERTEX);
		float fade = clamp(1.0 - (dist - 10.0) / 45.0, 0.0, 1.0);
		float k = 0.10 * UV2.y * fade;
		nw = normalize(nl + vec3(-k * gr.x, 0.0, -k * gr.y));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// espuma: faixa branca na praia, pulsando e correndo, com falhas irregulares
	float pulse = 0.65 + 0.35 * sin(time * 2.0 + w_pos.x * 3.0 + w_pos.z * 2.0);
	// (sem produto de senos em x e z: isso desenha um xadrez de blocos)
	float breakup = 0.75 + 0.25 * sin(w_pos.x * 1.7 + time * 1.4 + sin(w_pos.z * 1.1 + time) * 1.2);
	// arrebentacao: zona rasa com cristas que quebram e bolhas, andando em direcao a praia
	float surf = 1.0 - smoothstep(0.1, 0.7, COLOR.a);
	float bub = fbm2(w_pos.xz * 1.4 + vec2(-time * 0.35, time * 0.18) + 0.6 * vec2(sin(time * 0.5 + w_pos.z * 0.3), 0.0));
	float surf_foam = surf * (0.45 * brk + 0.75 * bub);
	surf_foam = smoothstep(0.42, 0.66, surf_foam);
	float foam = min(1.0, clamp(UV2.x, 0.0, 1.0) * pulse * breakup + open_foam + surf_foam);
	// brilho que oscila: pequenas variacoes de cor, em faixas tortas e longas
	float shim = 0.5 + 0.5 * sin(w_pos.x * 0.6 + time * 0.9 + sin(w_pos.z * 0.45 - time * 0.7) * 1.5);
	vec3 col = COLOR.rgb * (0.95 + 0.1 * shim);
	// espuma: branca com leve tom de azul nas bolhas mais escuras
	vec3 foam_col = vec3(0.93, 0.97, 1.0) * (0.9 + 0.1 * vnoise2(w_pos.xz * 9.0 + vec2(time * 0.6, 0.0)));
	col = mix(col, foam_col, foam);
	// reflexo do ceu: mais forte de longe (angulo rasante)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(col, sky_color, clamp(fres * 0.7 + 0.08, 0.0, 1.0));
	ROUGHNESS = 0.06 + 0.1 * UV2.y * (1.0 - COLOR.a * 0.5);
	// espuma nao reflete como agua: fica fosca
	ROUGHNESS = mix(ROUGHNESS, 0.85, foam);
	SPECULAR = 0.7;
	METALLIC = 0.0;
	// raso: quase transparente (mostra a areia); fundo: mais opaco
	ALPHA = mix(0.5, 0.88, clamp(COLOR.a, 0.0, 1.0));
	ALPHA = mix(ALPHA, 0.94, foam);
}
