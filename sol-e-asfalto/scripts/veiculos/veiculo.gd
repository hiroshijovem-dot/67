class_name Veiculo
extends RigidBody3D
## Carro/moto com suspensao por raio, pneu com limite de aderencia, dano e explosao.
## Quem dirige so mexe em acel (-1..1), vira (-1..1) e freio_mao.

const CURSO := 0.35
const FOLGA := 0.14
const CORES: Array[Color] = [
	Color(0.78, 0.14, 0.1), Color(0.93, 0.92, 0.88), Color(0.09, 0.1, 0.12), Color(0.1, 0.35, 0.5), Color(0.55, 0.57, 0.58),
	Color(0.95, 0.62, 0.08), Color(0.12, 0.42, 0.36), Color(0.62, 0.5, 0.34), Color(0.4, 0.1, 0.16), Color(0.85, 0.35, 0.12),
]

var tipo := "vereda"
var d: Dictionary
var moto := false
var motorista: Node = null         # Jogador ou Piloto
var acel := 0.0
var vira := 0.0
var freio_mao := false
var buzinando := false
var vida := 1000.0
var destruido := false
var fogo := 0.0
var rodas: Array[Dictionary] = []
var ang_dir := 0.0
var vf := 0.0
var no_chao := 0
var tempo_ar := 0.0
var derrapa := 0.0
var visual := Node3D.new()
var corpo := MeshInstance3D.new()
var mat := ShaderMaterial.new()
var cor := Color.WHITE
var condutor: Pessoa               # boneco visivel (so moto)
var v_ant := Vector3.ZERO
var _vy := 0.0                      # velocidade vertical do quadro anterior
var capotado := 0.0
var parado := 0.0
var na_agua := 0.0
var sirene := false
var missao := false                # nao pode sumir sozinho
var estacionado := false
var de_quem := ""                  # "policia", "colosso", ""
var trancado := false
var luz: SpotLight3D
var clarao: MeshInstance3D
var som_motor: AudioStreamPlayer3D
var som_pneu: AudioStreamPlayer3D
var som_sirene: AudioStreamPlayer3D
var fumaca: CPUParticles3D
var _raio := PhysicsRayQueryParameters3D.new()
var _t := 0.0
var _g := 14.0
static var _mat_clarao: ShaderMaterial


static func criar(tipo_: String, cor_ := Color(0, 0, 0, 0)) -> Veiculo:
	var v := Veiculo.new()
	v.tipo = tipo_
	v.d = Carroceria.MODELOS[tipo_]
	v.moto = v.d.get("moto", false)
	v.cor = cor_ if cor_.a > 0.0 else CORES[randi() % CORES.size()]
	return v


