class_name Combatente
extends Humano
## Policial ou capanga da Colosso: persegue a pe, prende, soca ou atira.

var lado := "policia"       # "policia" ou "colosso"
var arma := "pistola"
var alvo: Humano
var atira := true
var alcance := 24.0
var t_tiro := 1.0
var t_soco := 0.0
var prende := 0.0
var alerta := true
var guarda := Vector3.INF   # posto de guarda (capanga so ataca quando o jogador chega perto)
var visao := 30.0
var desvia := 0.0
var t_desvia := 0.0
var rajadas := 0
var velmax := 5.4
var ve := false
var _t_ve := 0.0
var pontaria := 1.0
var ao_cair := Callable()


func _ready() -> void:
	chave = "policial" if lado == "policia" else "capanga"
	if aparencia.is_empty():
		aparencia = Pessoa.FIXOS[chave]
	super()
	vida = 90.0
	alerta = guarda == Vector3.INF
	if arma != "punho":
		boneco.arma_mi.mesh = Armas.malha(arma)
	t_tiro = randf_range(0.8, 1.8)


func ao_ferir(_a: Node, _q: float) -> void:
	alerta = true
	if lado == "colosso":
		for h in Jogo.pessoas:
			if h is Combatente and h.lado == lado and h.global_position.distance_to(global_position) < 22.0:
				h.alerta = true


func ao_morrer(autor: Node) -> void:
	if autor is Jogador and lado == "policia" and Jogo.policia:
		Jogo.policia.crime(1.6, global_position, true)
	if ao_cair.is_valid():
		ao_cair.call()
	if arma != "punho":
		Item.soltar(Jogo.principal, arma, 14 if arma == "pistola" else 30, global_position + Vector3(0.4, 0.1, 0))
	if randf() < 0.5:
		Item.soltar(Jogo.principal, "grana", randi_range(20, 70), global_position + Vector3(-0.4, 0.1, 0))
	boneco.arma_mi.visible = false


func _physics_process(dt: float) -> void:
	if _corpo(dt):
		return
	alvo = Jogo.jogador
	if alvo == null or alvo.morto:
		_andar(Vector3.ZERO, dt)
		boneco.armado = false
		return
	var pa := alvo.global_position
	var d := pa - global_position
	var dist := d.length()
	_t_ve -= dt
	if _t_ve <= 0.0:
		_t_ve = 0.25
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), pa + Vector3(0, 1.1, 0), 1)
		ve = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if not alerta:
		boneco.armado = false
		if dist < visao * (0.55 if alvo.dirigindo else 1.0) and ve:
			alerta = true
			falar(["Ei! Área da Colosso!", "É ela! Pega!", "Quem deixou entrar?!"][randi() % 3])
			ao_ferir(null, 0.0)
		_andar(Vector3.ZERO, dt)
		return
	virar_para(pa, 0.18)
	var pode_atirar := atira and arma != "punho" and ve and dist < alcance
	var mov := Vector3.ZERO
	var perto := 1.3
	if pode_atirar:
		perto = 9.0 if lado == "colosso" else 7.0
	if dist > perto or not ve:
		mov = d.normalized() * velmax
	elif pode_atirar and rajadas <= 0:
		mov = global_basis.x * sin(Time.get_ticks_msec() * 0.001 + get_instance_id() % 7) * 1.6
	_andar(mov, dt)
	boneco.armado = pode_atirar
	boneco.mira = clampf(atan2(d.y + 0.1, Vector2(d.x, d.z).length()), -0.7, 0.7)
	if pode_atirar:
		t_tiro -= dt
		if t_tiro <= 0.0:
			if rajadas <= 0:
				rajadas = randi_range(1, 3) if arma == "pistola" else randi_range(4, 7)
			rajadas -= 1
			t_tiro = (0.32 if arma == "pistola" else 0.1) if rajadas > 0 else randf_range(0.9, 1.9)
			var erro := lerpf(0.35, 1.5, clampf(dist / alcance, 0.0, 1.0)) * pontaria
			if alvo.vel_mundo().length() > 5.0:
				erro *= 1.7
			var p := pa + Vector3(randf_range(-erro, erro), 1.0 + randf_range(-erro, erro) * 0.6, randf_range(-erro, erro))
			boneco.recuo_tiro = 1.0
			Armas.disparar(self, global_position + Vector3(0, 1.4, 0) - global_basis.z * 0.65, p, arma, 5.0 if arma == "pistola" else 3.0)
	elif dist < 1.6 and not alvo.dirigindo:
		if lado == "policia" and Jogo.policia.nivel <= 2:
			prende += dt
			if prende > 1.3 and alvo.estado == DE_PE and alvo.vel_mundo().length() < 3.0:
				Jogo.jogador.preso()
				prende = 0.0
		else:
			t_soco -= dt
			if t_soco <= 0.0:
				t_soco = 0.8
				boneco.golpe = 1.0
				boneco.golpe_lado *= -1.0
				Som.em("soco", global_position, -3.0)
				alvo.ferir(8.0, self, d.normalized() * 2.0)
	else:
		prende = maxf(0.0, prende - dt * 2.0)
	# policial tenta arrancar o jogador de carro parado
	if lado == "policia" and alvo.dirigindo and dist < 3.0 and Jogo.jogador.carro and Jogo.jogador.carro.linear_velocity.length() < 1.5:
		prende += dt * 0.8
		if prende > 1.6:
			prende = 0.0
			Jogo.jogador.preso()


func _andar(mov: Vector3, dt: float) -> void:
	mov.y = 0.0
	t_desvia -= dt
	if mov.length() > 0.5:
		if t_desvia <= 0.0:
			t_desvia = 0.2
			var o := global_position + Vector3(0, 0.7, 0)
			var esp := get_world_3d().direct_space_state
			var melhor := 0.0
			for a: float in [0.0, 0.55, -0.55, 1.15, -1.15, 1.8, -1.8]:
				var dir := mov.normalized().rotated(Vector3.UP, a)
				if esp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 2.4, 1)).is_empty():
					melhor = a
					break
			# mantem o lado escolhido para nao ficar oscilando
			if melhor != 0.0 and desvia != 0.0 and signf(melhor) != signf(desvia) and randf() < 0.85:
				melhor = -melhor
			desvia = melhor
		mov = mov.rotated(Vector3.UP, desvia)
	velocity.x = lerpf(velocity.x, mov.x, 0.2)
	velocity.z = lerpf(velocity.z, mov.z, 0.2)
	velocity.y = velocity.y - 14.0 * dt if not is_on_floor() else -0.5
	move_and_slide()
	boneco.vel = Vector2(velocity.x, velocity.z).length()


func _process(dt: float) -> void:
	boneco.animar(dt)
