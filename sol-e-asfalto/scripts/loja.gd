class_name Loja
extends Node3D
## Uma loja que "pensa": tem caixa, cofre, horario, clientes e memoria do que voce fez.

## abre, fecha, renda por hora (R$), ticket medio, teto do caixa antes da sangria pro cofre
const RAMO := {
	"mercado": [6, 23, 46.0, [8, 45], 420.0], "conveniencia": [0, 24, 38.0, [8, 40], 380.0], "farmacia": [7, 23, 52.0, [15, 70], 480.0],
	"padaria": [5, 20, 40.0, [6, 28], 300.0], "roupas": [9, 21, 60.0, [35, 140], 650.0], "eletronicos": [9, 20, 95.0, [80, 320], 1100.0],
	"joias": [10, 19, 170.0, [200, 700], 2400.0], "loterica": [8, 19, 110.0, [10, 60], 1300.0], "armas": [9, 20, 70.0, [40, 220], 800.0], "penhor": [9, 21, 85.0, [40, 260], 1000.0],
}
const LOOKS := {
	"Macacão da oficina": {"p": 0, "d": {}},
	"Camisa do Caju F.C.": {"p": 90, "d": {"camisa": Color(0.95, 0.4, 0.12), "manga": 0.5, "calca": Color(0.95, 0.95, 0.92), "bermuda": true, "cintura": Color(0.12, 0.45, 0.3), "sapato": Color(0.15, 0.15, 0.18)}},
	"Verão na orla": {"p": 120, "d": {"camisa": Color(0.1, 0.6, 0.62), "manga": 0.0, "calca": Color(0.98, 0.8, 0.3), "bermuda": true, "cintura": Color(0.95, 0.4, 0.45), "sapato": Color(0.95, 0.9, 0.8)}},
	"Jaqueta de estrada": {"p": 260, "d": {"camisa": Color(0.16, 0.13, 0.14), "manga": 1.0, "calca": Color(0.2, 0.27, 0.4), "cintura": Color(0.35, 0.2, 0.12), "sapato": Color(0.1, 0.09, 0.09)}},
	"Noite de gala": {"p": 480, "d": {"camisa": Color(0.7, 0.1, 0.2), "manga": 0.0, "calca": Color(0.7, 0.1, 0.2), "saia": true, "cintura": Color(0.95, 0.78, 0.3), "sapato": Color(0.95, 0.78, 0.3)}},
}

var d: Dictionary
var id := 0
var caixa := 0.0
var cofre := 0.0
var roubos := 0              # quantas vezes ja foi assaltada pelo jogador
var fama := 0.0              # cliente fiel (gasto total)
var fechada_ate := -1.0      # relogio absoluto (horas) em que reabre depois de um crime
var atendente: Pedestre
var vigia: Combatente
var clientes: Array[Pedestre] = []
var porta := StaticBody3D.new()
var porta_k := 0.0           # 0 aberta, 1 fechada
var rng := RandomNumberGenerator.new()
var t_cliente := 3.0
var ativo := false
# assalto
var susto := 0.0             # tempo que o atendente esta na mira
var rendido := false
var levado := 0
var t_alarme := 0.0
var alarme := false
var t_solta := 0.0
var coragem := 0.0
var _acum := 0.0
var _hora := -1.0
var luz := OmniLight3D.new()
var arrombando := 0.0


