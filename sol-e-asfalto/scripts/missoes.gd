class_name Missoes
extends Node3D
## Historia, bicos (taxi, rachas) e cajus dourados. Cada missao e uma funcao que espera
## as coisas acontecerem; se falhar no meio, as esperas devolvem false e a funcao termina.

const TOTAL_CAJUS := 20
const HISTORIA := [
	{"nome": "Café Passado", "quem": "zuleide", "premio": 250, "resumo": "Dona Zuleide precisa de uma entrega rápida no Largo da Matriz."},
	{"nome": "Guincho Pirata", "quem": "tiao", "premio": 400, "resumo": "Tião, na oficina da Vila Torneira, sabe onde foi parar o seu Carcará."},
	{"nome": "Sinal Pirata", "quem": "juca", "premio": 600, "resumo": "Juca Pixel quer falar com você no alto do Morro do Caju."},
	{"nome": "Racha na Orla", "quem": "juca", "premio": 800, "resumo": "Juca armou um racha na Orla do Sal. Fale com ele no morro."},
	{"nome": "Comboio", "quem": "tiao", "premio": 1200, "resumo": "Um caminhão da Colosso vai cruzar a cidade. Fale com Tião."},
	{"nome": "Torre Colosso", "quem": "zuleide", "premio": 5000, "resumo": "É hora de encarar Valdir Montenegro. Fale com Dona Zuleide."},
]

var ativa := false
var bico := ""                    # "taxi", "racha" ou "" (historia)
var vez := 0
var gente := {}                   # contatos: nome -> Pedestre
var lixo: Array = []              # nos criados pela missao
var marcos: Array = []
var cajus: Array[Item] = []
var rng := RandomNumberGenerator.new()
var _motivo := ""
var t_contato := 0.0
var taxi_carro: Veiculo
var turno := 0


func montar() -> void:
	rng.randomize()
	_espalhar_cajus()
	atualizar()


# ---------------------------------------------------------------- contatos

func _lugar(n: String) -> Array:
	var L := Jogo.mundo.locais
	var F := Jogo.mundo.frentes
	match n:
		"zuleide": return [L.boteco, F.boteco]
		"tiao": return [L.oficina_frente + F.oficina * 1.5 + F.oficina.cross(Vector3.UP) * -5.0, F.oficina]
	return [L.radio, (L.mirante - L.radio).normalized()]


func _chamar(n: String) -> Pedestre:
	if gente.has(n) and is_instance_valid(gente[n]) and not gente[n].morto and gente[n].fixo != "":
		return gente[n]
	if gente.has(n) and is_instance_valid(gente[n]):
		gente[n].queue_free()
	var l := _lugar(n)
	var g := Pedestre.new()
	g.chave = n
	g.aparencia = Pessoa.FIXOS[n]
	g.fixo = "livre"
	g.set_meta("fica", true)
	g.set_meta("contato", true)
	add_child(g)
	var p: Vector3 = l[0]
	p.y = _chao(p)
	g.global_position = p
	g.virar_para(p + l[1])
	gente[n] = g
	return g


func _chao(p: Vector3) -> float:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), p - Vector3(0, 6, 0), 1))
	return h.position.y if not h.is_empty() else p.y


func atual() -> Dictionary:
	var i: int = Jogo.progresso.missao
	return HISTORIA[i] if i < HISTORIA.size() else {}


func resumo() -> String:
	var m := atual()
	if m.is_empty():
		return "O bairro venceu a Colosso. A cidade é toda sua."
	return "%d/%d  %s: %s" % [int(Jogo.progresso.missao) + 1, HISTORIA.size(), m.nome, m.resumo]


## Recoloca o icone da proxima missao no mapa.
func atualizar() -> void:
	for n: String in ["zuleide", "tiao", "juca"]:
		Jogo.hud.tirar_icone(n)
	Jogo.hud.icone("casa", Jogo.mundo.locais.casa, Color("ff9a62"), "C", false)
	Jogo.hud.icone("oficina", Jogo.mundo.locais.oficina_frente, Color("6fc0e8"), "P", false)
	if ativa:
		return
	var m := atual()
	if m.is_empty():
		return
	Jogo.hud.icone(m.quem, _lugar(m.quem)[0], Hud.GENTE[m.quem][1], (Hud.GENTE[m.quem][0] as String).replace("Dona ", "").left(1))


func _physics_process(dt: float) -> void:
	if Jogo.jogador == null:
		return
	t_contato -= dt
	if t_contato <= 0.0:
		t_contato = 1.0
		for n: String in ["zuleide", "tiao", "juca"]:
			if _lugar(n)[0].distance_to(Jogo.jogador.global_position) < 90.0:
				_chamar(n)
	if ativa and _motivo == "":
		if Jogo.jogador.morto:
			falhar("Você apagou")
		elif bico == "taxi" and Jogo.jogador.carro != taxi_carro:
			falhar("%d corridas nesse turno" % turno)


func acao(p: Vector3) -> String:
	if ativa:
		return ""
	var m := atual()
	for n: String in gente:
		var g: Variant = gente[n]
		if is_instance_valid(g) and not g.morto and g.fixo != "" and g.global_position.distance_to(p) < 2.6:
			return "Falar com " + Hud.GENTE[n][0]
	if not m.is_empty() and m.quem == "zuleide" and p.distance_to(Jogo.mundo.locais.boteco) < 2.4:
		return "Falar com Dona Zuleide"
	return ""


func usar(p: Vector3) -> void:
	for n: String in gente:
		var g: Variant = gente[n]
		if is_instance_valid(g) and g.global_position.distance_to(p) < 2.8:
			var m := atual()
			if not m.is_empty() and m.quem == n:
				if Jogo.policia.nivel > 0:
					Jogo.hud.dizer(n, "Com a polícia na sua cola? Esfria a cabeça e volta depois.")
					return
				comecar(int(Jogo.progresso.missao))
			else:
				Jogo.hud.dizer(n, {"zuleide": ["Come alguma coisa, minha filha!", "Esse bairro é teimoso igual a mim."], "tiao": ["Bateu? Traz que eu desamasso.", "Pintura nova engana até a polícia."],
					"juca": ["Tá no ar a rádio mais pirata da baía!", "Achou caju dourado? Esses bichos valem ouro."]}[n][rng.randi() % 2])
			return


# ---------------------------------------------------------------- motor

func comecar(i: int) -> void:
	ativa = true
	bico = ""
	_motivo = ""
	vez += 1
	atualizar()
	var ok: bool = await [_m1, _m2, _m3, _m4, _m5, _m6][i].call()
	if ok and ativa:
		_vencer(i)


