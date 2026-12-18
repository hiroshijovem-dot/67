class_name Fishes
extends Node3D
## Peixes e medusas na agua, so visual: cardumes que nadam em volta do jogador e nao saem da agua.
## Sem colisao. Cada bioma do mar tem seus peixes: tropical (pequenos e coloridos), temperado (medios,
## prateados) e frio (grandes e escuros). As medusas flutuam perto da superficie, pulsando.
## Corpo com nadadeiras (um MultiMesh, cor por peixe), olhos (outro MultiMesh).
## Cada cardume anda numa direcao que gira devagar, e os peixes se mantem perto do centro dele.

const COUNT := 40
const SCHOOLS := 4
const NEAR_MIN := 8.0
const NEAR_MAX := 34.0
const BODY_LEN := 1.4
const BODY_H := 0.22
const MEDUSAS := 8
## cores por bioma do mar (0 tropical, 1 temperado, 2 frio); cada cardume escolhe uma
const PALETA: Array = [
	[Color(1.0, 0.45, 0.1), Color(1.0, 0.82, 0.15), Color(0.15, 0.4, 0.95), Color(1.0, 0.45, 0.6)],
	[Color(0.75, 0.8, 0.85), Color(0.35, 0.5, 0.4), Color(0.22, 0.24, 0.28), Color(0.5, 0.7, 0.85)],
	[Color(0.2, 0.25, 0.3), Color(0.55, 0.4, 0.2), Color(0.1, 0.2, 0.35), Color(0.7, 0.75, 0.8)],
]
## tamanho do peixe por bioma
const TAMANHO: Array = [0.8, 1.0, 1.35]
const MEDUSA_COLORS: Array = [Color(1.0, 0.6, 0.9, 0.5), Color(0.5, 0.9, 1.0, 0.5), Color(0.7, 0.5, 1.0, 0.5)]

var world
var body_mm: MultiMesh
var eye_mm: MultiMesh
var jelly_mm: MultiMesh
var pos := PackedVector3Array()
var dir := PackedVector3Array()
var spd := PackedFloat32Array()
var phase := PackedFloat32Array()
var active := PackedByteArray()
var school := PackedInt32Array()
var school_dir := PackedVector3Array()
var school_color: Array[Color] = []
var school_bio := PackedInt32Array()
var school_size := PackedFloat32Array()
var school_t := PackedFloat32Array()
var centers := PackedVector3Array()
var jpos := PackedVector3Array()
var jdir := PackedVector3Array()
var jphase := PackedFloat32Array()
var jact := PackedByteArray()
var t: float = 0.0


func _init(w) -> void:
	world = w


func _ready() -> void:
	pos.resize(COUNT)
	dir.resize(COUNT)
	spd.resize(COUNT)
	phase.resize(COUNT)
	active.resize(COUNT)
	school.resize(COUNT)
	school_dir.resize(SCHOOLS)
	centers.resize(SCHOOLS)
	school_bio.resize(SCHOOLS)
	school_size.resize(SCHOOLS)
	school_t.resize(SCHOOLS)
	school_color.resize(SCHOOLS)
	for s in range(SCHOOLS):
		var a: float = randf() * TAU
		school_dir[s] = Vector3(cos(a), 0.0, sin(a))
		_novo_cardume(s, randi() % 3)
	for i in range(COUNT):
		school[i] = i % SCHOOLS
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	body_mm = _make_mm(_build_body(), mat, COUNT, true)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0.03, 0.03, 0.04)
	var eb := BoxMesh.new()
	eb.size = Vector3(0.08, 0.08, 0.08)
	eye_mm = _make_mm(eb, em, COUNT * 2, false)
	# medusas: disco translucido que pulsa, com brilho proprio para aparecer no fundo escuro
	jpos.resize(MEDUSAS)
	jdir.resize(MEDUSAS)
	jphase.resize(MEDUSAS)
	jact.resize(MEDUSAS)
	var jm := SphereMesh.new()
	jm.radius = 0.4
	jm.height = 0.5
	var jmat := StandardMaterial3D.new()
	jmat.vertex_color_use_as_albedo = true
	jmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jmat.emission_enabled = true
	jmat.emission = Color(0.6, 0.8, 0.9)
	jmat.emission_energy_multiplier = 0.5
	jmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	jelly_mm = _make_mm(jm, jmat, MEDUSAS, true)