func _ready() -> void:
	rng.seed = 99 + id * 17
	var r: Array = RAMO[d.tipo]
	caixa = r[4] * rng.randf_range(0.25, 0.8)
	cofre = r[4] * rng.randf_range(0.5, 1.8)
	var m := Malha.new()
	m.extra = Vector2(0.3, 0)
	var w: float = d.w - 0.9
	var n := 14
	for k in n:
		var y: float = d.alt * k / n
		m.caixa(Vector3(0, y, 0), Vector3(w, d.alt / n - 0.03, 0.1), Color(0.62, 0.63, 0.62))
		m.caixa(Vector3(0, y + d.alt / n - 0.04, 0), Vector3(w, 0.04, 0.07), Color(0.4, 0.41, 0.41))
	var mi := MeshInstance3D.new()
	mi.mesh = m.malha()
	mi.material_override = Jogo.mundo.mat_solido
	porta.add_child(mi)
	var b := BoxShape3D.new()
	b.size = Vector3(w, d.alt, 0.25)
	var c := CollisionShape3D.new()
	c.shape = b
	c.position.y = d.alt * 0.5
	porta.add_child(c)
	porta.collision_layer = 1
	add_child(porta)
	_por_porta(0.0)
	luz.light_color = Color(1.0, 0.93, 0.8)
	luz.light_energy = 2.4
	luz.omni_range = 11.0
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 45.0
	luz.distance_fade_length = 10.0
	luz.omni_attenuation = 0.8
	luz.light_specular = 0.2
	luz.visible = false
	add_child(luz)
	luz.global_position = d.centro + Vector3(0, 1.9, 0)



func _por_porta(k: float) -> void:
	porta_k = k
	var t: Transform3D = d.t
	porta.global_transform = t * Transform3D(Basis.IDENTITY.scaled(Vector3(1, maxf(k, 0.02), 1)), Vector3(0, d.alt * (1.0 - k), d.zf - 0.15))
	(porta.get_child(1) as CollisionShape3D).disabled = k < 0.5


func nome() -> String:
	return d.nome


## Relogio que nao zera a meia-noite.
static func agora() -> float:
	return Jogo.progresso.get("dias", 0) * 24.0 + Jogo.clima.hora


func aberta() -> bool:
	if agora() < fechada_ate:
		return false
	var r: Array = RAMO[d.tipo]
	return Jogo.clima.hora >= r[0] and Jogo.clima.hora < r[1]


## Movimento da loja agora (0..1.6): pico no almoco e no fim da tarde, menos na chuva e com medo de assalto.
func movimento() -> float:
	if not aberta():
		return 0.0
	var h := Jogo.clima.hora
	var m := 0.45 + 0.6 * exp(-pow(h - 12.5, 2.0) / 5.0) + 0.75 * exp(-pow(h - 18.0, 2.0) / 6.0)
	m *= 1.0 - 0.45 * Jogo.clima.chuva
	m *= {"C": 1.15, "O": 1.2, "M": 0.75, "R": 0.9, "I": 0.8}.get(d.bairro, 1.0)
	return m / (1.0 + roubos * 0.22)


func situacao() -> String:
	if agora() < fechada_ate:
		return "Fechada após ocorrência"
	if not aberta():
		return "Fechada (abre às %dh)" % RAMO[d.tipo][0]
	var m := movimento()
	return "Aberta, " + ("lotada" if m > 1.0 else ("bom movimento" if m > 0.65 else "vazia"))


## O que da para supor olhando de fora: faixa de valores, nao o numero exato.
func estimativa() -> String:
	if not aberta():
		return "quase nada (fechada)"
	return _faixa(caixa)


func estimativa_cofre() -> String:
	return _faixa(cofre)


func _faixa(v: float) -> String:
	var p := 50.0 if v < 300.0 else (100.0 if v < 1000.0 else 250.0)
	var a := floorf(v / p) * p
	return "R$ %d a %d" % [int(a), int(a + p)]


func risco() -> String:
	if agora() < fechada_ate:
		return "Perícia no local, volta amanhã"
	if roubos >= 2:
		return "Risco alto: vigia armado e alarme rápido"
	if roubos == 1:
		return "Risco médio: já desconfiam de você"
	return "Risco baixo: ninguém te conhece aqui"


