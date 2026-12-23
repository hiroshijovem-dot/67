class_name Efeitos
extends Node3D
## Particulas, explosoes, marcas de pneu, tracantes, objetos quebrados e itens no chao.

const MARCAS := 420

var mm := MultiMesh.new()
var _im := 0
var _ult := {}
var _mat_fumaca: StandardMaterial3D
var _mat_faisca: StandardMaterial3D
var _mat_solido: ShaderMaterial
var tracos: Array = []


func _ready() -> void:
	_mat_fumaca = _mat_part(false)
	_mat_faisca = _mat_part(true)
	_mat_solido = ShaderMaterial.new()
	_mat_solido.shader = load("res://shaders/solido.gdshader")
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := PlaneMesh.new()
	q.size = Vector2(0.2, 0.75)
	mm.mesh = q
	mm.instance_count = MARCAS
	for i in MARCAS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.02, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-900, -50, -900), Vector3(1800, 200, 1800))
	add_child(mi)
	_criar_pegadas()


func _mat_part(soma: bool) -> StandardMaterial3D:
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.width = 48
	g.height = 48
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.55, Color(1, 1, 1, 0.65))
	g.gradient = gr
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = g
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if soma:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _solta(p: Vector3, qtd: int, vida: float, tam: Vector2, vel: Vector2, cor: Color, soma := false, grav := Vector3(0, -9, 0), abre := 180.0, dir := Vector3.UP) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = qtd
	c.lifetime = vida
	c.direction = dir
	c.spread = abre
	c.initial_velocity_min = vel.x
	c.initial_velocity_max = vel.y
	c.gravity = grav
	c.scale_amount_min = tam.x
	c.scale_amount_max = tam.y
	var q := QuadMesh.new()
	q.material = _mat_faisca if soma else _mat_fumaca
	c.mesh = q
	c.color = cor
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = g
	add_child(c)
	c.global_position = p
	c.emitting = true
	Jogo.sumir(c, vida + 0.6)
	return c


func batida(p: Vector3, forca: float) -> void:
	_solta(p, int(6 + forca * 22), 0.45, Vector2(0.03, 0.09), Vector2(3, 10), Color(1.0, 0.75, 0.3), true)
	if forca > 0.3:
		_solta(p, 6, 0.9, Vector2(0.5, 1.2), Vector2(0.5, 2.0), Color(0.6, 0.57, 0.52, 0.4), false, Vector3(0, 0.6, 0))


func poeira(p: Vector3, qtd := 4) -> void:
	_solta(p, qtd, 0.7, Vector2(0.3, 0.7), Vector2(0.4, 1.4), Color(0.7, 0.62, 0.5, 0.35), false, Vector3(0, 0.5, 0))


func impacto(p: Vector3, n: Vector3, gente := false) -> void:
	if gente:
		_solta(p, 8, 0.4, Vector2(0.05, 0.12), Vector2(1, 4), Color(0.95, 0.85, 0.4, 0.9), true, Vector3(0, -6, 0), 60.0, n)
	else:
		_solta(p, 7, 0.3, Vector2(0.03, 0.07), Vector2(2, 7), Color(1, 0.8, 0.4), true, Vector3(0, -9, 0), 50.0, n)
		_solta(p, 3, 0.6, Vector2(0.15, 0.4), Vector2(0.3, 1.2), Color(0.6, 0.57, 0.52, 0.5), false, Vector3(0, 0.4, 0), 40.0, n)


func respingo(p: Vector3) -> void:
	p.y = Cidade.MAR + 0.1
	_solta(p, 26, 0.9, Vector2(0.2, 0.6), Vector2(3, 8), Color(0.85, 0.95, 1.0, 0.7), false, Vector3(0, -12, 0), 35.0)


func chama(p: Vector3) -> void:
	_solta(p, 4, 0.6, Vector2(0.4, 1.0), Vector2(0.5, 2.0), Color(1.0, 0.5, 0.12, 0.9), true, Vector3(0, 5, 0), 40.0)


