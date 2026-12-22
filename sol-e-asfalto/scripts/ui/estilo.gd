class_name Estilo
extends RefCounted
## Cores, fontes e controles prontos da interface.

const PETROLEO := Color("0c2a30")
const SOL := Color("ffc52e")
const BRASA := Color("ff5a36")
const CREME := Color("fff2d8")
const AGUA := Color("35c2b4")
const FOLHA := Color("8ccf4d")
const CINZA := Color("9db4b2")

static var _t: FontFile
static var _x: FontVariation
static var _xb: FontVariation
static var _tema: Theme


static func titulo() -> Font:
	if _t == null:
		_t = load("res://fontes/bungee.woff2")
	return _t


static func texto() -> Font:
	if _x == null:
		_x = FontVariation.new()
		_x.base_font = load("res://fontes/barlow.woff2")
	return _x


static func forte() -> Font:
	if _xb == null:
		_xb = FontVariation.new()
		_xb.base_font = load("res://fontes/barlow.woff2")
		_xb.variation_embolden = 0.55
	return _xb


static func caixa(cor: Color, raio := 6, borda := 0, cor_borda := SOL, margem := 14.0, inclina := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.set_border_width_all(borda)
	s.border_color = cor_borda
	s.set_content_margin_all(margem)
	s.skew.x = inclina
	return s


static func tema() -> Theme:
	if _tema:
		return _tema
	var t := Theme.new()
	t.default_font = texto()
	t.default_font_size = 20
	var n := caixa(Color(CREME, 0.07), 4, 0, SOL, 10.0, 0.12)
	var h := caixa(SOL, 4, 0, SOL, 10.0, 0.12)
	var d := caixa(Color(CREME, 0.03), 4, 0, SOL, 10.0, 0.12)
	for s: StyleBoxFlat in [n, h, d]:
		s.content_margin_left = 20
		s.content_margin_right = 20
	t.set_stylebox("normal", "Button", n)
	t.set_stylebox("hover", "Button", h)
	t.set_stylebox("pressed", "Button", h)
	t.set_stylebox("focus", "Button", h)
	t.set_stylebox("disabled", "Button", d)
	t.set_color("font_color", "Button", CREME)
	for c: String in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", PETROLEO)
	t.set_color("font_disabled_color", "Button", Color(CREME, 0.35))
	t.set_color("font_color", "Label", CREME)
	t.set_stylebox("panel", "PanelContainer", caixa(Color(PETROLEO, 0.93), 8, 0, SOL, 22.0))
	var tr := caixa(Color(CREME, 0.15), 3, 0, SOL, 3.0)
	var gr := caixa(SOL, 3, 0, SOL, 3.0)
	t.set_stylebox("slider", "HSlider", tr)
	t.set_stylebox("grabber_area", "HSlider", gr)
	t.set_stylebox("grabber_area_highlight", "HSlider", gr)
	_tema = t
	return t


static func rotulo(tx: String, tam := 20, cor := CREME, fonte: Font = null) -> Label:
	var l := Label.new()
	l.text = tx
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	if fonte:
		l.add_theme_font_override("font", fonte)
	return l


static func botao(tx: String, f: Callable, tam := 24, grande := true) -> Button:
	var b := Button.new()
	b.text = tx
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", tam)
	if grande:
		b.add_theme_font_override("font", titulo())
	b.pressed.connect(func() -> void:
		Som.tocar("clique", -4.0)
		f.call())
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	return b
