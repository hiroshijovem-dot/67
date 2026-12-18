class_name Menu
extends Control
## Menus no visual do site (mesmo estilo do inventario): tela inicial, lista de mundos,
## criar mundo (nome e semente), excluir e pausa com Esc. Quem usa liga os sinais.

signal play_requested(entry: Dictionary)
signal resume_requested
signal exit_requested
signal quit_requested

const BTN := Color(0.29, 0.33, 0.44)
const BTN_DANGER := Color(0.48, 0.2, 0.23)
const BG_MENU := Color(0.06, 0.08, 0.15, 1.0)
const BG_PAUSE := Color(0.03, 0.04, 0.08, 0.62)

var reg: SystemFont
var bold: SystemFont
var backdrop: ColorRect
var screens: Dictionary = {}
var worlds_list: VBoxContainer
var worlds_empty: Label
var name_edit: LineEdit
var seed_edit: LineEdit
var confirm: ConfirmationDialog
var to_delete: Dictionary = {}
var _root: Control


func setup(font_reg: SystemFont, font_bold: SystemFont) -> void:
	reg = font_reg
	bold = font_bold
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fit()
	get_viewport().size_changed.connect(_fit)
	backdrop = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	screens["main"] = _build_main()
	screens["mundos"] = _build_worlds()
	screens["criar"] = _build_create()
	screens["pausa"] = _build_pause()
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
	var mundos: Array = Saves.list()
	worlds_empty.visible = mundos.is_empty()
	for e in mundos:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var quando: String = "nunca"
		if int(e["ultimo"]) != 0:
			quando = Time.get_datetime_string_from_unix_time(int(e["ultimo"]), true).substr(0, 16)
		var jogar := _button("%s  ·  semente %d  ·  %s" % [e["nome"], int(e["seed"]), quando], BTN, 360, func() -> void: play_requested.emit(e))
		jogar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jogar.clip_text = true
		row.add_child(jogar)
		row.add_child(_button("Excluir", BTN_DANGER, 90, func() -> void: _ask_delete(e)))
		worlds_list.add_child(row)
	_show("mundos")


func show_create() -> void:
	name_edit.text = "Mundo %d" % (Saves.list().size() + 1)
	seed_edit.text = ""
	_show("criar")
	name_edit.grab_focus()


func show_pause() -> void:
	_show("pausa")


func hide_menu() -> void:
	visible = false


func _show(nome: String) -> void:
	backdrop.color = BG_PAUSE if nome == "pausa" else BG_MENU
	for k in screens:
		screens[k].visible = (k == nome)
	visible = true


# ---------------------------------------------------------------- telas

func _build_main() -> Control:
	var v := _screen(420)
	v.add_child(_text("BLOCOVERSO", 40, true, 3))
	v.add_child(_text("sandbox de voxels", 14, false))
	v.add_child(_button("Jogar", BTN, 340, func() -> void: show_worlds()))
	v.add_child(_button("Sair do jogo", BTN_DANGER, 340, func() -> void: quit_requested.emit()))
	return _root


func _build_worlds() -> Control:
	var v := _screen(560)
	v.add_child(_text("Selecionar mundo", 20, true, 2))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	worlds_list = VBoxContainer.new()
	worlds_list.add_theme_constant_override("separation", 8)
	worlds_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(worlds_list)
	worlds_empty = _text("Nenhum mundo ainda. Crie um novo.", 13, false)
	v.add_child(worlds_empty)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(_button("Criar novo mundo", BTN, 300, func() -> void: show_create()))
	row.add_child(_button("Voltar", BTN, 150, func() -> void: _show("main")))
	return _root


func _build_create() -> Control:
	var v := _screen(460)
	v.add_child(_text("Criar novo mundo", 20, true, 2))
	v.add_child(_text("Nome do mundo", 13, false))
	name_edit = LineEdit.new()
	name_edit.max_length = 32
	name_edit.custom_minimum_size = Vector2(400, 36)
	name_edit.add_theme_font_override("font", reg)
	name_edit.text_submitted.connect(func(_t: String) -> void: _create())
	v.add_child(name_edit)
	v.add_child(_text("Semente (vazio = aleatória)", 13, false))
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "ex.: 12345 ou uma palavra"
	seed_edit.max_length = 40
	seed_edit.custom_minimum_size = Vector2(400, 36)
	seed_edit.add_theme_font_override("font", reg)
	seed_edit.text_submitted.connect(func(_t: String) -> void: _create())
	v.add_child(seed_edit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(_button("Criar mundo", BTN, 230, func() -> void: _create()))
	row.add_child(_button("Cancelar", BTN, 150, func() -> void: show_worlds()))
	return _root


func _build_pause() -> Control:
	var v := _screen(340)
	v.add_child(_text("Jogo pausado", 20, true, 2))
	v.add_child(_button("Continuar", BTN, 300, func() -> void: resume_requested.emit()))
	v.add_child(_button("Salvar e sair para o menu", BTN, 300, func() -> void: exit_requested.emit()))
	v.add_child(_button("Sair do jogo", BTN_DANGER, 300, func() -> void: quit_requested.emit()))
	return _root


func _create() -> void:
	var nome: String = name_edit.text.strip_edges()
	if nome == "":
		nome = "Mundo %d" % (Saves.list().size() + 1)
	var entry: Dictionary = Saves.create(nome, Saves.seed_from_text(seed_edit.text))
	play_requested.emit(entry)


func _ask_delete(e: Dictionary) -> void:
	to_delete = e
	confirm.popup_centered(Vector2i(420, 120))


func _on_confirm_delete() -> void:
	if not to_delete.is_empty():
		Saves.remove(to_delete)
	to_delete = {}
	show_worlds()


# ---------------------------------------------------------------- pecas de interface

## Caixa central com fundo escuro, borda e coluna de conteudo. Guarda a raiz em _root.
func _screen(width: float) -> VBoxContainer:
	_root = CenterContainer.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(width, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.13, 0.21)
	st.border_color = Color(0.23, 0.26, 0.38)
	st.set_border_width_all(3)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(18)
	box.add_theme_stylebox_override("panel", st)
	_root.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	return v


func _text(txt: String, size: int, is_bold: bool, shadow: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", bold if is_bold else reg)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0))
	l.add_theme_constant_override("shadow_offset_x", shadow)
	l.add_theme_constant_override("shadow_offset_y", shadow)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(txt: String, bg: Color, width: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(width, 42)
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _btn_style(bg))
	b.add_theme_stylebox_override("hover", _btn_style(bg.lightened(0.2)))
	b.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.15)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(on_press)
	return b


func _btn_style(bg: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = Color(0, 0, 0)
	st.set_border_width_all(3)
	st.border_width_bottom = 5
	st.set_corner_radius_all(3)
	st.set_content_margin_all(9)
	st.content_margin_left = 16
	st.content_margin_right = 16
	return st