func _ready() -> void:
	mass = d.massa
	collision_layer = 2
	collision_mask = 1 | 2
	can_sleep = false
	continuous_cd = true
	angular_damp = 0.6
	linear_damp = 0.02
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, d.r * (1.0 if not moto else 1.1), 0)
	var fm := PhysicsMaterial.new()
	fm.friction = 0.35
	fm.bounce = 0.12
	physics_material_override = fm
	if moto:
		_forma(Vector3(0.42, 0.75, 1.75), Vector3(0, 0.72, 0))
	else:
		var y0: float = 0.34 + d.get("alto", 0.0)
		var yc: float = d.perfil[2][1]
		_forma(Vector3(d.w - 0.06, yc - y0, d.l - 0.1), Vector3(0, (yc + y0) * 0.5, 0))
		var c: Array = d.cab
		_forma(Vector3(d.w - 0.4, d.teto - yc, (c[2] + c[3] - c[0] - c[1]) * 0.5), Vector3(0, (d.teto + yc) * 0.5, (c[0] + c[1] + c[2] + c[3]) * 0.25))
		if d.has("bau"):
			_forma(Vector3(d.w, d.bau[3] - d.bau[2], d.bau[1] - d.bau[0]), Vector3(0, (d.bau[3] + d.bau[2]) * 0.5, (d.bau[1] + d.bau[0]) * 0.5))
	mat.shader = load("res://shaders/carro.gdshader")
	_pintar()
	add_child(visual)
	corpo.mesh = Carroceria.malha(tipo)
	corpo.material_override = mat
	visual.add_child(corpo)
	var xs := [0.0] if moto else [-d.w * 0.5 + (0.12 if tipo != "caminhao" else 0.18), d.w * 0.5 - (0.12 if tipo != "caminhao" else 0.18)]
	for z: float in [-d.ent * 0.5, d.ent * 0.5]:
		for x: float in xs:
			var m := MeshInstance3D.new()
			m.mesh = Carroceria.roda(tipo)
			m.material_override = mat
			m.position = Vector3(x, d.r, z)
			visual.add_child(m)
			rodas.append({"p": Vector3(x, d.r, z), "frente": z < 0.0, "no": m, "chao": false, "giro": 0.0, "n": Vector3.UP, "x": FOLGA})
	_raio.collision_mask = 1
	_raio.exclude = [get_rid()]
	Jogo.veiculos.append(self)
	if _mat_clarao == null:
		_mat_clarao = ShaderMaterial.new()
		_mat_clarao.shader = load("res://shaders/clarao.gdshader")
		_mat_clarao.set_shader_parameter("forca", 0.75)
	clarao = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.5, 11.0)
	clarao.mesh = pm
	clarao.material_override = _mat_clarao
	clarao.position = Vector3(0, 0.12, -d.l * 0.5 - 4.6)
	clarao.visible = false
	add_child(clarao)


func _exit_tree() -> void:
	Jogo.veiculos.erase(self)


