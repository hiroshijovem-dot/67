extends Control
## Blocoverso Launcher: escolhe, baixa, atualiza e abre o jogo. Sem conta e sem multijogador.
## Telas: Jogar, Instalacoes, Novidades, Pasta do jogo, Configuracoes e Sobre.

const PAGINAS := ["Jogar", "Instalações", "Novidades", "Pasta do jogo", "Configurações", "Sobre"]
const ABAS_ESQ := ["Jogar", "Instalações", "Novidades", "Pasta do jogo"]
const ABAS_DIR := ["Configurações", "Sobre"]
## Jogo embutido no launcher (gerado por embutir.sh; so existe no executavel que traz o jogo dentro).
const EMBUTIDO_ZIP := "res://embutido/jogo.zip"
const EMBUTIDO_LISTA := "res://embutido/lista.json"

var cfg: Dictionary = {}
var raiz: String = ""
var lista: Array = []           # versoes validas da lista (cache ou da internet)
var novidades: Array = []
var _paginas: Dictionary = {}
var _abas: Dictionary = {}
var _conteudo: MarginContainer
var _status: Label
var _barra: ProgressBar
var _baixador: Baixador
var _lista_req: HTTPRequest
var _hero: Control
var _hero_sub: Label
var _cartoes: HBoxContainer
var _escolha: OptionButton
var _jogar_btn: Button
var _jogar_info: Label
var _linhas: VBoxContainer
var _novidades_txt: RichTextLabel
var _url_edit: LineEdit
var _raiz_edit: LineEdit
var _pasta_label: Label
var _confirma: ConfirmationDialog
var _excluir_alvo: String = ""
var _instalando: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cfg = Caminhos.carrega_config()
	raiz = str(cfg["raiz"])
	_constroi_ui()
	if not Caminhos.garante_pastas(raiz):
		_avisa("Não consegui criar as pastas em %s. Escolha outra pasta em Configurações." % raiz, true)
	_carrega_cache()
	_mescla_embutido()
	_mostra("Jogar")
	_atualiza_tudo()
	if str(cfg["url_lista"]) == "":
		_avisa("Configure o endereço da lista de versões em Configurações para baixar o jogo.")
	else:
		_busca_lista()
	_instala_embutidas()


# ---------------------------------------------------------------- lista de versoes

func _carrega_cache() -> void:
	var arq: String = Caminhos.launcher(raiz) + "/lista.json"
	if not FileAccess.file_exists(arq):
		return
	var f: FileAccess = FileAccess.open(arq, FileAccess.READ)
	var r: Dictionary = Versoes.le(f.get_as_text())
	f.close()
	if r["ok"]:
		lista = r["versoes"]
		novidades = r["novidades"]


func _busca_lista() -> void:
	var url: String = str(cfg["url_lista"])
	if not (url.begins_with("https://") or url.begins_with("http://")):
		_avisa("O endereço da lista precisa começar com https://", true)
		return
	_avisa("Buscando a lista de versões...")
	var err: int = _lista_req.request(url)
	if err != OK:
		_avisa("Não consegui buscar a lista (erro %d)." % err, true)


func _lista_chegou(resultado: int, codigo: int, _cabecalhos: PackedStringArray, corpo: PackedByteArray) -> void:
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		var usando: String = " Usando a última lista salva." if not lista.is_empty() else ""
		_avisa("Não consegui buscar a lista (rede ou endereço; HTTP %d).%s" % [codigo, usando], true)
		return
	var texto: String = corpo.get_string_from_utf8()
	var r: Dictionary = Versoes.le(texto)
	if not r["ok"]:
		_avisa(str(r["erro"]), true)
		return
	lista = r["versoes"]
	novidades = r["novidades"]
	_mescla_embutido()
	var f: FileAccess = FileAccess.open(Caminhos.launcher(raiz) + "/lista.json", FileAccess.WRITE)
	if f != null:
		f.store_string(texto)
		f.close()
	var msg: String = "Lista atualizada: %d versão(ões)." % lista.size()
	if int(r["descartadas"]) > 0:
		msg += " %d entrada(s) inválida(s) foram ignoradas." % int(r["descartadas"])
	_atualiza_tudo()
	_avisa(msg)