func _physics_process(dt: float) -> void:
	_economia()
	var alvo := 0.0 if aberta() or (rendido and atendente) else 1.0
	var p := Jogo.jogador.global_position if Jogo.jogador else Vector3.INF
	# nao fecha com o jogador la dentro
	if alvo > 0.0 and dentro(p):
		alvo = porta_k if porta_k > 0.0 and porta_k < 0.4 else 0.0
	if porta_k != alvo:
		_por_porta(move_toward(porta_k, alvo, dt * 0.6))
	luz.visible = porta_k < 0.5 and p.distance_to(d.centro) < 45.0
	var perto := p.distance_to(d.centro) < 85.0
	if perto and not ativo:
		ativo = true
		_povoar()
	elif not perto and ativo:
		ativo = false
		_esvaziar()
	if not ativo:
		return
	if aberta() and (atendente == null or not is_instance_valid(atendente)) and p.distance_to(d.centro) > 30.0:
		_povoar()
	if not aberta() and p.distance_to(d.centro) > 26.0 and is_instance_valid(atendente) and not rendido:
		_esvaziar()
	_clientela(dt)
	_assalto(dt, p)


func dentro(p: Vector3) -> bool:
	var l: Vector3 = (d.t as Transform3D).affine_inverse() * p
	return absf(l.x) < d.w * 0.5 and l.z < d.zf + 0.4 and l.z > d.zf - 10.0 and absf(l.y) < 3.5


func _economia() -> void:
	var h := agora()
	if _hora < 0.0:
		_hora = h
	var dh := h - _hora
	if dh < 0.05:
		return
	_hora = h
	var r: Array = RAMO[d.tipo]
	if aberta():
		# de longe a venda e estimada; de perto quem paga sao os clientes de verdade
		caixa += r[2] * movimento() * dh * rng.randf_range(0.6, 1.4) * (0.45 if ativo else 1.0)
	var teto: float = r[4] / (1.0 + roubos * 0.35)   # loja assaltada guarda menos no caixa
	if caixa > teto:
		var s := caixa * 0.6
		caixa -= s
		cofre += s
	if not aberta() and caixa > r[4] * 0.12 and fechada_ate < h:
		cofre += caixa - r[4] * 0.1
		caixa = r[4] * 0.1
	cofre = minf(cofre, r[4] * 3.5)
	roubos_esfria(dh)


func roubos_esfria(dh: float) -> void:
	_acum += dh
	if _acum > 72.0 and roubos > 0:   # tres dias de jogo sem crime: a loja relaxa um pouco
		_acum = 0.0
		roubos -= 1


func _povoar() -> void:
	if not aberta():
		return
	_esvaziar()
	atendente = Pedestre.new()
	atendente.set_meta("fica", true)
	atendente.set_meta("atendente", true)
	atendente.fixo = "livre"
	var ap := Pessoa.sortear(rng)
	ap["avental"] = d.tema.lightened(0.25)
	atendente.aparencia = ap
	Jogo.principal.add_child(atendente)
	atendente.global_position = d.atende
	atendente.rotation.y = d.t.basis.get_euler().y + PI
	coragem = rng.randf()
	susto = 0.0
	rendido = false
	alarme = false
	levado = 0
	if roubos > 0 and d.tipo != "mercado" or roubos > 1:
		vigia = Combatente.new()
		vigia.lado = "colosso"
		vigia.aparencia = Pessoa.FIXOS.policial.duplicate()
		vigia.aparencia["camisa"] = Color(0.3, 0.3, 0.32)
		vigia.aparencia["colete"] = Color(0.15, 0.15, 0.16)
		vigia.guarda = d.entrada
		vigia.visao = 0.0
		vigia.set_meta("vigia", true)
		Jogo.principal.add_child(vigia)
		vigia.global_position = d.entrada - d.t.basis.z * 2.2
		vigia.rotation.y = d.t.basis.get_euler().y + PI


func _esvaziar() -> void:
	for c: Variant in clientes + [atendente, vigia]:
		if is_instance_valid(c):
			c.queue_free()
	clientes.clear()
	atendente = null
	vigia = null


