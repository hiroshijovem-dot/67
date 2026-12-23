class_name Jogador
extends Humano
## A Faisca. Anda, corre, nada, briga, atira, rouba carro e dirige.

signal morreu
signal foi_presa
signal entrou(v: Veiculo)
signal saiu(v: Veiculo)

var carro: Veiculo
var colete := 0.0
var folego := 1.0
var mirando := false
var arma := "punho"
var municao := {"punho": 0, "chave": 0}
var t_arma := 0.0
var nadando := false
var controle := true
var t_vida := 0.0
var entrando: Veiculo
var t_entrar := 0.0
var alt_max := 0.0
var movimento := Vector2.ZERO     # joystick virtual
var toque := {"atirar": false, "mirar": false, "correr": false, "pular": false, "acel": false, "freio": false, "mao": false}
var _passo := 0.0
var _t_susto := 0.0
var salto := {}


func _ready() -> void:
	chave = "faisca"
	if aparencia.is_empty():
		aparencia = Pessoa.FIXOS.faisca
	super()
	collision_layer = 8
	collision_mask = 1 | 2
	vida = 100.0


func vel_mundo() -> Vector3:
	return carro.linear_velocity if carro else velocity


func dar_arma(t: String, mun: int) -> void:
	var nova: bool = not municao.has(t)
	municao[t] = int(municao.get(t, 0)) + mun
	Som.tocar("recarga")
	if nova:
		trocar(t)
		Jogo.dizer_dica(Armas.D[t].nome + " na mão. Troque de arma com Q ou a rodinha do mouse.")


func trocar_roupa(ap: Dictionary, nova: String) -> void:
	aparencia = ap
	chave = nova
	var antigo := boneco
	boneco = Pessoa.new()
	boneco.montar(ap, nova)
	add_child(boneco)
	boneco.visible = antigo.visible
	boneco.arma_mi.mesh = Armas.malha(arma)
	if agua > 0.0:
		boneco.molhar(agua, agua_h)
	antigo.queue_free()


func trocar(t: String) -> void:
	arma = t
	boneco.arma_mi.mesh = Armas.malha(t)
	if carro and carro.condutor:
		carro.condutor.arma_mi.mesh = Armas.malha(t)


func ciclar(s: int) -> void:
	var l: Array = Armas.LISTA.filter(func(a: String) -> bool: return municao.has(a) and (Armas.D[a].get("perto", false) or municao[a] > 0))
	if l.is_empty():
		return
	var i := l.find(arma)
	trocar(l[posmod(i + s, l.size())])
	Som.tocar("clique", -8.0)


func _apertou(a: String) -> bool:
	return controle and Input.is_action_just_pressed(a)


func _segura(a: String) -> bool:
	return controle and (Input.is_action_pressed(a) or toque.get(a, false))


func eixo() -> Vector2:
	if not controle:
		return Vector2.ZERO
	var e := Input.get_vector("esq", "dir", "frente", "tras")
	return e if e.length() > movimento.length() else movimento


func _unhandled_input(e: InputEvent) -> void:
	if not controle or morto:
		return
	if e.is_action_pressed("usar"):
		usar()
	elif e.is_action_pressed("arma_prox"):
		ciclar(1)
	elif e.is_action_pressed("arma_ant"):
		ciclar(-1)
	elif e.is_action_pressed("radio") and carro:
		Som.trocar_radio()
	elif e.is_action_pressed("buzina") and carro:
		carro.buzinar()


func usar() -> void:
	if morto or estado != DE_PE or entrando:
		return
	if carro:
		sair_do_carro()
	else:
		var v := veiculo_perto()
		if v:
			_comecar_entrar(v)


func veiculo_perto() -> Veiculo:
	var m := 3.4
	var r: Veiculo = null
	for v in Jogo.veiculos:
		if v.destruido or v.trancado:
			continue
		var l := v.to_local(global_position)
		var dx := maxf(0.0, absf(l.x) - v.d.w * 0.5)
		var dz := maxf(0.0, absf(l.z) - v.d.l * 0.5)
		var d := Vector2(dx, dz).length() + absf(l.y) * 0.4
		if d < m:
			m = d
			r = v
	return r if m < 2.3 else null


