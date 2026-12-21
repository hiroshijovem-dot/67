class_name Menu
extends Control
## Menus no estilo do Minecraft: titulo sobre o cenario girando, botoes cinza quadrados com texto
## amarelo ao passar o mouse, lista de mundos com selecao (duplo clique joga), criar mundo
## (nome e semente) e menu do jogo com Esc. Quem usa liga os sinais.

signal play_requested(entry: Dictionary)
signal resume_requested
signal exit_requested
signal quit_requested
signal ajuste_agua(nivel: int)

const BTN_FILL := Color(0.42, 0.42, 0.42)
const BTN_HOVER := Color(0.55, 0.55, 0.58)
const BTN_DOWN := Color(0.3, 0.3, 0.3)
const BTN_OFF := Color(0.24, 0.24, 0.24)
const BTN_EDGE := Color(0.1, 0.1, 0.1)
const ROW_SEL := Color(0.4, 0.46, 0.62)
const YELLOW := Color(1.0, 1.0, 0.63)
const TITLE_YELLOW := Color(1.0, 0.85, 0.25)
const SPLASHES := ["Cuidado com as ondas!", "Agora com mar!", "Pegue uma pá!", "Blocos por todo lado!", "Não pise no mar!"]

var reg: SystemFont
var bold: SystemFont
var dirt: TextureRect
var dim: ColorRect
var screens: Dictionary = {}
var worlds_list: VBoxContainer
var worlds_empty: Label
var play_btn: Button
var del_btn: Button
var name_edit: LineEdit
var seed_edit: LineEdit
var modo_btn: Button                     # alterna sobrevivencia / criativo para o mundo novo
var modo_sobrevivencia: bool = true      # mundo novo comeca em sobrevivencia
var confirm: ConfirmationDialog
var to_delete: Dictionary = {}
var sel: Dictionary = {}
var _root: Control
var agua_btn: Button
var distancia_btn: Button
var nuvens_btn: Button
var fps_btn: Button
var toque_btn: Button
var som_btn: Button
var tela_anterior: String = "main"
var party: Party = null                  # a party (multijogador) ligada a esta tela
var party_estado: Label                  # ultima mensagem da party (criada, entrou, erro...)
var party_codigo: Label
var party_copiar: Button
var party_criar_btn: Button
var party_entrada: LineEdit
var party_entrar_btn: Button
var party_lista: VBoxContainer
var party_sair_btn: Button


func setup() -> void:
	reg = _font(false)
	bold = _font(true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fit()
	get_viewport().size_changed.connect(_fit)
	dirt = TextureRect.new()
	dirt.texture = _dirt_texture()
	dirt.stretch_mode = TextureRect.STRETCH_TILE
	dirt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dirt.modulate = Color(0.42, 0.42, 0.42)
	dirt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dirt)
	dirt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim = ColorRect.new()
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screens["main"] = _build_main()
	screens["mundos"] = _build_worlds()
	screens["criar"] = _build_create()
	screens["pausa"] = _build_pause()
	screens["opcoes"] = _build_opcoes()
	screens["multi"] = _build_multi()
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Excluir este mundo? Isso não pode ser desfeito."
	confirm.get_ok_button().text = "Excluir"
	confirm.get_cancel_button().text = "Cancelar"
	confirm.confirmed.connect(_on_confirm_delete)
	add_child(confirm)
	visible = false


## O menu esta dentro de um CanvasLayer (nao e um Control), entao ancoras de tela cheia
## resolvem para tamanho zero: ocupa a janela pelo tamanho explicito, e acompanha quando ela muda.
func _fit() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size


func show_main() -> void:
	_show("main")


func show_worlds() -> void:
	for c in worlds_list.get_children():
		worlds_list.remove_child(c)
		c.queue_free()
	sel = {}
	var mundos: Array = Saves.list()
	worlds_empty.visible = mundos.is_empty()
	for e in mundos:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var b := Button.new()
		b.text = String(e["nome"])
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		_style_row(b)
		b.pressed.connect(func() -> void: _select(e, b))
		b.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).double_click:
				play_requested.emit(e))
		row.add_child(b)
		var quando := "nunca"
		if int(e["ultimo"]) != 0:
			quando = Time.get_datetime_string_from_unix_time(int(e["ultimo"]), true).substr(0, 16)
		var modo: String = "sobrevivência" if bool(e.get("sobrevivencia", false)) else "criativo"
		var info := _text("%s · semente %d\n%s" % [modo, int(e["seed"]), quando], 12, false, 0, Color(0.75, 0.75, 0.75))
		info.custom_minimum_size = Vector2(190, 0)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(info)
		worlds_list.add_child(row)
	_refresh_buttons()
	_show("mundos")