func _entrada(versao: String) -> Dictionary:
	for v in lista:
		if str(v["versao"]) == versao:
			return v
	return {}


# ---------------------------------------------------------------- instalar, atualizar, excluir

func _ocupado() -> bool:
	return _instalando != "" or _baixador.baixando()


func _instala(versao: String) -> void:
	if _ocupado():
		_avisa("Espere o download atual terminar.")
		return
	var e: Dictionary = _entrada(versao)
	if e.is_empty():
		_avisa("Essa versão não está na lista.", true)
		return
	if Instalador.instaladas(raiz).has(versao):
		_avisa("Essa versão já está instalada.")
		return
	if str(e["url"]) == Versoes.URL_EMBUTIDA:
		_instala_embutida(e)
		return
	_instalando = versao
	_barra.visible = true
	_barra.value = 0.0
	_avisa("Baixando %s..." % e["nome"])
	_baixador.baixa(str(e["url"]), Caminhos.downloads(raiz) + "/" + versao + ".zip", str(e["sha256"]))
	_atualiza_tudo()


## Instala a versao que veio dentro do launcher: copia o zip embutido para downloads e segue o mesmo caminho do download.
func _instala_embutida(e: Dictionary) -> void:
	var versao: String = str(e["versao"])
	var zip: String = Caminhos.downloads(raiz) + "/" + versao + ".zip"
	_instalando = versao
	_barra.visible = false
	_avisa("Instalando %s (já vem com o launcher)..." % e["nome"])
	var erro: String = _copia_embutida(zip, str(e["sha256"]))
	_baixou(erro == "", erro)


## Escreve o zip embutido em destino e confere o sha256. Devolve "" se deu certo, ou o motivo.
func _copia_embutida(destino: String, sha256: String) -> String:
	if not FileAccess.file_exists(EMBUTIDO_ZIP):
		return "o jogo não veio dentro deste launcher"
	var src: FileAccess = FileAccess.open(EMBUTIDO_ZIP, FileAccess.READ)
	if src == null:
		return "não consegui ler o jogo embutido"
	var dados: PackedByteArray = src.get_buffer(src.get_length())
	src.close()
	var dst: FileAccess = FileAccess.open(destino, FileAccess.WRITE)
	if dst == null:
		return "não consegui gravar em %s" % destino
	dst.store_buffer(dados)
	dst.close()
	if FileAccess.get_sha256(destino) != sha256.to_lower():
		DirAccess.remove_absolute(destino)
		return "o jogo embutido não confere (sha256 diferente)"
	return ""


## Lista embutida no launcher. Vazia se este launcher nao traz jogo dentro.
func _lista_embutida() -> Array:
	if not FileAccess.file_exists(EMBUTIDO_LISTA):
		return []
	var f: FileAccess = FileAccess.open(EMBUTIDO_LISTA, FileAccess.READ)
	var r: Dictionary = Versoes.le(f.get_as_text())
	f.close()
	return r["versoes"] if r["ok"] else []


## Junta a versao embutida na lista, sem repetir uma versao que ja esta la.
func _mescla_embutido() -> void:
	for e in _lista_embutida():
		var ja: bool = false
		for v in lista:
			if str(v["versao"]) == str(e["versao"]):
				ja = true
		if not ja:
			lista.append(e)


## Ao abrir, instala sozinho a versao embutida que ainda nao esta no PC.
func _instala_embutidas() -> void:
	if _ocupado():
		return
	var instaladas := Instalador.instaladas(raiz)
	for e in _lista_embutida():
		if not instaladas.has(str(e["versao"])):
			_instala_embutida(e)
			return


func _progresso(fracao: float, texto: String) -> void:
	_barra.value = fracao * 100.0
	_avisa(texto)


