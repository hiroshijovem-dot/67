class_name Hud
extends CanvasLayer
## Tudo que fica na tela durante o jogo. O desenho mora em Painel; telas (loja, mapa, celular) sao filhos.

const GENTE := {"faisca": ["Faísca", Estilo.SOL, 1.15, 2], "zuleide": ["Dona Zuleide", Color("ff7fa0"), 0.98, 0], "tiao": ["Tião", Color("6fc0e8"), 0.62, 1],
	"juca": ["Juca Pixel", Color("b48cff"), 1.02, 3], "valdir": ["Valdir Montenegro", Estilo.BRASA, 0.7, 0], "radio": ["Rádio", Estilo.AGUA, 0.85, 1]}

var mapa: Mapa
var maquete: Mapa3D
var painel := Painel.new()
var mini := ColorRect.new()
var retratos := {}
var icones := {}                 # id -> {no|pos, cor, txt, borda}
var rota_pts := PackedVector2Array()
var destino := Vector3.INF
var destino_manual := false
var t_rota := 0.0
var fala_quem := ""
var fala_txt := ""
var fala_t := 0.0
var fala_dur := 0.0
var _fala_n := 0
var objetivo := ""
var t_obj := 0.0
var contexto := ""
var progresso_ctx := 0.0
var cron := -1.0
var barra := {}
var dicas: Array = []            # [texto, tempo]
var cartao := {}                 # titulo grande {t, sub, cor, k}
var nome_topo := {"t": "", "k": 0.0}
var nome_radio_ := {"t": "", "k": 0.0}
var bairro := ""
var bairro_k := 0.0
var dor_k := 0.0
var grana_vis := 0.0
var grana_delta := 0
var grana_k := 0.0
var posts: Array = []            # feed do Buxixo {autor, txt, hora, curt}
var post_k := 0.0
var fade := 0.0
var fade_alvo := 0.0
var fade_vel := 1.6
var cine := 0.0                  # faixas de cinema
var cine_alvo := 0.0
var visivel := true
var tela: Control                # tela aberta (loja, mapa, celular)
var avaliacao: Array = []


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	mapa = Mapa.new()
	add_child(mapa)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/minimapa.gdshader")
	mini.material = m
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	maquete = Mapa3D.new()
	add_child(maquete)
	maquete.montar(mapa.tex)
	m.set_shader_parameter("mapa", maquete.vp.get_texture())
	add_child(mini)
	painel.h = self
	painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(painel)
	Jogo.dinheiro_mudou.connect(func(_v: int, d: int) -> void:
		grana_delta = d if grana_k <= 0.0 else grana_delta + d
		grana_k = 2.6)
	Jogo.aviso.connect(func(t: String, s: String) -> void: titulo(t, s))
	Jogo.dica.connect(recado)
	grana_vis = Jogo.dinheiro
	_retratos()


func _retratos() -> void:
	for n: String in Pessoa.FIXOS:
		var v := SubViewport.new()
		v.size = Vector2i(160, 160)
		v.own_world_3d = true
		v.transparent_bg = true
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(v)
		var p := Pessoa.fixo(n)
		v.add_child(p)
		p.animar(0.3)
		var l := DirectionalLight3D.new()
		l.rotation = Vector3(-0.6, 3.6, 0)
		l.light_energy = 1.3
		v.add_child(l)
		var we := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0, 0, 0, 0)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.75, 0.82, 0.9)
		e.ambient_light_energy = 0.75
		we.environment = e
		v.add_child(we)
		var c := Camera3D.new()
		c.fov = 24
		v.add_child(c)
		var y := 1.56 * p.escala
		c.look_at_from_position(Vector3(0.35, y + 0.05, -1.35), Vector3(0, y, 0), Vector3.UP)
		retratos[n] = v.get_texture()


# ------------------------------------------------------------------- API

func nome_carro(n: String) -> void:
	nome_topo = {"t": n, "k": 3.4}


func nome_radio(n: String) -> void:
	nome_radio_ = {"t": n, "k": 3.6}


func dor(k: float) -> void:
	dor_k = maxf(dor_k, k)


