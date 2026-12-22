class_name TelaLoja
extends Control
## Balcao de compras da loja.

var loja: Loja
var lista := VBoxContainer.new()
var saldo := Label.new()
var info := Label.new()


func _ready() -> void:
	var f := ColorRect.new()
	f.color = Color(Estilo.PETROLEO, 0.55)
	f.set_anchors_preset(PRESET_FULL_RECT)
	add_child(f)
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(620, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(Estilo.rotulo(loja.d.nome, 30, loja.d.tema.lightened(0.35), Estilo.titulo()))
	info.add_theme_color_override("font_color", Estilo.CINZA)
	v.add_child(info)
	lista.add_theme_constant_override("separation", 6)
	v.add_child(lista)
	var b := HBoxContainer.new()
	v.add_child(b)
	saldo.add_theme_font_override("font", Estilo.titulo())
	saldo.add_theme_font_size_override("font_size", 24)
	saldo.add_theme_color_override("font_color", Estilo.SOL)
	saldo.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_child(saldo)
	b.add_child(Estilo.botao("Sair", func() -> void: Jogo.hud.fechar(), 20))
	_montar(0)


func _montar(foco: int) -> void:
	for n in lista.get_children():
		n.queue_free()
	var ps := loja.produtos()
	info.text = loja.situacao() + ("  |  Freguesa da casa: %d%% de desconto" % int(round((1.0 - loja.desconto()) * 100.0)) if loja.desconto() < 1.0 else ("  |  Preço salgado pra quem assalta" if loja.desconto() > 1.0 else ""))
	saldo.text = "R$ %d" % Jogo.dinheiro
	for i in ps.size():
		var p: Dictionary = ps[i]
		var b := Estilo.botao("", func() -> void:
			if loja.comprar(i):
				_montar(i), 20, false)
		b.disabled = not p.ok or Jogo.dinheiro < p.preco
		b.custom_minimum_size.y = 54
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		h.offset_left = 20
		h.offset_right = -20
		h.mouse_filter = MOUSE_FILTER_IGNORE
		var t := VBoxContainer.new()
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.add_theme_constant_override("separation", -4)
		var a := 1.0 if not b.disabled else 0.4
		var n := Estilo.rotulo(p.nome, 20, Color(Estilo.CREME, a), Estilo.forte())
		var d := Estilo.rotulo(p.info, 15, Color(Estilo.CINZA, a))
		var pr := Estilo.rotulo("R$ %d" % p.preco if p.ok or Jogo.dinheiro < p.preco else "Já tem", 20, Color(Estilo.SOL, a), Estilo.titulo())
		t.add_child(n)
		t.add_child(d)
		h.add_child(t)
		h.add_child(pr)
		b.add_child(h)
		var pinta := func(on: bool) -> void:
			n.add_theme_color_override("font_color", Estilo.PETROLEO if on else Color(Estilo.CREME, a))
			d.add_theme_color_override("font_color", Color(Estilo.PETROLEO, 0.8) if on else Color(Estilo.CINZA, a))
			pr.add_theme_color_override("font_color", Estilo.PETROLEO if on else Color(Estilo.SOL, a))
		b.focus_entered.connect(pinta.bind(true))
		b.focus_exited.connect(pinta.bind(false))
		lista.add_child(b)
		if i == foco and not b.disabled:
			b.grab_focus.call_deferred()