func show_create() -> void:
	var n: int = Saves.list().size() + 1
	name_edit.text = "Novo mundo" if n == 1 else "Novo mundo %d" % n
	seed_edit.text = ""
	_show("criar")
	name_edit.grab_focus()


func show_pause() -> void:
	_show("pausa")


func hide_menu() -> void:
	visible = false


func _show(nome: String) -> void:
	var com_terra: bool = nome == "mundos" or nome == "criar" or nome == "opcoes" or nome == "multi"
	dirt.visible = com_terra
	dim.visible = not com_terra
	dim.color = Color(0, 0, 0, 0.55) if nome == "pausa" else Color(0, 0, 0, 0.18)
	for k in screens:
		screens[k].visible = (k == nome)
	visible = true


# ---------------------------------------------------------------- telas

func _build_main() -> Control:
	var v := _screen(400)
	_add(v, _text("BLOCOVERSO", 56, true, 4, TITLE_YELLOW))
	_add(v, _text(SPLASHES[randi() % SPLASHES.size()], 16, true, 2, YELLOW))
	_add(v, _spacer(18))
	_add(v, _button("Jogar", 400, func() -> void: show_worlds()))
	_add(v, _button("Multijogador", 400, func() -> void: show_multi()))
	_add(v, _button("Opções", 400, func() -> void: show_opcoes("main")))
	_add(v, _button("Sair do jogo", 400, func() -> void: quit_requested.emit()))
	_add(v, _spacer(10))
	_add(v, _text("Blocoverso · versão Godot", 12, false, 1, Color(0.85, 0.85, 0.85)))
	return _root


func _build_worlds() -> Control:
	var v := _screen(600)
	_add(v, _text("Selecionar mundo", 22, true, 2, Color(1, 1, 1)))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.45)))
	box.custom_minimum_size = Vector2(600, 300)
	_add(v, box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	worlds_list = VBoxContainer.new()
	worlds_list.add_theme_constant_override("separation", 4)
	worlds_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(worlds_list)
	worlds_empty = _text("Nenhum mundo ainda. Crie um novo.", 14, false, 1, Color(0.9, 0.9, 0.9))
	_add(v, worlds_empty)
	var row1 := _row()
	play_btn = _button("Jogar mundo selecionado", 296, func() -> void:
		if not sel.is_empty():
			play_requested.emit(sel))
	row1.add_child(play_btn)
	row1.add_child(_button("Criar novo mundo", 296, func() -> void: show_create()))
	_add(v, row1)
	var row2 := _row()
	del_btn = _button("Excluir", 296, func() -> void:
		if not sel.is_empty():
			_ask_delete(sel))
	row2.add_child(del_btn)
	row2.add_child(_button("Voltar", 296, func() -> void: _show("main")))
	_add(v, row2)
	return _root


func _build_create() -> Control:
	var v := _screen(480)
	_add(v, _text("Criar mundo novo", 22, true, 2, Color(1, 1, 1)))
	_add(v, _text("Nome do mundo", 14, false, 1, Color(0.9, 0.9, 0.9)))
	name_edit = LineEdit.new()
	name_edit.max_length = 32
	name_edit.custom_minimum_size = Vector2(440, 38)
	_style_field(name_edit)
	name_edit.text_submitted.connect(func(_t: String) -> void: _create())
	_add(v, name_edit)
	_add(v, _text("Semente", 14, false, 1, Color(0.9, 0.9, 0.9)))
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "ex.: 12345 ou uma palavra"
	seed_edit.max_length = 40
	seed_edit.custom_minimum_size = Vector2(440, 38)
	_style_field(seed_edit)
	seed_edit.text_submitted.connect(func(_t: String) -> void: _create())
	_add(v, seed_edit)
	_add(v, _text("Deixe em branco para um mundo aleatório", 12, false, 1, Color(0.75, 0.75, 0.75)))
	_add(v, _spacer(4))
	modo_btn = _button("", 440, func() -> void: _girar_modo())
	_add(v, modo_btn)
	_atualizar_modo_btn()
	_add(v, _spacer(4))
	var row := _row()
	row.add_child(_button("Criar mundo novo", 216, func() -> void: _create()))
	row.add_child(_button("Cancelar", 216, func() -> void: show_worlds()))
	_add(v, row)
	return _root


func _build_pause() -> Control:
	var v := _screen(400)
	_add(v, _button("Voltar ao jogo", 400, func() -> void: resume_requested.emit()))
	_add(v, _button("Opções", 400, func() -> void: show_opcoes("pausa")))
	_add(v, _button("Salvar e sair para o título", 400, func() -> void: exit_requested.emit()))
	_add(v, _button("Sair do jogo", 400, func() -> void: quit_requested.emit()))
	return _root


func _build_multi() -> Control:
	var v := _screen(480)
	_add(v, _text("Multijogador", 22, true, 2, Color(1, 1, 1)))
	_add(v, _text("Crie uma Party e mande o código para seus amigos, ou entre com um código recebido.", 13, false, 1, Color(0.9, 0.9, 0.9)))
	party_estado = _text("Crie uma Party ou entre com um código.", 13, false, 1, YELLOW)
	party_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	party_estado.custom_minimum_size = Vector2(480, 0)
	_add(v, party_estado)
	party_codigo = _text("", 20, true, 2, TITLE_YELLOW)
	_add(v, party_codigo)
	party_copiar = _button("Copiar código", 480, _copiar_codigo)
	_add(v, party_copiar)
	party_criar_btn = _button("Criar Party", 480, _criar_party)
	_add(v, party_criar_btn)
	party_entrada = LineEdit.new()
	party_entrada.placeholder_text = "Código da Party (ex.: BLV-ABCDE-FGHJK)"
	party_entrada.max_length = 20
	party_entrada.custom_minimum_size = Vector2(480, 38)
	_style_field(party_entrada)
	party_entrada.text_submitted.connect(func(_t: String) -> void: _entrar_party())
	_add(v, party_entrada)
	party_entrar_btn = _button("Entrar com código", 480, _entrar_party)
	_add(v, party_entrar_btn)
	_add(v, _text("Jogadores", 16, true, 1, Color(1, 1, 1)))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.45)))
	box.custom_minimum_size = Vector2(480, 150)
	_add(v, box)
	party_lista = VBoxContainer.new()
	party_lista.add_theme_constant_override("separation", 4)
	box.add_child(party_lista)
	party_sair_btn = _button("Sair da Party", 480, _sair_party)
	_add(v, party_sair_btn)
	_add(v, _button("Voltar", 480, func() -> void: _show("main")))
	return _root


