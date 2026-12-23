class_name Pedestre
extends Humano
## Morador: anda pelas calcadas, atravessa na faixa, foge de confusao e as vezes reage.

const FALAS_SUSTO := ["Ê, sai pra lá!", "Socorro!", "Tá doida?!", "Corre, gente!", "Minha Nossa!", "Vish!", "Chama a polícia!", "Hoje não!"]
const FALAS_ESBARRO := ["Opa, olha a frente!", "Calma, moça.", "Tô passando!", "Eita!", "Desculpa aí."]
const FALAS_OI := ["Dia bonito, né?", "Vai uma água de coco?", "Esse trânsito...", "A Colosso quer comprar até a calçada.", "Viu o jogo ontem?", "Cuidado com os buracos.", "Dizem que tem caju dourado por aí.", "Olha o sol de rachar!"]
const FALAS_CARRO := ["Meu carro!", "Ei! Volta aqui!", "Ladrona!", "Ainda faltavam 38 parcelas!", "Isso não vai ficar assim!"]

var de := 0
var para := 0
var pd := 0.0
var comp := 1.0
var cruza := false
var passo := 1.4
var fuga := 0.0
var perigo := Vector3.ZERO
var parado := 0.0
var solto_ := false           # fora da calcada (ex-motorista)
var destino_solto := Vector3.ZERO
var fixo := ""                # modo fixo: "fala", "danca", "mesa"...
var bravo: Humano = null
var t_soco := 0.0
var lateral := randf_range(-0.9, 0.9)
var _yant := 0.0
var rng := RandomNumberGenerator.new()
## Passos a cumprir: {p: Vector3, espera: float, modo: String, olha: Vector3, faz: Callable}
var roteiro: Array = []
var _espera := -1.0
var vel_roteiro := 1.6
var _t_preso := 0.0


func _ready() -> void:
	rng.randomize()
	if aparencia.is_empty():
		aparencia = Pessoa.sortear(rng)
	super()
	passo = rng.randf_range(1.15, 1.75)
	vida = 60.0


## Comeca a andar a partir de um canto de quarteirao.
func na_calcada(canto: int, frac := 0.0) -> void:
	de = canto
	solto_ = false
	_proximo(-1)
	pd = comp * frac
	_posicionar(0.0, true)


func _proximo(evita: int) -> void:
	var c: Dictionary = Jogo.cidade.cantos[de]
	var op: Array = c.viz.duplicate()
	op.erase(evita)
	cruza = false
	if fuga > 0.0:
		var m := -1e9
		for o: int in c.viz + c.cruza:
			var w := Cidade.warp(Jogo.cidade.cantos[o].uv)
			var s := Vector2(perigo.x, perigo.z).distance_to(w)
			if s > m:
				m = s
				para = o
		cruza = para in c.cruza
	elif not c.cruza.is_empty() and rng.randf() < 0.3:
		para = c.cruza[rng.randi() % c.cruza.size()]
		cruza = true
	else:
		para = op[rng.randi() % op.size()] if not op.is_empty() else c.viz[0]
	pd = 0.0
	comp = maxf(0.5, (Jogo.cidade.cantos[para].uv as Vector2).distance_to(Jogo.cidade.cantos[de].uv))


func _posicionar(_dt: float, seco := false) -> void:
	var a: Vector2 = Jogo.cidade.cantos[de].uv
	var b: Vector2 = Jogo.cidade.cantos[para].uv
	var d := (b - a) / comp
	var p := a + d * pd
	if not cruza:
		var k := smoothstep(0.0, 4.0, pd) * smoothstep(0.0, 4.0, comp - pd)
		p += Vector2(-d.y, d.x) * lateral * k
	var w := Cidade.warp(p)
	var y := Cidade.altura(w) + Cidade.MEIO_FIO
	if cruza and pd > 2.2 and pd < comp - 2.2:
		y -= Cidade.MEIO_FIO
	var n := Vector3(w.x, y if seco else lerpf(global_position.y, y, 0.3), w.y)
	var dd := n - global_position
	if not seco and Vector2(dd.x, dd.z).length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(-dd.x, -dd.z), 0.18)
	global_position = n