func _baixou(ok: bool, erro: String) -> void:
	var versao: String = _instalando
	var zip: String = Caminhos.downloads(raiz) + "/" + versao + ".zip"
	if not ok:
		_instalando = ""
		_barra.visible = false
		_avisa("Não instalei %s: %s" % [versao, erro], true)
		_atualiza_tudo()
		return
	_avisa("Instalando %s..." % versao)
	var tmp: String = Caminhos.launcher(raiz) + "/instalando/" + versao
	Instalador.remove_pasta(tmp)
	var r: Dictionary = Instalador.extrai(zip, tmp)
	var final_: String = Caminhos.pasta_versao(raiz, versao)
	if r["ok"] and DirAccess.dir_exists_absolute(final_):
		Instalador.remove_pasta(final_)  # pasta quebrada de uma tentativa antiga
	if r["ok"] and DirAccess.rename_absolute(tmp, final_) != OK:
		r = {"ok": false, "erro": "não consegui mover a versão para a pasta de versões"}
	if not r["ok"]:
		Instalador.remove_pasta(tmp)
		_avisa("Não instalei %s: %s" % [versao, r["erro"]], true)
	else:
		DirAccess.remove_absolute(zip)
		_avisa("%s instalada. Os mundos (Saves) continuam os mesmos." % versao)
	_instalando = ""
	_barra.visible = false
	_atualiza_tudo()


func _pede_exclusao(versao: String) -> void:
	if _ocupado():
		_avisa("Espere o download atual terminar.")
		return
	_excluir_alvo = versao
	_confirma.dialog_text = "Excluir a versão %s?\nSó o jogo dessa versão é apagado. Os mundos (Saves) não são apagados." % versao
	_confirma.popup_centered(Vector2i(460, 140))


func _confirmou_exclusao() -> void:
	if _excluir_alvo == "":
		return
	var pasta: String = Caminhos.pasta_versao(raiz, _excluir_alvo)
	if Instalador.remove_pasta(pasta):
		_avisa("Versão %s excluída. Os mundos (Saves) continuam." % _excluir_alvo)
	else:
		_avisa("Não consegui excluir %s. Feche o jogo e tente de novo." % _excluir_alvo, true)
	_excluir_alvo = ""
	_atualiza_tudo()


# ---------------------------------------------------------------- jogar

func _exe_instalado(versao: String) -> String:
	var e: Dictionary = _entrada(versao)
	if not e.is_empty():
		return str(e["exe"])
	for exe in Instalador.EXES:
		if FileAccess.file_exists(Caminhos.exe_da_versao(raiz, versao, exe)):
			return exe
	return ""


func _jogar_escolhida() -> void:
	var versao: String = _escolha.get_item_text(_escolha.selected)
	var exe_nome: String = _exe_instalado(versao)
	if exe_nome == "":
		_avisa("O executável de %s não foi encontrado. Reinstale a versão." % versao, true)
		return
	var e: Dictionary = _entrada(versao)
	var formato: int = int(e.get("formato_saves", 1)) if not e.is_empty() else 1
	var usado: int = Instalador.formato_saves_usado(raiz)
	if formato < usado:
		_avisa("Seus mundos são de uma versão mais nova do jogo. Use uma versão mais recente que %s." % versao, true)
		return
	Instalador.grava_formato_saves(raiz, formato)
	var exe: String = Caminhos.exe_da_versao(raiz, versao, exe_nome)
	var pid: int = OS.create_process(exe, PackedStringArray(["--pasta-saves=" + Caminhos.saves(raiz)]))
	if pid == -1:
		_avisa("Não consegui abrir o jogo em %s." % exe, true)
	else:
		_avisa("Jogo aberto (%s). Os mundos ficam em Saves." % versao)


func _on_jogar_pressionado() -> void:
	if _escolha.item_count == 0:
		if lista.is_empty():
			_avisa("Sem versão instalada e sem lista. Configure a lista em Configurações.", true)
		else:
			_instala(Versoes.mais_nova(lista))
		return
	_jogar_escolhida()


