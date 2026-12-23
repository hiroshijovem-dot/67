class_name VidaUrbana
extends Node3D
## O que faz a cidade parecer viva: rodas de bar, futebol, praia, musica, cachorros,
## gaivotas, e acontecimentos sorteados que rolam com ou sem voce.

var rng := RandomNumberGenerator.new()
var cenas: Array[Dictionary] = []
var t := 0.0
var t_evento := 25.0
var evento := {}
var bola: RigidBody3D
var time_a: Array[Humano] = []
var caes: Array[Cachorro] = []
var aves := MultiMesh.new()
var som_roda: AudioStreamPlayer3D
var filmagens := 0.0


func montar() -> void:
	rng.seed = 1234
	var L := Jogo.mundo.locais
	var bt: Vector3 = L.boteco
	var fr: Vector3 = Jogo.mundo.frentes.boteco
	var ld := fr.cross(Vector3.UP)
	# cada cena: centro, horario, funcao que cria as pessoas
	cenas = [
		{"p": bt, "h": [10, 26], "faz": func() -> Array:
			var r := []
			for i in 6:
				var c: Vector3 = bt + fr * (1.7 + (i % 2) * 3.6) + ld * (1.9 - (i / 2) * 4.2) * -1.0
				var a := i * 1.7
				r.append(_gente(c + Vector3(sin(a) * 0.85, 0, cos(a) * 0.85), c, "mesa"))
			return r},
		{"p": L.parque, "h": [6, 20], "faz": func() -> Array:
			var r := []
			for i in 4:
				var a := i * TAU / 4.0
				var c: Vector3 = L.parque + Vector3(cos(a) * 2.0, 0, sin(a) * 2.0)
				r.append(_gente(c, L.parque, "fala" if i % 2 == 0 else "livre"))
			return r},
		{"p": Jogo.mundo.locais.casa + fr * 14.0, "h": [18, 27], "musica": true, "faz": _roda_de_som},
		{"p": Vector3(L.campinho), "h": [8, 22], "faz": _futebol},
		{"p": Vector3(L.obra), "h": [7, 18], "faz": func() -> Array:
			var r := []
			var fx: Vector3 = Jogo.mundo.frentes.obra_x
			for i in 4:
				var c: Vector3 = L.obra + fx * (-12.0 + i * 8.0) - Jogo.mundo.frentes.obra * 6.0
				var g := _gente(c, c + fx, ["fala", "livre", "conserta", "livre"][i], Pessoa.FIXOS.capanga)
				r.append(g)
			return r},
		{"p": Vector3(L.trapiche), "h": [5, 21], "faz": func() -> Array:
			var r := []
			for i in 3:
				r.append(_gente(L.trapiche + Vector3(-1.6 + i * 1.6, 0.05, 1.5), L.trapiche + Vector3(0, 0, 30), "celular" if i == 1 else "livre"))
			return r},
	]
	# turma da praia em varios pontos
	for k in 6:
		var u := -360.0 + k * 140.0
		var p2 := Vector2(u, Cidade.limite().end.y + 26.0)
		var w := Cidade.warp(p2)
		var c := Vector3(w.x, Cidade.terreno(p2), w.y)
		cenas.append({"p": c, "h": [8, 18.5], "praia": true, "faz": _praia.bind(c, k)})
	# ambulantes nas banquinhas
	var bancas := []
	for cel: Vector2i in Jogo.mundo.quebraveis:
		for o: Dictionary in Jogo.mundo.quebraveis[cel]:
			if o.tipo == "banca":
				bancas.append(o)
	for o: Dictionary in bancas:
		cenas.append({"p": o.p, "h": [7, 21], "raio": 70.0, "faz": func() -> Array:
			if not o.vivo:
				return []
			var tr: Transform3D = o.t
			var r := [_gente(tr * Vector3(0, 0, -0.95), tr * Vector3(0, 0, 4), "fala" if rng.randf() < 0.5 else "livre")]
			if rng.randf() < 0.6:
				r.append(_gente(tr * Vector3(0.4, 0, 1.7), tr.origin, "livre"))
			return r})
	_criar_aves()