func fumaca_motor() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 14
	c.lifetime = 1.4
	c.direction = Vector3.UP
	c.spread = 14.0
	c.initial_velocity_min = 1.0
	c.initial_velocity_max = 2.0
	c.gravity = Vector3(0, 1.2, 0)
	c.scale_amount_min = 0.35
	c.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.material = _mat_fumaca
	c.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.7))
	g.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = g
	return c


func explosao(p: Vector3, raio: float, dano: float, origem: Node) -> void:
	Som.em("explosao", p, 8.0, randf_range(0.9, 1.05), 40.0)
	_solta(p, 26, 0.6, Vector2(1.2, 3.4), Vector2(3, 11), Color(1.0, 0.55, 0.15), true, Vector3(0, 3, 0))
	_solta(p, 12, 0.35, Vector2(2.0, 4.0), Vector2(1, 5), Color(1.0, 0.9, 0.6), true, Vector3.ZERO)
	_solta(p, 18, 2.6, Vector2(1.6, 3.8), Vector2(1, 5), Color(0.13, 0.12, 0.12, 0.75), false, Vector3(0, 2.4, 0))
	_solta(p, 30, 1.1, Vector2(0.06, 0.18), Vector2(8, 20), Color(1.0, 0.7, 0.25), true, Vector3(0, -14, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.6, 0.25)
	l.light_energy = 12.0
	l.omni_range = 26.0
	add_child(l)
	l.global_position = p + Vector3(0, 1.5, 0)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
	if Jogo.camera:
		Jogo.camera.tremer(clampf(1.3 - Jogo.camera.global_position.distance_to(p) / 45.0, 0.0, 1.0))
	for ve: Veiculo in Jogo.veiculos.duplicate():
		if ve == origem:
			continue
		var d := ve.global_position.distance_to(p)
		if d < raio * 1.25:
			var f := 1.0 - d / (raio * 1.25)
			ve.acordar()
			ve.levantar(5.0 * f + 1.0)
			ve.apply_impulse(((ve.global_position - p).normalized() + Vector3(0, 0.8, 0)) * ve.mass * 7.0 * f, Vector3(randf_range(-0.5, 0.5), 0.2, randf_range(-0.5, 0.5)))
			ve.ferir(dano * (0.35 + f) * 1.5, origem)
	for h: Humano in Jogo.pessoas.duplicate():
		var d := h.global_position.distance_to(p)
		if d < raio:
			var f := 1.0 - d / raio
			h.ferir(dano * (0.12 + f * 0.6), origem, ((h.global_position - p).normalized() + Vector3(0, 0.9, 0)) * 11.0 * (0.4 + f))
	for o in get_tree().get_nodes_in_group("alvos"):
		if o != origem and o.global_position.distance_to(p) < raio:
			(o.get_meta("alvo") as Callable).call(dano)
	assustar(p, 60.0)


## Barulho perigoso: pedestres e motoristas por perto fogem.
func assustar(p: Vector3, raio: float) -> void:
	for h in Jogo.pessoas:
		if h is Pedestre and h.global_position.distance_to(p) < raio:
			h.fugir_de(p)
	for ve in Jogo.veiculos:
		if ve.motorista is Piloto and ve.motorista.modo == "transito" and ve.global_position.distance_to(p) < raio * 0.7:
			ve.motorista.medo = 9.0


func traco(a: Vector3, b: Vector3) -> void:
	var m := Malha.new()
	m.tubo(a, b, 0.012, 4, Color(1.0, 0.9, 0.55, 0.0), 0.02)
	var mi := MeshInstance3D.new()
	mi.mesh = m.malha()
	mi.material_override = _mat_solido
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	Jogo.sumir(mi, 0.045)


func clarao_tiro(p: Vector3, dir: Vector3) -> void:
	_solta(p + dir * 0.12, 3, 0.07, Vector2(0.18, 0.42), Vector2(0.5, 2.5), Color(1.0, 0.8, 0.4), true, Vector3.ZERO, 12.0, dir)


## Pegadas: cova na areia ou agua no cimento. Somem aos poucos.
const PEGADAS := 520
var _pg := MultiMesh.new()
var _pg_i := 0
var _pg_v: Array = []            # {i, n, k, dur, xf}


func _criar_pegadas() -> void:
	var m := Malha.new()
	# sola e calcanhar, com borda levantada de areia: alfa do vertice = quanto escurece
	for q: Array in [[Vector3(0, 0, -0.055), 0.058, 0.088], [Vector3(0, 0, 0.085), 0.043, 0.05]]:
		var n := 10
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var pa: Vector3 = q[0] + Vector3(cos(a) * q[1], 0, sin(a) * q[2])
			var pb: Vector3 = q[0] + Vector3(cos(b) * q[1], 0, sin(b) * q[2])
			m.tri(q[0], pb, pa, Color(1, 1, 1, 1))
	_pg.transform_format = MultiMesh.TRANSFORM_3D
	_pg.use_colors = true
	_pg.mesh = m.malha()
	_pg.instance_count = PEGADAS
	for i in PEGADAS:
		_pg.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.75
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _pg
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-900, -50, -900), Vector3(1800, 200, 1800))
	add_child(mi)
	_pg_v.resize(PEGADAS)