func _atualiza_jogar() -> void:
	var instaladas: Array = Instalador.instaladas(raiz)
	var antes: String = _escolha.get_item_text(_escolha.selected) if _escolha.item_count > 0 else ""
	_escolha.clear()
	for v in instaladas:
		_escolha.add_item(v)
	if antes != "" and instaladas.has(antes):
		_escolha.select(instaladas.find(antes))
	elif _escolha.item_count > 0:
		_escolha.select(_escolha.item_count - 1)
	var nova: String = Versoes.mais_nova(lista)
	if _escolha.item_count == 0:
		_jogar_btn.text = ("Baixar a última versão" if nova != "" else "Jogar").to_upper()
		_jogar_info.text = "Nenhuma versão instalada." + (" A última é %s." % nova if nova != "" else " Configure a lista de versões.")
	else:
		_jogar_btn.text = ("Jogar " + _escolha.get_item_text(_escolha.selected)).to_upper()
		if nova != "" and not instaladas.has(nova):
			_jogar_info.text = "Há uma versão nova: %s. Atualize em Instalações." % nova
		else:
			_jogar_info.text = "Os mundos (Saves) são compartilhados entre as versões."
	_jogar_btn.disabled = _ocupado()


# ---------------------------------------------------------------- atualizar telas

func _atualiza_tudo() -> void:
	_atualiza_jogar()
	_monta_instalacoes()
	_monta_novidades()
	_monta_cartoes()
	_pasta_label.text = "Pasta do jogo:\n" + raiz
	var nova: String = Versoes.mais_nova(lista)
	if nova != "":
		_hero_sub.text = "Versão mais nova: %s   ·   %d versão(ões) na lista" % [nova, lista.size()]
	else:
		_hero_sub.text = "Configure a lista de versões em Configurações para baixar o jogo."


func _monta_instalacoes() -> void:
	for c in _linhas.get_children():
		_linhas.remove_child(c)
		c.queue_free()
	var instaladas: Array = Instalador.instaladas(raiz)
	if lista.is_empty():
		_linhas.add_child(_texto("Sem lista de versões. Configure o endereço em Configurações.", 14))
	for e in lista:
		var v: String = str(e["versao"])
		var inst: bool = instaladas.has(v)
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		var nome := Label.new()
		var estado: String = "Instalada" if inst else ("Versão mais nova" if v == Versoes.mais_nova(lista) else "Disponível")
		nome.text = "%s  ·  %s" % [e["nome"], estado]
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(nome)
		var b := Button.new()
		b.custom_minimum_size = Vector2(120, 34)
		if inst:
			b.text = "Excluir"
			b.pressed.connect(_pede_exclusao.bind(v))
		else:
			b.text = "Baixar"
			b.pressed.connect(_instala.bind(v))
		b.disabled = _ocupado()
		linha.add_child(b)
		_linhas.add_child(linha)
	for v in instaladas:
		if _entrada(v).is_empty():
			var linha := HBoxContainer.new()
			var nome := Label.new()
			nome.text = "%s  ·  Instalada (fora da lista)" % v
			nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			linha.add_child(nome)
			var b := Button.new()
			b.text = "Excluir"
			b.custom_minimum_size = Vector2(120, 34)
			b.disabled = _ocupado()
			b.pressed.connect(_pede_exclusao.bind(v))
			linha.add_child(b)
			_linhas.add_child(linha)


func _monta_novidades() -> void:
	var t: String = ""
	if novidades.is_empty():
		t = "Nenhuma novidade ainda."
	for n in novidades:
		t += "[b]%s[/b]  %s\n%s\n\n" % [_seguro(str(n["titulo"])), _seguro(str(n["data"])), _seguro(str(n["texto"]))]
	_novidades_txt.text = t


