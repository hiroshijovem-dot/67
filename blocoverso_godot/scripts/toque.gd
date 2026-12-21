class_name Toque
extends Control
## Controles de toque para celular e tablet. Ligam sozinhos no celular (ou pela opcao "Controles" do menu).
## Esquerda da tela: joystick que aparece onde o dedo encosta, e anda.
## Direita da tela: arrastar gira a visao.
## Botoes nos cantos: quebrar, colocar, pular, correr (segurando) e pausa, inventario, item, voar (um toque).
## O jogo le o estado com os metodos abaixo; quem aplica no jogador e a cena principal.

const RAIO_JOY := 90.0
const TAM_FONTE := 18
const TEMPO_DUPLO := 320   # ms: dois toques em pular seguidos alternam o voo

## true quando os botoes estao na tela (jogo rodando, sem pausa)
var mostra: bool = false
## true com o inventario aberto: so o botao Inv responde
var inv_aberto: bool = false
## joystick: x para a direita, y para baixo (negativo = para a frente)
var dir: Vector2 = Vector2.ZERO
var quebrando: bool = false
var colocando: bool = false
var pulando: bool = false
var correndo: bool = false
## arrasto acumulado desde a ultima leitura, em pixels da tela base
var olhar: Vector2 = Vector2.ZERO

var _dedos: Dictionary = {}      # indice do dedo -> papel ("joy", "olhar", nome do botao, "nada")
var _origem: Vector2 = Vector2.ZERO
var _origem_ativa: bool = false
var voar_ativo: bool = true       # no modo sobrevivencia o jogo desliga o botao Voar e o pulo duplo
var _fila: Array = []            # acoes de um toque, esperando o jogo ler
var _ult_pulo: int = 0


## Acha se o aparelho e de toque: celular ou tablet no navegador, ou Android/iOS.
static func detectado() -> bool:
	if OS.has_feature("android") or OS.has_feature("ios"):
		return true
	if OS.has_feature("web"):
		# o navegador devolve true como 1: por isso bool(), e nao r == true
		var r = JavaScriptBridge.eval("(navigator.maxTouchPoints > 1 && !matchMedia('(any-pointer: fine)').matches) || /Mobi|Android|iPhone|iPad|iPod/i.test(navigator.userAgent)")
		return bool(r)
	return false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	# sem os botoes na tela (pausa, menu), solta tudo que estava apertado
	if not mostra and not _dedos.is_empty():
		_dedos.clear()
		_origem_ativa = false
		dir = Vector2.ZERO
		quebrando = false
		colocando = false
		pulando = false
		correndo = false
	queue_redraw()


## Posicao e raio de cada botao, nos cantos da tela (acompanha o tamanho da janela).
func _botoes() -> Dictionary:
	var w: float = size.x
	var h: float = size.y
	var b: Dictionary = {
		"quebrar": {"c": Vector2(w - 130.0, h - 120.0), "r": 62.0},
		"colocar": {"c": Vector2(w - 56.0, h - 262.0), "r": 50.0},
		"pular": {"c": Vector2(w - 262.0, h - 124.0), "r": 48.0},
		"correr": {"c": Vector2(w - 236.0, h - 268.0), "r": 40.0},
		"pausa": {"c": Vector2(w - 52.0, 52.0), "r": 40.0},
		"inv": {"c": Vector2(w - 144.0, 52.0), "r": 40.0},
		"item": {"c": Vector2(w - 236.0, 52.0), "r": 40.0},
	}
	if voar_ativo:
		b["voar"] = {"c": Vector2(w - 328.0, 52.0), "r": 40.0}
	return b


## Nome do botao sob o dedo, ou "" se nenhum. Com o inventario aberto so vale o Inv.
func _acerta(p: Vector2) -> String:
	var b: Dictionary = _botoes()
	for nome in b.keys():
		if inv_aberto and nome != "inv":
			continue
		var c: Vector2 = b[nome]["c"]
		if p.distance_to(c) <= float(b[nome]["r"]) * 1.15:
			return nome
	return ""


func _input(ev: InputEvent) -> void:
	if not mostra:
		return
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_toca(t.index, t.position)
		else:
			_solta(t.index)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		_arrasta(d.index, d.position, d.relative)
		get_viewport().set_input_as_handled()