func recado(t: String) -> void:
	for d: Array in dicas:
		if d[0] == t:
			d[1] = 6.0
			return
	dicas.append([t, 6.0 + t.length() * 0.03])
	if dicas.size() > 3:
		dicas.pop_front()


func titulo(t: String, sub := "", cor := Estilo.SOL, dur := 3.2) -> void:
	cartao = {"t": t, "sub": sub, "cor": cor, "k": dur, "d": dur}


func icone(id: String, alvo: Variant, cor: Color, txt := "", borda := true) -> void:
	icones[id] = {"alvo": alvo, "cor": cor, "txt": txt, "borda": borda}


func tirar_icone(id: String) -> void:
	icones.erase(id)


func definir_objetivo(t: String) -> void:
	objetivo = t
	t_obj = 0.0


func ir_para(p: Vector3, manual := false) -> void:
	destino = p
	destino_manual = manual
	t_rota = 0.0
	if p == Vector3.INF:
		rota_pts = PackedVector2Array()


func dizer(quem: String, txt: String) -> float:
	fala_quem = quem
	fala_txt = txt
	fala_t = 0.0
	_fala_n = 0
	fala_dur = 1.3 + txt.length() * 0.052
	return fala_dur


func calar() -> void:
	fala_txt = ""


func escurecer(v: float, vel := 1.6) -> void:
	fade_alvo = v
	fade_vel = vel


func postar(autor: String, txt: String) -> void:
	posts.push_front({"autor": autor, "txt": txt, "hora": Jogo.clima.texto(), "curt": randi_range(3, 60)})
	if posts.size() > 30:
		posts.pop_back()
	post_k = 6.5


# ------------------------------------------------------------------- telas

func abrir(c: Control) -> void:
	fechar()
	tela = c
	c.theme = Estilo.tema()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func fechar() -> void:
	if tela:
		tela.queue_free()
		tela = null
		get_tree().paused = false
		Jogo.principal.prender_mouse()


func abrir_loja(l: Loja) -> void:
	var t := TelaLoja.new()
	t.loja = l
	abrir(t)


func _input(e: InputEvent) -> void:
	if not Jogo.jogando:
		return
	if tela:
		if e.is_action_pressed("pausa") or (e.is_action_pressed("mapa") and tela is TelaMapa) or (e.is_action_pressed("celular") and tela is TelaCelular):
			get_viewport().set_input_as_handled()
			fechar()
		return
	if get_tree().paused:
		return
	if e.is_action_pressed("mapa"):
		abrir(TelaMapa.new())
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("celular"):
		abrir(TelaCelular.new())
		get_viewport().set_input_as_handled()


func painel_ponto(c: Control, p: Vector2, cor: Color, t: String, r: float) -> void:
	c.draw_circle(p, r + 2.0, Estilo.PETROLEO)
	c.draw_circle(p, r, cor)
	if t != "":
		var f := Estilo.titulo()
		var tam := int(r * 1.2)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		c.draw_string(f, p + Vector2(-w * 0.5, tam * 0.37), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.PETROLEO)


# ------------------------------------------------------------------- ciclo

func _process(dt: float) -> void:
	var v := get_viewport().get_visible_rect().size
	fade = move_toward(fade, fade_alvo, dt * fade_vel)
	cine = move_toward(cine, cine_alvo, dt * 2.2)
	mini.visible = visivel and Jogo.jogando and cine < 0.1 and tela == null
	if fala_txt != "":
		fala_t += dt
		var n := int(fala_t * 34.0)
		if n > _fala_n and _fala_n < fala_txt.length():
			if n / 3 != _fala_n / 3:
				var g: Array = GENTE.get(fala_quem, GENTE.faisca)
				Som.tocar("voz%d" % ((g[3] + absi(hash(fala_txt.substr(n, 1)))) % 4), -13.0, g[2] * randf_range(0.93, 1.08))
			_fala_n = n
		if fala_t > fala_dur:
			fala_txt = ""
	if get_tree().paused and tela == null:
		painel.queue_redraw()
		return
	t_obj += dt
	bairro_k = maxf(0.0, bairro_k - dt)
	dor_k = maxf(0.0, dor_k - dt * 1.3)
	grana_k = maxf(0.0, grana_k - dt)
	post_k = maxf(0.0, post_k - dt)
	nome_topo.k = maxf(0.0, nome_topo.k - dt)
	nome_radio_.k = maxf(0.0, nome_radio_.k - dt)
	grana_vis = lerpf(grana_vis, Jogo.dinheiro, 1.0 - exp(-dt * 9.0))
	if absf(grana_vis - Jogo.dinheiro) < 0.6:
		grana_vis = Jogo.dinheiro
	if not cartao.is_empty():
		cartao.k -= dt
		if cartao.k <= 0.0:
			cartao = {}
	for d: Array in dicas:
		d[1] -= dt
	dicas = dicas.filter(func(d: Array) -> bool: return d[1] > 0.0)
	if Jogo.jogando and Jogo.jogador:
		_navegar(dt)
		var b := Jogo.cidade.bairro(Vector2(Jogo.jogador.global_position.x, Jogo.jogador.global_position.z))
		if b != bairro:
			bairro = b
			bairro_k = 4.0
	var r := raio()
	var c := centro_mini(v)
	mini.size = Vector2.ONE * r * 2.0
	mini.position = c - Vector2.ONE * r
	painel.queue_redraw()