func _make_mm(mesh: Mesh, mat: Material, count: int, use_col: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_col
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mm


# corpo afilado (focinho em -z, cauda em +z) mais nadadeiras: dorsal, cauda bifurcada e peitorais
static func _build_body() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := 14
	var seg := 12
	for si in range(stations - 1):
		var s0: float = float(si) / float(stations - 1)
		var s1: float = float(si + 1) / float(stations - 1)
		for k in range(seg):
			var a0: float = TAU * float(k) / float(seg)
			var a1: float = TAU * float(k + 1) / float(seg)
			var p00: Vector3 = _ring(s0, a0)
			var p01: Vector3 = _ring(s0, a1)
			var p10: Vector3 = _ring(s1, a0)
			var p11: Vector3 = _ring(s1, a1)
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
	# dorsal (em cima, no plano do meio)
	_tri(st, Vector3(0.0, 0.18, -0.22), Vector3(0.0, 0.18, 0.28), Vector3(0.0, 0.44, 0.0))
	# cauda bifurcada (plano do meio, vista de lado)
	_tri(st, Vector3(0.0, 0.08, 0.62), Vector3(0.0, 0.0, 0.8), Vector3(0.0, 0.38, 1.08))
	_tri(st, Vector3(0.0, -0.08, 0.62), Vector3(0.0, -0.36, 1.02), Vector3(0.0, 0.0, 0.8))
	_tri(st, Vector3(0.0, 0.08, 0.62), Vector3(0.0, -0.08, 0.62), Vector3(0.0, 0.0, 0.8))
	# peitorais dos dois lados
	for sx in [-1.0, 1.0]:
		_tri(st, Vector3(sx * 0.1, 0.0, -0.22), Vector3(sx * 0.3, -0.05, -0.06), Vector3(sx * 0.1, -0.1, -0.12))
	st.generate_normals()
	return st.commit()


# ponto do anel de secao s (0 focinho .. 1 cauda) no angulo a
static func _ring(s: float, a: float) -> Vector3:
	var z: float = lerpf(-BODY_LEN * 0.5, BODY_LEN * 0.5, s)
	var h: float = BODY_H * pow(sin(PI * (0.1 + 0.8 * s)), 0.75)
	var w: float = h * 0.55
	return Vector3(cos(a) * w, sin(a) * h, z)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Define o bioma (cor e tamanho) de um cardume.
func _novo_cardume(s: int, bio: int) -> void:
	school_bio[s] = bio
	school_size[s] = TAMANHO[bio]
	var cores: Array = PALETA[bio]
	school_color[s] = cores[randi() % cores.size()] as Color


func update(dt: float, px: float, py: float, pz: float) -> void:
	t += dt
	var me := Vector3(px, py, pz)
	# centro de cada cardume: media dos peixes perto do jogador
	var csum := PackedVector3Array()
	csum.resize(SCHOOLS)
	var ccount := PackedInt32Array()
	ccount.resize(SCHOOLS)
	for i in range(COUNT):
		if active[i] == 1 and pos[i].distance_to(me) <= NEAR_MAX + 12.0:
			csum[school[i]] = csum[school[i]] + pos[i]
			ccount[school[i]] += 1
	for s in range(SCHOOLS):
		centers[s] = csum[s] / float(ccount[s]) if ccount[s] > 0 else me
		# cardume sem peixe perto do jogador pode trocar de bioma (de vez em quando, para nao piscar)
		if ccount[s] == 0 and school_t[s] <= t:
			_novo_cardume(s, Gen.sea_bio_at(me.x + randf_range(-40.0, 40.0), me.z + randf_range(-40.0, 40.0)))
			school_t[s] = t + 6.0
		# cada cardume gira a direcao devagar, em sentidos diferentes
		var spin: float = 0.06 if s % 2 == 0 else -0.05
		school_dir[s] = school_dir[s].rotated(Vector3.UP, dt * spin)
	for i in range(COUNT):
		if active[i] == 0 or pos[i].distance_to(me) > NEAR_MAX + 12.0:
			_respawn(i, me)
		else:
			_swim(i, dt)
		_apply(i)
	_update_medusas(dt, me)


func _respawn(i: int, me: Vector3) -> void:
	active[i] = 0
	var s: int = school[i]
	for k in range(14):
		var x: float
		var z: float
		if k < 8 and centers[s].distance_to(me) < NEAR_MAX:
			# perto do centro do cardume
			x = centers[s].x + randf_range(-4.0, 4.0)
			z = centers[s].z + randf_range(-4.0, 4.0)
		else:
			var a: float = randf() * TAU
			var r: float = randf_range(NEAR_MIN, NEAR_MAX)
			x = me.x + cos(a) * r
			z = me.z + sin(a) * r
		# fundo logo abaixo da superficie, sem encostar na areia
		var y: float = randf_range(float(Gen.SEA) - 6.0, float(Gen.SEA) - 1.2)
		if _wet(x, y, z):
			pos[i] = Vector3(x, y, z)
			dir[i] = school_dir[s]
			spd[i] = randf_range(0.7, 1.4)
			phase[i] = randf() * TAU
			var c: Color = school_color[s]
			var f: float = randf_range(0.9, 1.1)
			body_mm.set_instance_color(i, Color(c.r * f, c.g * f, c.b * f))
			active[i] = 1
			return


func _swim(i: int, dt: float) -> void:
	var s: int = school[i]
	# direcao do cardume com um desvio lento de cada peixe; volta para o centro se ficar longe
	var wander: float = sin(t * 0.6 + phase[i]) * 0.5
	var desired: Vector3 = school_dir[s].rotated(Vector3.UP, wander)
	var c: Vector3 = centers[s]
	var to_c := Vector3(c.x - pos[i].x, 0.0, c.z - pos[i].z)
	if to_c.length() > 5.0:
		desired = (desired + to_c.normalized() * 1.5).normalized()
	# curva suave, sem virar de repente
	dir[i] = dir[i].lerp(desired, clampf(dt * 1.2, 0.0, 1.0)).normalized()
	var np: Vector3 = pos[i] + dir[i] * spd[i] * dt
	# bateu na parede de agua ou na areia: volta, e o cardume muda de rumo
	if not _wet(np.x, np.y, np.z) or np.y > float(Gen.SEA) - 0.3 or np.y < float(Gen.SEA) - 6.5:
		dir[i] = -dir[i]
		if randf() < 0.3:
			school_dir[s] = school_dir[s].rotated(Vector3.UP, PI * 0.5)
	else:
		pos[i] = np


func _apply(i: int) -> void:
	if active[i] == 0:
		var hidden := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
		body_mm.set_instance_transform(i, hidden)
		eye_mm.set_instance_transform(2 * i, hidden)
		eye_mm.set_instance_transform(2 * i + 1, hidden)
		return
	# o corpo balanca de lado (como um peixe nadando) e sobe e desce um pouco; o tamanho e do bioma
	var sway: float = sin(t * 7.0 + phase[i]) * 0.07
	var bob: float = sin(t * 1.6 + phase[i]) * 0.02
	var basis: Basis = (Basis.looking_at(dir[i], Vector3.UP) * Basis(Vector3.UP, sway)).scaled(Vector3.ONE * school_size[school[i]])
	var xf := Transform3D(basis, pos[i] + Vector3(0.0, bob, 0.0))
	body_mm.set_instance_transform(i, xf)
	eye_mm.set_instance_transform(2 * i, xf * Transform3D(Basis(), Vector3(0.08, 0.04, -0.5)))
	eye_mm.set_instance_transform(2 * i + 1, xf * Transform3D(Basis(), Vector3(-0.08, 0.04, -0.5)))


## Medusas: derivam devagar perto da superficie, sobem e descem e pulsam. Nao aparecem no mar frio.
func _update_medusas(dt: float, me: Vector3) -> void:
	for j in range(MEDUSAS):
		if jact[j] == 0 or jpos[j].distance_to(me) > NEAR_MAX + 12.0:
			_respawn_medusa(j, me)
		if jact[j] == 0:
			jelly_mm.set_instance_transform(j, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		jdir[j] = jdir[j].rotated(Vector3.UP, dt * sin(t * 0.25 + jphase[j]) * 0.6)
		var np: Vector3 = jpos[j] + jdir[j] * 0.3 * dt
		np.y = float(Gen.SEA) - 3.5 + sin(t * 0.9 + jphase[j]) * 1.2
		if _wet(np.x, np.y, np.z):
			jpos[j] = np
		# pulsa: a sombrinha abre e fecha
		var pulso: float = 1.0 + 0.12 * sin(t * 3.0 + jphase[j])
		jelly_mm.set_instance_transform(j, Transform3D(Basis().scaled(Vector3(1.0, pulso * 0.7, 1.0)), jpos[j]))


func _respawn_medusa(j: int, me: Vector3) -> void:
	jact[j] = 0
	for k in range(10):
		var a: float = randf() * TAU
		var r: float = randf_range(NEAR_MIN, NEAR_MAX)
		var x: float = me.x + cos(a) * r
		var z: float = me.z + sin(a) * r
		var y: float = float(Gen.SEA) - 3.5
		if Gen.sea_bio_at(x, z) == 2 or not _wet(x, y, z):
			continue
		jpos[j] = Vector3(x, y, z)
		jdir[j] = Vector3(cos(a + 1.0), 0.0, sin(a + 1.0))
		jphase[j] = randf() * TAU
		jelly_mm.set_instance_color(j, MEDUSA_COLORS[randi() % MEDUSA_COLORS.size()])
		jact[j] = 1
		return


func _wet(x: float, y: float, z: float) -> bool:
	var id: int = world.get_block(floori(x), floori(y), floori(z))
	return id == Blk.WATER or id == Blk.ALGA
