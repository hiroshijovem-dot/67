class_name Menu
extends CanvasLayer
## Carregamento, menu principal, pausa e opcoes.

var raiz := Control.new()
var marca := Marca.new()
var painel := VBoxContainer.new()
var carga := 0.0
var carga_txt := "Acordando a cidade"
var modo := "carga"       # carga, inicio, pausa, ""


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	raiz.theme = Estilo.tema()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(raiz)
	marca.m = self
	marca.set_anchors_preset(Control.PRESET_FULL_RECT)
	marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(marca)
	painel.add_theme_constant_override("separation", 10)
	raiz.add_child(painel)


func _limpar() -> void:
	for n in painel.get_children():
		painel.remove_child(n)
		n.queue_free()


func _por(botoes: Array) -> void:
	_limpar()
	var primeiro: Control
	for b: Control in botoes:
		painel.add_child(b)
		if primeiro == null and b is Button:
			primeiro = b
	painel.custom_minimum_size = Vector2(380, 0)
	painel.reset_size()
	if primeiro and not Jogo.toque:
		primeiro.grab_focus.call_deferred()


func _process(_dt: float) -> void:
	raiz.visible = modo != ""
	if modo == "":
		return
	var v := raiz.size
	painel.position = Vector2(76, maxf(210.0, v.y * 0.5 - painel.size.y * 0.5 + 90.0))
	if painel.position.y + painel.size.y > v.y - 16.0:
		painel.position.y = maxf(12.0, v.y - painel.size.y - 16.0)
	marca.queue_redraw()


func progresso(f: float, t: String) -> void:
	carga = f
	carga_txt = t


func inicio() -> void:
	modo = "inicio"
	var l := []
	if Jogo.tem_salvo():
		l.append(Estilo.botao("Continuar", func() -> void: Jogo.principal.comecar(true), 28))
	l.append(Estilo.botao("Novo jogo", func() -> void: Jogo.principal.comecar(false), 28))
	l.append(Estilo.botao("Controles", _controles.bind(inicio), 22))
	l.append(Estilo.botao("Opções", _opcoes.bind(inicio), 22))
	if not OS.has_feature("web"):
		l.append(Estilo.botao("Sair", func() -> void: get_tree().quit(), 22))
	_por(l)


func pausar() -> void:
	modo = "pausa"
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var l := [Estilo.botao("Voltar pra rua", continuar, 28), Estilo.botao("Mapa", func() -> void:
		continuar()
		Jogo.hud.abrir(TelaMapa.new()), 22)]
	if Jogo.missoes.ativa:
		l.append(Estilo.botao("Desistir da missão", func() -> void:
			continuar()
			Jogo.missoes.falhar("Você desistiu"), 22))
	l.append(Estilo.botao("Controles", _controles.bind(pausar), 22))
	l.append(Estilo.botao("Opções", _opcoes.bind(pausar), 22))
	l.append(Estilo.botao("Salvar e ir pro menu", func() -> void:
		if not Jogo.missoes.ativa:
			Jogo.salvar()
		get_tree().paused = false
		Jogo.jogando = false
		get_tree().reload_current_scene(), 22))
	_por(l)


func continuar() -> void:
	modo = ""
	_limpar()
	get_tree().paused = false
	Jogo.principal.prender_mouse()


func _controles(volta: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 3)
	for p: Array in [["W A S D", "Andar e dirigir"], ["Mouse", "Olhar"], ["Shift", "Correr"], ["Espaço", "Pular / freio de mão"], ["F", "Entrar e sair de veículos"], ["E", "Falar, comprar, arrombar, consertar"],
			["Botão esquerdo", "Bater / atirar"], ["Botão direito", "Mirar (rende atendentes)"], ["Q ou rodinha", "Trocar de arma"], ["M ou Tab", "Mapa e situação das lojas"], ["T", "Celular"], ["R", "Trocar rádio"], ["H", "Buzina"], ["V / C", "Câmera / olhar pra trás"]]:
		g.add_child(Estilo.rotulo(p[0], 18, Estilo.SOL, Estilo.forte()))
		g.add_child(Estilo.rotulo(p[1], 18))
	var c := PanelContainer.new()
	c.add_child(g)
	_por([c, Estilo.botao("Voltar", volta, 22)])