func _clientela(dt: float) -> void:
	clientes = clientes.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.roteiro.is_empty() and not c.morto)
	t_cliente -= dt * movimento()
	if t_cliente > 0.0 or alarme or rendido or not aberta() or clientes.size() >= 3 or not is_instance_valid(atendente):
		return
	t_cliente = rng.randf_range(5.0, 11.0)
	var c := Pedestre.new()
	var praia: bool = d.bairro == "O" and rng.randf() < 0.4
	c.aparencia = Pessoa.sortear(rng, praia)
	Jogo.principal.add_child(c)
	c.global_position = d.entrada + d.t.basis.x * rng.randf_range(-1.0, 1.0) + d.t.basis.z * 1.5
	c.solto_ = true
	c.destino_solto = d.entrada
	var gasto := rng.randi_range(RAMO[d.tipo][3][0], RAMO[d.tipo][3][1])
	var est: Vector3 = d.estantes[rng.randi() % d.estantes.size()]
	c.roteiro = [
		{"p": d.corredor, "espera": 0.1},
		{"p": est, "espera": rng.randf_range(2.0, 5.0), "olha": est - d.t.basis.x, "modo": ["livre", "celular"][rng.randi() % 2]},
		{"p": d.corredor, "espera": 0.05},
		{"p": d.balcao, "espera": 2.2, "olha": d.atende, "modo": "fala", "faz": func() -> void: _venda(gasto, c)},
		{"p": d.corredor, "espera": 0.05},
		{"p": d.entrada, "espera": 0.05},
	]
	clientes.append(c)


func _venda(v: int, c: Variant) -> void:
	caixa += v
	if is_instance_valid(c) and c.is_inside_tree():
		Som.em("moeda", d.balcao, -14.0)
		if rng.randf() < 0.25 and is_instance_valid(atendente):
			atendente.falar(["Volte sempre!", "Deu R$ %d." % v, "Mais alguma coisa?", "Obrigado, viu?"][rng.randi() % 4])


# ------------------------------------------------------------------ assalto

func _assalto(dt: float, _p: Vector3) -> void:
	var j := Jogo.jogador
	if j == null or not is_instance_valid(atendente):
		return
	if atendente.morto or atendente.fuga > 0.0:
		if not alarme and (atendente.morto or rendido):
			_disparar_alarme()
		return
	var a: Vector3 = atendente.global_position - j.global_position
	var na_mira: bool = j.mirando and j.carro == null and j.arma != "punho" and a.length() < 9.0 and dentro(j.global_position)
	if na_mira:
		var f := -Jogo.camera.global_basis.z
		na_mira = f.angle_to(atendente.global_position + Vector3(0, 1.1, 0) - Jogo.camera.global_position) < 0.4
	if na_mira:
		t_solta = 0.0
		susto += dt
		if not rendido and susto > 0.45:
			_render()
	elif rendido:
		t_solta += dt
		if t_solta > 2.5 and not alarme:
			atendente.falar("Agora! O alarme!")
			_disparar_alarme()
	if rendido:
		atendente.virar_para(j.global_position, 0.15)
		if not alarme:
			t_alarme -= dt
			if t_alarme <= 0.0:
				_disparar_alarme()
		if na_mira and caixa >= 1.0:
			# passa o dinheiro aos poucos: ficar mais tempo rende mais e arrisca mais
			_acum_d += dt * (55.0 + caixa * 0.16)
			if _acum_d >= 12.0:
				var q := minf(floorf(_acum_d), caixa)
				_acum_d = 0.0
				caixa -= q
				levado += int(q)
				Jogo.ganhar(int(q))
			if caixa < 1.0:
				caixa = 0.0
				Jogo.avisar("CAIXA LIMPO", "Levou R$ %d. O cofre ainda tem mais." % levado)
	if is_instance_valid(vigia) and (rendido or alarme):
		vigia.visao = 40.0
		vigia.alerta = true


var _acum_d := 0.0