func _toca(i: int, p: Vector2) -> void:
	var nome: String = _acerta(p)
	if nome == "":
		if inv_aberto:
			_dedos[i] = "nada"
		elif p.x < size.x * 0.5:
			if _origem_ativa:
				_dedos[i] = "nada"   # ja tem um dedo andando
			else:
				_dedos[i] = "joy"
				_origem_ativa = true
				_origem = p
				dir = Vector2.ZERO
		else:
			_dedos[i] = "olhar"
		return
	_dedos[i] = nome
	match nome:
		"pular":
			pulando = true
			var agora: int = Time.get_ticks_msec()
			if agora - _ult_pulo < TEMPO_DUPLO:
				if voar_ativo:
					_fila.append("voar")
				_ult_pulo = 0
			else:
				_ult_pulo = agora
		"quebrar", "colocar", "correr":
			_atualiza_segurados()
		_:
			_fila.append(nome)
	_atualiza_segurados()


func _solta(i: int) -> void:
	var papel: String = _dedos.get(i, "")
	_dedos.erase(i)
	if papel == "joy":
		_origem_ativa = false
		dir = Vector2.ZERO
	_atualiza_segurados()


func _arrasta(i: int, p: Vector2, rel: Vector2) -> void:
	var papel: String = _dedos.get(i, "")
	if papel == "joy":
		var v: Vector2 = (p - _origem) / RAIO_JOY
		if v.length() > 1.0:
			v = v.normalized()
		dir = Vector2.ZERO if v.length() < 0.2 else v
	elif papel == "olhar":
		olhar += rel


## Botoes segurados: ficam ligados enquanto algum dedo estiver neles.
func _atualiza_segurados() -> void:
	quebrando = _segura("quebrar")
	colocando = _segura("colocar")
	pulando = _segura("pular")
	correndo = _segura("correr")


func _segura(nome: String) -> bool:
	return _dedos.values().has(nome)


## Devolve o arrasto de visao desde a ultima leitura e zera.
func pega_olhar() -> Vector2:
	var g: Vector2 = olhar
	olhar = Vector2.ZERO
	return g


## Devolve as acoes de um toque (pausa, inv, item, voar) e esvazia a fila.
func pega_acoes() -> Array:
	var a: Array = _fila.duplicate()
	_fila.clear()
	return a


func _draw() -> void:
	if not mostra:
		return
	var font: Font = ThemeDB.fallback_font
	var w: float = size.x
	var h: float = size.y
	# na vertical o jogo fica pequeno e os botoes saem da tela: pede para girar
	var janela: Vector2i = DisplayServer.window_get_size()
	if janela.y > janela.x:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(w * 0.5 - 220.0, h * 0.5), "Gire o celular para a horizontal", HORIZONTAL_ALIGNMENT_CENTER, 440.0, 24, Color(1, 0.95, 0.7))
		return
	var b: Dictionary = _botoes()
	var ativos: Dictionary = {}
	for k in _dedos.values():
		ativos[k] = true
	# joystick: o anel aparece onde o dedo esta; sem dedo, uma dica no canto
	if _origem_ativa:
		draw_circle(_origem, RAIO_JOY, Color(1, 1, 1, 0.12))
		draw_arc(_origem, RAIO_JOY, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 2.0)
		draw_circle(_origem + dir * RAIO_JOY, 34.0, Color(1, 1, 1, 0.45))
	elif not inv_aberto:
		var dica := Vector2(150.0, h - 150.0)
		draw_arc(dica, RAIO_JOY, 0.0, TAU, 48, Color(1, 1, 1, 0.25), 2.0)
		draw_string(font, dica + Vector2(-60.0, 6.0), "andar", HORIZONTAL_ALIGNMENT_CENTER, 120.0, TAM_FONTE, Color(1, 1, 1, 0.5))
	var nomes: Dictionary = {
		"quebrar": "Quebrar", "colocar": "Colocar", "pular": "Pular", "correr": "Correr",
		"pausa": "Pausa", "inv": "Inv", "item": "Item", "voar": "Voar",
	}
	for nome in b.keys():
		if inv_aberto and nome != "inv":
			continue
		var c: Vector2 = b[nome]["c"]
		var r: float = b[nome]["r"]
		var apertado: bool = ativos.has(nome)
		draw_circle(c, r, Color(1, 1, 1, 0.45 if apertado else 0.2))
		draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.6), 2.0)
		draw_string(font, c + Vector2(-r, 6.0), nomes[nome], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, TAM_FONTE, Color(1, 1, 1, 0.9))