func _vencer(i: int) -> void:
	var m: Dictionary = HISTORIA[i]
	Jogo.progresso.missao = i + 1
	_limpar()
	Som.tocar("missao_ok", -2.0)
	Jogo.hud.titulo("MISSÃO CUMPRIDA", "%s   + R$ %d" % [m.nome, m.premio], Estilo.SOL, 5.0)
	Jogo.ganhar(m.premio)
	Jogo.postar_evento("missao", {"n": i})
	atualizar()
	Jogo.salvar()
	if i + 1 < HISTORIA.size():
		await get_tree().create_timer(6.0).timeout
		if not ativa:
			Jogo.dizer_dica(HISTORIA[i + 1].resumo)


func falhar(motivo: String) -> void:
	if not ativa or _motivo != "":
		return
	_motivo = motivo
	vez += 1
	var era := bico
	_limpar()
	if era == "taxi":
		Jogo.hud.titulo("FIM DO TURNO", motivo, Estilo.CREME, 3.0)
	else:
		Som.tocar("missao_ruim", -2.0)
		Jogo.hud.titulo("DEU RUIM", motivo, Estilo.BRASA, 4.2)
	atualizar()


func _limpar() -> void:
	ativa = false
	bico = ""
	for n: Variant in lixo:
		if not is_instance_valid(n):
			continue
		if n is Veiculo:
			n.missao = false
			if n.motorista is Piloto and n.motorista.modo != "transito":
				n.motorista.modo = "parado"
				if n.global_position.distance_to(Jogo.jogador.global_position) > 60.0:
					n.queue_free()
		elif n is Combatente and not n.morto and n.global_position.distance_to(Jogo.jogador.global_position) < 40.0:
			n.alerta = false
			n.guarda = n.global_position
			n.visao = 0.0
			Jogo.sumir(n, 20.0)
		else:
			n.queue_free()
	lixo.clear()
	tirar_marcos()
	var h := Jogo.hud
	h.definir_objetivo("")
	h.cron = -1.0
	h.barra = {}
	h.calar()
	h.cine_alvo = 0.0
	h.ir_para(Vector3.INF)
	for k: String in h.icones.keys():
		if k.begins_with("m_"):
			h.icones.erase(k)
	Jogo.camera.livre = false
	Jogo.jogador.controle = true
	Jogo.policia.bloqueado = false
	Jogo.policia.minimo = 0


## Espera ate a condicao valer. false = a missao acabou antes.
func ate(c: Callable) -> bool:
	var v := vez
	while ativa and v == vez and is_inside_tree():
		if not get_tree().paused and c.call():
			return true
		await get_tree().physics_frame
	return false


func espera(s: float) -> bool:
	var t := [0.0]
	return await ate(func() -> bool:
		t[0] += get_physics_process_delta_time()
		return t[0] >= s)


func _pulou() -> bool:
	return Input.is_action_just_pressed("falar") or Input.is_action_just_pressed("pular") or Input.is_action_just_pressed("atirar")


## Dialogo com camera de cena.
func cena(falas: Array, quem: Humano) -> bool:
	var j := Jogo.jogador
	var h := Jogo.hud
	if j.carro:
		j.sair_do_carro()
	j.controle = false
	h.cine_alvo = 1.0
	h.definir_objetivo("")
	var cam := Jogo.camera
	cam.livre = true
	var d := quem.global_position - j.global_position
	d.y = 0.0
	if d.length() < 0.5:
		d = quem.global_basis.z     # em cima da pessoa: vai para a frente dela
	else:
		quem.virar_para(j.global_position)
	if d.length() < 1.3 or d.length() > 2.6:
		var np := quem.global_position - d.normalized() * 1.7
		j.global_position = Vector3(np.x, _chao(np), np.z)
	quem.virar_para(j.global_position)
	j.virar_para(quem.global_position)
	var ant := ""
	for f: Array in falas:
		var dele: bool = f[0] != "faisca"
		if f[0] != ant:
			var a: Vector3 = quem.global_position if dele else j.global_position
			var b: Vector3 = j.global_position if dele else quem.global_position
			var dir := (a - b).normalized()
			var lado := dir.cross(Vector3.UP) * (0.62 if dele else -0.62)
			var alvo := a + Vector3(0, 1.42, 0)
			var pos := b - dir * 0.95 + lado + Vector3(0, 1.72, 0)
			var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(alvo, pos, 1))
			if not r.is_empty():
				pos = alvo.lerp(r.position, 0.88)
			cam.look_at_from_position(pos, alvo, Vector3.UP)
			cam.fov = 48.0
			ant = f[0]
		quem.boneco.modo = "fala" if dele else "livre"
		j.boneco.modo = "livre" if dele else "fala"
		var t := [h.dizer(f[0], f[1]) + 0.5]
		if not await ate(func() -> bool:
			t[0] -= get_physics_process_delta_time()
			return t[0] <= 0.0 or _pulou()):
			return false
	h.calar()
	quem.boneco.modo = "livre"
	j.boneco.modo = "livre"
	cam.livre = false
	cam.atras_de(j.rotation.y)
	h.cine_alvo = 0.0
	j.controle = true
	return true


## Conversa por cima do jogo, sem travar nada.
func papo(falas: Array) -> void:
	var v := vez
	for f: Array in falas:
		if v != vez:
			return
		await get_tree().create_timer(Jogo.hud.dizer(f[0], f[1]) + 0.35, false).timeout


func marco(p: Vector3, r := 3.0, cor := Estilo.SOL, id := "alvo", txt := "", rota := true) -> Node3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 1.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 28
	c.rings = 1
	m.mesh = c
	m.scale.y = 7.0 if r > 4.0 else 3.4
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/marcador.gdshader")
	s.set_shader_parameter("cor", cor)
	m.material_override = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = p + Vector3(0, m.scale.y * 0.5 - 0.05, 0)
	marcos.append(m)
	Jogo.hud.icone("m_" + id, p, cor, txt)
	if rota:
		Jogo.hud.ir_para(p)
	return m


func tirar_marcos() -> void:
	for m: Variant in marcos:
		if is_instance_valid(m):
			m.queue_free()
	marcos.clear()
	for k: String in Jogo.hud.icones.keys():
		if k.begins_with("m_"):
			Jogo.hud.icones.erase(k)
	Jogo.hud.ir_para(Vector3.INF)


## Marca um ponto e espera o jogador chegar (e parar, se pedido).
func chegar(p: Vector3, r := 4.0, para := false, cor := Estilo.SOL) -> bool:
	marco(p, r, cor)
	var ok := await ate(func() -> bool:
		var j := Jogo.jogador
		var d := Vector2(j.global_position.x - p.x, j.global_position.z - p.z).length()
		return d < r + 0.8 and absf(j.global_position.y - p.y) < 4.0 and (not para or j.vel_mundo().length() < 1.8))
	if ok:
		Som.tocar("ponto", -5.0)
		tirar_marcos()
	return ok