func _render() -> void:
	rendido = true
	t_alarme = maxf(3.0, rng.randf_range(9.0, 15.0) - roubos * 2.5)
	if coragem > 0.84 - roubos * 0.05:
		atendente.falar("Aqui não, violão!")
		atendente.fixo = ""
		atendente.bravo = Jogo.jogador
		_disparar_alarme()
		return
	atendente.boneco.modo = "rende"
	atendente.falar("Você de novo?!" if roubos > 0 else ["Calma! Leva tudo!", "Tá bom, tá bom!", "Não atira, moça!"][rng.randi() % 3], 3.0)
	for c in clientes:
		if is_instance_valid(c):
			c.fugir_de(Jogo.jogador.global_position)
	Jogo.dizer_dica("Continue mirando para encher a sacola. Quanto mais tempo, mais dinheiro e mais risco.")


func _disparar_alarme() -> void:
	if alarme:
		return
	alarme = true
	Som.em("alerta", d.centro, 6.0, 0.9, 30.0)
	Jogo.policia.crime(1.7 + roubos * 0.5, Jogo.jogador.global_position, true)
	roubos += 1
	_acum = 0.0
	fama = maxf(0.0, fama - 200.0)
	fechada_ate = agora() + 7.0 + roubos * 2.0
	Jogo.postar_evento("assalto", {"loja": nome(), "valor": levado})
	for _k in 3:
		get_tree().create_timer(0.8 + _k * 0.8).timeout.connect(func() -> void: Som.em("alerta", d.centro, 6.0, 0.9, 30.0))


## Texto da acao disponivel para o jogador perto do balcao ou do cofre.
func acao(p: Vector3) -> String:
	if not dentro(p):
		return ""
	if p.distance_to(d.cofre) < 1.3 and cofre > 5.0:
		return "Segure E: arrombar cofre"
	if p.distance_to(d.balcao) < 1.7:
		if not is_instance_valid(atendente) or atendente.morto or atendente.fuga > 0.0 or atendente.fixo == "":
			return "Limpar o caixa" if caixa >= 1.0 else ""
		if not rendido:
			return "Comprar"
	return ""


func usar(p: Vector3) -> void:
	var a := acao(p)
	if a == "Comprar":
		if Jogo.policia.nivel > 0:
			atendente.falar("Com a polícia atrás de você? Some daqui!")
			return
		atendente.falar("Fala, freguesa! O de sempre?" if fama > 250.0 else ("...o que você quer?" if roubos > 0 else ["Opa, pode escolher!", "Bem-vinda!", "Boa! Vai levar o quê?"][rng.randi() % 3]))
		Jogo.hud.abrir_loja(self)
	elif a == "Limpar o caixa":
		var q := int(caixa)
		caixa = 0.0
		levado += q
		Jogo.ganhar(q)
		_disparar_alarme()


## Chamado todo quadro enquanto E esta pressionado perto do cofre. Devolve 0..1.
func arrombar(dt: float) -> float:
	var t := 3.2 if Jogo.progresso.get("pe_de_cabra", false) else 7.0
	if arrombando == 0.0:
		get_tree().create_timer(2.0).timeout.connect(_disparar_alarme)
	arrombando += dt / t
	if int(arrombando * t * 3.0) != int((arrombando - dt / t) * t * 3.0):
		Som.em("lata", d.cofre, -8.0, randf_range(0.6, 0.9))
	if arrombando >= 1.0:
		arrombando = 0.0
		var q := int(cofre)
		cofre = 0.0
		levado += q
		Jogo.ganhar(q)
		Jogo.avisar("COFRE ABERTO", "+ R$ %d" % q)
		Jogo.policia.crime(1.8, d.cofre, true)
		return 0.0
	return arrombando


# ------------------------------------------------------------------ vendas ao jogador

func desconto() -> float:
	return (0.85 if fama > 600.0 else (0.93 if fama > 250.0 else 1.0)) * (1.0 + 0.25 * mini(roubos, 3))