## Tres cartoes com as ultimas novidades, na tela Jogar.
func _monta_cartoes() -> void:
	for c in _cartoes.get_children():
		_cartoes.remove_child(c)
		c.queue_free()
	if novidades.is_empty():
		_cartoes.add_child(_texto("Nenhuma novidade ainda.", 13))
		return
	for n in novidades.slice(0, 3):
		var cartao := PanelContainer.new()
		cartao.add_theme_stylebox_override("panel", _caixa(Color(0.17, 0.18, 0.21), 12))
		cartao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cartao.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var caixa := VBoxContainer.new()
		caixa.add_theme_constant_override("separation", 4)
		cartao.add_child(caixa)
		var titulo := _texto(str(n["titulo"]), 15)
		titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caixa.add_child(titulo)
		var data := _texto(str(n["data"]), 11)
		data.add_theme_color_override("font_color", Color(0.6, 0.62, 0.66))
		caixa.add_child(data)
		var resumo := _texto(_resumo(str(n["texto"]), 110), 12)
		resumo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caixa.add_child(resumo)
		_cartoes.add_child(cartao)


func _resumo(t: String, limite: int) -> String:
	var s: String = t.strip_edges()
	if s.length() <= limite:
		return s
	return s.substr(0, limite).strip_edges() + "…"


## Texto vindo da lista nao pode abrir tags do RichTextLabel.
func _seguro(s: String) -> String:
	return s.replace("[", "[lb]")


# ---------------------------------------------------------------- configuracoes

func _salva_config() -> void:
	var url: String = _url_edit.text.strip_edges()
	var nova_raiz: String = _raiz_edit.text.strip_edges().replace("\\", "/").rstrip("/")
	if url != "" and not (url.begins_with("https://") or url.begins_with("http://")):
		_avisa("O endereço da lista precisa começar com https:// (ou deixe em branco).", true)
		return
	if nova_raiz == "":
		_avisa("Escolha uma pasta para o jogo.", true)
		return
	if _ocupado():
		_avisa("Espere o download atual terminar antes de mudar a pasta.")
		return
	var mudou_raiz: bool = nova_raiz != raiz
	if mudou_raiz:
		var antiga: String = raiz
		raiz = nova_raiz
		if not Caminhos.garante_pastas(raiz):
			raiz = antiga
			_avisa("Não consegui criar as pastas em %s." % nova_raiz, true)
			return
	cfg["url_lista"] = url
	cfg["raiz"] = raiz
	if not Caminhos.salva_config(cfg):
		_avisa("Não consegui salvar a configuração.", true)
		return
	if mudou_raiz:
		lista = []
		novidades = []
		_carrega_cache()
		_avisa("Pasta trocada. Versões e Saves da pasta antiga não foram movidos.")
	else:
		_avisa("Configuração salva.")
	_atualiza_tudo()
	if url != "":
		_busca_lista()


# ---------------------------------------------------------------- interface