func _build_opcoes() -> Control:
	var v := _screen(400)
	_add(v, _text("Opções", 40, true, 3, TITLE_YELLOW))
	_add(v, _spacer(12))
	agua_btn = _button("", 400, _girar_agua)
	_add(v, agua_btn)
	_add(v, _text("Baixa: mais rápida · Alta: mais detalhe na água", 12, false, 1, Color(0.85, 0.85, 0.85)))
	_add(v, _spacer(12))
	som_btn = _button("", 400, _girar_som)
	_add(v, som_btn)
	_add(v, _spacer(12))
	distancia_btn = _button("", 400, _girar_distancia)
	_add(v, distancia_btn)
	nuvens_btn = _button("", 400, _girar_nuvens)
	_add(v, nuvens_btn)
	fps_btn = _button("", 400, _girar_fps)
	_add(v, fps_btn)
	toque_btn = _button("", 400, _girar_toque)
	_add(v, toque_btn)
	_add(v, _text("Perto e sem nuvens rendem mais FPS em PCs fracos", 12, false, 1, Color(0.85, 0.85, 0.85)))
	_add(v, _text("No celular, Automático liga os botões na tela sozinho", 12, false, 1, Color(0.85, 0.85, 0.85)))
	_add(v, _spacer(12))
	_add(v, _button("Voltar", 400, func() -> void: _show(tela_anterior)))
	return _root


func show_opcoes(de: String) -> void:
	tela_anterior = de
	_atualizar_agua_btn()
	_atualizar_som_btn()
	_atualizar_otim_btns()
	_show("opcoes")


## Passa para o proximo nivel de qualidade; quem aplica e guarda e a cena principal.
func _girar_agua() -> void:
	ajuste_agua.emit((Ajustes.agua + 1) % 3)
	_atualizar_agua_btn()


func _atualizar_agua_btn() -> void:
	agua_btn.text = "Qualidade da água: " + Ajustes.nome_agua()


## Passa para o proximo nivel de som (Alto, Médio, Baixo, Mudo) e guarda.
func _girar_som() -> void:
	Ajustes.girar_som()
	_atualizar_som_btn()