func _gente(p: Vector3, olha: Vector3, modo: String, ap := {}, praia := false) -> Pedestre:
	var g := Pedestre.new()
	g.aparencia = ap if not ap.is_empty() else Pessoa.sortear(rng, praia)
	g.fixo = modo
	g.set_meta("fica", true)
	add_child(g)
	g.global_position = p
	g.virar_para(olha)
	g.boneco.modo = modo
	return g


func _praia(c: Vector3, k: int) -> Array:
	var r := []
	for i in 4:
		var q := c + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-7, 5))
		q.y = Jogo.cidade.piso(Vector2(q.x, q.z))
		var m: String = ["deitado", "danca", "deitado", "fala", "livre"][(i + k) % 5]
		var g := _gente(q, c + Vector3(0, 0, 40), m, {}, true)
		if m == "deitado":
			g.boneco.rotation.x = PI * 0.5
			g.boneco.position.y = 0.17
		r.append(g)
	return r


func _roda_de_som() -> Array:
	var c: Vector3 = Jogo.mundo.locais.casa + Jogo.mundo.frentes.boteco * 14.0
	var r := []
	for i in 3:
		r.append(_gente(c + Vector3(-1.3 + i * 1.3, 0, -1.2), c + Vector3(0, 0, 6), "toca"))
	for i in 6:
		var a := -0.3 + i * 0.75
		r.append(_gente(c + Vector3(cos(a) * 3.4, 0, sin(a) * 2.8 + 0.8), c, "danca" if i % 3 != 2 else "filma"))
	if som_roda == null:
		som_roda = Som.fonte("radio_onda", self, 7.0)
	som_roda.global_position = c + Vector3(0, 1, 0)
	som_roda.play()
	return r


# ---------------------------------------------------------------- futebol

func _futebol() -> Array:
	time_a.clear()
	var c: Vector3 = Jogo.mundo.locais.campinho
	for i in 8:
		var verm := i % 2 == 0
		var ap := Pessoa.sortear(rng)
		ap["camisa"] = Color(0.95, 0.45, 0.12) if verm else Color(0.12, 0.45, 0.65)
		ap["manga"] = 0.5
		ap["calca"] = Color(0.95, 0.94, 0.9)
		ap["bermuda"] = true
		ap.erase("saia")
		var g := _gente(c + Vector3(rng.randf_range(-16, 16), 0, rng.randf_range(-10, 10)), c, "livre", ap)
		time_a.append(g)
	bola = RigidBody3D.new()
	bola.mass = 0.8
	bola.collision_layer = 0
	bola.collision_mask = 1
	bola.linear_damp = 0.55
	bola.angular_damp = 0.8
	var cs := CollisionShape3D.new()
	var sf := SphereShape3D.new()
	sf.radius = 0.16
	cs.shape = sf
	bola.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.55
	bola.physics_material_override = pm
	var m := Malha.new()
	m.bola(Vector3.ZERO, Vector3.ONE * 0.16, 12, 8, Color(0.97, 0.96, 0.92), 0.0, Color(0.25, 0.25, 0.28))
	var mi := MeshInstance3D.new()
	mi.mesh = m.malha()
	mi.material_override = Jogo.mundo.mat_solido
	bola.add_child(mi)
	add_child(bola)
	bola.global_position = c + Vector3(0, 1.0, 0)
	return time_a.duplicate()