## Areia em volta do ponto? A praia comeca depois do calcadao.
static func na_areia(p: Vector3) -> bool:
	return p.z > 200.0 and Cidade.unwarp(Vector2(p.x, p.z)).y > Cidade.limite().end.y - 0.5


func pegada(p: Vector3, dir: Vector3, lado: float, agua: float) -> void:
	var areia := na_areia(p)
	if not areia and agua < 0.15 or p.y < Cidade.MAR + 0.02:
		return
	if Jogo.camera and Jogo.camera.global_position.distance_squared_to(p) > 2500.0:
		return
	dir.y = 0.0
	dir = dir.normalized()
	var ld := dir.cross(Vector3.UP)
	var q := p + ld * lado * 0.105
	var n := Vector3.UP
	if areia:
		var u := Cidade.unwarp(Vector2(q.x, q.z))
		q.y = Jogo.mundo.altura_malha(u)
		var dx := Jogo.mundo.altura_malha(u + Vector2(0.4, 0)) - q.y
		var dz := Jogo.mundo.altura_malha(u + Vector2(0, 0.4)) - q.y
		n = Vector3(-dx / 0.4, 1, -dz / 0.4).normalized()
		if absf(q.y - p.y) > 0.4:
			return
	var z := -dir.slide(n).normalized()
	var xf := Transform3D(Basis(n.cross(z), n, z), q + n * 0.014)
	var i := _pg_i % PEGADAS
	_pg_i += 1
	_pg.set_instance_transform(i, xf)
	var molhada := agua > 0.15
	var c := Color(0.33, 0.22, 0.12, 0.8) if areia else Color(0.05, 0.055, 0.06, 0.5 * agua)
	if areia and molhada:
		c = Color(0.22, 0.14, 0.08, 0.85)
	# perto da agua a onda apaga logo; na areia seca dura bem mais
	var dur := 14.0 if not areia else (9.0 if q.y < Cidade.MAR + 0.25 else 95.0)
	_pg.set_instance_color(i, c)
	_pg_v[i] = {"c": c, "t": 0.0, "dur": dur}


var _pg_t := 0.0
func _physics_process(dt: float) -> void:
	_pg_t += dt
	if _pg_t < 0.5:
		return
	for i in PEGADAS:
		var v: Variant = _pg_v[i]
		if v == null:
			continue
		v.t += _pg_t
		var k: float = v.t / v.dur
		if k >= 1.0:
			_pg_v[i] = null
			_pg.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		elif k > 0.45:
			var c: Color = v.c
			_pg.set_instance_color(i, Color(c, c.a * (1.0 - (k - 0.45) / 0.55)))
	_pg_t = 0.0


## Pingos que caem da roupa encharcada.
func gotas(dono: Node3D) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 16
	c.lifetime = 0.55
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.24, 0.5, 0.16)
	c.position = Vector3(0, 0.95, 0)
	c.direction = Vector3.DOWN
	c.spread = 12.0
	c.initial_velocity_min = 0.1
	c.initial_velocity_max = 0.6
	c.gravity = Vector3(0, -9.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.045)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.85, 0.95, 1.0, 0.75)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = mt
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dono.add_child(c)
	return c


