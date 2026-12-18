shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// COLOR.rgb = cor do mar (bioma e profundidade), COLOR.a = profundidade (0 raso, 1 fundo)
// UV2.x = espuma (perto de areia e pedra), UV2.y = rugosidade do bioma
//
// Duas escalas de onda:
//  - trem de ondas de arrebentacao: frentes paralelas que dobram e mudam de altura ao longo da
//    crista (como as ondas que chegam na praia). A parte lenta (quanto a crista dobra e o tamanho
//    de cada trecho) e calculada no vertice e interpolada; a fase e o seno saem por pixel, de graca;
//  - marolas (ondulacao fina), por pixel: so perto da camera (LOD) e so onde elas aparecem.
//
// Custo, por pixel de agua (o que mais pesa numa GPU fraca):
//  - nenhum ruido de onda por pixel: a parte lenta vem do vertice;
//  - de longe: so a normal do vertice e a cor da crista (altura do vertice, w_h);
//  - perto: normal da onda (um gradiente, so seno) e marolas numa faixa mais estreita;
//  - bolhas da arrebentacao: so na agua rasa e com duas oitavas;
//  - paredes da agua (lados dos blocos): um ruido so, sem ondas.
uniform float time = 0.0;
uniform float wind = 0.0;
uniform vec3 sky_color : source_color = vec3(0.53, 0.77, 1.0);
uniform vec3 horizon_color : source_color = vec3(0.8, 0.9, 1.0);
// qualidade (ajustada pelo jogo, ver scripts/ajustes.gd): distancia do detalhe fino,
// distancia das marolas (0 = desligadas) e bolhas da arrebentacao (1 = ligadas)
uniform float lod_near = 44.0;
uniform float lod_chop = 28.0;
uniform float bubbles = 1.0;

varying vec3 w_pos;
varying vec3 w_n;
varying float w_top;
varying float w_amp;
varying float w_h;
varying float w_wob;
varying float w_seg;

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

// bolhas e manchas irregulares de arrebentacao: duas oitavas (a terceira nao se via)
float fbm2(vec2 p) {
	return 0.6 * vnoise2(p) + 0.4 * vnoise2(p * 2.03 + vec2(7.1, 3.7));
}

// parte lenta da onda, em (p): wob = quanto a crista dobra (fase), seg = altura de cada trecho.
// Muda devagar, por isso e calculada no vertice e interpolada para o pixel.
void swell_base(vec2 p, float t, out float wob, out float seg) {
	wob = (vnoise2(p * 0.12 + vec2(t * 0.02, -t * 0.015)) - 0.5) * 2.6
		+ (vnoise2(p * 0.33 + vec2(-t * 0.03, 1.7)) - 0.5) * 0.7;
	float along = dot(p, vec2(-0.34, 0.94));
	seg = 0.45 + 0.9 * vnoise2(vec2(along * 0.16, t * 0.03 + 9.0));
}

// altura do trem de ondas, ja multiplicada pela amplitude, a partir da parte lenta.
// Uma frente dominante e uma secundaria mais fraca. A altura de cada frente e u^3 (u = 0..1):
// a crista sai fina e o vale fica largo.
// info.x = u da frente principal (1 no topo da crista), info.y = fase da frente principal.
float swell_from(vec2 p, float t, float amp, float wob, float seg, out vec2 info) {
	vec2 d1 = vec2(0.94, 0.34);
	vec2 d2 = vec2(0.45, -0.89);
	float ph1 = dot(p, d1) * 0.55 + wob - t * 0.9;
	float ph2 = dot(p, d2) * 0.75 - t * 1.25;
	float u1 = 0.5 + 0.5 * sin(ph1);
	float u2 = 0.5 + 0.5 * sin(ph2);
	info = vec2(u1, ph1);
	return amp * (seg * (u1 * u1 * u1 - 0.25) + 0.4 * (u2 * u2 * u2 - 0.25));
}

// gradiente da mesma onda (dh/dx, dh/dz) numa so conta, pela regra da cadeia. wob e seg vem
// do vertice (constantes aqui): a normal fica um pouco mais reta na crista, sem trocar o formato.
vec2 swell_grad(vec2 p, float t, float amp, float wob, float seg, out vec2 info) {
	vec2 d1 = vec2(0.94, 0.34);
	vec2 d2 = vec2(0.45, -0.89);
	float ph1 = dot(p, d1) * 0.55 + wob - t * 0.9;
	float ph2 = dot(p, d2) * 0.75 - t * 1.25;
	float u1 = 0.5 + 0.5 * sin(ph1);
	float u2 = 0.5 + 0.5 * sin(ph2);
	// d(u^3)/dph = 3u^2 * du/dph = 3u^2 * 0.5 cos(ph) = 1.5 u^2 cos(ph)
	float a1 = seg * 1.5 * u1 * u1 * cos(ph1);
	float a2 = 0.4 * 1.5 * u2 * u2 * cos(ph2);
	info = vec2(u1, ph1);
	return amp * vec2(a1 * 0.55 * d1.x + a2 * 0.75 * d2.x, a1 * 0.55 * d1.y + a2 * 0.75 * d2.y);
}