func _jogar(dt: float) -> void:
	if bola == null or not is_instance_valid(bola):
		return
	var c: Vector3 = Jogo.mundo.locais.campinho
	var t0 := Transform3D(Basis(Vector3.UP, Construtor.giro_x(Cidade.unwarp(Vector2(c.x, c.z)))), c)
	var lb := t0.affine_inverse() * bola.global_position
	# gol ou lateral
	if absf(lb.x) > 27.3 or absf(lb.z) > 19.0:
		if absf(lb.x) > 27.3 and absf(lb.z) < 3.2:
			Som.em("grito", bola.global_position, 0.0, 0.8, 26.0)
			for g in time_a:
				if is_instance_valid(g) and not g.morto and (time_a.find(g) % 2 == 0) == (lb.x > 0.0):
					g.falar("GOOOL!")
					g.boneco.modo = "danca"
		bola.global_position = c + Vector3(rng.randf_range(-3, 3), 0.8, rng.randf_range(-3, 3))
		bola.linear_velocity = Vector3.ZERO
	var melhor := [null, null]
	for i in time_a.size():
		var g: Variant = time_a[i]
		if not is_instance_valid(g) or g.morto or g.fixo == "":
			continue
		var k := i % 2
		if melhor[k] == null or g.global_position.distance_to(bola.global_position) < melhor[k].global_position.distance_to(bola.global_position):
			melhor[k] = g
	for i in time_a.size():
		var g: Variant = time_a[i]
		if not is_instance_valid(g) or g.morto or g.fixo == "" or g.estado != Humano.DE_PE:
			continue
		var k := i % 2
		var alvo: Vector3
		var v := 3.4
		if g == melhor[k]:
			alvo = bola.global_position
			v = 5.6
		else:
			var casa := Vector3((-1.0 if k == 0 else 1.0) * (6.0 + (i / 2) * 5.0) + lb.x * 0.45, 0, (-9.0 + (i / 2) * 6.0) + lb.z * 0.3)
			alvo = t0 * casa
		var d: Vector3 = alvo - g.global_position
		d.y = 0.0
		if d.length() > 0.7:
			g.boneco.modo = "livre"
			g.boneco.vel = v
			g.virar_para(alvo, 0.2)
			g.global_position += d.normalized() * v * dt
		else:
			g.boneco.vel = 0.0
		if bola.global_position.distance_to(g.global_position + Vector3(0, 0.2, 0)) < 0.85 and bola.linear_velocity.length() < 9.0:
			var gol := t0 * Vector3(28.0 if k == 0 else -28.0, 0, rng.randf_range(-2.5, 2.5))
			var dir: Vector3 = (gol - bola.global_position).normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
			bola.linear_velocity = dir * rng.randf_range(6.0, 14.0) + Vector3(0, rng.randf_range(0.5, 4.0), 0)
			Som.em("soco", bola.global_position, -9.0, 1.6)
	# o jogador tambem chuta
	var j := Jogo.jogador
	if j and not j.carro and bola.global_position.distance_to(j.global_position + Vector3(0, 0.2, 0)) < 0.8 and j.velocity.length() > 0.8:
		bola.linear_velocity = -j.global_basis.z * (4.0 + j.velocity.length() * 1.7) + Vector3(0, 2.5, 0)
		Som.em("soco", bola.global_position, -6.0, 1.6)


# ---------------------------------------------------------------- aves