func objetivo(t: String) -> void:
	Jogo.hud.definir_objetivo(t)


func cronometro(s: float) -> void:
	Jogo.hud.cron = s


func _process(dt: float) -> void:
	if ativa and Jogo.hud.cron >= 0.0 and not get_tree().paused and Jogo.hud.cine < 0.1:
		Jogo.hud.cron = maxf(0.0, Jogo.hud.cron - dt)
		if Jogo.hud.cron <= 0.0:
			Jogo.hud.cron = -1.0
			falhar("O tempo acabou")


## Ponto de calcada perto de uv, com o lado da rua.
func beira(uv: Vector2) -> Dictionary:
	var m := 1e9
	var r := {}
	for i in Jogo.cidade.cantos.size():
		var c: Dictionary = Jogo.cidade.cantos[i]
		var o: Dictionary = Jogo.cidade.cantos[c.viz[0]]
		var a: Vector2 = c.uv
		var b: Vector2 = o.uv
		var md := a.lerp(b, 0.42)
		if md.distance_to(uv) < m:
			m = md.distance_to(uv)
			var q: Rect2 = Jogo.cidade.quarteiroes[i / 4].r
			var fora := (md - q.get_center())
			var n := (b - a).normalized()
			n = Vector2(-n.y, n.x)
			if n.dot(fora) < 0.0:
				n = -n
			r = {"p": Cidade.p3(md, Cidade.MEIO_FIO), "rua": Cidade.p3(md + n * 5.2, 0.05)}
	return r


func veiculo(tipo: String, p: Vector3, olha: Vector3, cor := Color(0, 0, 0, 0)) -> Veiculo:
	Jogo.transito.limpar(p, 7.0)
	var v := Jogo.transito.nascer(tipo, p, olha, cor)
	v.missao = true
	lixo.append(v)
	return v


func guarda(p: Vector3, arma := "punho", visao := 24.0) -> Combatente:
	var c := Combatente.new()
	c.lado = "colosso"
	c.arma = arma
	c.guarda = p
	c.visao = visao
	c.pontaria = 1.25
	add_child(c)
	p.y = _chao(p + Vector3(0, 0.6, 0)) + 0.05
	c.global_position = p
	c.rotation.y = rng.randf() * TAU
	lixo.append(c)
	return c


func perto_de(n: Node3D, d: float) -> bool:
	return is_instance_valid(n) and Jogo.jogador.global_position.distance_to(n.global_position) < d


# ---------------------------------------------------------------- 1. Cafe Passado

func _m1() -> bool:
	var z := _chamar("zuleide")
	if not await cena([
		["zuleide", "Faísca! Graças a Deus. O moço da entrega pediu as contas."],
		["zuleide", "Foi trabalhar pra Colosso. Diz que lá pagam em dia."],
		["faisca", "A Colosso que quer derrubar a sua porta?"],
		["zuleide", "Essa mesma. Tenho três marmitas esfriando e a moto parada ali."],
		["faisca", "Marmita fria é crime, dona Zuleide. Deixa comigo."]], z):
		return false
	Jogo.hud.titulo("CAFÉ PASSADO", "Missão 1", Estilo.CREME, 2.6)
	var rua: Vector3 = Jogo.mundo.locais.boteco_rua
	var moto := veiculo("mutuca", rua, rua + Vector3(20, 0, 0), Color(0.95, 0.42, 0.12))
	objetivo("Suba na moto em frente ao boteco (F)")
	Jogo.hud.icone("m_moto", moto, Estilo.SOL, "")
	Jogo.hud.ir_para(moto.global_position)
	if not await ate(func() -> bool: return Jogo.jogador.carro == moto):
		return false
	Jogo.hud.tirar_icone("m_moto")
	Jogo.dizer_dica("Espaço é o freio de mão. Siga a linha laranja no minimapa.")
	cronometro(75.0)
	var pontos := [Vector2(-285, 46), Vector2(-250, -30), Vector2(-60, -100)]
	var falas := ["Chegou quentinha! Fala pra Zuleide que ela é um anjo.", "Já tava mordendo a mesa, moça.", "Finalmente! Aqui no centro só tem sanduíche murcho."]
	for i in 3:
		var b := beira(pontos[i])
		objetivo("Entregue a marmita (%d de 3)" % (i + 1))
		var g := Pedestre.new()
		g.fixo = "acena"
		g.set_meta("fica", true)
		add_child(g)
		lixo.append(g)
		g.global_position = b.p
		g.virar_para(b.rua)
		g.boneco.modo = "acena"
		if not await chegar(b.rua, 4.2, true):
			return false
		if is_instance_valid(g):
			g.boneco.modo = "fala"
			g.falar(falas[i], 4.0)
		Jogo.ganhar(25)
		Jogo.hud.cron += 42.0
	objetivo("Volte para o boteco")
	if not await chegar(rua, 5.0, true):
		return false
	cronometro(-1.0)
	Jogo.progresso.garagem = "mutuca"
	return await cena([
		["zuleide", "Três entregas e nenhuma reclamação? Milagre!"],
		["zuleide", "Fica com a moto. E passa no Tião, na Vila Torneira. Ele viu o seu Carcará."],
		["faisca", "Meu carro?! Eu procuro aquele carro tem um mês!"]], _chamar("zuleide"))


# ---------------------------------------------------------------- 2. Guincho Pirata