func marca_pneu(p: Vector3, b: Basis, n: Vector3) -> void:
	var k := Vector2i(int(p.x * 2.0), int(p.z * 2.0))
	if _ult.get(k, -999) > _im - 200 and _ult.has(k):
		return
	_ult[k] = _im
	if _ult.size() > 600:
		_ult.clear()
	var fr := b.z.slide(n).normalized()
	mm.set_instance_transform(_im % MARCAS, Transform3D(Basis(n.cross(fr), n, fr), p + n * 0.012))
	_im += 1


# ------------------------------------------------------------- objetos de rua

func quebrar_perto(v: Veiculo, sp: float) -> void:
	var p := v.global_position
	var q: Dictionary = Jogo.mundo.quebraveis
	var c := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
	var inv := v.global_transform.affine_inverse()
	var hw: float = v.d.w * 0.5 + 0.25
	var hl: float = v.d.l * 0.5 + 0.3
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var l: Array = q.get(c + Vector2i(dx, dz), [])
			for o: Dictionary in l:
				if not o.vivo:
					continue
				var e := inv * (o.p as Vector3)
				if absf(e.x) < hw and absf(e.z) < hl and absf(e.y) < 1.6:
					_quebrar(o, v, sp)


func _quebrar(o: Dictionary, v: Veiculo, sp: float) -> void:
	o.vivo = false
	(o.mm as MultiMesh).set_instance_transform(o.i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -60, 0)))
	var pesado: bool = o.tipo in ["poste", "semaforo", "banca", "telefone", "hidrante"]
	Som.em("lata" if pesado else "madeira", o.p, 0.0 if pesado else -5.0, randf_range(0.85, 1.15))
	if pesado:
		v.linear_velocity *= 0.86
		v.v_ant = v.linear_velocity
		batida(o.p + Vector3(0, 0.5, 0), 0.4)
		if v.motorista is Jogador:
			Jogo.camera.tremer(0.2)
	if o.tipo == "hidrante":
		_jato(o.p)
	if o.tipo == "barril":
		poeira(o.p, 8)
	var r := RigidBody3D.new()
	r.collision_layer = 0
	r.collision_mask = 1
	r.mass = 40.0
	var mi := MeshInstance3D.new()
	mi.mesh = Jogo.mundo.moldes[o.tipo]
	var m := ShaderMaterial.new()
	m.shader = _mat_solido.shader
	mi.material_override = m
	r.add_child(mi)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	var ab: AABB = mi.mesh.get_aabb()
	bx.size = (ab.size * 0.8).max(Vector3.ONE * 0.12)
	cs.shape = bx
	cs.position = ab.get_center()
	r.add_child(cs)
	add_child(r)
	r.global_transform = o.t
	r.linear_velocity = v.linear_velocity * randf_range(0.7, 1.0) + Vector3(0, sp * 0.22, 0)
	r.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	Jogo.sumir(r, 9.0)


func _jato(p: Vector3) -> void:
	var c := CPUParticles3D.new()
	c.amount = 60
	c.lifetime = 1.1
	c.direction = Vector3.UP
	c.spread = 8.0
	c.initial_velocity_min = 8.0
	c.initial_velocity_max = 11.0
	c.gravity = Vector3(0, -14, 0)
	c.scale_amount_min = 0.2
	c.scale_amount_max = 0.55
	var q := QuadMesh.new()
	q.material = _mat_fumaca
	c.mesh = q
	c.color = Color(0.8, 0.93, 1.0, 0.6)
	add_child(c)
	c.global_position = p
	get_tree().create_timer(14.0, false).timeout.connect(func() -> void:
		if is_instance_valid(c):
			c.emitting = false)
	Jogo.sumir(c, 16.0)


## Restaura postes e lixeiras longe do jogador.
func arrumar(p: Vector3) -> void:
	for c: Vector2i in Jogo.mundo.quebraveis:
		if Vector2(c.x * 12.0, c.y * 12.0).distance_to(Vector2(p.x, p.z)) < 230.0:
			continue
		for o: Dictionary in Jogo.mundo.quebraveis[c]:
			if not o.vivo:
				o.vivo = true
				(o.mm as MultiMesh).set_instance_transform(o.i, o.t)