func solto(assustado: bool) -> void:
	solto_ = true
	if assustado:
		fugir_de(Jogo.jogador.global_position if Jogo.jogador else global_position)
		if rng.randf() < 0.3 and Jogo.jogador:
			bravo = Jogo.jogador
			fuga = 0.0
		falar(FALAS_CARRO[rng.randi() % FALAS_CARRO.size()])
	_canto_perto()


func _canto_perto() -> void:
	var m := 1e9
	for k in Jogo.cidade.cantos.size():
		var w := Cidade.warp(Jogo.cidade.cantos[k].uv)
		var s := Vector2(global_position.x, global_position.z).distance_to(w)
		if fuga > 0.0:
			s -= Vector2(perigo.x, perigo.z).distance_to(w) * 0.6
		if s < m:
			m = s
			de = k
	var w2 := Cidade.warp(Jogo.cidade.cantos[de].uv)
	destino_solto = Vector3(w2.x, Cidade.altura(w2) + Cidade.MEIO_FIO, w2.y)


func fugir_de(p: Vector3) -> void:
	if morto or bravo:
		return
	if has_meta("dentro"):
		# em casa nao tem para onde correr
		if fixo != "rende" and estado == DE_PE and boneco.modo != "deitado":
			boneco.rotation.x = 0.0
			fixo = "rende"
			boneco.modo = "rende"
			falar(FALAS_SUSTO[rng.randi() % FALAS_SUSTO.size()])
		return
	roteiro.clear()
	if boneco.modo in ["celular", "filma", "fala", "rende"]:
		boneco.modo = "livre"
	if fuga <= 0.0 and rng.randf() < 0.3:
		falar(FALAS_SUSTO[rng.randi() % FALAS_SUSTO.size()])
	perigo = p
	if fuga <= 0.0 and not solto_ and fixo == "" and comp > 0.0:
		# volta se o perigo esta na frente
		var b := Cidade.warp(Jogo.cidade.cantos[para].uv)
		var a := Cidade.warp(Jogo.cidade.cantos[de].uv)
		var q := Vector2(p.x, p.z)
		if b.distance_to(q) < a.distance_to(q):
			var t := de
			de = para
			para = t
			pd = comp - pd
	if fixo != "":
		fixo = ""
		boneco.modo = "livre"
		boneco.position.y = 0.0
		solto_ = true
		_canto_perto()
	fuga = rng.randf_range(7.0, 12.0)


func ao_ferir(autor: Node, _q: float) -> void:
	if morto:
		return
	if autor is Humano:
		if rng.randf() < 0.28 and vida > 25.0:
			bravo = autor
			falar(["Cê vai ver!", "Vem, então!", "Agora mexeu com a pessoa errada!"][rng.randi() % 3])
		else:
			fugir_de(autor.global_position)
	Som.em("grito", global_position, -4.0, rng.randf_range(0.85, 1.25))


func ao_morrer(autor: Node) -> void:
	if autor is Jogador and Jogo.policia:
		Jogo.policia.crime(1.0, global_position)
	if rng.randf() < 0.7:
		Item.soltar(Jogo.principal, "grana", rng.randi_range(8, 60), global_position + Vector3(0, 0.1, 0))


func ao_levantar() -> void:
	if has_meta("dentro"):
		fixo = "rende" if bravo == null else ""
		boneco.modo = "rende" if bravo == null else "livre"
		return
	solto_ = true
	_canto_perto()