func _forma(t: Vector3, p: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = t
	var c := CollisionShape3D.new()
	c.shape = b
	c.position = p
	add_child(c)


func _pintar() -> void:
	mat.set_shader_parameter("pintura", cor)
	var c2 := Color(0.94, 0.93, 0.89)
	if tipo == "taxi":
		c2 = Color(0.05, 0.32, 0.33)
	mat.set_shader_parameter("pintura2", c2)


func repintar(c: Color) -> void:
	cor = c
	_pintar()


func consertar() -> void:
	vida = 1000.0
	fogo = 0.0
	mat.set_shader_parameter("dano", 0.0)
	if fumaca:
		fumaca.emitting = false


## Acorda um carro estacionado (freeze) para reagir a batidas.
func acordar() -> void:
	if freeze:
		freeze = false
	parado = 0.0


func ocupado() -> bool:
	return motorista != null


func frente() -> Vector3:
	return -global_basis.z


func _physics_process(dt: float) -> void:
	if freeze:
		return
	var b := global_basis
	var up := b.y
	var fr := -b.z
	var v := _sem_catapulta(linear_velocity)
	vf = v.dot(fr)
	var va := absf(vf)
	if motorista == null or destruido:
		acel = 0.0
		vira = 0.0
	_agua(dt)
	# direcao: menos angulo em alta velocidade
	var am: float = lerpf(0.62, 0.095, clampf(va / 38.0, 0.0, 1.0) ** 0.62)
	if moto:
		am = lerpf(0.55, 0.05, clampf(va / 38.0, 0.0, 1.0) ** 0.55)
	ang_dir = move_toward(ang_dir, vira * am, dt * lerpf(3.2, 1.3, clampf(va / 30.0, 0.0, 1.0)))
	var F := 0.0
	var fre := 0.0
	if acel > 0.02:
		if vf > -1.0:
			F = acel * d.forca * (1.0 - clampf(vf / d.vmax, 0.0, 1.0) ** 2.0)
			if vf < 9.0:
				F *= 1.25
		else:
			fre = acel
	elif acel < -0.02:
		if vf > 1.0:
			fre = -acel
		else:
			F = acel * d.forca * 0.6 * (1.0 - clampf(-vf / 11.0, 0.0, 1.0))
	else:
		fre = 0.035 if motorista else 0.5
	var nq := rodas.size()
	var mr := mass / nq
	var k := mr * _g / FOLGA * 0.92
	var c := 2.0 * 0.42 * sqrt(k * mr)
	var espaco := get_world_3d().direct_space_state
	var grip: float = d.grip * (1.0 - 0.22 * Jogo.clima.chuva if Jogo.clima else 1.0)
	no_chao = 0
	derrapa = 0.0
	for r in rodas:
		var o := to_global(r.p + Vector3(0, CURSO, 0))
		var alc: float = CURSO + d.r + FOLGA
		_raio.from = o
		_raio.to = o - up * alc
		var h := espaco.intersect_ray(_raio)
		if h.is_empty() or h.normal.dot(up) < 0.3:
			r.chao = false
			r.x = move_toward(r.x, 0.0, dt * 1.5)
			r.giro += (vf / d.r) * dt
			continue
		no_chao += 1
		r.chao = true
		var x := alc - o.distance_to(h.position)
		r.x = x
		r.n = h.normal
		var braco: Vector3 = h.position - global_position
		var vp := v + angular_velocity.cross(braco - b * center_of_mass)
		var vn: float = vp.dot(h.normal)
		var N := maxf(0.0, k * x - c * vn)
		if x > CURSO and vn < 0.0:
			N += (x - CURSO) * k * 6.0      # batente: segura a pancada, mas nao devolve o tranco
		elif vn > 1.0:
			N *= 0.5
		N = minf(N, mr * _g * 6.0)
		var dw := fr
		if r.frente:
			dw = fr.rotated(up, -ang_dir)
		var lado: Vector3 = dw.cross(h.normal).normalized()
		dw = (h.normal as Vector3).cross(lado).normalized()
		var vl := vp.dot(lado)
		var vd := vp.dot(dw)
		var mu := grip
		if freio_mao and not r.frente:
			mu *= 0.42 if not moto else 0.7
		var fy := -vl * mr / dt * 0.42
		var fx := 0.0
		if moto:
			fx = F if not r.frente else 0.0
		else:
			fx = F * (0.32 if r.frente else 0.68) * 0.5
		if fre > 0.0:
			var alvo := -vd * mr / dt * 0.5
			fx += clampf(alvo, -fre * mr * 17.0, fre * mr * 17.0)
		if freio_mao and not r.frente:
			fx += clampf(-vd * mr / dt * 0.4, -mr * 9.0, mr * 9.0)
		fx -= vd * mr * 0.035
		var lim := mu * N
		var tot := sqrt(fx * fx + fy * fy)
		if tot > lim and tot > 0.0:
			var q := lim / tot
			fx *= q
			fy *= q
			if absf(vl) > 2.2:
				derrapa = maxf(derrapa, clampf((absf(vl) - 2.0) / 6.0, 0.0, 1.0))
		apply_force(h.normal * N, braco)
		# aplica a forca lateral mais perto do centro de massa: carro inclina sem capotar a toa
		var alto: Vector3 = up * (d.r * 0.85)
		apply_force(dw * fx + lado * fy, braco + alto)
		r.giro += (vd / d.r if not (freio_mao and not r.frente) else 0.0) * dt
	if no_chao > 0:
		tempo_ar = 0.0
		apply_central_force(-up * vf * vf * mass * 0.004)
	else:
		tempo_ar += dt
		if motorista is Jogador:
			apply_torque(b.x * -acel * mass * 1.2 + up * -vira * mass * 0.9)
	if moto:
		_equilibrar(dt, b)
	else:
		_desvirar(dt, up)
	_impacto(dt, v)
	_estado(dt)


## Batida amassa, empurra e gira, mas nao catapulta. Rampa sobe aos poucos; pancada sobe de uma vez.
func _sem_catapulta(v: Vector3) -> Vector3:
	var teto := maxf(_vy + 1.8, 2.0) if no_chao > 0 else maxf(_vy + 0.25, 2.6)
	if v.y > teto:
		v.y = teto
		linear_velocity = v
	if angular_velocity.length_squared() > 30.0:
		angular_velocity = angular_velocity.limit_length(5.5)
	_vy = v.y
	return v


## Explosao pode levantar o carro, com limite.
func levantar(vy: float) -> void:
	_vy = maxf(_vy, minf(vy, 7.5))


func _equilibrar(dt: float, b: Basis) -> void:
	var n := Vector3.UP
	var soma := Vector3.ZERO
	for r in rodas:
		if r.chao:
			soma += r.n
	if soma != Vector3.ZERO:
		n = soma.normalized()
	if destruido or (motorista == null and vf < 1.0):
		n = (n + b.x * -0.25).normalized()  # descanso lateral
	var fr := -b.z
	var erro := b.y.cross(n).dot(fr)
	var w := angular_velocity.dot(fr)
	angular_velocity += fr * (erro * 11.0 - w) * minf(1.0, dt * 14.0)
	if no_chao == 0:
		var lat := b.x
		var we := angular_velocity.dot(lat)
		angular_velocity -= lat * we * minf(1.0, dt * 2.0)
	var yaw := angular_velocity.dot(b.y)
	var inc := clampf(atan(yaw * vf / _g), -0.75, 0.75)
	visual.rotation.z = lerpf(visual.rotation.z, inc, 1.0 - exp(-9.0 * dt))


func _desvirar(dt: float, up: Vector3) -> void:
	if up.y < 0.35 and linear_velocity.length() < 3.0:
		capotado += dt
		if capotado > 1.4:
			capotado = 0.0
			var y := atan2(global_basis.z.x, global_basis.z.z)
			global_transform = Transform3D(Basis(Vector3.UP, y), global_position + Vector3(0, 0.9, 0))
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			v_ant = Vector3.ZERO
	else:
		capotado = 0.0


func _impacto(_dt: float, v: Vector3) -> void:
	var dv := v_ant - v
	v_ant = v
	var up := global_basis.y
	var vert := absf(dv.dot(up))
	var forca := (dv - up * dv.dot(up)).length() + maxf(0.0, vert - 5.5) * 0.6
	if forca > 2.6 and _t > 0.5:
		var forte := clampf(forca / 16.0, 0.08, 1.0)
		if forca > 4.5:
			var q := (forca - 3.0) * 26.0
			# quem faz percurso de missao so sofre de verdade quando a jogadora esta por perto
			if motorista is Piloto and motorista.modo != "transito" and Jogo.jogador and Jogo.jogador.global_position.distance_to(global_position) > 9.0:
				q *= 0.12
			ferir(q, null)
		if Jogo.efeitos:
			Jogo.efeitos.batida(global_position + up * 0.5 - dv.normalized() * d.l * 0.4 * -1.0, forte)
		Som.em("batida_forte" if forte > 0.45 else "batida", global_position, linear_to_db(0.35 + forte))
		if motorista is Jogador:
			Jogo.camera.tremer(forte * 0.6)
			if moto and forca > 9.0:
				motorista.cair_da_moto(v_ant * 0.6 + dv * 0.7)
			elif forca > 12.0:
				motorista.ferir((forca - 12.0) * 2.2, null, Vector3.ZERO)
		if motorista is Piloto:
			motorista.bateu(forca)


func ferir(q: float, autor: Node) -> void:
	if destruido:
		return
	acordar()
	vida -= q
	mat.set_shader_parameter("dano", clampf(1.0 - vida / 1000.0, 0.0, 1.0) * 0.9)
	if motorista is Piloto:
		motorista.atacado(autor)
	if vida < 420.0 and fumaca == null and Jogo.efeitos:
		fumaca = Jogo.efeitos.fumaca_motor()
		fumaca.position = Vector3(0, d.perfil[1][1] if d.has("perfil") else 0.6, -d.l * 0.36)
		add_child(fumaca)
	if fumaca:
		fumaca.emitting = vida < 420.0
		fumaca.color = Color(0.75, 0.75, 0.75, 0.5) if vida > 180.0 else Color(0.12, 0.11, 0.1, 0.8)
	if vida <= 0.0 and fogo <= 0.0:
		fogo = 4.0
		vida = 0.0


func _estado(dt: float) -> void:
	_t += dt
	if fogo > 0.0 and not destruido:
		fogo -= dt
		if Jogo.efeitos and int(_t * 14.0) != int((_t - dt) * 14.0):
			Jogo.efeitos.chama(global_position + fr_motor())
		if fogo <= 0.0:
			explodir()
	# derruba postes, lixeiras, etc.
	var sp := linear_velocity.length()
	if sp > 2.0:
		Jogo.efeitos.quebrar_perto(self, sp)
	# estacionado sem ninguem: congela para economizar
	if motorista == null and sp < 0.25 and angular_velocity.length() < 0.25 and no_chao > 0:
		parado += dt
		if parado > 1.0:
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			freeze = true
	else:
		parado = 0.0


func fr_motor() -> Vector3:
	return global_basis * Vector3(0, 0.8, -d.l * 0.34)


func explodir() -> void:
	if destruido:
		return
	destruido = true
	fogo = 0.0
	acordar()
	mat.set_shader_parameter("dano", 1.0)
	cor = Color(0.05, 0.045, 0.04)
	_pintar()
	sirene = false
	levantar(6.5)
	apply_central_impulse(Vector3(randf_range(-1, 1), 6.5, randf_range(-1, 1)) * mass)
	apply_torque_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * mass * 2.0)
	var p := global_position + Vector3(0, 0.6, 0)
	if motorista is Jogador:
		motorista.sair_do_carro(true)
		motorista.ferir(200.0, null, Vector3.UP * 6.0)
	elif motorista is Piloto:
		motorista.morrer_dentro()
	Jogo.efeitos.explosao(p, 7.5, 420.0, self)