func raio() -> float:
	return 78.0 if Jogo.toque else 100.0


func centro_mini(v: Vector2) -> Vector2:
	return Vector2(108, 108) if Jogo.toque else Vector2(136, v.y - 134)


func alcance() -> float:
	var j := Jogo.jogador
	return lerpf(80.0, 165.0, clampf(j.vel_mundo().length() / 38.0, 0.0, 1.0)) if j.carro else 62.0


func _navegar(dt: float) -> void:
	var p := Jogo.jogador.global_position
	maquete.seguir(p, Jogo.camera.yaw, alcance(), raio(), mini.visible)
	if destino == Vector3.INF:
		return
	if destino_manual and p.distance_to(destino) < 16.0:
		ir_para(Vector3.INF)
		return
	t_rota -= dt
	if t_rota <= 0.0:
		t_rota = 0.7
		rota_pts = PackedVector2Array()
		if p.distance_to(destino) < 40.0:
			rota_pts.append(Vector2(p.x, p.z))
			rota_pts.append(Vector2(destino.x, destino.z))
		else:
			var r := Jogo.cidade.rota(p, destino)
			for i in r.size() - 1:
				var a := Cidade.unwarp(Vector2(r[i].x, r[i].z))
				var b := Cidade.unwarp(Vector2(r[i + 1].x, r[i + 1].z))
				for k in 5:
					rota_pts.append(Cidade.warp(a.lerp(b, k / 5.0)))
			rota_pts.append(Vector2(destino.x, destino.z))


func pos_icone(i: Dictionary) -> Vector3:
	var a: Variant = i.alvo
	if a is Vector3:
		return a
	if is_instance_valid(a):
		return a.global_position
	return Vector3.INF


# ------------------------------------------------------------------- desenho