// marolas do mar (chop): ruido esticado na direcao do vento, sem a grade de senos.
// Fino na direcao do vento e longo na crista: vira listras de espuma e textura de marola.
// Uma oitava so (com ganho para manter a amplitude de antes).
float chop_h(vec2 p, float t) {
	vec2 d1 = vec2(0.94, 0.34);
	vec2 perp = vec2(-0.34, 0.94);
	vec2 q = vec2(dot(p, d1) * 0.9 - t * 1.6, dot(p, perp) * 0.32 + t * 0.15);
	return (vnoise2(q) - 0.5) * 1.25;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_top = step(0.5, NORMAL.y);
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_amp = 0.0;
	w_h = 0.0;
	w_wob = 0.0;
	w_seg = 0.0;
	if (w_top > 0.5) {
		// mar aberto: ondas altas; perto da praia: menores (a onda diminui na raso)
		float deep = 0.25 + 0.75 * COLOR.a;
		w_amp = (0.45 + 0.55 * deep) * UV2.y * (1.0 + 0.6 * wind);
		// na borda com a terra a agua fica presa ao bloco: sem onda onde ha terra ao lado
		// (a malha marca isso na espuma, UV2.x > 0 quando um vizinho do vertice e bloco solido)
		w_amp *= 1.0 - smoothstep(0.0, 0.3, UV2.x);
		// a parte lenta vai para o fragmento (interpolada); a altura vai no vertice (silhueta)
		float wob;
		float seg;
		swell_base(wp.xz, time, wob, seg);
		w_wob = wob;
		w_seg = seg;
		vec2 info;
		float h = swell_from(wp.xz, time, w_amp, wob, seg, info);
		w_h = h;
		VERTEX.y += h;
		wp.y += h;
	}
	w_pos = wp;
}

