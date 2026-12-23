class_name Humano
extends CharacterBody3D
## Base de toda pessoa: vida, tombo, morte e boneco animado.

enum { DE_PE, TOMBO, CHAO, LEVANTA }

var boneco: Pessoa
var aparencia := {}
var chave := ""
var vida := 100.0
var vida_max := 100.0
var morto := false
var estado := DE_PE
var t_estado := 0.0
var giro := Vector3.ZERO
var dirigindo := false
var forma := CollisionShape3D.new()
var tempo_morto := 0.0
var imune := 0.0
# agua na roupa e rastro dos pes
var agua := 0.0               # 1 = pingando, 0 = seca
var agua_h := 0.0             # ate onde molhou (m)
var _t_agua := 0.0
var _gotas: CPUParticles3D
var _pe := 1.0
var _ult_pe := Vector3.INF


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	var c := CapsuleShape3D.new()
	c.radius = 0.3
	c.height = 1.72
	forma.shape = c
	forma.position.y = 0.87
	add_child(forma)
	boneco = Pessoa.new()
	boneco.montar(aparencia, chave)
	add_child(boneco)
	Jogo.pessoas.append(self)


func _exit_tree() -> void:
	Jogo.pessoas.erase(self)


func vel_mundo() -> Vector3:
	return velocity


func virar_para(p: Vector3, k := 1.0) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), k)


func ferir(q: float, autor: Node, empurrao := Vector3.ZERO) -> void:
	if morto:
		return
	vida -= q
	if vida <= 0.0:
		vida = 0.0
		morto = true
		derrubar(empurrao + Vector3(0, 1.5, 0))
		ao_morrer(autor)
	elif empurrao.length() > 6.0:
		derrubar(empurrao)
	ao_ferir(autor, q)


func ao_ferir(_autor: Node, _q: float) -> void:
	pass


func ao_morrer(_autor: Node) -> void:
	pass


func derrubar(imp: Vector3) -> void:
	estado = TOMBO
	t_estado = 0.0
	velocity = imp
	giro = Vector3(randf_range(4.0, 8.0) * signf(randf() - 0.5), randf_range(-3, 3), 0) * clampf(imp.length() / 9.0, 0.25, 1.4)
	boneco.modo = "mole"
	boneco.armado = false


## Atropelamento: chamado por veiculos em movimento. Ver Transito._atropelar.
func atropelado(v: Veiculo, sp: float) -> void:
	if imune > 0.0:
		return
	imune = 0.8
	var lado := (global_position - v.global_position)
	lado.y = 0.0
	var imp := v.linear_velocity * 0.75 + lado.normalized() * 2.0 + Vector3(0, clampf(sp * 0.28, 1.5, 6.5), 0)
	Som.em("tombo", global_position, 0.0)
	var autor: Node = v.motorista if v.motorista is Jogador else null
	ferir(maxf(0.0, sp - 3.5) * 5.2, autor, imp if sp > 3.0 else imp * 0.5)
	if estado == DE_PE and sp > 2.5:
		derrubar(imp)


## Molha e seca a roupa. Entrou no mar ate o joelho, molha ate o joelho.
func _umidade(dt: float) -> void:
	_t_agua -= dt
	if _t_agua > 0.0:
		return
	_t_agua = 0.2
	var fundo := Cidade.MAR - global_position.y
	var no_mar := fundo > 0.12 and fundo < 6.0
	if no_mar:
		agua = 1.0
		agua_h = maxf(agua_h if agua > 0.0 else 0.0, 2.2 if fundo > 1.15 or estado != DE_PE else fundo + 0.1)
	elif Jogo.clima.chuva > 0.4 and not has_meta("dentro") and (Jogo.interiores.dentro == null or not Jogo.interiores.dentro.dentro(global_position)) and not dirigindo:
		if agua < 0.7:
			agua = minf(0.7, agua + 0.2 * 0.12)
			agua_h = 2.2
	elif agua > 0.0:
		# sol forte seca mais rapido; correr tambem
		agua = maxf(0.0, agua - 0.2 / (34.0 if Jogo.clima.noite < 0.4 else 55.0))
	if agua <= 0.0:
		if agua_h > 0.0:
			agua_h = 0.0
			boneco.molhar(0.0)
		if _gotas:
			_gotas.queue_free()
			_gotas = null
		return
	boneco.molhar(agua, agua_h / boneco.escala)
	if _gotas == null and agua > 0.35 and not no_mar and visible:
		_gotas = Jogo.efeitos.gotas(self)
	if _gotas:
		_gotas.emitting = agua > 0.35 and not no_mar and boneco.visible