func produtos() -> Array:
	var j := Jogo.jogador
	var r := []
	var P := func(n: String, info: String, preco: int, f: Callable, ok := true) -> void:
		r.append({"nome": n, "info": info, "preco": maxi(0, int(preco * desconto())), "faz": f, "ok": ok})
	var cura := func(q: float) -> Callable: return func() -> void: j.vida = minf(100.0, j.vida + q)
	match d.tipo:
		"mercado", "conveniencia":
			P.call("Água de coco", "Recupera 35 de vida", 12, cura.call(35.0), j.vida < 100.0)
			P.call("Marmita caprichada", "Vida cheia", 30, cura.call(100.0), j.vida < 100.0)
			P.call("Energético Turbina", "Fôlego sem fim por 90 s", 18, func() -> void: j.set_meta("turbo", 90.0))
			P.call("Ração de cachorro", "Todo caramelo vira seu amigo", 10, func() -> void: Jogo.progresso.racao = Jogo.progresso.get("racao", 0) + 3)
		"padaria":
			P.call("Pão de queijo", "Recupera 20 de vida", 6, cura.call(20.0), j.vida < 100.0)
			P.call("Café coado", "Fôlego sem fim por 45 s", 4, func() -> void: j.set_meta("turbo", 45.0))
		"farmacia":
			P.call("Curativo", "Recupera 50 de vida", 20, cura.call(50.0), j.vida < 100.0)
			P.call("Kit completo", "Vida cheia e já entra em ação", 45, cura.call(100.0), j.vida < 100.0)
		"armas":
			P.call("Chave de roda", "Corpo a corpo. Derruba na hora", 60, func() -> void: j.dar_arma("chave", 0), not j.municao.has("chave"))
			for a: String in ["pistola", "rajada", "lancacoco"]:
				var x: Dictionary = Armas.D[a]
				var tem: bool = j.municao.has(a)
				P.call(x.nome if not tem else "Munição: " + x.nome, "%d tiros" % x.lote, x.preco if not tem else x.preco / 4, func() -> void: j.dar_arma(a, x.lote))
			P.call("Colete", "Absorve 70% do dano", 220, func() -> void: j.colete = 100.0, j.colete < 100.0)
		"roupas":
			for n: String in LOOKS:
				P.call(n, "Trocar de visual", LOOKS[n].p, func() -> void: Jogo.vestir(n), Jogo.progresso.get("look", "Macacão da oficina") != n)
		"eletronicos":
			P.call("Rádio da polícia", "Mostra viaturas no mapa", 380, func() -> void: Jogo.progresso.radio_pm = true, not Jogo.progresso.get("radio_pm", false))
			P.call("Farejador de caju", "Mostra cajus dourados no mapa", 450, func() -> void: Jogo.progresso.farejador = true, not Jogo.progresso.get("farejador", false))
		"joias":
			P.call("Corrente da sorte", "+25% em todo dinheiro que ganhar", 1500, func() -> void: Jogo.progresso.sorte = true, not Jogo.progresso.get("sorte", false))
			P.call("Relógio de bolso", "Avança 6 horas", 90, func() -> void: Jogo.clima.pular(6.0))
		"loterica":
			P.call("Raspadinha", "Pode dar bom", 20, func() -> void:
				var s := randf()
				var g := 500 if s < 0.02 else (120 if s < 0.1 else (40 if s < 0.3 else 0))
				if g > 0:
					Jogo.ganhar(g)
				Jogo.hud.recado("Raspou e ganhou R$ %d!" % g if g > 0 else "Não foi dessa vez."))
		"penhor":
			P.call("Pé de cabra", "Arromba cofre na metade do tempo", 300, func() -> void: Jogo.progresso.pe_de_cabra = true, not Jogo.progresso.get("pe_de_cabra", false))
			P.call("Pistola usada", "Com 12 tiros", 120, func() -> void: j.dar_arma("pistola", 12))
	return r


func comprar(i: int) -> bool:
	var p: Dictionary = produtos()[i]
	if not p.ok or Jogo.dinheiro < p.preco:
		Som.tocar("vazio")
		return false
	Jogo.ganhar(-p.preco)
	Som.tocar("moeda", -4.0)
	caixa += p.preco       # seu dinheiro cai no caixa da loja
	fama += p.preco
	(p.faz as Callable).call()
	return true