func _comecar_entrar(v: Veiculo) -> void:
	entrando = v
	t_entrar = 0.0
	v.acordar()
	Som.em("porta", v.global_position)


func _entrar(v: Veiculo) -> void:
	entrando = null
	if v.destruido or not is_instance_valid(v):
		return
	if v.motorista is Piloto:
		var p: Piloto = v.motorista
		if p.modo == "perseguir":
			# arrancou o policial da viatura
			p.soltar()
			Jogo.policia.crime(1.2, global_position, true)
		else:
			p.ejetar()
			Jogo.policia.crime(0.55, global_position)
	elif v.de_quem == "policia":
		Jogo.policia.crime(0.8, global_position)
	elif v.estacionado and not v.missao and v.de_quem != "faisca":
		Jogo.policia.crime(0.25, global_position)
	v.estacionado = false
	v.sirene = false
	carro = v
	dirigindo = true
	v.motorista = self
	v.acordar()
	v.por_condutor(aparencia, chave)
	if v.condutor:
		v.condutor.arma_mi.mesh = Armas.malha(arma)
	boneco.visible = false
	forma.disabled = true
	velocity = Vector3.ZERO
	Som.radio_ligada(true)
	Jogo.hud.nome_carro(v.d.nome)
	entrou.emit(v)


func sair_do_carro(forcado := false) -> void:
	if carro == null:
		return
	var v := carro
	var sp := v.linear_velocity
	carro = null
	dirigindo = false
	v.motorista = null
	v.tirar_condutor()
	boneco.visible = true
	forma.disabled = false
	global_position = v.porta(-1.0) - Vector3(0, 0.75, 0)
	rotation = Vector3(0, atan2(v.global_basis.z.x, v.global_basis.z.z), 0)
	velocity = sp
	alt_max = global_position.y
	Som.em("porta", v.global_position)
	Som.radio_ligada(false)
	if sp.length() > 7.0:
		derrubar(sp * 0.8 + Vector3(0, 2.0, 0))
		if not forcado:
			ferir(maxf(0.0, sp.length() - 9.0) * 1.6, null, Vector3.ZERO)
	saiu.emit(v)


func cair_da_moto(v: Vector3) -> void:
	if carro == null:
		return
	sair_do_carro(true)
	derrubar(v.limit_length(15.0) + Vector3(0, 4.0, 0))
	ferir(clampf(v.length() * 1.1, 4.0, 40.0), null, Vector3.ZERO)


func ferir(q: float, autor: Node, empurrao := Vector3.ZERO) -> void:
	if morto or not controle and autor != null:
		return
	if colete > 0.0:
		var a := minf(colete, q * 0.7)
		colete -= a
		q -= a
	if q > 1.0:
		Jogo.hud.dor(clampf(q / 30.0, 0.15, 1.0))
		t_vida = 0.0
	super(q, autor, empurrao)


func ao_ferir(_autor: Node, q: float) -> void:
	if q > 6.0 and not morto:
		Som.tocar("ai", -4.0, randf_range(0.95, 1.1))


func ao_morrer(_autor: Node) -> void:
	if carro:
		sair_do_carro(true)
	morreu.emit()


func preso() -> void:
	if morto or not controle:
		return
	if carro:
		sair_do_carro(true)
	foi_presa.emit()


## Volta ao mundo no hospital/delegacia/casa.
func renascer(p: Vector3, yaw := 0.0) -> void:
	if carro:
		sair_do_carro(true)
	morto = false
	vida = 100.0
	estado = DE_PE
	tempo_morto = 0.0
	velocity = Vector3.ZERO
	global_position = p
	rotation = Vector3(0, yaw, 0)
	boneco.rotation = Vector3.ZERO
	boneco.position = Vector3.ZERO
	boneco.modo = "livre"
	alt_max = p.y
	nadando = false


