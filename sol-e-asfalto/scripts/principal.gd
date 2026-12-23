extends Node3D
## Monta a cidade, liga os sistemas e cuida do que o jogador pode fazer em cada lugar.

var menu := Menu.new()
var ctx_e := ""                 # acao do botao E
var _faz := Callable()          # toque curto
var _segura := Callable()       # segurar E: recebe dt e devolve 0..1
var t_ctx := 0.0
var voo := 0.0
var pronto := false
var _preso := false             # mouse estava preso (navegador solta com Esc)
var t_post := 30.0
var t_garagem := 0.0
var trocando := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Jogo.iniciar_cena(self)
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	var filhos := Node3D.new()
	filhos.process_mode = Node.PROCESS_MODE_PAUSABLE
	Jogo.cidade = Cidade.new()
	Jogo.cidade.montar()
	Jogo.clima = DiaNoite.new()
	Jogo.clima.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(Jogo.clima)
	Jogo.mundo = Construtor.new()
	add_child(Jogo.mundo)
	Jogo.mundo.progresso.connect(menu.progresso)
	await Jogo.mundo.construir(Jogo.cidade)
	Jogo.clima.criar_farol(Jogo.mundo.locais.farol)
	Jogo.efeitos = Efeitos.new()
	Jogo.transito = Transito.new()
	Jogo.policia = Policia.new()
	Jogo.missoes = Missoes.new()
	Jogo.lojas = Lojas.new()
	Jogo.vida = VidaUrbana.new()
	Jogo.interiores = Interiores.new()
	Jogo.camera = Camera.new()
	Jogo.hud = Hud.new()
	for n: Node in [Jogo.efeitos, Jogo.transito, Jogo.policia, Jogo.missoes, Jogo.lojas, Jogo.vida, Jogo.interiores, Jogo.camera]:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(n)
	add_child(Jogo.hud)
	Jogo.camera.livre = true
	Jogo.camera.make_current()
	menu.progresso(0.96, "Abrindo as lojas")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Jogo.lojas.montar()
	Jogo.vida.montar()
	Jogo.interiores.montar()
	Jogo.aplicar_conf()
	Jogo.clima.hora = 16.6
	pronto = true
	menu.inicio()
	Som.tema(true)


func adicionar(n: Node) -> void:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)


func prender_mouse() -> void:
	if Jogo.jogando and not Jogo.toque and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_preso = false   # so conta como preso quando o navegador confirmar, ver _process


func comecar(continua: bool) -> void:
	if trocando:
		return
	trocando = true
	Jogo.zerar()
	if continua:
		Jogo.carregar()
	Jogo.hud.escurecer(1.0, 3.0)
	await get_tree().create_timer(0.45).timeout
	menu.modo = ""
	menu._limpar()
	var j := Jogador.new()
	var ap: String = Jogo.progresso.get("look", "Macacão da oficina")
	j.aparencia = Jogo.aparencia(ap)
	Jogo.jogador = j
	adicionar(j)
	if ap != "Macacão da oficina" or Jogo.progresso.get("cabelo", 0) != 0:
		Jogo.vestir(ap)
	j.global_position = Jogo.mundo.locais.casa + Vector3(0, 0.3, 0)
	var f: Vector3 = Jogo.mundo.frentes.casa
	j.rotation.y = atan2(-f.x, -f.z)
	j.alt_max = j.global_position.y
	j.morreu.connect(_morreu)
	j.foi_presa.connect(_presa)
	for a: String in Jogo.progresso.armas:
		j.municao[a] = int(Jogo.progresso.armas[a])
	Jogo.clima.hora = Jogo.progresso.hora
	if Jogo.progresso.has("lojas"):
		Jogo.lojas.restaurar(Jogo.progresso.lojas)
	Jogo.camera.livre = false
	Jogo.camera.atras_de(j.rotation.y)
	Jogo.jogando = true
	Jogo.missoes.montar()
	Som.tema(false)
	if Jogo.toque:
		add_child(Toque.new())
	Jogo.hud.grana_vis = Jogo.dinheiro
	Jogo.hud.escurecer(0.0, 1.0)
	prender_mouse()
	trocando = false
	if not continua:
		Jogo.hud.titulo("BAÍA DO CAJU", "Uma cidade que não quer ser vendida", Estilo.SOL, 4.2)
		await get_tree().create_timer(4.6, false).timeout
		Jogo.dizer_dica("Dona Zuleide te espera no boteco, do outro lado do largo (Z no mapa).")
		await get_tree().create_timer(9.0, false).timeout
		Jogo.dizer_dica("T abre o celular. Lá dá para ver o movimento e o caixa de cada loja.")
	else:
		Jogo.dizer_dica(Jogo.missoes.resumo())


func _unhandled_input(e: InputEvent) -> void:
	if not Jogo.jogando:
		return
	if e.is_action_pressed("pausa") and Jogo.hud.tela == null:
		if menu.modo == "":
			menu.pausar()
		else:
			menu.continuar()
	elif e is InputEventMouseButton and e.pressed and not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		prender_mouse()
	elif e.is_action_pressed("falar") and not get_tree().paused and _faz.is_valid() and Jogo.jogador.controle:
		_faz.call()
		t_ctx = 0.0


