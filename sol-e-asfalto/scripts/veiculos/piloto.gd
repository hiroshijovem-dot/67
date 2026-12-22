class_name Piloto
extends Node
## Motorista controlado pelo computador: transito, perseguicao, corrida e fuga.

var v: Veiculo
var modo := "transito"      # transito, rota, perseguir, fugir, parado
var pts := PackedVector3Array()
var i := 0
var ei := -1                 # aresta atual (modo transito)
var no_dest := -1
var fim_faixa := 0           # indice do ponto de retencao dentro de pts
var prox := {}               # proxima aresta ja escolhida
var cruzeiro := 10.0
var alvo: Node3D
var vel_max := 26.0
var circuito := false
var volta := 0
var travado := 0.0
var re := 0.0
var paciencia := 0.0
var medo := 0.0
var t_rota := 0.0
var aparencia := {}
var chave := ""
var terminou := false
var chegou := Callable()
var rng := RandomNumberGenerator.new()
var desvio := 0.0
var _pensa := 0.0
var _vdes := 0.0


static func assumir(ve: Veiculo, modo_ := "transito", aparencia_ := {}, chave_ := "") -> Piloto:
	var p := Piloto.new()
	p.v = ve
	p.modo = modo_
	p.rng.randomize()
	p.aparencia = aparencia_ if not aparencia_.is_empty() else Pessoa.sortear(p.rng)
	p.chave = chave_
	ve.motorista = p
	ve.acordar()
	ve.por_condutor(p.aparencia, chave_)
	ve.add_child(p)
	return p


func soltar() -> void:
	if is_instance_valid(v) and v.motorista == self:
		v.motorista = null
		v.tirar_condutor()
		v.acel = 0.0
	queue_free()


func seguir_faixa(info: Dictionary) -> void:
	ei = info.ei
	no_dest = Jogo.cidade.outro(Jogo.cidade.arestas[ei], info.de)
	pts = info.pts
	i = info.i + 1
	fim_faixa = pts.size() - 1
	_escolher_saida()


func _escolher_saida() -> void:
	var c := Jogo.cidade
	var op: Array[int] = []
	for e: int in c.vizinhos[no_dest]:
		if e != ei:
			op.append(e)
	var e2: int = op[rng.randi() % op.size()] if not op.is_empty() else ei
	var faixa := rng.randi() % int(c.arestas[e2].faixas)
	var seg := c.faixa(e2, no_dest, faixa)
	var a := pts[pts.size() - 1]
	var d1 := (a - pts[pts.size() - 2]).normalized()
	var b := seg[0]
	var ctl := a + d1 * maxf(2.0, (b - a).dot(d1))
	prox = {"ei": e2, "seg": seg}
	for k in range(1, 6):
		var t := k / 6.0
		pts.append(a.lerp(ctl, t).lerp(ctl.lerp(b, t), t))
	pts.append_array(seg)


func _avancar_faixa() -> void:
	var seg: PackedVector3Array = prox.seg
	var c := Jogo.cidade
	ei = prox.ei
	no_dest = c.outro(c.arestas[ei], no_dest)
	pts = seg
	i = 1
	fim_faixa = pts.size() - 1
	_escolher_saida()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(v) or v.destruido:
		return
	medo = maxf(0.0, medo - dt)
	if v.freeze:
		v.acordar()
	match modo:
		"transito": _transito(dt)
		"rota": _rota(dt)
		"perseguir": _perseguir(dt)
		"parado":
			v.acel = 0.0
			v.vira = 0.0
			v.freio_mao = true


## Segue pts com mira a frente. Devolve o angulo ate o ponto-guia.
func _guiar(vdes: float, dt: float) -> float:
	var p := v.global_position
	var olha := clampf(3.4 + absf(v.vf) * 0.42, 4.0, 17.0)
	while i < pts.size() - 1:
		var d := pts[i] - p
		d.y = 0.0
		var seg := pts[mini(i + 1, pts.size() - 1)] - pts[i]
		if d.length() < olha * 0.75 or (d.dot(seg) < 0.0 and d.length() < 14.0):
			i += 1
		else:
			break
	return _mirar(pts[i], vdes, dt)