func _physics_process(dt: float) -> void:
	if _corpo(dt):
		if morto and tempo_morto > 14.0:
			queue_free()
		return
	_umidade(dt)
	if fixo != "":
		return
	fuga = maxf(0.0, fuga - dt)
	if bravo:
		_brigar(dt)
		return
	if parado > 0.0:
		parado -= dt
		boneco.vel = 0.0
		if parado <= 0.0 and boneco.modo in ["celular", "fala", "filma"]:
			boneco.modo = "livre"
		return
	var v := 5.6 if fuga > 0.0 else passo * (1.7 if Jogo.clima.chuva > 0.4 else 1.0)
	if not roteiro.is_empty() and fuga <= 0.0:
		_seguir_roteiro(dt)
		return
	if solto_:
		var d := destino_solto - global_position
		d.y = 0.0
		if d.length() < 1.2:
			solto_ = false
			na_calcada(de)
			return
		virar_para(destino_solto, 0.15)
		var alvo := d.normalized() * v
		velocity = Vector3(alvo.x, velocity.y - 14.0 * dt, alvo.z)
		move_and_slide()
		if is_on_floor():
			velocity.y = 0.0
		if get_slide_collision_count() > 1 and rng.randf() < 0.02:
			global_position += Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1))
		boneco.vel = v
		return
	# espera o sinal para atravessar
	if cruza and pd < 1.8 and fuga <= 0.0 and _carro_vindo():
		boneco.vel = 0.0
		return
	pd += v * dt
	if pd >= comp:
		var ant := de
		de = para
		_proximo(ant)
		if fuga <= 0.0 and rng.randf() < 0.14:
			parado = rng.randf_range(3.0, 8.0)
			boneco.modo = ["celular", "livre", "celular", "fala"][rng.randi() % 4]
	_posicionar(dt)
	boneco.vel = v


func _seguir_roteiro(dt: float) -> void:
	var r: Dictionary = roteiro[0]
	if _espera >= 0.0:
		_espera -= dt
		boneco.vel = 0.0
		if r.has("olha"):
			virar_para(r.olha, 0.12)
		if _espera < 0.0:
			boneco.modo = "livre"
			roteiro.pop_front()
			if r.has("faz"):
				(r.faz as Callable).call()
			if roteiro.is_empty() and is_inside_tree() and fixo == "":
				solto_ = true
				_canto_perto()
		return
	var d: Vector3 = r.p - global_position
	d.y = 0.0
	_t_preso += dt
	if d.length() < 0.35 or _t_preso > 14.0:
		_t_preso = 0.0
		_espera = r.get("espera", 0.0)
		boneco.modo = r.get("modo", "livre")
		return
	virar_para(r.p, 0.18)
	var a := d.normalized() * vel_roteiro
	velocity = Vector3(a.x, velocity.y - 14.0 * dt, a.z)
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0
	boneco.vel = vel_roteiro


func _carro_vindo() -> bool:
	for v in Jogo.veiculos:
		if v.linear_velocity.length() < 2.0:
			continue
		var d := global_position - v.global_position
		if d.length() < 26.0 and d.dot(v.linear_velocity) > 0.0:
			return true
	return false


func _brigar(dt: float) -> void:
	if not is_instance_valid(bravo) or bravo.morto or global_position.distance_to(bravo.global_position) > 30.0 or bravo.dirigindo:
		bravo = null
		solto_ = true
		_canto_perto()
		return
	var d := bravo.global_position - global_position
	d.y = 0.0
	virar_para(bravo.global_position, 0.2)
	t_soco -= dt
	var v := Vector3.ZERO
	if d.length() > 1.15:
		v = d.normalized() * 4.6
	elif t_soco <= 0.0:
		t_soco = 0.9
		boneco.golpe = 1.0
		boneco.golpe_lado *= -1.0
		Som.em("soco", global_position, -4.0)
		bravo.ferir(6.0, self, d.normalized() * 1.5)
	velocity = Vector3(v.x, velocity.y - 14.0 * dt, v.z)
	move_and_slide()
	boneco.vel = v.length()


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist := cam.global_position.distance_to(global_position)
	if dist > 75.0 and Engine.get_process_frames() % 3 != get_instance_id() % 3:
		return
	boneco.animar(dt * (3.0 if dist > 75.0 else 1.0))


func esbarrar() -> void:
	if fuga <= 0.0 and parado <= 0.0 and not morto and rng.randf() < 0.5:
		falar(FALAS_ESBARRO[rng.randi() % FALAS_ESBARRO.size()])
		parado = 1.2