func _m2() -> bool:
	if not await cena([
		["tiao", "Senta que a notícia é torta, Faísca."],
		["tiao", "Seu Carcará não foi roubado. Foi guinchado. Pela Colosso."],
		["faisca", "A Colosso virou guincho agora?"],
		["tiao", "Guincham carro de quem não vende a casa. Tá tudo no pátio do porto."],
		["faisca", "Então hoje eu faço uma retirada."],
		["tiao", "Leva essa chave de roda. Serve pra parafuso e pra capanga."]], _chamar("tiao")):
		return false
	Jogo.hud.titulo("GUINCHO PIRATA", "Missão 2", Estilo.CREME, 2.6)
	if not Jogo.jogador.municao.has("chave"):
		Jogo.jogador.dar_arma("chave", 0)
	Jogo.jogador.trocar("chave")
	var pt: Vector3 = Jogo.mundo.locais.patio
	var meio := (pt - Jogo.cidade.p3(Vector2(330, -105))).normalized()
	var car := veiculo("carcara", pt, pt + meio * -10.0, Color(0.1, 0.62, 0.6))
	car.de_quem = "faisca"
	objetivo("Vá até o pátio da Colosso no Porto Ferrugem")
	Jogo.hud.icone("m_car", car, Estilo.SOL, "")
	Jogo.hud.ir_para(pt)
	var gs := []
	for k in 4:
		var a := k * TAU / 4.0 + 0.5
		gs.append(guarda(pt + Vector3(cos(a) * 5.0, 0.4, sin(a) * 5.0), "punho", 13.0))
	if not await ate(func() -> bool: return perto_de(car, 32.0) or Jogo.jogador.carro == car):
		return false
	papo([["faisca", "Achei você, meu querido. Quem são esses quatro?"]])
	objetivo("Pegue o Carcará de volta")
	if not await ate(func() -> bool:
		if not is_instance_valid(car) or car.destruido:
			falhar("O Carcará virou sucata")
		return Jogo.jogador.carro == car):
		return false
	Jogo.hud.tirar_icone("m_car")
	Jogo.hud.barra = {"nome": "Carcará", "k": 1.0, "cor": Estilo.FOLHA}
	papo([["radio", "Atenção, equipe: levaram o carro amarelo... quer dizer, azul! Vai atrás!"], ["faisca", "É verde-água, sua anta!"]])
	var cs := []
	for k in 2:
		var i := Jogo.cidade.faixa_sorteada(pt, 60.0, 140.0, rng)
		if i.is_empty():
			continue
		var v := veiculo("mandacaru", i.pts[i.i], i.pts[i.i + 1], Color(0.12, 0.19, 0.34))
		v.de_quem = "colosso"
		var p := Piloto.assumir(v, "perseguir", Pessoa.FIXOS.capanga, "capanga")
		p.alvo = Jogo.jogador
		p.vel_max = 24.0
		cs.append(v)
		Jogo.hud.icone("m_c%d" % k, v, Estilo.BRASA, "")
	objetivo("Leve o Carcará inteiro até a oficina do Tião")
	var of: Vector3 = Jogo.mundo.locais.oficina_frente
	marco(of, 4.5)
	if not await ate(func() -> bool:
		if car.destruido:
			falhar("O Carcará virou sucata")
			return false
		Jogo.hud.barra.k = car.vida / 1000.0
		return Jogo.jogador.carro == car and Jogo.jogador.global_position.distance_to(of) < 6.0 and absf(car.vf) < 2.5):
		return false
	tirar_marcos()
	Jogo.hud.barra = {}
	for v: Variant in cs:
		if is_instance_valid(v) and v.motorista is Piloto:
			v.motorista.modo = "parado"
	Jogo.progresso.garagem = "carcara"
	car.consertar()
	return await cena([
		["tiao", "Olha só! Veio até com a poeira original."],
		["faisca", "Tião, tinha mais de vinte carros lá. Gente do morro, da vila..."],
		["tiao", "Eles querem o bairro inteiro. O Juca, da rádio, anda gravando coisa. Sobe lá no morro."]], _chamar("tiao"))


# ---------------------------------------------------------------- 3. Sinal Pirata