func _mirar(q: Vector3, vdes: float, dt: float) -> float:
	var l := v.global_transform.affine_inverse() * q
	var ang := atan2(l.x, -l.z)
	if re > 0.0:
		re -= dt
		v.freio_mao = false
		v.acel = -0.9
		v.vira = clampf(-ang * 2.0, -1.0, 1.0)
		return ang
	v.vira = clampf(ang * 2.1 + desvio, -1.0, 1.0)
	# freia nas curvas conforme o angulo
	var vmax := vdes / (1.0 + absf(ang) * 1.5)
	var e := vmax - v.vf
	v.freio_mao = false
	if vdes <= 0.05:
		v.acel = -1.0 if v.vf > 0.6 else 0.0
		if v.vf < 1.0:
			v.freio_mao = true
	else:
		v.acel = clampf(e * 0.35, -1.0, 1.0) if absf(e) > 0.3 else 0.12
	# preso?
	if vdes > 2.0 and absf(v.vf) < 0.8:
		travado += dt
		if travado > 1.8:
			travado = 0.0
			re = rng.randf_range(0.9, 1.7)
	else:
		travado = maxf(0.0, travado - dt * 2.0)
	return ang


func _transito(dt: float) -> void:
	if pts.is_empty():
		return
	if i > fim_faixa + 6:
		_avancar_faixa()
	_pensa -= dt
	if _pensa <= 0.0:
		_pensa = 0.12
		var vd := cruzeiro * (1.9 if medo > 0.0 else 1.0)
		var p := v.global_position
		# semaforo
		var c := Jogo.cidade
		if i <= fim_faixa and medo <= 0.0:
			var dist: float = p.distance_to(pts[fim_faixa]) - v.d.l * 0.5
			var cor := c.semaforo(no_dest, c.arestas[ei].horiz, Jogo.clima.relogio)
			if cor == 2 or (cor == 1 and dist > 6.0):
				vd = minf(vd, sqrt(maxf(0.0, 2.0 * 3.6 * (dist - 0.6))))
			if not c.tem_semaforo(no_dest) and dist < 16.0:
				vd = minf(vd, 6.0)
		elif i > fim_faixa:
			vd = minf(vd, 7.5)
		_vdes = minf(vd, _livre_a_frente())
		# impaciencia
		if _vdes < 0.5:
			paciencia += 0.12
			if paciencia > 7.0 and rng.randf() < 0.02:
				v.buzinar()
		else:
			paciencia = 0.0
	_guiar(_vdes, dt)
	if _vdes < 1.0:
		travado = 0.0


## Velocidade segura considerando carros e pedestres no caminho.
func _livre_a_frente() -> float:
	var melhor := 99.0
	var t := v.global_transform.affine_inverse()
	var meio: float = v.d.w * 0.5
	var curva := tan(v.ang_dir) / maxf(v.d.ent, 1.0) * 0.5
	for o in Jogo.veiculos:
		if o == v:
			continue
		var l := t * o.global_position
		if l.z > 1.0 or l.z < -32.0 or absf(l.y) > 3.0:
			continue
		var x := l.x - curva * l.z * l.z
		var alinh := absf(o.global_basis.z.dot(v.global_basis.z))
		var lo: float = lerpf(o.d.l, o.d.w, alinh) * 0.5
		if absf(x) > meio + lo + 0.35:
			continue
		var d: float = -l.z - v.d.l * 0.5 - lerpf(o.d.w, o.d.l, alinh) * 0.5 - 1.6
		var vo := maxf(0.0, o.linear_velocity.dot(-v.global_basis.z))
		melhor = minf(melhor, vo + maxf(0.0, d) * 0.75)
		if d < 0.2 and vo < 1.0:
			melhor = 0.0
	if medo <= 0.0:
		for h in Jogo.pessoas:
			if h.dirigindo:
				continue
			var l := t * h.global_position
			if l.z > 0.0 or l.z < -20.0 or absf(l.x - curva * l.z * l.z) > meio + 0.9 or absf(l.y) > 2.5:
				continue
			melhor = minf(melhor, maxf(0.0, -l.z - v.d.l * 0.5 - 2.0) * 0.7)
	return melhor


func definir_rota(r: PackedVector3Array, vel: float, circ := false) -> void:
	modo = "rota"
	pts = r
	i = 0
	vel_max = vel
	circuito = circ
	terminou = false