func _constroi_ui() -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0.10, 0.11, 0.13)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)

	var corpo := HBoxContainer.new()
	corpo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corpo.add_theme_constant_override("separation", 0)
	add_child(corpo)

	# coluna da esquerda: o bloco do jogo (por enquanto so existe um jogo)
	var lateral := MarginContainer.new()
	lateral.custom_minimum_size = Vector2(72, 0)
	lateral.add_theme_constant_override("margin_left", 8)
	lateral.add_theme_constant_override("margin_top", 8)
	lateral.add_theme_constant_override("margin_right", 8)
	corpo.add_child(lateral)
	var tile := Button.new()
	tile.text = "B"
	tile.tooltip_text = "Blocoverso"
	tile.custom_minimum_size = Vector2(56, 56)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile.focus_mode = Control.FOCUS_NONE
	tile.add_theme_font_size_override("font_size", 26)
	tile.add_theme_color_override("font_color", Color(0.15, 0.12, 0.05))
	tile.add_theme_color_override("font_hover_color", Color(0.15, 0.12, 0.05))
	for estado in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(estado, _caixa(Color(1.0, 0.85, 0.25)))
	tile.pressed.connect(_mostra.bind("Jogar"))
	lateral.add_child(tile)

	var direita := VBoxContainer.new()
	direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direita.add_theme_constant_override("separation", 0)
	corpo.add_child(direita)

	# barra de abas no topo: as da esquerda e as de configuracao/sobre na direita
	var topo := PanelContainer.new()
	topo.add_theme_stylebox_override("panel", _caixa(Color(0.13, 0.14, 0.16), 0))
	direita.add_child(topo)
	var margem_topo := MarginContainer.new()
	margem_topo.add_theme_constant_override("margin_left", 12)
	margem_topo.add_theme_constant_override("margin_right", 12)
	topo.add_child(margem_topo)
	var abas := HBoxContainer.new()
	abas.add_theme_constant_override("separation", 4)
	margem_topo.add_child(abas)
	for nome in ABAS_ESQ:
		abas.add_child(_nova_aba(nome))
	var meio := Control.new()
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	abas.add_child(meio)
	for nome in ABAS_DIR:
		abas.add_child(_nova_aba(nome))

	_conteudo = MarginContainer.new()
	_conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_conteudo.add_theme_constant_override("margin_left", 22)
	_conteudo.add_theme_constant_override("margin_top", 14)
	_conteudo.add_theme_constant_override("margin_right", 22)
	_conteudo.add_theme_constant_override("margin_bottom", 6)
	direita.add_child(_conteudo)

	_paginas["Jogar"] = _pagina_jogar()
	_paginas["Instalações"] = _pagina_instalacoes()
	_paginas["Novidades"] = _pagina_novidades()
	_paginas["Pasta do jogo"] = _pagina_pasta()
	_paginas["Configurações"] = _pagina_configuracoes()
	_paginas["Sobre"] = _pagina_sobre()
	for p in PAGINAS:
		_conteudo.add_child(_paginas[p])

	# rodape: progresso do download e a mensagem de status
	var rodape := VBoxContainer.new()
	rodape.add_theme_constant_override("separation", 4)
	var margem := MarginContainer.new()
	margem.add_theme_constant_override("margin_left", 22)
	margem.add_theme_constant_override("margin_right", 22)
	margem.add_theme_constant_override("margin_bottom", 8)
	margem.add_child(rodape)
	direita.add_child(margem)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(0, 10)
	_barra.show_percentage = false
	_barra.visible = false
	rodape.add_child(_barra)
	_status = _texto("", 13)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rodape.add_child(_status)

	_lista_req = HTTPRequest.new()
	_lista_req.timeout = 30.0
	add_child(_lista_req)
	_lista_req.request_completed.connect(_lista_chegou)

	_baixador = Baixador.new()
	add_child(_baixador)
	_baixador.progresso.connect(_progresso)
	_baixador.terminou.connect(_baixou)

	_confirma = ConfirmationDialog.new()
	_confirma.title = "Excluir versão"
	_confirma.get_ok_button().text = "Excluir"
	_confirma.get_cancel_button().text = "Cancelar"
	_confirma.confirmed.connect(_confirmou_exclusao)
	add_child(_confirma)


func _nova_aba(nome: String) -> Button:
	var b := Button.new()
	b.text = nome
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_mostra.bind(nome))
	_abas[nome] = b
	return b


## Aba ativa fica com o traco verde embaixo, como nos lançadores de jogo.
func _estilo_aba(b: Button, ativa: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_width_bottom = 3
	s.border_color = Color(0.45, 0.85, 0.30) if ativa else Color(0, 0, 0, 0)
	s.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", s)
	b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(1, 1, 1) if ativa else Color(0.68, 0.70, 0.74))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_font_size_override("font_size", 15)


