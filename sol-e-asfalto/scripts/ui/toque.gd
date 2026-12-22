class_name Toque
extends CanvasLayer
## Controles de tela para celular: alavanca a esquerda, camera arrastando a direita, botoes.

var d := Desenho.new()


func _ready() -> void:
	layer = 6
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(d)


func _process(_dt: float) -> void:
	visible = Jogo.jogando and not get_tree().paused and Jogo.hud.cine < 0.3
	d.queue_redraw()


func _input(e: InputEvent) -> void:
	if visible:
		d.entrada(e)


class Desenho extends Control:
	var dedo := -1
	var base := Vector2.ZERO
	var ponta := Vector2.ZERO
	var cam := -1
	var presos := {}      # dedo -> botao

	func botoes() -> Dictionary:
		var v := size
		var b := {"pausa": [Vector2(v.x - 40, 150), 24.0, "II"], "mapa": [Vector2(v.x - 100, 150), 24.0, "M"], "celular": [Vector2(v.x - 160, 150), 24.0, "@"]}
		if Jogo.jogador.carro:
			b.acel = [Vector2(v.x - 82, v.y - 120), 56.0, "GÁS"]
			b.freio = [Vector2(v.x - 208, v.y - 74), 46.0, "RÉ"]
			b.mao = [Vector2(v.x - 196, v.y - 184), 34.0, "MÃO"]
			b.radio = [Vector2(v.x - 60, v.y - 320), 26.0, "FM"]
			b.usar = [Vector2(v.x - 70, v.y - 236), 34.0, "SAIR"]
		else:
			b.atirar = [Vector2(v.x - 84, v.y - 130), 52.0, "BATE" if Armas.D[Jogo.jogador.arma].get("perto", false) else "FOGO"]
			b.pular = [Vector2(v.x - 200, v.y - 74), 40.0, "PULA"]
			b.correr = [Vector2(v.x - 206, v.y - 176), 36.0, "CORRE"]
			b.mirar = [Vector2(v.x - 76, v.y - 240), 34.0, "MIRA"]
			b.arma = [Vector2(v.x - 60, v.y - 320), 26.0, "ARMA"]
			if Jogo.hud.contexto.begins_with("F"):
				b.usar = [Vector2(v.x - 160, v.y - 270), 36.0, "ENTRA"]
		if Jogo.principal.ctx_e != "":
			b.falar = [Vector2(v.x * 0.5, v.y - 120), 40.0, "E"]
		return b

	func entrada(e: InputEvent) -> void:
		var j := Jogo.jogador
		if e is InputEventScreenTouch:
			if e.pressed:
				var bs := botoes()
				for n: String in bs:
					if e.position.distance_to(bs[n][0]) < bs[n][1] * 1.25:
						presos[e.index] = n
						_aperta(n, true)
						return
				if e.position.x < size.x * 0.45:
					dedo = e.index
					base = e.position
					ponta = e.position
				elif cam < 0:
					cam = e.index
			else:
				if presos.has(e.index):
					_aperta(presos[e.index], false)
					presos.erase(e.index)
				if e.index == dedo:
					dedo = -1
					j.movimento = Vector2.ZERO
				if e.index == cam:
					cam = -1
		elif e is InputEventScreenDrag:
			if e.index == dedo:
				ponta = e.position
				var m := (ponta - base) / 62.0
				j.movimento = m.limit_length(1.0)
				if m.length() > 1.5:
					base = ponta - m.normalized() * 93.0
			elif e.index == cam or presos.get(e.index, "") == "atirar":
				Jogo.camera.girar(e.relative.x * 2.4, e.relative.y * 2.0)

	func _aperta(n: String, v: bool) -> void:
		var j := Jogo.jogador
		match n:
			"correr", "mirar":
				if v:
					j.toque[n] = not j.toque[n]
			"atirar", "acel", "freio", "mao", "pular":
				j.toque[n] = v
			"usar":
				if v: j.usar()
			"arma":
				if v: j.ciclar(1)
			"radio":
				if v: Som.trocar_radio()
			_:
				var ev := InputEventAction.new()
				ev.action = {"pausa": "pausa", "mapa": "mapa", "celular": "celular", "falar": "falar"}[n]
				ev.pressed = v
				Input.parse_input_event(ev)

	func _draw() -> void:
		if Jogo.jogador == null:
			return
		var f := Estilo.titulo()
		var c := base if dedo >= 0 else Vector2(130, size.y - 130)
		draw_circle(c, 66, Color(Estilo.PETROLEO, 0.35))
		draw_arc(c, 66, 0, TAU, 40, Color(Estilo.CREME, 0.5), 3.0, true)
		draw_circle(c + ((ponta - base).limit_length(62) if dedo >= 0 else Vector2.ZERO), 28, Color(Estilo.SOL, 0.75))
		var bs := botoes()
		for n: String in bs:
			var b: Array = bs[n]
			var on: bool = n in presos.values() or Jogo.jogador.toque.get(n, false)
			draw_circle(b[0], b[1], Color(Estilo.SOL if on else Estilo.PETROLEO, 0.7 if on else 0.5))
			draw_arc(b[0], b[1], 0, TAU, 36, Color(Estilo.CREME, 0.6), 2.5, true)
			var t := int(clampf(b[1] * 0.42, 11, 22))
			var w := f.get_string_size(b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
			draw_string(f, b[0] + Vector2(-w * 0.5, t * 0.36), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t, Estilo.PETROLEO if on else Estilo.CREME)