func _physics_process(dt: float) -> void:
	t_arma = maxf(0.0, t_arma - dt)
	t_vida += dt
	if t_vida > 9.0 and vida < 45.0 and not morto:
		vida = minf(45.0, vida + dt * 3.0)
	mirando = _segura("mirar") and not morto and estado == DE_PE
	_umidade(dt)
	if carro:
		_dirigir(dt)
		return
	if _corpo(dt):
		mirando = false
		if global_position.y < Cidade.MAR - 0.6:
			estado = DE_PE
			boneco.rotation.x = 0.0
			boneco.position.y = 0.0
		return
	if entrando:
		_indo_entrar(dt)
		return
	_nado()
	var e := eixo()
	var cy := Jogo.camera.yaw
	var dir := Vector3(e.x, 0, e.y).rotated(Vector3.UP, cy)
	var corre := _segura("correr") and e.length() > 0.3 and folego > 0.02 and not mirando
	var v := 4.3
	if corre: v = 7.4
	elif mirando: v = 2.6
	elif _segura("andar"): v = 1.6
	folego = clampf(folego + (-dt / 9.0 if corre else dt / 5.0), 0.0, 1.0)
	var turbo: float = get_meta("turbo", 0.0)
	if turbo > 0.0:
		set_meta("turbo", turbo - dt)
		folego = 1.0
	if nadando:
		v = 3.4 if corre else 2.3
		var ac := dir * v
		velocity.x = lerpf(velocity.x, ac.x, 1.0 - exp(-dt * 3.0))
		velocity.z = lerpf(velocity.z, ac.z, 1.0 - exp(-dt * 3.0))
		var alvo_y := Cidade.MAR - 1.28
		velocity.y = lerpf(velocity.y, (alvo_y - global_position.y) * 4.0, 1.0 - exp(-dt * 6.0))
		boneco.modo = "nado"
	else:
		var ac := dir * v
		var k := 1.0 - exp(-dt * (12.0 if is_on_floor() else 2.5))
		velocity.x = lerpf(velocity.x, ac.x, k)
		velocity.z = lerpf(velocity.z, ac.z, k)
		if is_on_floor():
			var queda := alt_max - global_position.y
			if queda > 5.0:
				ferir((queda - 4.5) * 9.0, null, Vector3.ZERO)
				Som.em("tombo", global_position)
				if queda > 8.0 and not morto:
					derrubar(velocity * 0.5)
			alt_max = global_position.y
			velocity.y = -1.0
			if _apertou("pular") or toque.pular:
				toque.pular = false
				velocity.y = 6.0
				Som.em("pulo", global_position, -9.0)
			boneco.modo = "livre"
		else:
			velocity.y -= 14.0 * dt
			alt_max = maxf(alt_max, global_position.y)
			if velocity.y > 1.0 or alt_max - global_position.y > 0.6:
				boneco.modo = "ar"
	move_and_slide()
	_empurrar()
	var hv := Vector2(velocity.x, velocity.z).length()
	boneco.vel = hv
	var tiro: bool = not Armas.D[arma].get("perto", false)
	boneco.armado = tiro and (mirando or t_arma > 0.0 or _segura("atirar"))
	if boneco.armado:
		rotation.y = lerp_angle(rotation.y, cy, 1.0 - exp(-dt * 18.0))
		boneco.mira = Jogo.camera.pitch + 0.04
	elif e.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-dt * 11.0))
	_passos(dt, hv)
	if is_on_floor():
		_rastro()
	_atacar()


## Banho, mangueira, lavanderia: q = 1 encharca, 0 seca na hora.
func molhar(q: float, motivo := "") -> void:
	agua = q
	agua_h = 2.2 if q > 0.0 else 0.01
	_t_agua = 0.0
	if motivo == "chuveiro":
		Som.em("agua", global_position, -4.0, 1.2)
		vida = minf(100.0, vida + 5.0)
	elif motivo == "seca":
		Som.tocar("item")