func _process(dt: float) -> void:
	if not pronto:
		return
	if not Jogo.jogando:
		_passear(dt)
		return
	if get_tree().paused:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_preso = true
	elif _preso and OS.has_feature("web") and Jogo.hud.tela == null and menu.modo == "":
		_preso = false
		menu.pausar()
		return
	t_ctx -= dt
	if t_ctx <= 0.0:
		t_ctx = 0.1
		_contexto()
	_segurar(dt)
	_garagem(dt)
	t_post -= dt
	if t_post <= 0.0:
		t_post = randf_range(28.0, 55.0)
		Jogo.postar_ambiente()


## Camera do menu: passeio pela cidade no fim da tarde.
func _passear(dt: float) -> void:
	voo += dt
	var T := [[Vector2(-260, 236), Vector2(60, 232), 7.0, 5.0], [Vector2(-90, 150), Vector2(-90, 40), 9.0, 5.0], [Vector2(-50, 20), Vector2(-50, -140), 5.0, 9.0], [Vector2(-150, -120), Vector2(-260, -190), 24.0, 16.0]]
	var k := int(voo / 11.0) % T.size()
	var q := fmod(voo, 11.0) / 11.0
	var a: Vector2 = T[k][0]
	var b: Vector2 = T[k][1]
	var p := Cidade.p3(a.lerp(b, q * 0.55), T[k][2])
	var o := Cidade.p3(a.lerp(b, q * 0.55 + 0.6), T[k][3])
	Jogo.camera.look_at_from_position(p, o + Vector3(sin(voo * 0.2) * 4.0, 0, 0), Vector3.UP)
	Jogo.camera.fov = 62.0


func _contexto() -> void:
	var j := Jogo.jogador
	ctx_e = ""
	_faz = Callable()
	_segura = Callable()
	var ctx_f := ""
	if j.morto or not j.controle or j.estado != Humano.DE_PE:
		Jogo.hud.contexto = ""
		return
	var p := j.global_position
	var L := Jogo.mundo.locais
	if j.carro:
		if absf(j.carro.vf) < 3.0:
			if p.distance_to(L.oficina_frente) < 8.0 and not j.carro.destruido and Jogo.missoes.bico == "":
				ctx_e = "Consertar e pintar por R$ 120"
				_faz = _pintar
			elif not Jogo.missoes.ativa and j.carro.tipo == "taxi":
				ctx_e = "Fazer corridas de táxi"
				_faz = Jogo.missoes.taxi
			elif not Jogo.missoes.ativa and int(Jogo.progresso.missao) >= 4 and p.distance_to(Jogo.missoes.largada()) < 9.0:
				ctx_e = "Correr um racha"
				_faz = Jogo.missoes.racha_livre
	else:
		var a := Jogo.missoes.acao(p)
		if a != "":
			ctx_e = a
			_faz = Jogo.missoes.usar.bind(p)
		elif Jogo.lojas.perto and Jogo.lojas.perto.acao(p) != "":
			ctx_e = Jogo.lojas.perto.acao(p)
			if ctx_e.begins_with("Segure"):
				_segura = Jogo.lojas.perto.arrombar
			else:
				_faz = Jogo.lojas.perto.usar.bind(p)
		elif Jogo.vida.acao(p) != "":
			ctx_e = Jogo.vida.acao(p)
			if ctx_e.begins_with("Segure"):
				_segura = Jogo.vida.consertar
			else:
				_faz = Jogo.vida.usar.bind(p)
		elif Jogo.interiores.acao(p) != "":
			ctx_e = Jogo.interiores.acao(p)
			if ctx_e.begins_with("Segure"):
				_segura = Jogo.interiores.segurar
			else:
				_faz = Jogo.interiores.usar.bind(p)
		elif p.distance_to(L.casa) < 2.6 and not Jogo.missoes.ativa and Jogo.policia.nivel == 0:
			ctx_e = "Dormir e salvar"
			_faz = _dormir
		var v := j.veiculo_perto()
		if v and not j.nadando:
			ctx_f = ("F: tomar " if v.motorista else "F: entrar em ") + v.d.nome
	var s := ctx_f
	if ctx_e != "":
		s = ctx_e if ctx_e.begins_with("Segure") else "E: " + ctx_e
	Jogo.hud.contexto = s


func _segurar(dt: float) -> void:
	if _segura.is_valid() and Input.is_action_pressed("falar") and Jogo.jogador.controle:
		Jogo.hud.progresso_ctx = _segura.call(dt)
	else:
		if Jogo.hud.progresso_ctx > 0.0 and Jogo.jogador.boneco.modo == "conserta":
			Jogo.jogador.boneco.modo = "livre"
		Jogo.hud.progresso_ctx = 0.0


