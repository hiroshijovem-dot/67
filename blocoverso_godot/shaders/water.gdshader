shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// COLOR.rgb = cor do mar (bioma e profundidade), COLOR.a = profundidade (0 raso, 1 fundo)
// UV2.x = espuma (perto de areia e pedra), UV2.y = rugosidade do bioma
//
// Duas escalas de onda:
//  - trem de ondas de arrebentacao, no vertice: frentes paralelas que dobram e mudam de altura
//    ao longo da crista (como as ondas que chegam na praia). Frequencia baixa para nao aliasar
//    na grade de blocos;
//  - ondulacao fina, por pixel no fragmento: so mexe na normal, some de longe.
uniform float time = 0.0;
uniform float wind = 0.0;
uniform vec3 sky_color : source_color = vec3(0.53, 0.77, 1.0);

varying vec3 w_pos;
varying vec3 w_n;
varying float w_top;
varying float w_amp;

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

// altura do trem de ondas de arrebentacao em (p), ja multiplicada pela amplitude.
// Uma frente dominante e uma secundaria mais fraca. A altura de cada frente e u^3 (u = 0..1):
// a crista sai fina e o vale fica largo.
// Irregularidade: a fase da frente dominante dobra com ruido lento (a crista nao e reta),
// e cada trecho de crista tem altura propria.
// info.x = u da frente principal (1 no topo da crista), info.y = fase da frente principal.
float swell_h(vec2 p, float t, float amp, out vec2 info) {
	vec2 d1 = vec2(0.94, 0.34);
	vec2 d2 = vec2(0.45, -0.89);
	float wob = (vnoise2(p * 0.12 + vec2(t * 0.02, -t * 0.015)) - 0.5) * 2.6
		+ (vnoise2(p * 0.33 + vec2(-t * 0.03, 1.7)) - 0.5) * 0.7;
	float ph1 = dot(p, d1) * 0.55 + wob - t * 0.9;
	float ph2 = dot(p, d2) * 0.75 - t * 1.25;
	float u1 = 0.5 + 0.5 * sin(ph1);
	float u2 = 0.5 + 0.5 * sin(ph2);
	float along = dot(p, vec2(-0.34, 0.94));
	float seg = 0.45 + 0.9 * vnoise2(vec2(along * 0.16, t * 0.03 + 9.0));
	info = vec2(u1, ph1);
	return amp * (seg * (u1 * u1 * u1 - 0.25) + 0.4 * (u2 * u2 * u2 - 0.25));
}

// marolas do mar (chop): ruido esticado na direcao do vento, sem a grade de senos.
// Fino na direcao do vento e longo na crista: vira listras de espuma e textura de marola.
float chop_h(vec2 p, float t) {
	vec2 d1 = vec2(0.94, 0.34);
	vec2 perp = vec2(-0.34, 0.94);
	vec2 q = vec2(dot(p, d1) * 0.9 - t * 1.6, dot(p, perp) * 0.32 + t * 0.15);
	return (vnoise2(q) - 0.5) + 0.5 * (vnoise2(q * 2.3 + vec2(3.1, 7.7)) - 0.5);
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
		// na borda com a terra a agua fica presa ao bloco: sem onda onde ha terra ao lado
		// (a malha marca isso na espuma, UV2.x > 0 quando um vizinho do vertice e bloco solido)
		w_amp *= 1.0 - smoothstep(0.0, 0.3, UV2.x);
		// so a altura vai no vertice (silhueta); a normal de cada pixel e calculada no fragmento
		vec2 info;
		float h = swell_h(wp.xz, time, w_amp, info);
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
		// normal = -gradiente da altura, por diferenca finita (inclui o dobrar da crista)
		float e = 0.2;
		vec2 info;
		vec2 dummy;
		float h0 = swell_h(w_pos.xz, time, w_amp, info);
		float hx = swell_h(w_pos.xz + vec2(e, 0.0), time, w_amp, dummy);
		float hz = swell_h(w_pos.xz + vec2(0.0, e), time, w_amp, dummy);
		vec3 nl = vec3(-(hx - h0) / e, 1.0, -(hz - h0) / e);
		// espuma de crista: so no topo fino da frente de onda, em faixas paralelas a crista,
		// quebrando em pedacos ao longo dela
		float lip = smoothstep(0.93, 0.995, info.x);
		float along = dot(w_pos.xz, vec2(-0.34, 0.94));
		float streak = vnoise2(vec2(along * 0.9, info.y * 0.45));
		float gap = smoothstep(0.25, 0.55, vnoise2(vec2(along * 1.3, info.y * 0.35 + 7.0)));
		open_foam = clamp(lip * (0.1 + 1.4 * streak) - 0.2, 0.0, 1.0) * gap;
		// quanto mais alta a crista, mais ela quebra (usado na arrebentacao da praia)
		brk = smoothstep(0.5, 0.95, info.x);
		// marolas, so perto (de longe vira media e some): longe nem calcula
		float dist = length(VERTEX);
		float fade = clamp(1.0 - (dist - 10.0) / 45.0, 0.0, 1.0);
		nw = normalize(nl);
		if (fade > 0.0) {
			float ce = 0.12;
			float c0 = chop_h(w_pos.xz, time);
			float cx = chop_h(w_pos.xz + vec2(ce, 0.0), time);
			float cz = chop_h(w_pos.xz + vec2(0.0, ce), time);
			vec2 gr = vec2(cx - c0, cz - c0) / ce;
			float k = 0.22 * UV2.y * fade;
			nw = normalize(nl + vec3(-k * gr.x, 0.0, -k * gr.y));
			// listras de espuma nos picos das marolas (so perto)
			float white = smoothstep(0.3, 0.55, c0) * fade;
			open_foam = max(open_foam, white * 0.8);
		}
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// espuma: faixa branca na praia, pulsando e correndo, com falhas irregulares
	float pulse = 0.65 + 0.35 * sin(time * 2.0 + w_pos.x * 3.0 + w_pos.z * 2.0);
	// (sem produto de senos em x e z: isso desenha um xadrez de blocos)
	float breakup = 0.75 + 0.25 * sin(w_pos.x * 1.7 + time * 1.4 + sin(w_pos.z * 1.1 + time) * 1.2);
	// arrebentacao: zona rasa com cristas que quebram e bolhas, andando em direcao a praia
	float surf = 1.0 - smoothstep(0.1, 0.7, COLOR.a);
	// bolhas da arrebentacao: so na zona rasa (no mar fundo o valor e zero e nao precisa calcular)
	float surf_foam = 0.0;
	if (surf > 0.0) {
		float bub = fbm2(w_pos.xz * 1.4 + vec2(-time * 0.35, time * 0.18) + 0.6 * vec2(sin(time * 0.5 + w_pos.z * 0.3), 0.0));
		surf_foam = smoothstep(0.42, 0.66, surf * (0.45 * brk + 0.75 * bub));
	}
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