func _criar_aves() -> void:
	var m := Malha.new()
	var br := Color(0.95, 0.95, 0.93)
	m.bola(Vector3.ZERO, Vector3(0.09, 0.08, 0.26), 7, 5, br)
	m.extra = Vector2(0, 0)
	for s: float in [-1.0, 1.0]:
		m.quad(Vector3(0, 0.03, 0.1), Vector3(s * 0.4, 0.12, 0.08), Vector3(s * 0.4, 0.12, -0.08), Vector3(0, 0.03, -0.12), br)
		m.quad(Vector3(0, 0.03, -0.12), Vector3(s * 0.4, 0.12, -0.08), Vector3(s * 0.4, 0.12, 0.08), Vector3(0, 0.03, 0.1), br)
		m.tri(Vector3(s * 0.4, 0.12, 0.08), Vector3(s * 0.8, 0.02, 0.14), Vector3(s * 0.4, 0.12, -0.08), Color(0.35, 0.36, 0.38))
		m.tri(Vector3(s * 0.4, 0.12, -0.08), Vector3(s * 0.8, 0.02, 0.14), Vector3(s * 0.4, 0.12, 0.08), Color(0.35, 0.36, 0.38))
	aves.transform_format = MultiMesh.TRANSFORM_3D
	aves.mesh = m.malha()
	aves.instance_count = 26
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = aves
	mi.material_override = Jogo.mundo.mat_solido
	mi.custom_aabb = AABB(Vector3(-900, -10, -900), Vector3(1800, 120, 1800))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _voar() -> void:
	var tt := Jogo.clima.relogio
	for i in aves.instance_count:
		var g := i / 7
		var cx := -330.0 + g * 210.0
		var c := Jogo.cidade.p3(Vector2(cx, 275.0))
		var a := tt * (0.22 + 0.03 * (i % 5)) + i * 0.9
		var r := 16.0 + (i % 7) * 4.0
		var p := c + Vector3(cos(a) * r * 1.6, 11.0 + (i % 6) * 2.4 + sin(tt * 0.6 + i) * 2.0, sin(a) * r)
		var fr := Vector3(-sin(a) * 1.6, 0.05, cos(a)).normalized()
		var bate := sin(tt * 9.0 + i * 2.0) * (0.45 if sin(tt * 0.5 + i) > 0.0 else 0.1)
		var b := Basis.looking_at(fr, Vector3.UP).rotated(fr, -0.35)
		aves.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(1.0 - absf(bate) * 0.3, 1.0 + bate * 4.0, 1.0)), p))


# ---------------------------------------------------------------- ciclo

func _physics_process(dt: float) -> void:
	if Jogo.jogador == null:
		return
	filmagens = maxf(0.0, filmagens - dt)
	var p := Jogo.jogador.global_position
	_jogar(dt)
	t -= dt
	if t <= 0.0:
		t = 0.5
		_cenas(p)
		_cachorros(p)
		_ritmo()
	_eventos(dt, p)


func _process(_dt: float) -> void:
	if Jogo.jogador and Jogo.jogador.global_position.z > 60.0:
		_voar()


func _na_hora(h: Array) -> bool:
	var x := Jogo.clima.hora
	return (x >= h[0] and x < h[1]) or (h[1] > 24 and x < h[1] - 24)


func _cenas(p: Vector3) -> void:
	for c in cenas:
		var d: float = (c.p as Vector3).distance_to(p)
		var r: float = c.get("raio", 105.0)
		var viva: bool = c.has("g")
		var chove: bool = c.get("praia", false) and Jogo.clima.chuva > 0.4
		if not viva and d < r and d > 18.0 and _na_hora(c.h) and not chove:
			c.g = (c.faz as Callable).call()
			return
		elif viva and (d > r + 25.0 or ((not _na_hora(c.h) or chove) and d > 45.0)):
			for g: Variant in c.g:
				if is_instance_valid(g):
					g.queue_free()
			c.erase("g")
			if c.get("musica", false) and som_roda:
				som_roda.stop()
			if c.p == Jogo.mundo.locais.campinho and is_instance_valid(bola):
				bola.queue_free()
				bola = null
				time_a.clear()


## Hora do rush, madrugada vazia, chuva: muda a quantidade de carro e gente.
func _ritmo() -> void:
	var h := Jogo.clima.hora
	var rush := exp(-pow(h - 8.0, 2.0) / 1.6) + exp(-pow(h - 18.0, 2.0) / 2.2)
	Jogo.transito.max_carros = int(17 + rush * 6.0)
	var q := Jogo.cidade.quarteirao_em(Vector2(Jogo.jogador.global_position.x, Jogo.jogador.global_position.z))
	Jogo.transito.max_gente = int(28 * {"C": 1.3, "O": 1.25, "B": 1.2, "M": 1.15, "K": 1.0, "R": 0.85, "I": 0.65, "P": 0.35, "X": 0.7, "F": 1.0}.get(q.get("tipo", "C"), 0.8) + rush * 5.0)