## Marca os pes no chao: fundo na areia, pegada de agua no cimento.
func _rastro() -> void:
	if estado != DE_PE or dirigindo:
		return
	var p := global_position
	if _ult_pe != Vector3.INF and p.distance_squared_to(_ult_pe) < (0.36 if boneco.vel < 3.0 else 0.9):
		return
	var ant := _ult_pe
	_ult_pe = p
	if ant == Vector3.INF or ant.distance_squared_to(p) > 9.0:
		return
	_pe = -_pe
	Jogo.efeitos.pegada(p, p - ant, _pe, agua)


## Cuida do tombo. Devolve true enquanto a pessoa nao controla o corpo.
func _corpo(dt: float) -> bool:
	imune = maxf(0.0, imune - dt)
	if estado == DE_PE:
		return false
	t_estado += dt
	var g := 14.0
	match estado:
		TOMBO:
			velocity.y -= g * dt
			boneco.rotation.x += giro.x * dt
			boneco.rotation.y += giro.y * dt
			boneco.position.y = 0.55
			var c := move_and_slide()
			if c and is_on_floor():
				velocity.x *= 1.0 - minf(1.0, dt * 4.5)
				velocity.z *= 1.0 - minf(1.0, dt * 4.5)
				giro *= 1.0 - minf(1.0, dt * 6.0)
				if Vector2(velocity.x, velocity.z).length() < 1.4 and t_estado > 0.35:
					estado = CHAO
					t_estado = 0.0
					boneco.modo = "caido"
			if t_estado > 6.0:
				estado = CHAO
				t_estado = 0.0
				boneco.modo = "caido"
		CHAO:
			var alvo := PI * 0.5 if sin(boneco.rotation.x) >= 0.0 else -PI * 0.5
			boneco.rotation.x = lerp_angle(boneco.rotation.x, alvo, 1.0 - exp(-10.0 * dt))
			boneco.position.y = lerpf(boneco.position.y, 0.17, 1.0 - exp(-10.0 * dt))
			velocity = Vector3(0, velocity.y - g * dt, 0)
			if not is_on_floor():
				move_and_slide()
			if morto:
				tempo_morto += dt
			elif t_estado > 1.1:
				estado = LEVANTA
				t_estado = 0.0
				boneco.modo = "levanta"
				rotation.y += boneco.rotation.y
				boneco.rotation.y = 0.0
		LEVANTA:
			boneco.rotation.x = lerp_angle(boneco.rotation.x, 0.0, 1.0 - exp(-7.0 * dt))
			boneco.position.y = lerpf(boneco.position.y, 0.0, 1.0 - exp(-8.0 * dt))
			if t_estado > 0.75:
				estado = DE_PE
				boneco.rotation.x = 0.0
				boneco.position.y = 0.0
				boneco.modo = "livre"
				velocity = Vector3.ZERO
				ao_levantar()
	return true


func ao_levantar() -> void:
	pass


func falar(t: String, dur := 2.6) -> void:
	if has_node("balao"):
		get_node("balao").free()
	var l := Label3D.new()
	l.name = "balao"
	l.text = t
	l.font = load("res://fontes/barlow.woff2")
	l.font_size = 44
	l.pixel_size = 0.0055
	l.outline_size = 14
	l.outline_modulate = Color(0.05, 0.12, 0.14, 0.9)
	l.modulate = Color(1, 0.97, 0.88)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.15, 0)
	l.visibility_range_end = 28.0
	add_child(l)
	Jogo.sumir(l, dur)