func _opcoes(volta: Callable) -> void:
	var l: Array = []
	for o: Array in [["Volume geral", "volume", 0.0, 1.0], ["Música", "musica", 0.0, 1.0], ["Sensibilidade", "sens", 0.3, 2.5], ["Gente e carros", "densidade", 0.3, 1.4]]:
		var h := HBoxContainer.new()
		var r := Estilo.rotulo(o[0], 20)
		r.custom_minimum_size.x = 170
		var s := HSlider.new()
		s.min_value = o[2]
		s.max_value = o[3]
		s.step = 0.05
		s.value = Jogo.conf[o[1]]
		s.custom_minimum_size = Vector2(240, 30)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(v: float) -> void:
			Jogo.conf[o[1]] = v
			Jogo.aplicar_conf())
		h.add_child(r)
		h.add_child(s)
		l.append(h)
	for o: Array in [["Sombras", "sombras"], ["Inverter olhar vertical", "inverter"]]:
		var b := Estilo.botao("", func() -> void: pass, 20, false)
		var tx := func() -> void: b.text = "%s: %s" % [o[0], "ligado" if Jogo.conf[o[1]] else "desligado"]
		b.pressed.connect(func() -> void:
			Jogo.conf[o[1]] = not Jogo.conf[o[1]]
			tx.call()
			Jogo.aplicar_conf())
		tx.call()
		l.append(b)
	var c := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	for n: Control in l:
		v.add_child(n)
	c.add_child(v)
	_por([c, Estilo.botao("Voltar", func() -> void:
		Jogo.gravar_conf()
		volta.call(), 22)])


class Marca extends Control:
	var m: Menu

	func _draw() -> void:
		var v := size
		if m.modo == "carga":
			draw_rect(Rect2(Vector2.ZERO, v), Estilo.PETROLEO)
			var c := Vector2(v.x * 0.72, v.y * 0.62)
			for k in 5:
				draw_circle(c, 270.0 - k * 34.0, Estilo.BRASA.lerp(Estilo.SOL, k / 4.0) * Color(1, 1, 1, 1))
			for k in 7:
				draw_rect(Rect2(c.x - 300, c.y + 30 + k * 36, 600, 6 + k * 3.6), Estilo.PETROLEO)
		elif m.modo == "pausa":
			draw_rect(Rect2(Vector2.ZERO, v), Color(Estilo.PETROLEO, 0.72))
		else:
			var g := PackedVector2Array([Vector2.ZERO, Vector2(v.x * 0.62, 0), Vector2(v.x * 0.42, v.y), Vector2(0, v.y)])
			draw_polygon(g, PackedColorArray([Color(Estilo.PETROLEO, 0.9), Color(Estilo.PETROLEO, 0.0), Color(Estilo.PETROLEO, 0.0), Color(Estilo.PETROLEO, 0.9)]))
		var f := Estilo.titulo()
		var tam := 92 if v.y > 560 else 60
		if m.painel.position.y < 180.0 and m.painel.get_child_count() > 0:
			tam = 0
		if tam > 0:
			draw_set_transform(Vector2(76, 60 + tam * 0.7), -0.035)
			draw_string(f, Vector2(5, 5), "SOL &", HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.PETROLEO)
			draw_string(f, Vector2(0, 0), "SOL &", HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.SOL)
			draw_string(f, Vector2(5, tam * 0.92 + 5), "ASFALTO", HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.PETROLEO)
			draw_string(f, Vector2(0, tam * 0.92), "ASFALTO", HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.CREME)
			draw_set_transform(Vector2.ZERO)
		if m.modo == "carga":
			var w := minf(520.0, v.x - 152.0)
			var p := Vector2(76, v.y - 96)
			draw_string(Estilo.forte(), p + Vector2(0, -14), m.carga_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Estilo.CREME)
			draw_rect(Rect2(p, Vector2(w, 12)), Color(Estilo.CREME, 0.15))
			draw_rect(Rect2(p, Vector2(w * m.carga, 12)), Estilo.SOL)