## Caixa de cor com cantos arredondados: fundo de botoes, cartoes e barras.
func _caixa(cor: Color, margem: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(6)
	s.set_content_margin_all(margem)
	return s


func _mostra(nome: String) -> void:
	for p in _paginas:
		_paginas[p].visible = (p == nome)
	for p in _abas:
		_estilo_aba(_abas[p], p == nome)


func _pagina() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.visible = false
	return v


func _pagina_jogar() -> Control:
	var v := _pagina()

	# banner: ceu, nuvens e um pedaco de terreno desenhado com blocos
	_hero = Control.new()
	_hero.custom_minimum_size = Vector2(0, 240)
	_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero.clip_contents = true
	_hero.draw.connect(_desenha_hero)
	v.add_child(_hero)
	var textos := MarginContainer.new()
	textos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	textos.add_theme_constant_override("margin_left", 22)
	textos.add_theme_constant_override("margin_bottom", 16)
	_hero.add_child(textos)
	var legenda := VBoxContainer.new()
	legenda.alignment = BoxContainer.ALIGNMENT_END
	legenda.add_theme_constant_override("separation", 2)
	textos.add_child(legenda)
	var titulo := _texto("BLOCOVERSO", 44)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	titulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	titulo.add_theme_constant_override("shadow_offset_x", 3)
	titulo.add_theme_constant_override("shadow_offset_y", 3)
	legenda.add_child(titulo)
	_hero_sub = _texto("", 15)
	_hero_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_hero_sub.add_theme_constant_override("shadow_offset_x", 1)
	_hero_sub.add_theme_constant_override("shadow_offset_y", 1)
	legenda.add_child(_hero_sub)

	# barra de jogar: escolha da versao a esquerda, botao grande no meio, aviso a direita
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 14)
	v.add_child(barra)
	_escolha = OptionButton.new()
	_escolha.custom_minimum_size = Vector2(190, 52)
	_escolha.item_selected.connect(func(_i: int) -> void: _atualiza_jogar())
	barra.add_child(_escolha)
	_jogar_btn = Button.new()
	_jogar_btn.custom_minimum_size = Vector2(300, 52)
	_jogar_btn.add_theme_font_size_override("font_size", 22)
	_jogar_btn.add_theme_color_override("font_color", Color.WHITE)
	_jogar_btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.63, 0.66))
	_jogar_btn.add_theme_stylebox_override("normal", _caixa(Color(0.33, 0.68, 0.20), 10))
	_jogar_btn.add_theme_stylebox_override("hover", _caixa(Color(0.40, 0.76, 0.26), 10))
	_jogar_btn.add_theme_stylebox_override("pressed", _caixa(Color(0.26, 0.55, 0.16), 10))
	_jogar_btn.add_theme_stylebox_override("disabled", _caixa(Color(0.27, 0.28, 0.30), 10))
	_jogar_btn.pressed.connect(_on_jogar_pressionado)
	barra.add_child(_jogar_btn)
	_jogar_info = _texto("", 13)
	_jogar_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jogar_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	barra.add_child(_jogar_info)

	var rotulo := _texto("Novidades recentes", 15)
	rotulo.add_theme_color_override("font_color", Color(0.75, 0.77, 0.80))
	v.add_child(rotulo)
	_cartoes = HBoxContainer.new()
	_cartoes.add_theme_constant_override("separation", 12)
	v.add_child(_cartoes)
	return v


## Desenha o banner: ceu, nuvens e terreno em blocos (o mesmo jeito de bloco do jogo).
func _desenha_hero() -> void:
	var w: float = _hero.size.x
	var h: float = _hero.size.y
	var tam := 34.0
	_hero.draw_rect(Rect2(0, 0, w, h), Color(0.42, 0.66, 0.95))
	_hero.draw_rect(Rect2(w * 0.10, 26, 120, 24), Color(1, 1, 1, 0.9))
	_hero.draw_rect(Rect2(w * 0.46, 52, 160, 26), Color(1, 1, 1, 0.9))
	_hero.draw_rect(Rect2(w * 0.78, 20, 110, 22), Color(1, 1, 1, 0.9))
	var topo: int = int(floor(h * 0.45 / tam))
	_hero.draw_rect(Rect2(0, topo * tam, w, h), Color(0.12, 0.10, 0.08))
	for ly in range(topo, int(ceil(h / tam))):
		for lx in range(int(ceil(w / tam)) + 1):
			var base := Color(0.36, 0.66, 0.24)  # grama
			if ly > topo:
				base = Color(0.48, 0.32, 0.19)  # terra
			if ly > topo + 2:
				base = Color(0.50, 0.50, 0.53)  # pedra
			var k: float = 0.85 + 0.25 * _ruido(lx, ly)
			_hero.draw_rect(Rect2(lx * tam, ly * tam, tam - 2, tam - 2), Color(base.r * k, base.g * k, base.b * k))
	_hero.draw_rect(Rect2(0, h * 0.55, w, h * 0.45), Color(0, 0, 0, 0.30))