func _empurrar() -> void:
	for h in Jogo.pessoas:
		if h is Pedestre and h.estado == DE_PE and h.global_position.distance_squared_to(global_position) < 0.42 and velocity.length() > 2.0:
			h.esbarrar()


func _nado() -> void:
	var fundo := global_position.y < Cidade.MAR - 1.0
	if fundo and not nadando:
		nadando = true
		Som.em("agua", global_position, -2.0)
		Jogo.efeitos.respingo(global_position)
	elif nadando and (is_on_floor() and global_position.y > Cidade.MAR - 1.15 or global_position.y > Cidade.MAR - 0.7):
		nadando = false
		alt_max = global_position.y
		boneco.modo = "livre"


func _indo_entrar(dt: float) -> void:
	var v := entrando
	t_entrar += dt
	if not is_instance_valid(v) or v.destruido or t_entrar > 1.4:
		entrando = null
		return
	var alvo: Vector3 = v.global_position - v.global_basis.x * (v.d.w * 0.5 + 0.35)
	if v.moto:
		alvo = v.global_position
	var d: Vector3 = alvo - global_position
	d.y = 0.0
	virar_para(v.global_position, 0.3)
	velocity = d.limit_length(1.0) * 6.5 + Vector3(0, -2, 0)
	collision_mask = 1
	move_and_slide()
	collision_mask = 1 | 2
	boneco.vel = Vector2(velocity.x, velocity.z).length()
	if d.length() < 0.7 or t_entrar > 0.75:
		_entrar(v)


func _dirigir(dt: float) -> void:
	var c := carro
	global_position = c.global_position + Vector3(0, 0.3, 0)
	rotation.y = c.global_rotation.y
	var e := eixo()
	var a := -e.y
	if toque.acel: a = 1.0
	if toque.freio: a = -1.0
	if Jogo.toque and not (toque.acel or toque.freio) and Input.get_vector("esq", "dir", "frente", "tras").length() < 0.1:
		a = 0.0
	if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.1 and controle and not mirando: a = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	c.acel = a if controle else 0.0
	c.vira = e.x
	c.freio_mao = (controle and Input.is_action_pressed("pular")) or toque.mao or not controle
	_salto(dt)
	var tiro: bool = not Armas.D[arma].get("perto", false) and arma != "lancacoco"
	if c.condutor:
		c.condutor.armado = tiro and (mirando or t_arma > 0.0)
		c.condutor.mira = Jogo.camera.pitch
	if tiro:
		_atacar()


## Registra saltos longos com premio em dinheiro.
func _salto(_dt: float) -> void:
	var c := carro
	if c.tempo_ar > 0.35:
		if salto.is_empty():
			salto = {"p": c.global_position, "y": c.global_position.y, "g": 0.0, "r": c.global_rotation.y}
		salto.t = c.tempo_ar
		salto.f = c.global_position
	elif not salto.is_empty() and c.no_chao >= (1 if c.moto else 3):
		var dist := Vector2(salto.p.x - salto.f.x, salto.p.z - salto.f.z).length()
		if salto.t > 0.95 and dist > 14.0:
			var pr := int(dist * 2.0 + salto.t * 20.0)
			Jogo.avisar("SALTO! %d m" % int(dist), "+ R$ %d" % pr)
			Jogo.ganhar(pr)
		salto = {}
	elif not salto.is_empty() and c.no_chao > 0 and c.linear_velocity.length() < 1.0:
		salto = {}


func _passos(dt: float, hv: float) -> void:
	if not is_on_floor() or hv < 0.8:
		return
	_passo += hv * dt
	if _passo > lerpf(0.72, 1.35, clampf(hv / 7.4, 0.0, 1.0)):
		_passo = 0.0
		Som.em("passo", global_position, -14.0 + hv, randf_range(0.85, 1.15))