func _agua(dt: float) -> void:
	var fundo := global_position.y + 0.5
	if fundo > Cidade.MAR:
		na_agua = maxf(0.0, na_agua - dt)
		return
	na_agua += dt
	acel = 0.0
	apply_central_force(Vector3.UP * mass * _g * clampf(1.05 - na_agua * 0.12, 0.35, 1.05))
	linear_velocity *= 1.0 - minf(1.0, dt * 1.8)
	angular_velocity *= 1.0 - minf(1.0, dt * 1.5)
	if na_agua > 0.05 and na_agua - dt <= 0.05:
		Som.em("agua", global_position, 2.0)
		Jogo.efeitos.respingo(global_position)
	if na_agua > 1.6:
		if motorista is Jogador:
			motorista.sair_do_carro(true)
		elif motorista is Piloto:
			motorista.morrer_dentro()
		vida = 0.0
		destruido = true


func _process(dt: float) -> void:
	for r in rodas:
		var n: MeshInstance3D = r.no
		n.position.y = r.p.y + clampf(r.x - FOLGA, -FOLGA, CURSO * 0.5)
		n.basis = Basis(Vector3.UP, -ang_dir if r.frente else 0.0) * Basis(Vector3.RIGHT, -r.giro)
	var cam := get_viewport().get_camera_3d()
	if cam == null or Jogo.clima == null:
		return
	var dist := cam.global_position.distance_to(global_position)
	var liga := Jogo.clima.noite > 0.3 and motorista != null and not destruido
	mat.set_shader_parameter("farol", 1.0 if liga else 0.0)
	mat.set_shader_parameter("freio", 1.0 if (acel < -0.1 and vf > 0.5) or (freio_mao and motorista != null) else 0.0)
	mat.set_shader_parameter("sirene", 1.0 if sirene else 0.0)
	clarao.visible = liga and no_chao > 0 and dist < 160.0
	if motorista is Jogador:
		if luz == null:
			luz = SpotLight3D.new()
			luz.spot_range = 42.0
			luz.spot_angle = 34.0
			luz.light_energy = 9.0
			luz.light_color = Color(1, 0.93, 0.78)
			luz.position = Vector3(0, 0.75, -d.l * 0.5)
			luz.rotation.x = -0.1
			add_child(luz)
		luz.visible = liga
	elif luz:
		luz.visible = false
	if condutor:
		condutor.inclina = visual.rotation.z
		condutor.animar(dt)
	_sons(dt, dist)


