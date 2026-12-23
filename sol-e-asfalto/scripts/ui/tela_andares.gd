class_name TelaAndares
extends Control
## Painel do elevador (ou da escada): escolhe o andar.

var d: Dictionary
var atual := 0


func _ready() -> void:
	var f := ColorRect.new()
	f.color = Color(Estilo.PETROLEO, 0.5)
	f.set_anchors_preset(PRESET_FULL_RECT)
	add_child(f)
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(Estilo.rotulo("ESCADA" if d.get("escada", false) else "ELEVADOR", 26, Estilo.SOL, Estilo.titulo()))
	var g := GridContainer.new()
	var n := Interiores.pisos(d)
	g.columns = 4 if n > 6 else 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	var foco: Button = null
	for k in range(n - 1, -2, -1):
		if k == -1 and not d.has("topo"):
			continue
		var andar := k
		var nome := "Terraço" if k == -1 else ("Térreo" if k == 0 else "%dº andar" % k)
		var b := Estilo.botao(nome, func() -> void:
			Jogo.hud.fechar()
			Jogo.interiores.ir(d, andar), 18)
		b.disabled = k == atual
		b.custom_minimum_size.x = 150
		g.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	v.add_child(Estilo.botao("Ficar aqui", func() -> void: Jogo.hud.fechar(), 18))
	if foco:
		foco.grab_focus()