func _atualizar_som_btn() -> void:
	som_btn.text = "Som: " + Ajustes.nome_som()


func _girar_distancia() -> void:
	Ajustes.girar_distancia()
	_atualizar_otim_btns()


func _girar_nuvens() -> void:
	Ajustes.girar_nuvens()
	_atualizar_otim_btns()


func _girar_fps() -> void:
	Ajustes.girar_fps()
	_atualizar_otim_btns()


func _girar_toque() -> void:
	Ajustes.girar_toque()
	_atualizar_otim_btns()


func _atualizar_otim_btns() -> void:
	distancia_btn.text = "Distância de desenho: " + Ajustes.nome_distancia()
	nuvens_btn.text = "Nuvens: " + Ajustes.nome_nuvens()
	fps_btn.text = "Limite de FPS: " + Ajustes.nome_fps()
	toque_btn.text = "Controles de toque: " + Ajustes.nome_toque()


func _girar_modo() -> void:
	modo_sobrevivencia = not modo_sobrevivencia
	_atualizar_modo_btn()


func _atualizar_modo_btn() -> void:
	modo_btn.text = "Modo: Sobrevivência" if modo_sobrevivencia else "Modo: Criativo"


func _create() -> void:
	var nome: String = name_edit.text.strip_edges()
	if nome == "":
		nome = "Novo mundo"
	var entry: Dictionary = Saves.create(nome, Saves.seed_from_text(seed_edit.text), modo_sobrevivencia)
	play_requested.emit(entry)


func _select(e: Dictionary, b: Button) -> void:
	for row in worlds_list.get_children():
		var rb: Button = row.get_child(0)
		rb.button_pressed = (rb == b)
	sel = e
	_refresh_buttons()


func _refresh_buttons() -> void:
	if play_btn != null:
		play_btn.disabled = sel.is_empty()
		del_btn.disabled = sel.is_empty()


func _ask_delete(e: Dictionary) -> void:
	to_delete = e
	confirm.popup_centered(Vector2i(420, 120))


func _on_confirm_delete() -> void:
	if not to_delete.is_empty():
		Saves.remove(to_delete)
	to_delete = {}
	show_worlds()


# ---------------------------------------------------------------- multijogador (Party)

## Liga esta tela a uma party (criada pela cena principal) e acompanha suas mudancas.
func ligar_party(p: Party) -> void:
	party = p
	p.lista_mudou.connect(_atualiza_party)
	p.estado.connect(_party_msg)
	_atualiza_party()


func show_multi() -> void:
	_atualiza_party()
	_show("multi")


func _party_msg(txt: String) -> void:
	if party_estado != null:
		party_estado.text = txt


func _criar_party() -> void:
	if party != null:
		party.criar_auto()


func _entrar_party() -> void:
	if party != null:
		party.entrar(party_entrada.text)


func _sair_party() -> void:
	if party != null:
		party.sair()
		_party_msg("Você saiu da Party.")


func _copiar_codigo() -> void:
	if party != null and party.codigo != "":
		DisplayServer.clipboard_set(party.codigo)
		_party_msg("Código copiado. Mande para seus amigos.")


## Redesenha a lista de jogadores e os botoes conforme o estado da party.
func _atualiza_party() -> void:
	if party == null or party_lista == null:
		return
	for c in party_lista.get_children():
		party_lista.remove_child(c)
		c.queue_free()
	var ids: Array = party.jogadores.keys()
	ids.sort()
	if ids.is_empty():
		party_lista.add_child(_text("Ninguém na Party ainda.", 13, false, 1, Color(0.75, 0.75, 0.75)))
	var eu: int = multiplayer.get_unique_id()
	for id in ids:
		var j: Dictionary = party.jogadores[id]
		var marca: String = ""
		if id == 1:
			marca += "  (host)"
		if id == eu:
			marca += "  (você)"
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 10)
		var nome := _text(String(j["nome"]) + marca, 14, false, 1, Color(0.95, 0.95, 0.95))
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(nome)
		if party.e_host and id != 1:
			var k := _button("Expulsar", 110, party.expulsar.bind(id))
			k.custom_minimum_size = Vector2(110, 30)
			linha.add_child(k)
		party_lista.add_child(linha)
	var em_party: bool = party.codigo != ""
	party_codigo.visible = em_party and party.e_host
	party_codigo.text = "Código: " + party.codigo
	party_copiar.visible = em_party and party.e_host
	party_criar_btn.visible = not em_party
	party_criar_btn.disabled = party.ocupado
	party_entrada.visible = not em_party
	party_entrar_btn.visible = not em_party
	party_sair_btn.visible = em_party


