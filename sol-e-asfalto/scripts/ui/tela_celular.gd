class_name TelaCelular
extends Control
## Celular da Faisca: Buxixo (rede social da cidade), Pontos (lojas) e Corre (progresso).

var aba := 0
var corpo := VBoxContainer.new()
var abas: Array[Button] = []


func _ready() -> void:
	var f := ColorRect.new()
	f.color = Color(Estilo.PETROLEO, 0.45)
	f.set_anchors_preset(PRESET_FULL_RECT)
	add_child(f)
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	var s := Estilo.caixa(Color("10333a"), 30, 7, Color("081a1e"), 20.0)
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size = Vector2(430, 640)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var topo := HBoxContainer.new()
	var hr := Estilo.rotulo(Jogo.clima.texto() + ("  chuva" if Jogo.clima.chuva > 0.4 else ("  noite" if Jogo.clima.noite > 0.5 else "  sol")), 16, Estilo.CINZA)
	hr.size_flags_horizontal = SIZE_EXPAND_FILL
	topo.add_child(hr)
	topo.add_child(Estilo.rotulo("R$ %d" % Jogo.dinheiro, 16, Estilo.SOL, Estilo.titulo()))
	v.add_child(topo)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	v.add_child(hb)
	for i in 3:
		var b := Estilo.botao(["Buxixo", "Pontos", "Corre"][i], _abrir.bind(i), 17)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.toggle_mode = true
		hb.add_child(b)
		abas.append(b)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	corpo.size_flags_horizontal = SIZE_EXPAND_FILL
	corpo.add_theme_constant_override("separation", 10)
	sc.add_child(corpo)
	v.add_child(Estilo.botao("Guardar celular", func() -> void: Jogo.hud.fechar(), 17))
	_abrir(0)


func _abrir(i: int) -> void:
	aba = i
	for k in 3:
		abas[k].set_pressed_no_signal(k == i)
	for n in corpo.get_children():
		n.queue_free()
	match i:
		0: _feed()
		1: _pontos()
		2: _corre()


func _cartao(cor: Color) -> VBoxContainer:
	var p := PanelContainer.new()
	var s := Estilo.caixa(Color(Estilo.CREME, 0.07), 8, 0, cor, 12.0)
	s.border_width_left = 4
	p.add_theme_stylebox_override("panel", s)
	corpo.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	return v


func _linha(v: Control, t: String, tam: int, cor: Color, f: Font = null) -> void:
	var l := Estilo.rotulo(t, tam, cor, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)


func _feed() -> void:
	if Jogo.hud.posts.is_empty():
		_linha(corpo, "Nada por aqui ainda. Dá uma volta na cidade.", 17, Estilo.CINZA)
	for p: Dictionary in Jogo.hud.posts:
		var v := _cartao(Estilo.AGUA)
		_linha(v, p.autor, 15, Estilo.AGUA, Estilo.forte())
		_linha(v, p.txt, 18, Estilo.CREME)
		_linha(v, "%s   %d curtidas" % [p.hora, p.curt], 14, Estilo.CINZA)


func _pontos() -> void:
	_linha(corpo, "O caixa sobe com o movimento e vai pro cofre quando enche. Toque para traçar a rota.", 15, Estilo.CINZA)
	var ls := Jogo.lojas.todas.duplicate()
	var p := Jogo.jogador.global_position
	ls.sort_custom(func(a: Loja, b: Loja) -> bool: return a.d.entrada.distance_to(p) < b.d.entrada.distance_to(p))
	for l: Loja in ls:
		var b := Estilo.botao("%s\n%s\nCaixa %s   |   %d m" % [l.d.nome, l.situacao(), l.estimativa(), int(l.d.entrada.distance_to(p))], func() -> void:
			Jogo.hud.ir_para(l.d.entrada, true)
			Jogo.hud.fechar(), 16, false)
		corpo.add_child(b)


func _corre() -> void:
	var pr := Jogo.progresso
	var v := _cartao(Estilo.SOL)
	_linha(v, "História", 17, Estilo.SOL, Estilo.titulo())
	_linha(v, Jogo.missoes.resumo(), 18, Estilo.CREME)
	v = _cartao(Color("ffb52e"))
	_linha(v, "Cajus dourados", 17, Estilo.SOL, Estilo.titulo())
	_linha(v, "%d de %d encontrados" % [pr.cajus.size(), Missoes.TOTAL_CAJUS], 18, Estilo.CREME)
	v = _cartao(Estilo.AGUA)
	_linha(v, "Bicos", 17, Estilo.SOL, Estilo.titulo())
	_linha(v, "%d corridas de táxi, %d rachas vencidos" % [int(pr.entregas), int(pr.rachas)], 18, Estilo.CREME)
	v = _cartao(Estilo.BRASA)
	_linha(v, "Folha corrida", 17, Estilo.SOL, Estilo.titulo())
	_linha(v, "%d lojas assaltadas, %d vezes presa, %d vezes no posto" % [int(pr.get("assaltos", 0)), int(pr.get("prisoes", 0)), int(pr.get("mortes", 0))], 18, Estilo.CREME)
