class_name TelaMapa
extends Control
## Mapa grande: arrasta, aproxima, marca destino e mostra como esta cada loja.

var zoom := 0.95
var centro := Vector2.ZERO
var arrasta := false
var andou := 0.0
var perto: Loja
var toques := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR
	centro = Vector2(Jogo.jogador.global_position.x, Jogo.jogador.global_position.z)
	var b := Estilo.botao("Fechar", func() -> void: Jogo.hud.fechar(), 20)
	b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	b.position = Vector2(-150, 24)
	b.size = Vector2(120, 44)
	b.focus_mode = FOCUS_NONE
	add_child(b)


func _tela(w: Vector2) -> Vector2:
	return (w - centro) * zoom + size * 0.5


func _mundo(p: Vector2) -> Vector2:
	return (p - size * 0.5) / zoom + centro


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(1.15, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1.0 / 1.15, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			arrasta = e.pressed
			if e.pressed:
				andou = 0.0
			elif andou < 8.0:
				_marcar(_mundo(e.position))
	elif e is InputEventMouseMotion:
		if arrasta:
			andou += e.relative.length()
			centro -= e.relative / zoom
		perto = null
		for l in Jogo.lojas.todas:
			if _tela(Vector2(l.d.entrada.x, l.d.entrada.z)).distance_to(e.position) < 16.0:
				perto = l
		queue_redraw()


func _zoom(k: float, p: Vector2) -> void:
	var w := _mundo(p)
	zoom = clampf(zoom * k, 0.55, 4.0)
	centro += w - _mundo(p)
	queue_redraw()


func _marcar(w: Vector2) -> void:
	if perto:
		w = Vector2(perto.d.entrada.x, perto.d.entrada.z)
	var h := Jogo.hud
	if h.destino_manual and Vector2(h.destino.x, h.destino.z).distance_to(w) < 14.0 / zoom:
		h.ir_para(Vector3.INF)
	else:
		h.ir_para(Vector3(w.x, Cidade.altura(w), w.y), true)
		h.t_rota = -1.0
		h._navegar(0.0)
	Som.tocar("ponto", -6.0)
	queue_redraw()


func _process(_dt: float) -> void:
	var m := Input.get_vector("esq", "dir", "frente", "tras")
	if m != Vector2.ZERO:
		centro += m * 9.0 / zoom
		queue_redraw()


func _draw() -> void:
	var h := Jogo.hud
	draw_rect(Rect2(Vector2.ZERO, size), Color("1d6f7c"))
	draw_texture_rect(h.mapa.tex, Rect2(_tela(Mapa.ORIGEM), Mapa.TAM * zoom), false)
	var ft := Estilo.titulo()
	var fb := Estilo.forte()
	for q: Array in [["Morro do Caju", -330, -285], ["Jardim Goiaba", -105, -285], ["Vila Torneira", 285, -250], ["Porto Ferrugem", 375, -105], ["Centro Velho", -100, -195], ["Obra da Colosso", 0, -105],
			["Parque das Garças", 0, -10], ["Campinho da Vila", -285, 85], ["Largo da Matriz", -100, 100], ["Orla do Sal", 50, 175], ["Praia do Sal", -40, 262], ["Farol", -450, 78]]:
		var p := _tela(Cidade.warp(Vector2(q[1], q[2])))
		var n: String = q[0]
		var tam := int(clampf(14 * zoom, 12, 26))
		var w := ft.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_string_outline(ft, p - Vector2(w * 0.5, 0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 7, Color(Estilo.PETROLEO, 0.8))
		draw_string(ft, p - Vector2(w * 0.5, 0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.CREME)
	if h.rota_pts.size() > 1:
		var r := PackedVector2Array()
		for q in h.rota_pts:
			r.append(_tela(q))
		draw_polyline(r, Estilo.PETROLEO, 9.0, true)
		draw_polyline(r, Estilo.BRASA, 5.0, true)
	for l in Jogo.lojas.todas:
		h.painel_ponto(self, _tela(Vector2(l.d.entrada.x, l.d.entrada.z)), Estilo.SOL if l.aberta() else Estilo.CINZA, "$", 11.0)
	if Jogo.progresso.get("farejador", false):
		for c: Item in Jogo.missoes.cajus:
			if is_instance_valid(c):
				h.painel_ponto(self, _tela(Vector2(c.global_position.x, c.global_position.z)), Color("ffb52e"), "c", 7.0)
	for i: Dictionary in h.icones.values():
		var w := h.pos_icone(i)
		if w != Vector3.INF:
			h.painel_ponto(self, _tela(Vector2(w.x, w.z)), i.cor, i.txt, 12.0)
	if h.destino_manual and h.destino != Vector3.INF:
		h.painel_ponto(self, _tela(Vector2(h.destino.x, h.destino.z)), Estilo.BRASA, "", 9.0)
	var j := Jogo.jogador
	var pj := _tela(Vector2(j.global_position.x, j.global_position.z))
	var fr := j.carro.frente() if j.carro else -j.global_basis.z
	var a := Vector2(fr.x, fr.z).angle()
	var ps := PackedVector2Array()
	for q: Vector2 in [Vector2(17, 0), Vector2(-12, 11), Vector2(-6, 0), Vector2(-12, -11)]:
		ps.append(pj + q.rotated(a))
	draw_colored_polygon(ps, Estilo.CREME)
	ps.append(ps[0])
	draw_polyline(ps, Estilo.PETROLEO, 3.0, true)
	draw_rect(Rect2(0, size.y - 42, size.x, 42), Color(Estilo.PETROLEO, 0.85))
	draw_string(fb, Vector2(24, size.y - 15), "Clique marca o destino. Arraste para mover, rodinha para aproximar. Passe o mouse num $ para ver o caixa da loja.", HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 17, Estilo.CREME)
	if perto:
		var l := perto
		var p := _tela(Vector2(l.d.entrada.x, l.d.entrada.z)) + Vector2(20, -46)
		var li := [l.d.nome, l.situacao(), "Caixa agora: " + l.estimativa(), "Cofre: " + l.estimativa_cofre(), l.risco()]
		var w := 0.0
		for s: String in li:
			w = maxf(w, fb.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
		p.x = minf(p.x, size.x - w - 50)
		p.y = clampf(p.y, 10, size.y - 180)
		draw_rect(Rect2(p, Vector2(w + 30, 128)), Color(Estilo.PETROLEO, 0.95))
		draw_rect(Rect2(p, Vector2(5, 128)), Estilo.SOL)
		for k in li.size():
			draw_string(fb, p + Vector2(18, 25 + k * 23), li[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, [Estilo.SOL, Estilo.CREME, Estilo.FOLHA, Estilo.CREME, Estilo.CINZA][k])