func _atacar() -> void:
	var a: Dictionary = Armas.D[arma]
	var quer: bool = _segura("atirar") if a.get("auto", false) or a.get("perto", false) else (_apertou("atirar") or toque.atirar)
	if not quer or t_arma > 0.0 or nadando:
		return
	if a.get("perto", false):
		if carro:
			return
		t_arma = a.cad
		_soco(a)
		return
	if municao.get(arma, 0) <= 0:
		Som.tocar("vazio", -6.0)
		t_arma = 0.3
		ciclar(1)
		return
	t_arma = a.cad
	municao[arma] -= 1
	if carro == null:
		rotation.y = Jogo.camera.yaw
	var ex: Array[RID] = [get_rid()]
	if carro:
		ex.append(carro.get_rid())
	var h := Jogo.camera.ponto_mira(a.alc, ex)
	var alvo: Vector3 = h.position
	var aj := _ajuda_mira(a.alc)
	if aj != Vector3.INF:
		alvo = aj
	var de := global_position + Vector3(0, 1.4, 0) - global_basis.z * 0.6 + global_basis.x * 0.12
	if carro:
		var lado := signf((carro.global_transform.affine_inverse() * alvo).x)
		de = carro.global_position + carro.global_basis.x * lado * (carro.d.w * 0.5 + 0.1) + Vector3(0, minf(1.3, carro.d.teto), 0)
	Armas.disparar(self, de, alvo, arma)
	boneco.recuo_tiro = 1.0
	if carro and carro.condutor:
		carro.condutor.recuo_tiro = 1.0
	Jogo.camera.pitch += 0.006
	Jogo.camera.tremer(0.07)
	Jogo.efeitos.assustar(global_position, 32.0)
	Jogo.policia.crime(0.06, global_position)


## Ajuda de mira: puxa para o inimigo mais proximo do centro da tela.
func _ajuda_mira(alc: float) -> Vector3:
	var cam := Jogo.camera
	var f := -cam.global_basis.z
	var melhor := 0.16 if Jogo.toque or not Input.get_connected_joypads().is_empty() else 0.035
	var r := Vector3.INF
	for h in Jogo.pessoas:
		if h == self or h.morto or (h is Pedestre and h.bravo == null and not mirando):
			continue
		var p := h.global_position + Vector3(0, 1.05, 0)
		var d := p - cam.global_position
		if d.length() > alc or d.dot(f) < 1.0:
			continue
		var a := f.angle_to(d)
		if a < melhor:
			melhor = a
			r = p
	return r


func _soco(a: Dictionary) -> void:
	boneco.golpe = 1.0
	boneco.golpe_lado = 1.0 if arma == "chave" else -boneco.golpe_lado
	var f := -global_basis.z
	var acertou := false
	for h: Humano in Jogo.pessoas.duplicate():
		if h == self or h.morto or h.dirigindo:
			continue
		var d := h.global_position - global_position
		if d.length() < 1.75 and d.normalized().dot(f) > 0.35:
			var forte: bool = arma == "chave" or randf() < 0.25
			h.ferir(a.dano, self, d.normalized() * (8.0 if forte else 2.5) + Vector3(0, 2.0 if forte else 0.0, 0))
			Jogo.efeitos.impacto(h.global_position + Vector3(0, 1.3, 0), -f, true)
			Jogo.policia.crime(0.22, global_position)
			acertou = true
			break
	if not acertou:
		for o in get_tree().get_nodes_in_group("alvos"):
			if o.global_position.distance_to(global_position + f * 0.8) < 2.0:
				(o.get_meta("alvo") as Callable).call(a.dano)
				Jogo.efeitos.impacto(global_position + f + Vector3(0, 1.2, 0), -f)
				return
		for v in Jogo.veiculos:
			var l := v.to_local(global_position + f * 0.9)
			if absf(l.x) < v.d.w * 0.5 + 0.2 and absf(l.z) < v.d.l * 0.5 + 0.2 and absf(l.y) < 2.0:
				v.ferir(a.dano * 1.2, self)
				Som.em("lata", global_position, -4.0, 1.2)
				return
	Som.em("soco" if acertou else "vento", global_position, 0.0 if acertou else -8.0, randf_range(0.9, 1.1))


func _process(dt: float) -> void:
	if not carro:
		boneco.animar(dt)