func _antena(p: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var m := Malha.new()
	m.caixa(Vector3.ZERO, Vector3(1.8, 1.0, 1.8), Color(0.3, 0.32, 0.36))
	m.caixa(Vector3(0, 1.0, 0), Vector3(1.1, 1.3, 0.9), Color(0.13, 0.2, 0.35))
	m.caixa(Vector3(0, 1.3, 0.46), Vector3(0.8, 0.5, 0.04), Color(1.0, 0.75, 0.2, 0.2))
	m.tubo(Vector3(0, 2.3, 0), Vector3(0, 6.5, 0), 0.08, 6, Color(0.75, 0.75, 0.75))
	for k in 4:
		m.tubo(Vector3(-0.9 + k * 0.1, 3.4 + k * 0.8, 0), Vector3(0.9 - k * 0.1, 3.4 + k * 0.8, 0), 0.03, 5, Color(0.75, 0.75, 0.75))
	m.bola(Vector3(0, 6.6, 0), Vector3.ONE * 0.16, 8, 6, Color(1, 0.15, 0.1, 0.0))
	var mi := MeshInstance3D.new()
	mi.mesh = m.malha()
	mi.material_override = Jogo.mundo.mat_solido
	b.add_child(mi)
	var s := BoxShape3D.new()
	s.size = Vector3(1.8, 2.4, 1.8)
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 1.2
	b.add_child(c)
	add_child(b)
	b.global_position = Vector3(p.x, _chao(p), p.z)
	b.add_to_group("alvos")
	b.set_meta("vida", 170.0)
	b.set_meta("alvo", func(dn: float) -> void:
		var v: float = b.get_meta("vida") - dn
		b.set_meta("vida", v)
		Som.em("lata", b.global_position, -3.0, 0.8)
		if v <= 0.0 and not b.is_queued_for_deletion():
			Jogo.efeitos.explosao(b.global_position + Vector3(0, 1.5, 0), 3.5, 60.0, b)
			b.queue_free())
	lixo.append(b)
	return b


func _m3() -> bool:
	if not await cena([
		["juca", "Tá no ar a Dendê FM... ou estaria, se a Colosso não chiasse tudo."],
		["faisca", "Você é o Juca? Achei que fosse mais alto."],
		["juca", "É o microfone que ajuda. Olha: três bloqueadores de sinal, bem no meio do bairro."],
		["juca", "Sem rádio, ninguém fica sabendo do despejo de sexta."],
		["faisca", "Despejo? Que despejo?"],
		["juca", "Viu? Ninguém sabe. Toma isso aqui e derruba aquelas antenas."]], _chamar("juca")):
		return false
	Jogo.hud.titulo("SINAL PIRATA", "Missão 3", Estilo.CREME, 2.6)
	Jogo.jogador.dar_arma("pistola", 60)
	Jogo.dizer_dica("Botão direito mira, esquerdo atira. Também dá para quebrar na pancada.")
	var L := Jogo.mundo.locais
	var ps := [L.campinho + Vector3(14, 0, 14), L.parque + Vector3(7, 0, 5), L.orla + Vector3(0, 0, 13)]
	var ans := []
	for k in 3:
		ans.append(_antena(ps[k]))
		for g in 2 + k:
			var a := g * TAU / (2 + k) + 0.7
			guarda(ps[k] + Vector3(cos(a) * 3.8, 0, sin(a) * 3.8), "pistola" if g < k else "punho", 20.0)
		Jogo.hud.icone("m_a%d" % k, ans[k], Estilo.SOL, str(k + 1))
	var falta := [3]
	objetivo("Destrua os bloqueadores da Colosso (0 de 3)")
	Jogo.hud.ir_para(ans[0].global_position)
	if not await ate(func() -> bool:
		var n := 0
		var m := 1e9
		var alvo := Vector3.INF
		for k in 3:
			if is_instance_valid(ans[k]):
				n += 1
				var d: float = Jogo.jogador.global_position.distance_to(ans[k].global_position)
				if d < m:
					m = d
					alvo = ans[k].global_position
			else:
				Jogo.hud.tirar_icone("m_a%d" % k)
		if n != falta[0]:
			falta[0] = n
			objetivo("Destrua os bloqueadores da Colosso (%d de 3)" % (3 - n))
			if n == 2: papo([["juca", "Opa! Voltou um chiadinho com ritmo!"]])
			if n == 1: papo([["juca", "Já dá pra ouvir o refrão! Falta um!"]])
			if n > 0: Jogo.hud.ir_para(alvo)
		return n == 0):
		return false
	objetivo("")
	await papo([["juca", "ESTAMOS NO AR! Bom dia, Baía do Caju! Aqui é Juca Pixel!"], ["juca", "Sexta-feira querem derrubar o Largo da Matriz. Repito: querem. Vamos ver se conseguem."], ["faisca", "Bonito. Agora toca uma música, vai."]])
	return ativa


# ---------------------------------------------------------------- 4. Racha

const PISTA := [Vector2i(3, 6), Vector2i(6, 6), Vector2i(8, 6), Vector2i(8, 4), Vector2i(7, 4), Vector2i(7, 2), Vector2i(5, 2), Vector2i(5, 4), Vector2i(3, 4), Vector2i(3, 5), Vector2i(1, 5), Vector2i(1, 6), Vector2i(3, 6)]


func _m4() -> bool:
	if not await cena([
		["juca", "A audiência explodiu! E agora o pessoal do racha quer te conhecer."],
		["faisca", "Correr por quê? Eu tenho mais o que fazer."],
		["juca", "Porque quem ganha leva o prêmio. E quem banca o prêmio é o sobrinho do Valdir."],
		["faisca", "...Onde é a largada?"]], _chamar("juca")):
		return false
	Jogo.hud.titulo("RACHA NA ORLA", "Missão 4", Estilo.CREME, 2.6)
	return await _corrida(1)


func racha_livre() -> void:
	ativa = true
	bico = "racha"
	_motivo = ""
	vez += 1
	atualizar()
	if await _corrida(2):
		var pr := 300 + int(Jogo.progresso.rachas) * 50
		Jogo.progresso.rachas += 1
		_limpar()
		Som.tocar("missao_ok", -2.0)
		Jogo.hud.titulo("PRIMEIRO LUGAR", "+ R$ %d" % pr, Estilo.SOL, 4.0)
		Jogo.ganhar(pr)
		Jogo.postar_evento("racha", {})
		atualizar()


func largada() -> Vector3:
	return Cidade.p3(Vector2(Cidade.XL[3] - 30.0, Cidade.ZL[6] + 3.6), 0.1)


func _corrida(nivel: int) -> bool:
	var ini := largada()
	if Jogo.jogador.global_position.distance_to(ini) > 12.0 or Jogo.jogador.carro == null:
		objetivo("Arrume um carro rápido e vá até a largada na orla")
		marco(ini, 5.0)
		if not await ate(func() -> bool:
			var j := Jogo.jogador
			return j.carro != null and j.global_position.distance_to(ini) < 7.0 and j.vel_mundo().length() < 3.0):
			return false
		tirar_marcos()
	var j := Jogo.jogador
	Jogo.transito.limpar(ini, 90.0)
	Jogo.transito.ligado = false
	j.controle = false
	Jogo.hud.escurecer(1.0, 4.0)
	await espera(0.35)
	var fr := (Cidade.p3(Vector2(Cidade.XL[3], Cidade.ZL[6] + 3.6)) - ini).normalized()
	var lado := fr.cross(Vector3.UP)
	var c := j.carro
	if c == null:
		Jogo.transito.ligado = true
		Jogo.hud.escurecer(0.0)
		falhar("Você saiu do carro na largada")
		return false
	c.consertar()
	c.global_transform = Transform3D(Basis.looking_at(fr, Vector3.UP), ini + Vector3(0, 0.4, 0) + lado * 1.6)
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.v_ant = Vector3.ZERO
	Jogo.camera.atras_de(c.global_rotation.y)
	var pts := PackedVector3Array()
	var chks: Array[Vector3] = []
	for k in PISTA.size():
		var n: Vector2i = PISTA[k]
		chks.append(Cidade.p3(Cidade.p3_uv(n), 0.1))
		if k > 0:
			var a := Cidade.p3_uv(PISTA[k - 1])
			var b := Cidade.p3_uv(n)
			var qt := int(a.distance_to(b) / 22.0)
			for q in range(1, qt + 1):
				pts.append(Cidade.p3(a.lerp(b, float(q) / qt), 0.1))
	var riv: Array[Veiculo] = []
	var tipos := ["carcara", "vereda", "carcara"]
	for k in 3:
		var p := ini + fr * (-6.5 * ((k + 1) / 2)) + lado * (-1.8 if k % 2 == 0 else 1.6)
		var v := veiculo(tipos[k], p, p + fr, [Color(0.85, 0.15, 0.2), Color(0.95, 0.95, 0.9), Color(0.4, 0.2, 0.6)][k])
		var pi := Piloto.assumir(v, "parado")
		pi.definir_rota(pts, [23.0, 21.5, 24.5][k] + nivel * 1.2)
		pi.modo = "parado"
		riv.append(v)
		Jogo.hud.icone("m_r%d" % k, v, Color("d9a4ff"), "")
	Jogo.hud.escurecer(0.0, 2.0)
	for t: String in ["3", "2", "1"]:
		Jogo.hud.titulo(t, "", Estilo.CREME, 0.95)
		Som.tocar("ponto", -4.0, 0.7)
		if not await espera(1.0):
			Jogo.transito.ligado = true
			return false
	Jogo.hud.titulo("PISA!", "", Estilo.SOL, 1.0)
	Som.tocar("ponto", 0.0, 1.3)
	j.controle = true
	for v in riv:
		if is_instance_valid(v) and v.motorista is Piloto:
			v.motorista.modo = "rota"
	Jogo.transito.ligado = true
	Jogo.policia.bloqueado = true
	var venceu := [true]
	for k in range(1, chks.size()):
		var m := marco(chks[k], 8.0, Estilo.SOL if k < chks.size() - 1 else Estilo.FOLHA, "chk", "")
		var ok := await ate(func() -> bool:
			var na_frente := 1
			var pj := j.global_position
			var meu: float = k * 1000.0 - pj.distance_to(chks[k])
			for v in riv:
				if not is_instance_valid(v) or not v.motorista is Piloto:
					continue
				var pi: Piloto = v.motorista
				var kk := _trecho(pi.i, pts, chks)
				if pi.terminou:
					kk = chks.size()
				var dele: float = kk * 1000.0 - (0.0 if kk >= chks.size() else v.global_position.distance_to(chks[kk]))
				if dele > meu:
					na_frente += 1
				# elastico leve: quem dispara alivia, quem ficou acelera
				pi.vel_max = clampf(25.5 + nivel + (meu - dele) * 0.012, 17.0, 34.0)
			objetivo("%dº de 4    Portal %d de %d" % [na_frente, k, chks.size() - 1])
			venceu[0] = na_frente == 1
			if j.carro == null and j.estado == Humano.DE_PE:
				Jogo.hud.cron = 20.0 if Jogo.hud.cron < 0.0 else Jogo.hud.cron
			elif j.carro:
				Jogo.hud.cron = -1.0
			return j.carro != null and Vector2(pj.x - chks[k].x, pj.z - chks[k].z).length() < 10.5)
		if not ok:
			return false
		Som.tocar("ponto", -5.0, 1.0 + k * 0.03)
		if is_instance_valid(m):
			m.queue_free()
	if not venceu[0]:
		falhar("Você não chegou em primeiro")
		return false
	return true


func _trecho(i: int, pts: PackedVector3Array, chks: Array[Vector3]) -> int:
	var p := pts[mini(i, pts.size() - 1)]
	var soma := 0
	for k in range(1, chks.size()):
		var a := Cidade.p3_uv(PISTA[k - 1])
		var b := Cidade.p3_uv(PISTA[k])
		soma += int(a.distance_to(b) / 22.0)
		if i < soma:
			return k
	return chks.size() - (0 if p == pts[pts.size() - 1] and i >= pts.size() else 1)


# ---------------------------------------------------------------- 5. Comboio

func _m5() -> bool:
	if not await cena([
		["tiao", "Um cliente meu dirige pra Colosso. Falou mais do que devia."],
		["tiao", "Hoje sai um caminhão do porto pra obra com os contratos de despejo. Os originais."],
		["faisca", "Se os originais sumirem..."],
		["tiao", "Sexta-feira vira feriado. Só que vai com escolta."],
		["faisca", "Escolta é só um jeito chique de dizer trânsito."]], _chamar("tiao")):
		return false
	Jogo.hud.titulo("COMBOIO", "Missão 5", Estilo.CREME, 2.6)
	if not Jogo.jogador.municao.has("rajada"):
		Jogo.jogador.dar_arma("rajada", 150)
	var nos := [Vector2i(9, 1), Vector2i(9, 3), Vector2i(7, 3), Vector2i(7, 5), Vector2i(4, 5), Vector2i(4, 4), Vector2i(2, 4), Vector2i(2, 2), Vector2i(4, 2)]
	var pts := PackedVector3Array()
	for k in range(1, nos.size()):
		var a := Cidade.p3_uv(nos[k - 1])
		var b := Cidade.p3_uv(nos[k])
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x) * 2.6
		for q in 8:
			pts.append(Cidade.p3(a.lerp(b, (q + 0.5) / 8.0) + n, 0.1))
	var cam := veiculo("caminhao", pts[0] + Vector3(0, 0.3, 0), pts[1])
	cam.de_quem = "colosso"
	cam.trancado = true
	var pc := Piloto.assumir(cam, "rota", Pessoa.FIXOS.capanga, "capanga")
	pc.definir_rota(pts, 11.5)
	pc.lados = [0.0, 4.4]
	for k in 2:
		var v := veiculo("mandacaru", pts[0] + (pts[0] - pts[1]).normalized() * 11.0 * (k + 1) + Vector3(0, 0.3, 0), pts[0], Color(0.12, 0.19, 0.34))
		v.de_quem = "colosso"
		var p := Piloto.assumir(v, "perseguir", Pessoa.FIXOS.capanga, "capanga")
		p.alvo = cam
		p.vel_max = 17.0
		Jogo.hud.icone("m_e%d" % k, v, Color("ffb39f"), "")
	Jogo.hud.icone("m_cam", cam, Estilo.BRASA, "!")
	objetivo("Pare o caminhão antes que ele chegue à obra")
	Jogo.hud.barra = {"nome": "Caminhão", "k": 1.0}
	var bravo := [false]
	if not await ate(func() -> bool:
		if not is_instance_valid(cam):
			falhar("Perdemos o caminhão")
			return false
		Jogo.hud.barra.k = clampf((cam.vida - 380.0) / 620.0, 0.0, 1.0)
		if pc.terminou:
			falhar("O caminhão chegou à obra")
			return false
		if Engine.get_physics_frames() % 60 == 0:
			Jogo.hud.ir_para(cam.global_position)
		if not bravo[0] and cam.vida < 960.0:
			bravo[0] = true
			pc.vel_max = 15.0
			for v: Variant in lixo:
				if is_instance_valid(v) and v is Veiculo and v != cam and v.motorista is Piloto:
					v.motorista.alvo = Jogo.jogador
					v.motorista.vel_max = 27.0
			papo([["radio", "Estão atacando o caminhão! Escolta, resolve isso!"]])
		return cam.vida <= 380.0 or cam.destruido):
		return false
	Jogo.hud.barra = {}
	if not cam.destruido:
		cam.vida = 380.0
		if cam.motorista is Piloto:
			cam.motorista.modo = "parado"
	await espera(1.6)
	if not is_instance_valid(cam):
		return false
	if cam.motorista is Piloto:
		cam.motorista.ejetar(true)
	var pego := [false]
	var pos: Vector3 = cam.global_position + cam.global_basis.z * (cam.d.l * 0.5 + 1.8)
	pos.y = _chao(pos)
	var it := Item.soltar(self, "pasta", 0, pos, 0.0)
	it.ao_pegar = func() -> void: pego[0] = true
	lixo.append(it)
	objetivo("Pegue a pasta com os contratos")
	marco(pos, 1.6)
	if not await ate(func() -> bool: return pego[0]):
		return false
	tirar_marcos()
	for k: String in ["m_e0", "m_e1", "m_cam"]:
		Jogo.hud.tirar_icone(k)
	papo([["radio", "Aqui é Valdir Montenegro. Avisem a polícia. Toda ela."], ["faisca", "Ele ligou pessoalmente? Que honra."]])
	Jogo.policia.definir(3)
	objetivo("Despiste a polícia. Suma da vista ou troque a pintura na oficina")
	if not await ate(func() -> bool: return Jogo.policia.nivel == 0):
		return false
	objetivo("Leve os contratos para Dona Zuleide")
	if not await chegar(Jogo.mundo.locais.boteco, 3.0):
		return false
	return await cena([
		["faisca", "Um caminhão, dois jipes e meia delegacia depois..."],
		["zuleide", "São os contratos! Assinatura falsa, olha. Eu nunca fiz esse Z."],
		["zuleide", "Agora falta ele devolver o que já levou. O homem mora naquela torre."],
		["faisca", "Então amanhã eu subo."]], _chamar("zuleide"))