func _cachorros(p: Vector3) -> void:
	caes = caes.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	for c in caes:
		if c.global_position.distance_to(p) > 120.0 and not c.amigo:
			c.queue_free()
	if caes.size() < 3 and rng.randf() < 0.2:
		for _k in 6:
			var i := rng.randi() % Jogo.cidade.cantos.size()
			var w := Cidade.warp(Jogo.cidade.cantos[i].uv)
			var q := Vector3(w.x, Cidade.altura(w) + Cidade.MEIO_FIO, w.y)
			var d := q.distance_to(p)
			if d > 28.0 and d < 80.0 and not Jogo.transito._visivel(q, 60.0):
				var c := Cachorro.new()
				add_child(c)
				c.global_position = q
				c.casa = q
				caes.append(c)
				return


# ---------------------------------------------------------------- acontecimentos

func _eventos(dt: float, p: Vector3) -> void:
	if evento.is_empty():
		if Jogo.missoes.ativa or Jogo.policia.nivel > 0:
			return
		t_evento -= dt
		if t_evento <= 0.0:
			t_evento = rng.randf_range(45.0, 85.0)
			_sortear(p)
		return
	evento.t += dt
	(evento.passo as Callable).call(dt, p)


func _ponto_calcada(p: Vector3, dmin: float, dmax: float) -> int:
	for _k in 40:
		var i := rng.randi() % Jogo.cidade.cantos.size()
		var w := Cidade.warp(Jogo.cidade.cantos[i].uv)
		var d := Vector2(p.x, p.z).distance_to(w)
		if d > dmin and d < dmax:
			return i
	return -1


func _sortear(p: Vector3) -> void:
	var o := rng.randi() % 3
	if o == 0:
		_ladrao(p)
	elif o == 1:
		_enguicado(p)
	else:
		_briga(p)


func _fim() -> void:
	for n: Variant in evento.get("soltar", []):
		if is_instance_valid(n):
			if n is Veiculo:
				n.missao = false
			else:
				n.remove_meta("fica")
	Jogo.hud.tirar_icone("evento")
	evento = {}


## Trombadinha correndo com uma bolsa: derrube e devolva.
func _ladrao(p: Vector3) -> void:
	var i := _ponto_calcada(p, 25.0, 60.0)
	if i < 0:
		return
	var g := Pedestre.new()
	add_child(g)
	g.set_meta("fica", true)
	g.na_calcada(i)
	g.vida = 40.0
	g.fuga = 60.0
	g.perigo = g.global_position
	var vit := Pedestre.new()
	add_child(vit)
	vit.set_meta("fica", true)
	vit.na_calcada(i)
	vit.parado = 45.0
	vit.boneco.modo = "acena"
	vit.falar("Pega ladrão! Minha bolsa!", 5.0)
	Jogo.hud.recado("Pega ladrão! Alcance o trombadinha e devolva a bolsa.")
	Jogo.hud.icone("evento", g, Color(0.95, 0.3, 0.25), "!")
	evento = {"t": 0.0, "g": g, "vit": vit, "soltar": [g, vit], "passo": func(_dt: float, _p: Vector3) -> void:
		if not is_instance_valid(evento.g) or not is_instance_valid(evento.vit) or evento.t > 55.0:
			_fim()
			return
		var lad: Pedestre = evento.g
		lad.fuga = 10.0
		lad.perigo = Jogo.jogador.global_position
		if lad.estado != Humano.DE_PE or lad.morto:
			var q := lad.global_position + Vector3(0, 0.1, 0)
			Item.soltar(Jogo.principal, "pasta", 0, q, 60.0).ao_pegar = func() -> void:
				Jogo.ganhar(90)
				Jogo.avisar("GENTE BOA", "Bolsa devolvida: + R$ 90")
				Jogo.postar_evento("heroi", {})
			_fim()}