func _sons(dt: float, dist: float) -> void:
	var perto := dist < 60.0
	if motorista != null and not destruido and perto:
		if som_motor == null:
			som_motor = Som.fonte("motor_moto" if moto else ("motor_grave" if tipo in ["caminhao", "jangada", "mandacaru"] else "motor"), self, 9.0)
		if not som_motor.playing:
			som_motor.play()
		var va := absf(vf)
		# marchas de mentirinha: o giro sobe e cai
		var m := fmod(va / d.vmax * 4.6, 1.0) if va > 2.0 else 0.0
		var rpm: float = 0.55 + absf(acel) * 0.18 + m * 0.75 + va / d.vmax * 0.35
		som_motor.pitch_scale = lerpf(som_motor.pitch_scale, rpm, 1.0 - exp(-8.0 * dt))
		som_motor.volume_db = -11.0 + absf(acel) * 5.0 + (0.0 if motorista is Jogador else -5.0)
	elif som_motor and som_motor.playing:
		som_motor.stop()
	if derrapa > 0.12 and perto:
		if som_pneu == null:
			som_pneu = Som.fonte("pneu", self, 8.0)
		if not som_pneu.playing:
			som_pneu.play(randf())
		som_pneu.volume_db = linear_to_db(derrapa * 0.7)
		for r in rodas:
			if r.chao and (not r.frente or derrapa > 0.5):
				Jogo.efeitos.marca_pneu(to_global(r.p) - r.n * (d.r - 0.03), global_basis, r.n)
	elif som_pneu and som_pneu.playing:
		som_pneu.stop()
	if sirene and dist < 190.0:
		if som_sirene == null:
			som_sirene = Som.fonte("sirene", self, 22.0)
		if not som_sirene.playing:
			som_sirene.play()
	elif som_sirene and som_sirene.playing:
		som_sirene.stop()


func buzinar() -> void:
	if not buzinando:
		buzinando = true
		Som.em("buzina_moto" if moto else "buzina", global_position, -2.0, randf_range(0.94, 1.06))
		get_tree().create_timer(0.55).timeout.connect(func() -> void: buzinando = false)


## Coloca/tira o boneco visivel na moto.
func por_condutor(aparencia: Dictionary, chave := "") -> void:
	if not moto or condutor:
		return
	condutor = Pessoa.new()
	condutor.montar(aparencia, chave)
	condutor.modo = "moto"
	condutor.position = Vector3(0, -0.12, 0.2)
	visual.add_child(condutor)


func tirar_condutor() -> void:
	if condutor:
		condutor.queue_free()
		condutor = null


## Ponto livre ao lado do carro para alguem descer.
func porta(lado := -1.0) -> Vector3:
	var esp := get_world_3d().direct_space_state
	for s: float in [lado, -lado]:
		var p: Vector3 = global_position + global_basis.x * s * (d.w * 0.5 + 0.7) + Vector3(0, 0.9, 0)
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), p + global_basis.x * s * 0.4, 1)
		if esp.intersect_ray(q).is_empty():
			return p
	return global_position + Vector3(0, d.teto + 1.0, 0)