# ---------------------------------------------------------------- 6. Torre Colosso

func _m6() -> bool:
	if not await cena([
		["zuleide", "O bairro todo já sabe. O Juca não fala de outra coisa."],
		["zuleide", "As escrituras que ele roubou estão no alto da torre. Com ele."],
		["faisca", "Cinco andares de capanga e um chefe no telhado. Já vi esse filme."],
		["zuleide", "E como termina?"],
		["faisca", "Com o povo comendo de graça no seu boteco."]], _chamar("zuleide")):
		return false
	Jogo.hud.titulo("TORRE COLOSSO", "Missão final", Estilo.BRASA, 3.0)
	var j := Jogo.jogador
	if not j.municao.has("lancacoco"):
		j.dar_arma("lancacoco", 8)
	if j.municao.get("rajada", 0) < 120:
		j.dar_arma("rajada", 120)
	j.colete = 100.0
	var L := Jogo.mundo.locais
	var fx: Vector3 = Jogo.mundo.frentes.obra_x
	var fz: Vector3 = Jogo.mundo.frentes.obra
	objetivo("Entre na obra da Colosso")
	if not await chegar(L.obra, 6.0):
		return false
	Jogo.policia.bloqueado = true
	Jogo.policia.limpar(true)
	papo([["valdir", "Tem uma mecânica no meu canteiro. Alguém aí quer bônus de Natal?"]])
	var topo: Vector3 = L.obra_topo
	var alt: float = (topo.y - L.obra_centro.y) / 5.0
	for a in 5:
		for k in ([3, 2, 2, 2, 2][a] as int):
			var p: Vector3 = L.obra_centro + Vector3(0, a * alt + 0.4, 0) + fx * rng.randf_range(-11, 11) + fz * rng.randf_range(-9, 9)
			var g := guarda(p, "pistola" if (a + k) % 3 else "rajada", 17.0)
			g.pontaria = 1.5
	Item.soltar(self, "vida", 60, L.obra_centro + Vector3(0, alt * 2.0 + 0.1, 0), 0.0)
	Item.soltar(self, "colete", 0, L.obra_centro + Vector3(0, alt * 3.0 + 0.1, 0) + fx * 5.0, 0.0)
	var vd := Pedestre.new()
	vd.chave = "valdir"
	vd.aparencia = Pessoa.FIXOS.valdir
	vd.fixo = "livre"
	vd.set_meta("fica", true)
	add_child(vd)
	vd.vida = 1e9
	vd.global_position = topo + Vector3(0, 0.05, 0) - fz * 8.0
	vd.virar_para(topo)
	lixo.append(vd)
	objetivo("Suba pelas rampas até o topo da torre")
	Jogo.hud.icone("m_val", vd, Estilo.BRASA, "V")
	Jogo.hud.ir_para(Vector3.INF)
	if not await ate(func() -> bool: return is_instance_valid(vd) and j.global_position.y > topo.y - 1.0 and j.global_position.distance_to(vd.global_position) < 13.0):
		return false
	for n: Variant in lixo:
		if is_instance_valid(n) and n is Combatente and not n.morto:
			n.queue_free()
	if j.carro:
		j.sair_do_carro()
	if not await cena([
		["valdir", "Moça, isso aqui é propriedade privada."],
		["faisca", "O Largo também era. De todo mundo."],
		["valdir", "Progresso não pede licença. E eu não espero elevador."],
		["faisca", "Elevador? Que elevador?!"]], vd):
		return false
	Jogo.hud.escurecer(1.0, 3.0)
	await espera(0.5)
	if not ativa:
		return false
	vd.queue_free()
	# Valdir desce e foge de carro; a Faisca vai atras no que estiver na porta
	var ini := Cidade.p3(Vector2(Cidade.XL[4] + 30, Cidade.ZL[3] + 2.8), 0.4)
	var fr := (Cidade.p3(Vector2(Cidade.XL[4] + 60, Cidade.ZL[3] + 2.8), 0.4) - ini).normalized()
	Jogo.transito.limpar(ini, 60.0)
	var fuga := veiculo("mandacaru", ini + fr * 24.0, ini + fr * 40.0, Color(0.95, 0.93, 0.86))
	fuga.de_quem = "colosso"
	fuga.trancado = true
	var nos := [Vector2i(5, 3), Vector2i(7, 3), Vector2i(7, 6), Vector2i(1, 6), Vector2i(1, 4), Vector2i(3, 4), Vector2i(3, 2), Vector2i(6, 2), Vector2i(6, 5), Vector2i(9, 5), Vector2i(9, 0)]
	var pts := PackedVector3Array()
	for k in range(1, nos.size()):
		var a := Cidade.p3_uv(nos[k - 1])
		var b := Cidade.p3_uv(nos[k])
		var d := (b - a).normalized()
		for q in 7:
			pts.append(Cidade.p3(a.lerp(b, (q + 0.5) / 7.0) + Vector2(-d.y, d.x) * 2.5, 0.1))
	var pv := Piloto.assumir(fuga, "rota", Pessoa.FIXOS.valdir, "valdir")
	pv.definir_rota(pts, 20.0)
	pv.lados = [0.0, 2.5, 5.0]
	pv.modo = "parado"
	var meu := veiculo("carcara", ini, ini + fr, Color(0.1, 0.62, 0.6))
	meu.de_quem = "faisca"
	j.global_position = meu.porta() - Vector3(0, 0.7, 0)
	j.velocity = Vector3.ZERO
	j.alt_max = j.global_position.y
	await get_tree().physics_frame
	j._entrar(meu)
	Jogo.camera.atras_de(meu.global_rotation.y)
	Jogo.hud.escurecer(0.0, 2.0)
	if not await espera(0.8):
		return false
	pv.modo = "rota"
	Jogo.hud.icone("m_val", fuga, Estilo.BRASA, "V")
	Jogo.hud.barra = {"nome": "Mandacaru do Valdir", "k": 1.0}
	objetivo("Destrua o carro do Valdir. Bata, atire, jogue um coco")
	papo([["valdir", "Sai da minha cola, sua... sua MECÂNICA!"], ["faisca", "Obrigada. São doze anos de profissão."], ["juca", "Dona Baía do Caju, estamos ao vivo com uma perseguição!"]])
	var seg := [0]
	if not await ate(func() -> bool:
		if not is_instance_valid(fuga):
			return true
		if fuga.vida <= 0.0 or fuga.destruido:
			return true
		var d := j.global_position.distance_to(fuga.global_position)
		pv.vel_max = clampf(27.0 - d * 0.07, 15.0, 27.0)
		Jogo.hud.barra.k = fuga.vida / 1000.0
		if d > 340.0 or pv.terminou:
			falhar("Valdir escapou")
			return false
		seg[0] += 1
		if seg[0] % 45 == 0:
			Jogo.hud.ir_para(fuga.global_position)
		if pv.v.na_agua > 0.5:
			return true
		return false):
		return false
	Jogo.hud.barra = {}
	Jogo.hud.ir_para(Vector3.INF)
	objetivo("")
	await espera(3.5)
	if j.morto:
		return false
	Jogo.hud.escurecer(1.0, 1.5)
	await espera(1.2)
	if not ativa:
		return false
	if j.carro:
		j.sair_do_carro(true)
	var z := _chamar("zuleide")
	await get_tree().physics_frame
	z = _chamar("zuleide")
	j.renascer(z.global_position - z.global_basis.z * 1.7 + Vector3(0, 0.05, 0))
	Jogo.clima.hora = 17.2
	await espera(0.4)
	Jogo.hud.escurecer(0.0, 1.5)
	if not await cena([
		["faisca", "Escrituras de volta. Valdir também: saiu do mato direto pra viatura."],
		["zuleide", "Olha essa praça cheia, Faísca. Ninguém vendeu."],
		["zuleide", "Senta. Hoje a marmita é por conta da casa."],
		["faisca", "Marmita quente, dona Zuleide. Do jeito que tem que ser."]], z):
		return false
	Jogo.hud.titulo("SOL & ASFALTO", "O bairro ficou de pé. Obrigada por jogar!", Estilo.SOL, 6.0)
	await espera(5.5)
	return ativa