## Carro enguicado: a Faisca e mecanica, afinal.
func _enguicado(p: Vector3) -> void:
	var info := Jogo.cidade.faixa_sorteada(p, 45.0, 95.0, rng)
	if info.is_empty() or Jogo.transito._visivel(info.pts[info.i], 90.0):
		return
	var v := Jogo.transito.nascer(["pitanga", "vereda"][rng.randi() % 2], info.pts[info.i], info.pts[info.i + 1])
	v.missao = true
	v.trancado = true
	v.ferir(640.0, null)
	var g := _gente(v.global_position + v.frente() * (v.d.l * 0.5 + 0.7), v.global_position, "conserta")
	Jogo.hud.icone("evento", v, Color(0.3, 0.8, 0.9), "+")
	Jogo.hud.recado("Tem um carro enguiçado aqui perto. Uma mecânica resolvia isso rapidinho.")
	evento = {"t": 0.0, "v": v, "soltar": [v, g], "conserto": 0.0, "passo": func(_dt: float, _p: Vector3) -> void:
		if not is_instance_valid(evento.v) or evento.v.destruido or evento.t > 110.0 or evento.v.global_position.distance_to(Jogo.jogador.global_position) > 190.0:
			_fim()}


func acao(p: Vector3) -> String:
	if evento.has("conserto") and is_instance_valid(evento.v) and p.distance_to(evento.v.global_position + evento.v.frente() * evento.v.d.l * 0.5) < 2.3:
		return "Segure E: consertar motor"
	for c in caes:
		if is_instance_valid(c) and c.global_position.distance_to(p) < 1.8 and not c.amigo:
			return "Fazer carinho"
	return ""


func usar(p: Vector3) -> void:
	for c in caes:
		if is_instance_valid(c) and c.global_position.distance_to(p) < 1.8 and not c.amigo:
			c.carinho()
			return


func consertar(dt: float) -> float:
	evento.conserto += dt / 3.0
	Jogo.jogador.boneco.modo = "conserta"
	if evento.conserto >= 1.0:
		var v: Veiculo = evento.v
		v.consertar()
		v.trancado = false
		Som.tocar("item")
		Jogo.ganhar(70)
		Jogo.avisar("MOTOR NOVO", "+ R$ 70 e um buzinaço de agradecimento")
		Jogo.postar_evento("conserto", {})
		v.buzinar()
		_fim()
		return 0.0
	return evento.conserto


func _briga(p: Vector3) -> void:
	var i := _ponto_calcada(p, 25.0, 55.0)
	if i < 0:
		return
	var a := Pedestre.new()
	var b := Pedestre.new()
	for g: Pedestre in [a, b]:
		add_child(g)
		g.na_calcada(i)
		g.vida = 70.0
	b.global_position += Vector3(1.6, 0, 0.4)
	a.bravo = b
	b.bravo = a
	a.falar(["Fura-fila!", "Esse gol foi impedido!", "Devolve meu guarda-chuva!"][rng.randi() % 3], 4.0)
	evento = {"t": 0.0, "passo": func(_dt: float, _p: Vector3) -> void:
		if evento.t > 20.0:
			_fim()}
	Jogo.postar_evento("briga", {})


## Alguem por perto para e filma a confusao.
func filmar(p: Vector3) -> bool:
	if filmagens > 0.0:
		return false
	for h in Jogo.pessoas:
		if h is Pedestre and h.fuga <= 0.0 and h.estado == Humano.DE_PE and not h.has_meta("fica") and h.roteiro.is_empty():
			var d := h.global_position.distance_to(p)
			if d > 9.0 and d < 40.0:
				h.virar_para(p)
				h.parado = 7.0
				h.boneco.modo = "filma"
				h.falar("Tô filmando tudo!")
				filmagens = 25.0
				return true
	return false