## Numero entre 0 e 1 fixo para cada posicao: o banner fica igual em toda abertura.
func _ruido(x: int, y: int) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)


func _pagina_instalacoes() -> Control:
	var v := _pagina()
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(rolagem)
	_linhas = VBoxContainer.new()
	_linhas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_linhas.add_theme_constant_override("separation", 10)
	rolagem.add_child(_linhas)
	return v


func _pagina_novidades() -> Control:
	var v := _pagina()
	_novidades_txt = RichTextLabel.new()
	_novidades_txt.bbcode_enabled = true
	_novidades_txt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_novidades_txt)
	return v


func _pagina_configuracoes() -> Control:
	var v := _pagina()
	v.add_child(_texto("Endereço da lista de versões (JSON):", 14))
	_url_edit = LineEdit.new()
	_url_edit.placeholder_text = "https://... (deixe em branco se ainda não tiver)"
	_url_edit.text = str(cfg["url_lista"])
	_url_edit.custom_minimum_size = Vector2(560, 36)
	v.add_child(_url_edit)
	v.add_child(_texto("Pasta do jogo:", 14))
	_raiz_edit = LineEdit.new()
	_raiz_edit.text = raiz
	_raiz_edit.custom_minimum_size = Vector2(560, 36)
	v.add_child(_raiz_edit)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	v.add_child(linha)
	var salvar := Button.new()
	salvar.text = "Salvar"
	salvar.custom_minimum_size = Vector2(150, 40)
	salvar.pressed.connect(_salva_config)
	linha.add_child(salvar)
	var buscar := Button.new()
	buscar.text = "Buscar lista agora"
	buscar.custom_minimum_size = Vector2(180, 40)
	buscar.pressed.connect(_busca_lista)
	linha.add_child(buscar)
	var padrao := Button.new()
	padrao.text = "Usar pasta padrão"
	padrao.custom_minimum_size = Vector2(170, 40)
	padrao.pressed.connect(func() -> void: _raiz_edit.text = Caminhos.pasta_padrao())
	linha.add_child(padrao)
	return v


func _pagina_pasta() -> Control:
	var v := _pagina()
	_pasta_label = _texto("", 14)
	_pasta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_pasta_label)
	var abrir := Button.new()
	abrir.text = "Abrir a pasta do jogo"
	abrir.custom_minimum_size = Vector2(280, 40)
	abrir.pressed.connect(func() -> void: OS.shell_open(raiz))
	v.add_child(abrir)
	var saves := Button.new()
	saves.text = "Abrir a pasta dos mundos (Saves)"
	saves.custom_minimum_size = Vector2(280, 40)
	saves.pressed.connect(func() -> void: OS.shell_open(Caminhos.saves(raiz)))
	v.add_child(saves)
	v.add_child(_texto("Versões em Versions/, mundos em Saves/, capturas em Screenshots/.", 13))
	return v


func _pagina_sobre() -> Control:
	var v := _pagina()
	v.add_child(_texto("Blocoverso Launcher  ·  versão %s" % Caminhos.VERSAO_LAUNCHER, 15))
	v.add_child(_texto("Escolhe, baixa, atualiza e abre o Blocoverso.\nSem conta, sem login e sem servidor próprio: a lista de versões é a que você configurar.", 14))
	return v


func _texto(t: String, tamanho: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tamanho)
	return l


## Mostra uma mensagem na barra de baixo. erro = true deixa em vermelho.
func _avisa(t: String, erro: bool = false) -> void:
	_status.text = t
	_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if erro else Color(0.92, 0.92, 0.92))