# ---------------------------------------------------------------- pecas de interface

## Tela centrada, sem caixa: so os itens, sobre o fundo (cenario ou terra).
func _screen(width: float) -> VBoxContainer:
	_root = CenterContainer.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(width, 0)
	v.add_theme_constant_override("separation", 10)
	_root.add_child(v)
	return v


func _row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h


func _add(v: Control, c: Control) -> void:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(c)


func _spacer(h: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _font(is_bold: bool) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Verdana", "DejaVu Sans", "Liberation Sans", "Arial", "sans-serif"])
	if is_bold:
		f.font_weight = 700
	return f


## Textura de terra do atlas, ampliada 2x (tile de 32 px), para o fundo das telas de mundo.
func _dirt_texture() -> Texture2D:
	var src: Image = Atlas.get_texture().get_image()
	var t: int = Blk.tiles_of(Blk.DIRT)[0]
	var x: int = (t % Atlas.COLS) * Atlas.TILE
	var y: int = (t / Atlas.COLS) * Atlas.TILE
	var tile: Image = src.get_region(Rect2i(x, y, Atlas.TILE, Atlas.TILE))
	tile.resize(Atlas.TILE * 2, Atlas.TILE * 2, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(tile)


func _text(txt: String, size: int, is_bold: bool, shadow: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", bold if is_bold else reg)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.1, 0.1, 0.1, 0.9))
	l.add_theme_constant_override("shadow_offset_x", shadow)
	l.add_theme_constant_override("shadow_offset_y", shadow)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(txt: String, width: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(width, 40)
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	b.add_theme_color_override("font_hover_color", YELLOW)
	b.add_theme_color_override("font_pressed_color", YELLOW)
	b.add_theme_color_override("font_focus_color", YELLOW)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.55))
	b.add_theme_color_override("font_shadow_color", Color(0.12, 0.12, 0.12))
	b.add_theme_constant_override("shadow_offset_x", 2)
	b.add_theme_constant_override("shadow_offset_y", 2)
	b.add_theme_stylebox_override("normal", _box(BTN_FILL))
	b.add_theme_stylebox_override("hover", _box(BTN_HOVER))
	b.add_theme_stylebox_override("pressed", _box(BTN_DOWN))
	b.add_theme_stylebox_override("disabled", _box(BTN_OFF))
	b.add_theme_stylebox_override("focus", _box(BTN_FILL))
	b.pressed.connect(on_press)
	return b


## Linha da lista: cinza normal, azulada quando selecionada (como o Minecraft).
func _style_row(b: Button) -> void:
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	b.add_theme_color_override("font_hover_color", YELLOW)
	b.add_theme_color_override("font_pressed_color", YELLOW)
	b.add_theme_color_override("font_focus_color", YELLOW)
	b.add_theme_stylebox_override("normal", _box(Color(0.2, 0.2, 0.2, 0.6)))
	b.add_theme_stylebox_override("hover", _box(Color(0.32, 0.32, 0.36, 0.7)))
	b.add_theme_stylebox_override("pressed", _box(ROW_SEL))
	b.add_theme_stylebox_override("focus", _box(Color(0.2, 0.2, 0.2, 0.6)))


func _style_field(e: LineEdit) -> void:
	e.add_theme_font_override("font", reg)
	e.add_theme_font_size_override("font_size", 16)
	e.add_theme_color_override("font_color", Color(1, 1, 1))
	e.add_theme_color_override("font_placeholder_color", Color(0.55, 0.55, 0.55))
	e.add_theme_color_override("caret_color", Color(1, 1, 1))
	var st := _box(Color(0.04, 0.04, 0.04))
	st.border_color = Color(0.6, 0.6, 0.6)
	e.add_theme_stylebox_override("normal", st)
	var sf := _box(Color(0.04, 0.04, 0.04))
	sf.border_color = Color(1, 1, 1)
	e.add_theme_stylebox_override("focus", sf)


func _box(bg: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = BTN_EDGE
	st.set_border_width_all(2)
	st.set_corner_radius_all(0)
	st.set_content_margin_all(6)
	st.content_margin_left = 12
	st.content_margin_right = 12
	return st


func _panel(bg: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(0)
	st.set_content_margin_all(6)
	return st