func _pintar() -> void:
	if trocando:
		return
	var j := Jogo.jogador
	if Jogo.dinheiro < 120:
		Jogo.dizer_dica("Falta grana: são R$ 120.")
		Som.tocar("vazio")
		return
	if Jogo.policia.nivel > 0 and Jogo.policia.visto < 2.0:
		Jogo.dizer_dica("Com a polícia olhando não adianta pintar. Despiste primeiro!")
		return
	trocando = true
	j.controle = false
	Jogo.hud.escurecer(1.0, 3.0)
	await get_tree().create_timer(0.6).timeout
	Som.tocar("vento", 0.0, 0.6)
	if j.carro:
		Jogo.ganhar(-120)
		j.carro.consertar()
		if not j.carro.tipo in ["viatura", "taxi"]:
			j.carro.repintar(Veiculo.CORES[randi() % Veiculo.CORES.size()])
	Jogo.policia.limpar(true)
	await get_tree().create_timer(0.7).timeout
	Jogo.hud.escurecer(0.0, 2.0)
	j.controle = true
	trocando = false
	Jogo.hud.titulo("PINTURA NOVA", "Ninguém reconhece mais", Estilo.AGUA, 2.4)


func _dormir() -> void:
	if trocando:
		return
	trocando = true
	Jogo.jogador.controle = false
	Jogo.hud.escurecer(1.0, 2.0)
	await get_tree().create_timer(1.0).timeout
	Jogo.clima.pular(8.0)
	Jogo.jogador.vida = 100.0
	Jogo.salvar()
	Som.tocar("item")
	Jogo.hud.escurecer(0.0, 1.4)
	Jogo.jogador.controle = true
	trocando = false
	Jogo.hud.titulo("JOGO SALVO", "Dia %d, %s" % [int(Jogo.progresso.dias) + 1, Jogo.clima.texto()], Estilo.SOL, 2.6)


## Deixa o veiculo da Faisca esperando na garagem.
func _garagem(dt: float) -> void:
	t_garagem -= dt
	if t_garagem > 0.0:
		return
	t_garagem = 2.0
	var g: String = Jogo.progresso.get("garagem", "")
	if g == "" or Jogo.missoes.ativa:
		return
	var p: Vector3 = Jogo.mundo.locais.casa_vaga
	var d := p.distance_to(Jogo.jogador.global_position)
	if d > 120.0 or (d < 25.0 and Jogo.progresso.tempo > 12.0):
		return
	for v in Jogo.veiculos:
		if (v.de_quem == "faisca" and not v.destruido and v.global_position.distance_to(p) < 160.0) or v.global_position.distance_to(p) < 5.0:
			return
	var v := Jogo.transito.nascer(g, p, p + Jogo.mundo.frentes.casa, Color(0.1, 0.62, 0.6) if g == "carcara" else Color(0.95, 0.42, 0.12))
	v.de_quem = "faisca"


func _morreu() -> void:
	Jogo.progresso.mortes = Jogo.progresso.get("mortes", 0) + 1
	Som.radio_ligada(false)
	Jogo.hud.titulo("APAGOU", "", Estilo.BRASA, 3.4)
	Som.tocar("missao_ruim", -2.0)
	Engine.time_scale = 0.35
	await get_tree().create_timer(2.2, true, false, true).timeout
	Engine.time_scale = 1.0
	await _acordar(Jogo.mundo.locais.boteco + Jogo.mundo.frentes.boteco * 3.0, "Dona Zuleide achou você na calçada", 0.1, 300)


func _presa() -> void:
	Jogo.progresso.prisoes = Jogo.progresso.get("prisoes", 0) + 1
	var j := Jogo.jogador
	j.controle = false
	j.boneco.modo = "rende"
	Som.radio_ligada(false)
	Jogo.hud.titulo("RODOU!", "", Color("4d8dff"), 3.2)
	Som.tocar("missao_ruim", -2.0)
	if Jogo.missoes.ativa:
		Jogo.missoes.falhar("Você foi presa")
		j.controle = false
	await get_tree().create_timer(2.6).timeout
	for a: String in j.municao:
		j.municao[a] = int(j.municao[a] * 0.5)
	await _acordar(Cidade.p3(Vector2(-142, -52), 0.4), "A fiança levou parte da grana e da munição", 0.15, 600)


func _acordar(p: Vector3, msg: String, frac: float, teto: int) -> void:
	Jogo.hud.escurecer(1.0, 2.0)
	await get_tree().create_timer(0.8).timeout
	Jogo.policia.limpar(true)
	for h: Humano in Jogo.pessoas.duplicate():
		if h is Combatente:
			h.queue_free()
	var j := Jogo.jogador
	j.renascer(p)
	j.controle = true
	Jogo.camera.atras_de(j.rotation.y)
	Jogo.clima.pular(3.0)
	var perde := mini(teto, int(Jogo.dinheiro * frac))
	if perde > 0:
		Jogo.ganhar(-perde)
	Jogo.hud.escurecer(0.0, 1.2)
	Jogo.dizer_dica(msg + ".")