class Painel extends Control:
	var h: Hud
	var _pol := PackedVector2Array()

	func tx(p: Vector2, s: String, tam: int, cor: Color, fonte: Font = null, alinha := HORIZONTAL_ALIGNMENT_LEFT, larg := -1.0, borda := 6) -> void:
		var f := fonte if fonte else Estilo.forte()
		if borda > 0:
			draw_string_outline(f, p, s, alinha, larg, tam, borda, Color(Estilo.PETROLEO, cor.a * 0.85))
		draw_string(f, p, s, alinha, larg, tam, cor)

	func larg(s: String, tam: int, f: Font) -> float:
		return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x

	func _draw() -> void:
		var v := size
		if h.dor_k > 0.0:
			for k in 6:
				draw_rect(Rect2(Vector2.ZERO, v).grow(-k * 14.0), Color(Estilo.BRASA, h.dor_k * 0.16 * (1.0 - k / 6.0)), false, 28.0)
		if Jogo.jogando and h.visivel and h.tela == null:
			var a := 1.0 - h.cine
			if a > 0.02:
				_mini(v)
				_status(v)
				_mira(v)
				_avisos(v)
				if Jogo.jogador.carro:
					_velocimetro(v)
			_objetivo(v)
		if h.cine > 0.0:
			var al := v.y * 0.1 * smoothstep(0.0, 1.0, h.cine)
			draw_rect(Rect2(0, 0, v.x, al), Color(0.02, 0.05, 0.06))
			draw_rect(Rect2(0, v.y - al, v.x, al), Color(0.02, 0.05, 0.06))
		if h.fade > 0.0:
			draw_rect(Rect2(Vector2.ZERO, v), Color(0.02, 0.05, 0.06, h.fade))
		if h.tela == null:
			_cartao(v)
			_fala(v)

	func _mini(v: Vector2) -> void:
		var c := h.centro_mini(v)
		var r := h.raio()
		var j := Jogo.jogador
		var mq := h.maquete
		if mq.vp.size.x < 8 or not mq.cam.is_inside_tree():
			return
		var yaw := Jogo.camera.yaw
		var pj := j.global_position
		var dirx := Vector2(cos(yaw), -sin(yaw))
		var diry := Vector2(sin(yaw), cos(yaw))
		if h.rota_pts.size() > 1:
			var pts := PackedVector2Array()
			var lim := h.alcance() * 1.9
			for q in h.rota_pts:
				if q.distance_to(Vector2(pj.x, pj.z)) < lim:
					var s := mq.proj(Vector3(q.x, Cidade.altura(q) + 0.6, q.y))
					if s != Vector2.INF:
						pts.append(s)
			if _pol.is_empty():
				for k in 24:
					_pol.append(Vector2.from_angle(k * TAU / 24.0) * (r - 3.0))
			for s in (Geometry2D.intersect_polyline_with_polygon(pts, _pol) if pts.size() > 1 else []) as Array[PackedVector2Array]:
				if s.size() < 2:
					continue
				for k in s.size():
					s[k] += c
				draw_polyline(s, Color(Estilo.PETROLEO, 0.7), 7.0, true)
				draw_polyline(s, Estilo.BRASA, 4.0, true)
		var lista: Array = h.icones.values()
		if Jogo.lojas:
			for l in Jogo.lojas.todas:
				lista.append({"alvo": l.d.entrada, "cor": Estilo.CREME if l.aberta() else Estilo.CINZA, "txt": "$", "borda": false})
		if Jogo.policia.nivel > 0 or Jogo.progresso.get("radio_pm", false):
			for ve in Jogo.veiculos:
				if ve.de_quem == "policia" and ve.motorista is Piloto:
					lista.append({"alvo": ve, "cor": Color("4d8dff"), "txt": "", "borda": false})
			for g in Jogo.pessoas:
				if g is Combatente and g.lado == "policia" and not g.morto:
					lista.append({"alvo": g, "cor": Color("4d8dff"), "txt": "", "borda": false})
		if h.destino_manual and h.destino != Vector3.INF:
			lista.append({"alvo": h.destino, "cor": Estilo.BRASA, "txt": "", "borda": true})
		for i: Dictionary in lista:
			var w := h.pos_icone(i)
			if w == Vector3.INF:
				continue
			# alfinetes: a haste nasce no chao da maquete e a bolinha fica no alto
			var pe := mq.proj(w + Vector3(0, 0.5, 0))
			var p := mq.proj(w + Vector3(0, h.alcance() * 0.13, 0)) if i.txt != "" else pe
			var fora := p == Vector2.INF or p.length() > r - 6.0
			if fora:
				if not i.borda:
					continue
				var d := Vector2(w.x - pj.x, w.z - pj.z)
				p = Vector2(d.dot(dirx), d.dot(diry)).normalized() * (r - 2.0)
			elif i.txt != "" and pe != Vector2.INF and pe.length() < r:
				draw_line(c + pe, c + p, Estilo.PETROLEO, 4.0, true)
				draw_line(c + pe, c + p, i.cor, 1.6, true)
			_ponto(c + p, i.cor, i.txt, 9.0 if i.txt != "" else 5.0)
		# seta da jogadora, deitada na maquete e com volume
		var fr := -j.global_basis.z if j.carro == null else j.carro.frente()
		fr = Vector3(fr.x, 0, fr.z).normalized()
		var la := fr.cross(Vector3.UP)
		var tm := h.alcance() * 0.1
		var o := pj + Vector3(0, 1.0, 0)
		var bico := c + mq.proj(o + fr * tm * 1.25)
		var ed := c + mq.proj(o - fr * tm * 0.85 - la * tm * 0.85)
		var di := c + mq.proj(o - fr * tm * 0.85 + la * tm * 0.85)
		var tras := c + mq.proj(o - fr * tm * 0.4 + Vector3.UP * tm * 0.55)
		var som := Vector2(0, 5)
		draw_colored_polygon(PackedVector2Array([bico + som, di + som, ed + som]), Color(0, 0, 0, 0.35))
		draw_polyline(PackedVector2Array([bico, ed, tras, di, bico]), Estilo.PETROLEO, 5.0, true)
		draw_colored_polygon(PackedVector2Array([bico, ed, tras]), Estilo.CREME)
		draw_colored_polygon(PackedVector2Array([bico, tras, di]), Color("e8b93a"))
		# norte
		var n := Vector2(0, -1)
		n = Vector2(n.dot(dirx), n.dot(diry)) * (r + 1.0)
		draw_circle(c + n, 9.0, Estilo.PETROLEO)
		tx(c + n + Vector2(-5, 5), "N", 13, Estilo.CREME, null, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
		# aneis: vida (esquerda), colete (direita), folego (base)
		var ra := r + 9.0
		_arco(c, ra, PI * 0.62, PI * 1.46, j.vida / 100.0, Estilo.FOLHA if j.vida > 30.0 else Estilo.BRASA, 9.0)
		_arco(c, ra, PI * 0.38, -PI * 0.46, j.colete / 100.0, Color("6fc0e8"), 9.0)
		_arco(c, ra, PI * 0.585, PI * 0.415, j.folego, Estilo.CREME, 5.0)
		# calor: cinco chamas em leque por cima do mapa
		var pol := Jogo.policia
		var pisca: float = 1.0 if pol.visto < 1.0 else (0.45 + 0.55 * absf(sin(Time.get_ticks_msec() * 0.006)))
		for k in 5:
			var ang := -PI * 0.5 + (k - 2) * 0.235
			if Jogo.toque:
				ang = PI * 0.0 + (k - 2) * 0.27
			var q := c + Vector2.from_angle(ang) * (ra + 20.0)
			_chama(q, 11.0, Color(Estilo.BRASA, pisca) if k < pol.nivel else Color(Estilo.PETROLEO, 0.55), k < pol.nivel)

	func _arco(c: Vector2, r: float, a: float, b: float, k: float, cor: Color, e: float) -> void:
		draw_arc(c, r, a, b, 40, Color(Estilo.PETROLEO, 0.75), e + 3.0, true)
		if k > 0.01:
			draw_arc(c, r, a, lerpf(a, b, clampf(k, 0.0, 1.0)), 40, cor, e - 1.0, true)

	func _chama(p: Vector2, t: float, cor: Color, viva: bool) -> void:
		var tt := Time.get_ticks_msec() * 0.008 + p.x
		var on := sin(tt) * 1.4 if viva else 0.0
		var pts := PackedVector2Array([p + Vector2(on, -t * 1.25), p + Vector2(t * 0.55, -t * 0.25), p + Vector2(t * 0.66, t * 0.4), p + Vector2(t * 0.3, t * 0.9), p + Vector2(-t * 0.3, t * 0.9), p + Vector2(-t * 0.66, t * 0.4), p + Vector2(-t * 0.42, -t * 0.2), p + Vector2(-t * 0.15, -t * 0.45)])
		draw_colored_polygon(pts, cor)
		if viva:
			draw_circle(p + Vector2(0, t * 0.4), t * 0.33, Color(Estilo.SOL, cor.a))

	func _ponto(p: Vector2, cor: Color, t: String, r: float) -> void:
		draw_circle(p, r + 1.8, Estilo.PETROLEO)
		draw_circle(p, r, cor)
		if t != "":
			var f := Estilo.titulo()
			var w := larg(t, 11, f)
			draw_string(f, p + Vector2(-w * 0.5, 4.2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Estilo.PETROLEO)

	func _status(v: Vector2) -> void:
		var x := v.x - 26.0
		var f := Estilo.titulo()
		var y0 := 48.0
		var s := "R$ " + _mil(int(h.grana_vis))
		tx(Vector2(x - larg(s, 34, f), y0), s, 34, Estilo.SOL, f)
		if h.grana_k > 0.0 and h.grana_delta != 0:
			var d := ("+ " if h.grana_delta > 0 else "- ") + _mil(absi(h.grana_delta))
			tx(Vector2(x - larg(d, 20, f), y0 + 62), d, 20, Color(Estilo.FOLHA if h.grana_delta > 0 else Estilo.BRASA, minf(1.0, h.grana_k)), f)
		var hr := Jogo.clima.texto()
		tx(Vector2(x - larg(hr, 20, Estilo.forte()), y0 + 28), hr, 20, Estilo.CREME)
		var ar: Dictionary = Armas.D[Jogo.jogador.arma]
		var nm: String = ar.nome
		if not ar.get("perto", false):
			nm += "  " + str(Jogo.jogador.municao.get(Jogo.jogador.arma, 0))
		tx(Vector2(x - larg(hr, 20, Estilo.forte()) - 22 - larg(nm, 20, Estilo.forte()), y0 + 28), nm, 20, Estilo.CREME)
		if h.cron >= 0.0:
			var t := "%d:%02d" % [int(h.cron) / 60, int(h.cron) % 60]
			var w := larg(t, 40, f)
			tx(Vector2(v.x * 0.5 - w * 0.5, 58), t, 40, Estilo.BRASA if h.cron < 10.0 else Estilo.CREME, f)
		if not h.barra.is_empty():
			var w := 320.0
			var p := Vector2(v.x * 0.5 - w * 0.5, 82 if h.cron >= 0.0 else 40)
			tx(p + Vector2(0, -6), h.barra.nome, 17, Estilo.CREME)
			draw_rect(Rect2(p, Vector2(w, 12)), Color(Estilo.PETROLEO, 0.85))
			draw_rect(Rect2(p + Vector2(2, 2), Vector2((w - 4) * clampf(h.barra.k, 0.0, 1.0), 8)), h.barra.get("cor", Estilo.BRASA))
		if h.nome_topo.k > 0.0:
			var a := minf(1.0, h.nome_topo.k)
			tx(Vector2(x - larg(h.nome_topo.t, 26, f), v.y - 150), h.nome_topo.t, 26, Color(Estilo.CREME, a), f)
		if h.nome_radio_.k > 0.0 and Jogo.jogador.carro:
			var a := minf(1.0, h.nome_radio_.k)
			var w2 := larg(h.nome_radio_.t, 22, Estilo.forte())
			tx(Vector2(v.x * 0.5 - w2 * 0.5, 36 if h.cron < 0.0 and h.barra.is_empty() else 116), h.nome_radio_.t, 22, Color(Estilo.AGUA, a))
		if h.bairro_k > 0.0:
			var a := minf(1.0, h.bairro_k) * minf(1.0, (4.0 - h.bairro_k) * 3.0)
			var yb := v.y - (182.0 if Jogo.jogador.carro else 34.0)
			if Jogo.toque:
				yb = 150.0
			tx(Vector2(x - larg(h.bairro, 28, f), yb), h.bairro, 28, Color(Estilo.SOL, a), f)

	func _mil(n: int) -> String:
		var s := str(n)
		var r := ""
		while s.length() > 3:
			r = "." + s.right(3) + r
			s = s.left(s.length() - 3)
		return s + r

	func _velocimetro(v: Vector2) -> void:
		if Jogo.toque:
			return
		var c := v - Vector2(104, 34)
		var ve := Jogo.jogador.carro
		var k := clampf(absf(ve.vf) / 46.0, 0.0, 1.0)
		draw_arc(c, 74, -PI, 0, 40, Color(Estilo.PETROLEO, 0.75), 15.0, true)
		draw_arc(c, 74, -PI, -PI + PI * k, 40, Estilo.SOL if k < 0.75 else Estilo.BRASA, 10.0, true)
		for i in 9:
			var d := Vector2.from_angle(-PI + PI * i / 8.0)
			draw_line(c + d * 58, c + d * 63, Color(Estilo.CREME, 0.8), 2.0, true)
		var s := str(int(absf(ve.vf) * 3.6))
		var f := Estilo.titulo()
		tx(c + Vector2(-larg(s, 38, f) * 0.5, -4), s, 38, Estilo.CREME, f)
		tx(c + Vector2(-16, 14), "km/h", 14, Estilo.CREME, null, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		if ve.vida < 999.0:
			draw_rect(Rect2(c + Vector2(-60, 20), Vector2(120, 6)), Color(Estilo.PETROLEO, 0.8))
			draw_rect(Rect2(c + Vector2(-60, 20), Vector2(120 * ve.vida / 1000.0, 6)), Estilo.FOLHA if ve.vida > 420.0 else Estilo.BRASA)

	func _mira(v: Vector2) -> void:
		var j := Jogo.jogador
		if not j.mirando or j.morto:
			return
		var c := v * 0.5
		var ab := 9.0 + j.t_arma * 40.0
		var cor := Estilo.CREME
		for a in 3:
			var d := Vector2.from_angle(-PI * 0.5 + a * TAU / 3.0)
			draw_line(c + d * ab, c + d * (ab + 9.0), Estilo.PETROLEO, 5.0, true)
			draw_line(c + d * ab, c + d * (ab + 9.0), cor, 2.5, true)
		draw_circle(c, 2.6, Estilo.PETROLEO)
		draw_circle(c, 1.7, Estilo.SOL)

	func _objetivo(v: Vector2) -> void:
		if h.objetivo == "" or h.cine > 0.3:
			return
		var x := 28.0 if not Jogo.toque else 230.0
		var w := 380.0
		var f := Estilo.forte()
		var tam := f.get_multiline_string_size(h.objetivo, HORIZONTAL_ALIGNMENT_LEFT, w, 21)
		var k := smoothstep(0.0, 0.35, h.t_obj)
		var p := Vector2(x - (1.0 - k) * 60.0, 30.0)
		var brilho := maxf(0.0, 1.0 - h.t_obj * 0.7)
		var cx := PackedVector2Array([p + Vector2(-8, -4), p + Vector2(tam.x + 26, -4), p + Vector2(tam.x + 14, tam.y + 14), p + Vector2(-8, tam.y + 14)])
		draw_colored_polygon(cx, Color(Estilo.PETROLEO.lerp(Estilo.SOL, brilho * 0.7), 0.78 * k))
		draw_rect(Rect2(p + Vector2(-8, -4), Vector2(5, tam.y + 18)), Color(Estilo.SOL, k))
		draw_multiline_string(f, p + Vector2(6, 21), h.objetivo, HORIZONTAL_ALIGNMENT_LEFT, w, 21, -1, Color(Estilo.CREME, k))

	func _avisos(v: Vector2) -> void:
		var f := Estilo.forte()
		var y := 34.0 + (0.0 if h.objetivo == "" else f.get_multiline_string_size(h.objetivo, HORIZONTAL_ALIGNMENT_LEFT, 380, 21).y + 32.0)
		var x := 28.0 if not Jogo.toque else 230.0
		for d: Array in h.dicas:
			var a := clampf(d[1], 0.0, 1.0)
			var t := f.get_multiline_string_size(d[0], HORIZONTAL_ALIGNMENT_LEFT, 360, 18)
			draw_rect(Rect2(x - 8, y - 2, t.x + 22, t.y + 12), Color(Estilo.PETROLEO, 0.7 * a))
			draw_multiline_string(f, Vector2(x + 2, y + 18), d[0], HORIZONTAL_ALIGNMENT_LEFT, 360, 18, -1, Color(Estilo.CREME, a))
			y += t.y + 20.0
		if h.post_k > 0.0 and not h.posts.is_empty() and h.fala_txt == "":
			var po: Dictionary = h.posts[0]
			var a := minf(1.0, h.post_k) * minf(1.0, (6.5 - h.post_k) * 4.0)
			var t := f.get_multiline_string_size(po.txt, HORIZONTAL_ALIGNMENT_LEFT, 280, 16)
			var p := Vector2(v.x - 330.0 + (1.0 - a) * 40.0, 134.0)
			draw_rect(Rect2(p, Vector2(304, t.y + 36)), Color(Estilo.CREME, 0.92 * a))
			draw_rect(Rect2(p, Vector2(5, t.y + 36)), Color(Estilo.AGUA, a))
			draw_string(f, p + Vector2(16, 20), po.autor, HORIZONTAL_ALIGNMENT_LEFT, 280, 15, Color("0f7a72", a))
			draw_multiline_string(f, p + Vector2(16, 40), po.txt, HORIZONTAL_ALIGNMENT_LEFT, 280, 16, -1, Color(Estilo.PETROLEO, a))
		if h.contexto != "":
			var s := h.contexto
			var w := larg(s, 22, f)
			var p := Vector2(v.x * 0.5 - w * 0.5, v.y - 176.0)
			var cx := PackedVector2Array([p + Vector2(-22, -26), p + Vector2(w + 26, -26), p + Vector2(w + 18, 12), p + Vector2(-30, 12)])
			draw_colored_polygon(cx, Color(Estilo.PETROLEO, 0.8))
			if h.progresso_ctx > 0.0:
				var k := h.progresso_ctx
				draw_colored_polygon(PackedVector2Array([p + Vector2(-29, 7), p + Vector2(-29 + (w + 48) * k, 7), p + Vector2(-30 + (w + 48) * k, 12), p + Vector2(-30, 12)]), Estilo.SOL)
			draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Estilo.CREME)

	func _cartao(v: Vector2) -> void:
		if h.cartao.is_empty():
			return
		var c := h.cartao
		var e: float = c.d - c.k
		var a := minf(1.0, e * 5.0) * minf(1.0, c.k * 2.0)
		var f := Estilo.titulo()
		var tam := 64
		while larg(c.t, tam, f) > v.x - 80.0 and tam > 24:
			tam -= 4
		var w := larg(c.t, tam, f)
		var y := v.y * 0.36
		var esc := lerpf(1.25, 1.0, smoothstep(0.0, 0.22, e))
		draw_set_transform(Vector2(v.x * 0.5, y), 0.0, Vector2.ONE * esc)
		var bw := w * 0.5 + 34.0
		draw_colored_polygon(PackedVector2Array([Vector2(-bw + 14, -tam * 0.86), Vector2(bw + 14, -tam * 0.86), Vector2(bw - 14, tam * 0.24), Vector2(-bw - 14, tam * 0.24)]), Color(Estilo.PETROLEO, 0.82 * a))
		draw_string(f, Vector2(-w * 0.5, 0), c.t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(c.cor, a))
		if c.sub != "":
			var ws := larg(c.sub, 24, Estilo.forte())
			tx(Vector2(-ws * 0.5, tam * 0.24 + 32), c.sub, 24, Color(Estilo.CREME, a))
		draw_set_transform(Vector2.ZERO)

	func _fala(v: Vector2) -> void:
		if h.fala_txt == "":
			return
		var g: Array = h.GENTE.get(h.fala_quem, h.GENTE.faisca)
		var f := Estilo.forte()
		var w := minf(680.0, v.x - 220.0)
		var s := h.fala_txt.left(int(h.fala_t * 34.0) + 1)
		var tam := f.get_multiline_string_size(h.fala_txt, HORIZONTAL_ALIGNMENT_LEFT, w, 23)
		var alt := maxf(tam.y + 40.0, 86.0)
		var x := v.x * 0.5 - (minf(w, tam.x) + 90.0) * 0.5
		var y := v.y - alt - maxf(30.0, v.y * 0.1 * h.cine + 14.0)
		draw_rect(Rect2(x + 40, y, minf(w, tam.x) + 84, alt), Color(Estilo.PETROLEO, 0.88))
		var c := Vector2(x + 40, y + alt * 0.5)
		draw_circle(c, 50, g[1])
		draw_circle(c, 45, Estilo.PETROLEO.lerp(g[1], 0.35))
		if h.retratos.has(h.fala_quem):
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for k in 32:
				var d := Vector2.from_angle(k * TAU / 32.0)
				pts.append(c + d * 45)
				uvs.append(Vector2(0.5, 0.5) + d * 0.48)
			draw_colored_polygon(pts, Color.WHITE, uvs, h.retratos[h.fala_quem])
		draw_string(Estilo.titulo(), Vector2(x + 104, y + 25), g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, g[1])
		draw_multiline_string(f, Vector2(x + 104, y + 52), s, HORIZONTAL_ALIGNMENT_LEFT, w, 23, -1, Estilo.CREME)
