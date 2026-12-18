class_name Fishes
extends Node3D
## Peixes na agua, so visual: nadam em volta do jogador e nao saem da agua. Sem colisao.
## Um MultiMesh para o corpo e outro para a barbatana, com uma cor por peixe.

const COUNT := 40
const NEAR_MIN := 8.0
const NEAR_MAX := 34.0
const COLORS: Array[Color] = [
	Color(1.0, 0.5, 0.12), Color(1.0, 0.85, 0.2), Color(0.25, 0.55, 1.0),
	Color(1.0, 0.4, 0.62), Color(0.9, 0.93, 0.97), Color(0.6, 0.3, 0.9),
]

var world
var body_mm: MultiMesh
var fin_mm: MultiMesh
var pos := PackedVector3Array()
var dir := PackedVector3Array()
var spd := PackedFloat32Array()
var phase := PackedFloat32Array()
var turn_t := PackedFloat32Array()
var active := PackedByteArray()
var t: float = 0.0
var started: bool = false


func _init(w) -> void:
	world = w


func _ready() -> void:
	pos.resize(COUNT)
	dir.resize(COUNT)
	spd.resize(COUNT)
	phase.resize(COUNT)
	turn_t.resize(COUNT)
	active.resize(COUNT)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.2, 0.7)
	var fm := BoxMesh.new()
	fm.size = Vector3(0.04, 0.26, 0.22)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	body_mm = _make_mm(bm, mat)
	fin_mm = _make_mm(fm, mat)


func _make_mm(mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = COUNT
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mm


func update(dt: float, px: float, py: float, pz: float) -> void:
	t += dt
	var me := Vector3(px, py, pz)
	for i in range(COUNT):
		if not started or active[i] == 0 or pos[i].distance_to(me) > NEAR_MAX + 12.0:
			_respawn(i, px, pz)
		else:
			_swim(i, dt)
		_apply(i)
	started = true


func _respawn(i: int, px: float, pz: float) -> void:
	active[i] = 0
	for k in range(14):
		var a: float = randf() * TAU
		var r: float = randf_range(NEAR_MIN, NEAR_MAX)
		var x: float = px + cos(a) * r
		var z: float = pz + sin(a) * r
		# fundo logo abaixo da superficie, sem encostar na areia
		var y: float = randf_range(float(Gen.SEA) - 6.0, float(Gen.SEA) - 1.2)
		if _wet(x, y, z):
			pos[i] = Vector3(x, y, z)
			var b: float = randf() * TAU
			dir[i] = Vector3(cos(b), 0.0, sin(b))
			spd[i] = randf_range(0.6, 1.6)
			phase[i] = randf() * TAU
			turn_t[i] = randf_range(1.0, 3.0)
			var c: Color = COLORS[randi() % COLORS.size()]
			body_mm.set_instance_color(i, c)
			fin_mm.set_instance_color(i, c.darkened(0.2))
			active[i] = 1
			return


func _swim(i: int, dt: float) -> void:
	turn_t[i] -= dt
	if turn_t[i] <= 0.0:
		turn_t[i] = randf_range(1.0, 3.0)
		dir[i] = dir[i].rotated(Vector3.UP, randf_range(-1.0, 1.0))
	var np: Vector3 = pos[i] + dir[i] * spd[i] * dt
	# bateu na parede de agua ou na areia: volta
	if not _wet(np.x, np.y, np.z) or np.y > float(Gen.SEA) - 0.3 or np.y < float(Gen.SEA) - 6.5:
		dir[i] = -dir[i]
		turn_t[i] = 1.0
	else:
		pos[i] = np


func _apply(i: int) -> void:
	if active[i] == 0:
		var hidden := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
		body_mm.set_instance_transform(i, hidden)
		fin_mm.set_instance_transform(i, hidden)
		return
	var bob: float = sin(t * 2.0 + phase[i]) * 0.03
	var xf := Transform3D(Basis.looking_at(dir[i], Vector3.UP), pos[i] + Vector3(0.0, bob, 0.0))
	body_mm.set_instance_transform(i, xf)
	# barbatana balanca de lado, atras do corpo (o corpo olha para -Z)
	var wiggle: float = sin(t * 9.0 + phase[i]) * 0.06
	fin_mm.set_instance_transform(i, xf * Transform3D(Basis(), Vector3(wiggle, 0.0, 0.42)))


func _wet(x: float, y: float, z: float) -> bool:
	var id: int = world.get_block(floori(x), floori(y), floori(z))
	return id == Blk.WATER or id == Blk.ALGA