# ---------------------------------------------------------------- taxi

func taxi() -> void:
	ativa = true
	bico = "taxi"
	_motivo = ""
	vez += 1
	atualizar()
	var carro := Jogo.jogador.carro
	Jogo.hud.titulo("BANDEIRA DOIS", "Corridas de táxi", Estilo.SOL, 2.2)
	taxi_carro = carro
	turno = 0
	while ativa:
		var pj := Jogo.jogador.global_position
		var b := {}
		for _k in 40:
			var c: Dictionary = Jogo.cidade.cantos[rng.randi() % Jogo.cidade.cantos.size()]
			var q := beira(c.uv)
			var d: float = q.p.distance_to(pj)
			if d > 35.0 and d < 150.0:
				b = q
				break
		if b.is_empty():
			b = beira(Vector2.ZERO)
		objetivo("Busque o passageiro")
		var g := Pedestre.new()
		g.fixo = "acena"
		g.set_meta("fica", true)
		add_child(g)
		lixo.append(g)
		g.global_position = b.p
		g.virar_para(b.rua)
		g.boneco.modo = "acena"
		marco(b.rua, 4.0)
		if not await ate(func() -> bool: return Jogo.jogador.global_position.distance_to(b.rua) < 5.0 and absf(carro.vf) < 1.5):
			return
		tirar_marcos()
		if is_instance_valid(g):
			g.fixo = ""
			g.roteiro = [{"p": carro.global_position + (g.global_position - carro.global_position).normalized() * 1.5, "espera": 0.1}]
			g.vel_roteiro = 3.0
		if not await espera(1.5):
			return
		if is_instance_valid(g):
			g.queue_free()
		Som.em("porta", carro.global_position)
		var alvo := {}
		var nome := ""
		for _k in 60:
			var i := rng.randi() % Jogo.lojas.todas.size()
			var l: Loja = Jogo.lojas.todas[i]
			var d: float = l.d.entrada.distance_to(carro.global_position)
			if d > 160.0 and d < 700.0:
				alvo = beira(Cidade.unwarp(Vector2(l.d.entrada.x, l.d.entrada.z)))
				nome = l.d.nome
				break
		if alvo.is_empty():
			alvo = beira(Vector2(300, 100))
			nome = "VILA TORNEIRA"
		var dist: float = alvo.rua.distance_to(carro.global_position)
		cronometro(16.0 + dist / 8.5)
		objetivo("Leve o passageiro: " + nome)
		Jogo.hud.dizer("radio", ["Pé na tábua que eu tô atrasada!", "Pode ir com calma. Mentira, não pode.", "Conhece um atalho? Eu também não."][rng.randi() % 3])
		marco(alvo.rua, 4.5, Estilo.FOLHA)
		if not await ate(func() -> bool: return Jogo.jogador.global_position.distance_to(alvo.rua) < 6.0 and absf(carro.vf) < 1.5):
			return
		tirar_marcos()
		var gorj := int(maxf(0.0, Jogo.hud.cron) * 1.5)
		cronometro(-1.0)
		turno += 1
		Jogo.progresso.entregas += 1
		var pago := 18 + int(dist * 0.13) + gorj
		Jogo.ganhar(pago)
		Jogo.hud.titulo("R$ %d" % pago, "Gorjeta de R$ %d" % gorj, Estilo.FOLHA, 1.8)
		if not await espera(1.4):
			return