void fragment() {
	bool top = w_top > 0.5;
	// LOD: o detalhe fino so existe perto da camera. VERTEX aqui esta em coordenadas de vista,
	// entao length(VERTEX) e a distancia. Faixa mais estreita (16..44 blocos).
	float dist = length(VERTEX);
	float near = top ? 1.0 - smoothstep(lod_near * 0.36, lod_near, dist) : 0.0;
	// marolas: ainda mais perto (textura de agua de fio fino some antes do resto)
	float cw = (top && lod_chop > 0.0) ? 1.0 - smoothstep(lod_chop * 0.43, lod_chop, dist) : 0.0;

	// normal por pixel: sem ela, a normal interpolada entre os cantos de cada bloco faz faixas (xadrez)
	vec3 nw = w_n;
	float open_foam = 0.0;
	float brk = 0.0;
	if (near > 0.0) {
		vec2 info;
		vec2 g = swell_grad(w_pos.xz, time, w_amp, w_wob, w_seg, info);
		vec3 nl = normalize(vec3(-g.x, 1.0, -g.y));
		// espuma de crista: so no topo fino da frente de onda (lip > 0), em faixas paralelas a crista
		float lip = smoothstep(0.93, 0.995, info.x);
		if (lip > 0.0) {
			float along = dot(w_pos.xz, vec2(-0.34, 0.94));
			float streak = vnoise2(vec2(along * 0.9, info.y * 0.45));
			float gap = smoothstep(0.25, 0.55, vnoise2(vec2(along * 1.3, info.y * 0.35 + 7.0)));
			open_foam = clamp(lip * (0.1 + 1.4 * streak) - 0.2, 0.0, 1.0) * gap;
		}
		// quanto mais alta a crista, mais ela quebra (usado na arrebentacao da praia)
		brk = smoothstep(0.5, 0.95, info.x);
		vec3 nc = nl;
		if (cw > 0.0) {
			// marolas: tres amostras do chop, so muito perto
			float ce = 0.12;
			float c0 = chop_h(w_pos.xz, time);
			float cx = chop_h(w_pos.xz + vec2(ce, 0.0), time);
			float cz = chop_h(w_pos.xz + vec2(0.0, ce), time);
			vec2 gr = vec2(cx - c0, cz - c0) / ce;
			float k = 0.22 * UV2.y * cw;
			nc = normalize(nl + vec3(-k * gr.x, 0.0, -k * gr.y));
			// listras de espuma nos picos das marolas
			float white = smoothstep(0.3, 0.55, c0) * cw;
			open_foam = max(open_foam, white * 0.8);
		}
		// entre perto e longe a normal vai saindo suavemente para a do vertice (sem estalo)
		nw = normalize(mix(w_n, nc, near));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// espuma: faixa branca na praia, pulsando e correndo, com falhas irregulares
	float pulse = 0.65 + 0.35 * sin(time * 2.0 + w_pos.x * 3.0 + w_pos.z * 2.0);
	// (sem produto de senos em x e z: isso desenha um xadrez de blocos)
	float breakup = 0.75 + 0.25 * sin(w_pos.x * 1.7 + time * 1.4 + sin(w_pos.z * 1.1 + time) * 1.2);
	// arrebentacao: zona rasa com cristas que quebram e bolhas, andando em direcao a praia
	float surf = 1.0 - smoothstep(0.1, 0.7, COLOR.a);
	// bolhas da arrebentacao: so no topo da zona rasa (paredes e fundo nao precisam)
	float surf_foam = 0.0;
	if (top && surf > 0.0 && bubbles > 0.5) {
		float bub = fbm2(w_pos.xz * 1.4 + vec2(-time * 0.35, time * 0.18) + 0.6 * vec2(sin(time * 0.5 + w_pos.z * 0.3), 0.0));
		surf_foam = smoothstep(0.42, 0.66, surf * (0.45 * brk + 0.75 * bub));
	}
	float foam = min(1.0, clamp(UV2.x, 0.0, 1.0) * pulse * breakup + open_foam + surf_foam);

	// brilho que oscila: pequenas variacoes de cor, em faixas tortas e longas
	float shim = 0.5 + 0.5 * sin(w_pos.x * 0.6 + time * 0.9 + sin(w_pos.z * 0.45 - time * 0.7) * 1.5);
	// crista e vale: a cor acompanha a onda, tambem de longe (a altura vem do vertice)
	float crest = w_amp > 0.01 ? clamp((w_h / (w_amp + 0.03)) * 1.6 - 0.4, -1.0, 1.0) : 0.0;
	vec3 col;
	if (top) {
		col = COLOR.rgb * (0.97 + 0.06 * shim);
		// vale mais fundo e crista com um toque de turquesa (a luz atravessa a crista fina)
		col *= 1.0 - 0.14 * max(-crest, 0.0);
		col = mix(col, col * 1.25 + vec3(0.02, 0.06, 0.06), 0.5 * max(crest, 0.0));
	} else {
		// parede da agua: clara perto da superficie, escura embaixo, com listras de luz que descem
		float yf = fract(w_pos.y);
		float sv = vnoise2(vec2((w_pos.x + w_pos.z) * 1.5, w_pos.y * 2.2 - time * 0.7));
		// clareia para aqua: uma parede vista de dentro d'agua nao pode ficar azul-tinta
		vec3 wall = mix(COLOR.rgb, vec3(0.5, 0.8, 0.92), 0.4);
		col = wall * mix(0.7, 1.1, yf) * (0.93 + 0.14 * sv);
	}
	// espuma: branca, com leve variacao (seno barato, sem ruido por pixel)
	vec3 foam_col = vec3(0.93, 0.97, 1.0) * (0.95 + 0.05 * sin(w_pos.x * 7.0 + w_pos.z * 5.0 + time * 0.6));
	col = mix(col, foam_col, foam);

	// reflexo do ceu com degrade: horizonte mais claro, zenite na cor do ceu
	vec3 R = reflect(-VIEW, NORMAL);
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float zen = clamp(dot(R, up_v) * 1.4 + 0.25, 0.0, 1.0);
	vec3 refl = mix(horizon_color, sky_color, zen);
	// reflexo mais forte de longe (angulo rasante); espuma nao reflete como agua
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float fk = clamp(fres * 0.75 + 0.1, 0.0, 1.0) * (1.0 - foam);
	ALBEDO = mix(col, refl, fk);

	ROUGHNESS = top ? 0.06 + 0.1 * UV2.y * (1.0 - COLOR.a * 0.5) : 0.12;
	// espuma fica fosca
	ROUGHNESS = mix(ROUGHNESS, 0.85, foam);
	SPECULAR = 0.7;
	METALLIC = 0.0;
	// superficie: raso quase transparente (mostra a areia), fundo mais opaco.
	// paredes: mais transparentes, e mais opacas onde o reflexo de borda aparece
	float dep = clamp(COLOR.a, 0.0, 1.0);
	ALPHA = top ? mix(0.5, 0.88, dep) : mix(0.3, 0.56, dep) + 0.22 * fres;
	ALPHA = mix(ALPHA, 0.94, foam);
}