func _rota(dt: float) -> void:
	if pts.is_empty() or terminou:
		v.acel = 0.0
		v.freio_mao = true
		return
	# olha a curva que vem
	var p := v.global_position
	var vd := vel_max
	if i + 1 < pts.size():
		var a := pts[i] - p
		var b := pts[i + 1] - pts[i]
		a.y = 0.0
		b.y = 0.0
		if a.length() > 0.5 and b.length() > 0.5:
			var ang := a.angle_to(b)
			var vc := lerpf(vel_max, 8.5, clampf(ang / 1.25, 0.0, 1.0))
			vd = minf(vd, sqrt(vc * vc + 2.0 * 8.0 * maxf(0.0, a.length() - 6.0)))
	_pensa -= dt
	if _pensa <= 0.0:
		_pensa = 0.1
		desvio = _desviar()
	_guiar(vd, dt)
	var f := pts[pts.size() - 1] - p
	f.y = 0.0
	if i >= pts.size() - 1 and f.length() < 11.0:
		if circuito:
			i = 0
			volta += 1
		else:
			terminou = true
			if chegou.is_valid():
				chegou.call()


## Tenta contornar obstaculos em alta velocidade.
func _desviar() -> float:
	var t := v.global_transform.affine_inverse()
	var s := 0.0
	for o in Jogo.veiculos:
		if o == v or o == alvo:
			continue
		var l := t * o.global_position
		var alc := 8.0 + absf(v.vf) * 0.7
		if l.z > 0.0 or l.z < -alc or absf(l.x) > 3.0 or absf(l.y) > 3.0:
			continue
		s += (-1.0 if l.x >= 0.0 else 1.0) * (1.0 - absf(l.z) / alc) * 0.8
	return clampf(s, -0.8, 0.8)


func _perseguir(dt: float) -> void:
	if not is_instance_valid(alvo):
		v.acel = 0.0
		return
	var pa := alvo.global_position
	var p := v.global_position
	var d := p.distance_to(pa)
	t_rota -= dt
	_pensa -= dt
	if _pensa <= 0.0:
		_pensa = 0.1
		desvio = _desviar() if d > 14.0 else 0.0
	var direto := d < 45.0 and _visao(pa)
	if direto:
		var va := Vector3.ZERO
		if alvo is Humano:
			va = alvo.vel_mundo()
		elif alvo is Veiculo:
			va = alvo.linear_velocity
		var q := pa + va * clampf(d / 30.0, 0.0, 0.9)
		var vd := vel_max
		if va.length() < 3.0:
			vd = clampf((d - 7.0) * 1.6, 0.0, vel_max)
		_mirar(q, vd, dt)
		t_rota = 0.0
	else:
		if t_rota <= 0.0 or i >= pts.size() - 1:
			t_rota = 2.2
			pts = Jogo.cidade.rota(p, pa)
			i = 1 if pts.size() > 1 else 0
		var vd := vel_max
		if i + 1 < pts.size():
			var a := pts[i] - p
			var b := pts[i + 1] - pts[i]
			var vc := lerpf(vel_max, 9.0, clampf(a.angle_to(b) / 1.25, 0.0, 1.0))
			vd = minf(vd, sqrt(vc * vc + 16.0 * maxf(0.0, a.length() - 6.0)))
		_guiar(vd, dt)


func _visao(q: Vector3) -> bool:
	var r := PhysicsRayQueryParameters3D.create(v.global_position + Vector3(0, 1.2, 0), q + Vector3(0, 1.0, 0), 1)
	return v.get_world_3d().direct_space_state.intersect_ray(r).is_empty()


func bateu(forca: float) -> void:
	if modo == "transito" and forca > 5.0:
		medo = 6.0 if rng.randf() < 0.4 else 0.0
		if rng.randf() < 0.6:
			v.buzinar()


func atacado(autor: Node) -> void:
	if modo == "transito" and autor != null:
		medo = 14.0
		if rng.randf() < 0.25 and v.vf < 6.0:
			ejetar(true)


## O motorista sai do carro andando (roubo ou panico). Devolve o pedestre criado.
func ejetar(assustado := true) -> Pedestre:
	var ve := v
	var p := Pedestre.new()
	p.aparencia = aparencia
	p.chave = chave
	Jogo.principal.add_child(p)
	p.global_position = ve.porta(-1.0)
	p.solto(assustado)
	soltar()
	return p


func morrer_dentro() -> void:
	if modo == "perseguir" and Jogo.policia:
		Jogo.policia.perdeu_viatura(v)
	soltar()