# ---------------------------------------------------------------- cajus

func _espalhar_cajus() -> void:
	var L := Jogo.mundo.locais
	var ps: Array[Vector3] = [L.farol_base, L.trapiche, L.obra_topo + Jogo.mundo.frentes.obra_x * 9.0, L.radio + Vector3(2, 0, 3), L.parque + Vector3(0, 0, -9), L.casa + Vector3(0, 0, 4)]
	var r := RandomNumberGenerator.new()
	r.seed = 777
	var esp := get_world_3d().direct_space_state
	var lim := Cidade.limite()
	var tent := 0
	while ps.size() < TOTAL_CAJUS and tent < 900:
		tent += 1
		var uv := Vector2(r.randf_range(lim.position.x, lim.end.x), r.randf_range(lim.position.y, lim.end.y + 34.0))
		var w := Cidade.warp(uv)
		if Jogo.cidade.na_rua(uv):
			continue
		var y := Jogo.cidade.piso(w)
		var h := esp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(w.x, y + 60.0, w.y), Vector3(w.x, y - 3.0, w.y), 1))
		if h.is_empty() or absf(h.position.y - y) > 0.8:
			continue
		var longe := true
		for p in ps:
			if Vector2(p.x, p.z).distance_to(w) < 85.0:
				longe = false
		if longe:
			ps.append(Vector3(w.x, h.position.y, w.y))
	for k in ps.size():
		if k in Jogo.progresso.cajus or float(k) in Jogo.progresso.cajus:
			continue
		var p := ps[k]
		p.y = _chao(p + Vector3(0, 0.8, 0)) + 0.1
		var i := Item.soltar(self, "caju", 0, p, 0.0)
		cajus.append(i)
		i.ao_pegar = func() -> void:
			Jogo.progresso.cajus.append(k)
			var n: int = Jogo.progresso.cajus.size()
			Jogo.ganhar(100)
			Jogo.hud.titulo("CAJU DOURADO", "%d de %d" % [n, TOTAL_CAJUS], Color("ffb52e"), 2.6)
			if n == TOTAL_CAJUS:
				Jogo.ganhar(5000)
				Jogo.postar_evento("cajus", {})
