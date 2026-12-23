class_name Pessoa
extends Node3D
## Boneco com esqueleto: malha gerada por codigo + animacao procedural.
## Olha para -Z. Troque "modo" e "vel" e chame animar(dt) todo quadro.

enum { QUADRIL, TRONCO, CABECA, BRACO_E, ANTE_E, BRACO_D, ANTE_D, COXA_E, CANELA_E, PE_E, COXA_D, CANELA_D, PE_D }

const JUNTAS: Array[Vector3] = [
	Vector3(0, 0.93, 0), Vector3(0, 1.03, 0), Vector3(0, 1.46, 0),
	Vector3(-0.2, 1.385, 0), Vector3(-0.235, 1.12, 0), Vector3(0.2, 1.385, 0), Vector3(0.235, 1.12, 0),
	Vector3(-0.095, 0.9, 0), Vector3(-0.1, 0.5, 0), Vector3(-0.1, 0.1, 0.02),
	Vector3(0.095, 0.9, 0), Vector3(0.1, 0.5, 0), Vector3(0.1, 0.1, 0.02),
]
const PAIS: Array[int] = [-1, 0, 1, 1, 3, 1, 5, 0, 7, 8, 0, 10, 11]

const PELES: Array[Color] = [Color(0.54, 0.38, 0.29), Color(0.66, 0.48, 0.37), Color(0.77, 0.58, 0.45), Color(0.86, 0.69, 0.55), Color(0.93, 0.79, 0.67)]
const ROUPAS: Array[Color] = [Color(0.9, 0.35, 0.25), Color(0.15, 0.5, 0.55), Color(0.95, 0.78, 0.3), Color(0.92, 0.9, 0.84), Color(0.35, 0.4, 0.62), Color(0.5, 0.65, 0.35), Color(0.85, 0.5, 0.6), Color(0.2, 0.2, 0.24), Color(0.95, 0.55, 0.2)]
const CALCAS: Array[Color] = [Color(0.2, 0.28, 0.42), Color(0.3, 0.38, 0.5), Color(0.55, 0.47, 0.36), Color(0.18, 0.18, 0.2), Color(0.4, 0.42, 0.3), Color(0.6, 0.3, 0.25)]

## Personagens da historia e uniformes.
const FIXOS := {
	"faisca": {"pele": Color(0.72, 0.53, 0.4), "camisa": Color(0.98, 0.8, 0.22), "manga": 0.0, "calca": Color(0.93, 0.42, 0.14), "sapato": Color(0.24, 0.17, 0.13), "cabelo": "cachos", "cor_cabelo": Color(0.13, 0.07, 0.05), "faixa": Color(0.08, 0.62, 0.62), "cintura": Color(0.93, 0.42, 0.14), "luva": Color(0.2, 0.2, 0.22), "corpo": -0.12, "fem": true},
	"zuleide": {"pele": Color(0.66, 0.48, 0.37), "camisa": Color(0.82, 0.25, 0.4), "manga": 0.5, "calca": Color(0.3, 0.25, 0.5), "saia": true, "sapato": Color(0.8, 0.6, 0.3), "cabelo": "coque", "cor_cabelo": Color(0.7, 0.68, 0.66), "avental": Color(0.96, 0.94, 0.88), "corpo": 0.5, "fem": true, "altura": 0.93},
	"tiao": {"pele": Color(0.56, 0.4, 0.31), "camisa": Color(0.2, 0.42, 0.5), "manga": 0.5, "calca": Color(0.2, 0.25, 0.36), "sapato": Color(0.15, 0.13, 0.12), "cabelo": "bone", "cor_cabelo": Color(0.15, 0.12, 0.1), "cor_chapeu": Color(0.95, 0.72, 0.16), "barba": true, "corpo": 0.55, "altura": 1.05},
	"juca": {"pele": Color(0.8, 0.61, 0.47), "camisa": Color(0.45, 0.25, 0.7), "manga": 1.0, "calca": Color(0.55, 0.47, 0.36), "bermuda": true, "sapato": Color(0.95, 0.95, 0.9), "cabelo": "fones", "cor_cabelo": Color(0.1, 0.65, 0.6), "corpo": -0.3, "altura": 0.96},
	"valdir": {"pele": Color(0.92, 0.76, 0.65), "camisa": Color(0.93, 0.91, 0.86), "manga": 1.0, "terno": Color(0.95, 0.93, 0.88), "calca": Color(0.9, 0.88, 0.82), "sapato": Color(0.35, 0.16, 0.08), "cabelo": "careca", "cor_cabelo": Color(0.8, 0.8, 0.8), "bigode": true, "corpo": 0.75, "gravata": Color(0.7, 0.12, 0.12), "altura": 1.02},
	"policial": {"pele": Color(0.72, 0.53, 0.4), "camisa": Color(0.4, 0.5, 0.62), "manga": 0.5, "calca": Color(0.13, 0.17, 0.26), "sapato": Color(0.08, 0.08, 0.09), "cabelo": "quepe", "cor_cabelo": Color(0.1, 0.08, 0.07), "cor_chapeu": Color(0.13, 0.17, 0.26), "colete": Color(0.1, 0.13, 0.2), "corpo": 0.15},
	"capanga": {"pele": Color(0.78, 0.59, 0.46), "camisa": Color(0.14, 0.2, 0.34), "manga": 0.5, "calca": Color(0.25, 0.25, 0.28), "sapato": Color(0.12, 0.1, 0.1), "cabelo": "capacete", "cor_cabelo": Color(0.1, 0.08, 0.07), "cor_chapeu": Color(1.0, 0.78, 0.15), "colete": Color(1.0, 0.72, 0.12), "corpo": 0.4, "altura": 1.04},
}

static var _cache := {}
static var _mat: ShaderMaterial

var esq := Skeleton3D.new()
var corpo_mi := MeshInstance3D.new()
var mao: BoneAttachment3D
var arma_mi := MeshInstance3D.new()
var modo := "livre"
var vel := 0.0
var fase := randf() * TAU
var tempo := randf() * 10.0
var mira := 0.0           # inclinacao vertical da mira
var armado := false       # segura arma apontada
var golpe := 0.0          # 1 -> 0 durante o soco
var golpe_lado := 1.0
var recuo_tiro := 0.0
var inclina := 0.0        # curva na moto
var alvo: Array[Vector3] = []
var atual: Array[Vector3] = []
var alt_quadril := 0.0
var alt_atual := 0.0
var escala := 1.0
var _mat_agua: ShaderMaterial


static func sortear(rng: RandomNumberGenerator, praia := false) -> Dictionary:
	var fem := rng.randf() < 0.5
	var d := {
		"pele": PELES[rng.randi() % PELES.size()], "camisa": ROUPAS[rng.randi() % ROUPAS.size()],
		"manga": [0.0, 0.5, 0.5, 1.0][rng.randi() % 4], "calca": CALCAS[rng.randi() % CALCAS.size()],
		"sapato": [Color(0.9, 0.9, 0.86), Color(0.2, 0.16, 0.14), Color(0.75, 0.25, 0.2)][rng.randi() % 3],
		"cabelo": (["cachos", "longo", "coque", "rabo", "curto"] if fem else ["curto", "curto", "bone", "careca", "cachos"])[rng.randi() % 5],
		"cor_cabelo": [Color(0.09, 0.06, 0.05), Color(0.2, 0.12, 0.08), Color(0.42, 0.26, 0.13), Color(0.6, 0.58, 0.55)][rng.randi() % 4],
		"cor_chapeu": ROUPAS[rng.randi() % ROUPAS.size()], "corpo": rng.randf_range(-0.35, 0.65), "fem": fem,
		"bermuda": rng.randf() < (0.95 if praia else 0.35), "barba": not fem and rng.randf() < 0.3, "altura": rng.randf_range(0.93, 1.06),
	}
	if fem and rng.randf() < 0.3:
		d["saia"] = true
	if praia:
		d["manga"] = 0.0
		if not fem and rng.randf() < 0.6:
			d["camisa"] = d["pele"]
	return d


func montar(d: Dictionary, chave := "") -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/solido.gdshader")
	for i in JUNTAS.size():
		esq.add_bone("o%d" % i)
		esq.set_bone_parent(i, PAIS[i])
		var o := JUNTAS[i] - (JUNTAS[PAIS[i]] if PAIS[i] >= 0 else Vector3.ZERO)
		esq.set_bone_rest(i, Transform3D(Basis.IDENTITY, o))
		esq.set_bone_pose_position(i, o)
		alvo.append(Vector3.ZERO)
		atual.append(Vector3.ZERO)
	add_child(esq)
	var k := chave if chave != "" else str(d.hash())
	if not _cache.has(k):
		_cache[k] = _malha(d)
	corpo_mi.mesh = _cache[k][0]
	corpo_mi.skin = _cache[k][1]
	corpo_mi.material_override = _mat
	esq.add_child(corpo_mi)
	corpo_mi.skeleton = NodePath("..")
	mao = BoneAttachment3D.new()
	mao.bone_name = "o%d" % ANTE_D
	esq.add_child(mao)
	arma_mi.position = Vector3(0.0, -0.3, -0.03)
	arma_mi.material_override = _mat
	mao.add_child(arma_mi)
	escala = d.get("altura", 1.0)
	scale = Vector3.ONE * escala


static func fixo(nome: String) -> Pessoa:
	var p := Pessoa.new()
	p.montar(FIXOS[nome], nome)
	return p


# --------------------------------------------------------------- malha

static func _malha(d: Dictionary) -> Array:
	var m := Malha.new()
	var ossos := PackedInt32Array()
	var pesos := PackedFloat32Array()
	var pele: Color = d.pele
	var cam: Color = d.get("terno", d.camisa)
	var cal: Color = d.calca
	var g: float = d.get("corpo", 0.0)
	var fem: bool = d.get("fem", false)
	var bar := maxf(g, 0.0)
	var gm := 1.0 + g * 0.16

	var rigido := func(osso: int) -> void:
		while pesos.size() < m.v.size() * 4:
			ossos.append_array([osso, 0, 0, 0])
			pesos.append_array([1.0, 0.0, 0.0, 0.0])

	# aneis: [centro, rx, rz, ossoA, ossoB, pesoB, cor]
	var tubo := func(an: Array, seg: int) -> void:
		for j in an.size() - 1:
			var a: Array = an[j]
			var b: Array = an[j + 1]
			for i in seg:
				var t0 := TAU * i / seg
				var t1 := TAU * (i + 1) / seg
				m.quad(a[0] + Vector3(sin(t0) * a[1], 0, cos(t0) * a[2]), a[0] + Vector3(sin(t1) * a[1], 0, cos(t1) * a[2]),
					b[0] + Vector3(sin(t1) * b[1], 0, cos(t1) * b[2]), b[0] + Vector3(sin(t0) * b[1], 0, cos(t0) * b[2]), a[6])
				for q: Array in [a, a, b, b]:
					ossos.append_array([q[3], q[4], 0, 0])
					pesos.append_array([1.0 - q[5], q[5], 0.0, 0.0])

	# tronco
	var cq := 0.158 + (0.012 if fem else 0.0)
	var ci := 0.128 if fem else 0.145
	var bz := -0.05 * bar
	tubo.call([
		[Vector3(0, 0.80, 0), 0.10, 0.075, 0, 0, 0.0, cal],
		[Vector3(0, 0.86, 0), cq * 0.96 * gm, 0.115 * gm, 0, 0, 0.0, cal],
		[Vector3(0, 0.94, 0), cq * gm, 0.118 * gm, 0, 1, 0.1, cal],
		[Vector3(0, 0.985, 0), cq * 0.97 * gm, 0.115 * gm, 0, 1, 0.3, d.get("cintura", Color(0.16, 0.12, 0.1))],
		[Vector3(0, 1.015, bz * 0.6), (ci + 0.012) * gm, (0.108 + bar * 0.05) * gm, 0, 1, 0.6, cam],
		[Vector3(0, 1.10, bz), (ci + bar * 0.03) * gm, (0.105 + bar * 0.07) * gm, 1, 1, 0.0, cam],
		[Vector3(0, 1.20, bz * 0.6), 0.158 * gm, (0.115 + bar * 0.03) * gm, 1, 1, 0.0, cam],
		[Vector3(0, 1.29, -0.012 if fem else 0.0), 0.176 * gm, 0.122, 1, 1, 0.0, cam],
		[Vector3(0, 1.37, 0.0), 0.172 * gm, 0.104, 1, 1, 0.0, cam],
		[Vector3(0, 1.425, 0.005), 0.115, 0.082, 1, 1, 0.0, cam if d.manga > 0.0 else pele],
		[Vector3(0, 1.45, 0.005), 0.062, 0.062, 1, 2, 0.3, pele],
		[Vector3(0, 1.53, 0.0), 0.055, 0.058, 2, 2, 0.0, pele],
	], 12)
	if fem:
		for s: float in [-1.0, 1.0]:
			m.bola(Vector3(s * 0.058, 1.275, -0.062), Vector3(0.082, 0.075, 0.066), 10, 7, cam)
		rigido.call(TRONCO)

	# pernas
	var berm: bool = d.get("bermuda", false)
	var saia: bool = d.get("saia", false)
	for s: float in [-1.0, 1.0]:
		var o := COXA_E if s < 0 else COXA_D
		var x := s * 0.092
		var c1 := pele if saia else cal
		var c2 := pele if (berm or saia) else cal
		tubo.call([
			[Vector3(x * 1.1, 0.10, 0.02), 0.043, 0.046, o + 1, o + 2, 0.4, pele if (berm or saia) else cal.darkened(0.15)],
			[Vector3(x * 1.1, 0.14, 0.02), 0.05 if c2 == cal else 0.04, 0.054 if c2 == cal else 0.044, o + 1, o + 1, 0.0, c2],
			[Vector3(x * 1.1, 0.33, 0.022), 0.062, 0.07, o + 1, o + 1, 0.0, c2],
			[Vector3(x * 1.07, 0.455, 0.004), 0.06, 0.064, o + 1, o, 0.25, c2],
			[Vector3(x * 1.05, 0.505, -0.004), 0.063, 0.068, o, o + 1, 0.5, c2],
			[Vector3(x * 1.05, 0.55, -0.002), 0.066 + (0.014 if berm else 0.0), 0.072 + (0.014 if berm else 0.0), o, o + 1, 0.2, c1],
			[Vector3(x * 1.02, 0.7, 0.0), 0.08 * gm, 0.088 * gm, o, o, 0.0, c1],
			[Vector3(x, 0.84, 0.0), 0.088 * gm, 0.1 * gm, o, 0, 0.3, c1],
			[Vector3(x * 0.9, 0.93, 0.0), 0.08 * gm, 0.098 * gm, 0, 0, 0.0, c1],
		], 9)
		# sapato
		var sp: Color = d.sapato
		m.bola(Vector3(x * 1.1, 0.066, -0.035), Vector3(0.052, 0.056, 0.125), 9, 6, sp)
		m.caixa(Vector3(x * 1.1, 0.0, -0.04), Vector3(0.1, 0.035, 0.255), sp.darkened(0.35) if sp.v < 0.5 else Color(0.95, 0.95, 0.93), 7)
		rigido.call(o + 2)
	if saia:
		tubo.call([
			[Vector3(0, 0.52, 0), 0.215 * gm, 0.19 * gm, COXA_E, COXA_D, 0.5, cal],
			[Vector3(0, 0.75, 0), 0.195 * gm, 0.155 * gm, 0, 0, 0.0, cal],
			[Vector3(0, 0.96, 0), cq * 1.03 * gm, 0.123 * gm, 0, 0, 0.0, cal],
		], 12)

	# bracos
	var mg: float = d.manga
	for s: float in [-1.0, 1.0]:
		var o := BRACO_E if s < 0 else BRACO_D
		var ca := cam if mg > 0.9 else pele
		var cb := cam if mg > 0.3 else pele
		var ax := 0.004 if mg > 0.3 else 0.0
		tubo.call([
			[Vector3(s * 0.252, 0.875, -0.008), 0.026, 0.03, o + 1, o + 1, 0.0, pele],
			[Vector3(s * 0.25, 0.9, -0.006), 0.031, 0.035, o + 1, o + 1, 0.0, ca],
			[Vector3(s * 0.244, 1.02, 0.0), 0.041 * gm, 0.043 * gm, o + 1, o + 1, 0.0, ca],
			[Vector3(s * 0.237, 1.1, 0.002), 0.04 * gm, 0.043 * gm, o + 1, o, 0.35, ca],
			[Vector3(s * 0.232, 1.14, 0.002), 0.042 * gm, 0.045 * gm, o, o + 1, 0.35, ca],
			[Vector3(s * 0.224, 1.21, 0.0), (0.048 + ax * 2.0) * gm, (0.052 + ax * 2.0) * gm, o, o, 0.0, cb],
			[Vector3(s * 0.21, 1.32, 0.0), (0.055 + ax) * gm, (0.062 + ax) * gm, o, o, 0.0, cb],
			[Vector3(s * 0.19, 1.39, 0.0), (0.05 + ax) * gm, 0.06 * gm, o, TRONCO, 0.35, cb],
			[Vector3(s * 0.155, 1.425, 0.0), 0.03, 0.045, TRONCO, TRONCO, 0.0, cb],
		], 8)
		var cm: Color = d.get("luva", pele)
		m.bola(Vector3(s * 0.253, 0.825, -0.012), Vector3(0.028, 0.062, 0.04), 8, 6, cm)
		m.bola(Vector3(s * 0.235, 0.845, -0.05), Vector3(0.015, 0.032, 0.018), 6, 4, cm)
		rigido.call(o + 1)

	_cabeca(m, d, pele)
	rigido.call(CABECA)

	# acessorios do tronco
	if d.has("avental"):
		var a: Color = d.avental
		m.quad(Vector3(-0.13, 1.05, -0.185 * gm), Vector3(0.13, 1.05, -0.185 * gm), Vector3(0.09, 1.34, -0.135), Vector3(-0.09, 1.34, -0.135), a)
		m.quad(Vector3(0.13, 1.05, -0.185 * gm), Vector3(-0.13, 1.05, -0.185 * gm), Vector3(-0.09, 1.34, -0.135), Vector3(0.09, 1.34, -0.135), a)
		rigido.call(TRONCO)
		m.quad(Vector3(0.17, 0.62, -0.2 * gm), Vector3(-0.17, 0.62, -0.2 * gm), Vector3(-0.15, 1.05, -0.185 * gm), Vector3(0.15, 1.05, -0.185 * gm), a)
		rigido.call(QUADRIL)
	if d.has("terno"):
		m.quad(Vector3(0.045, 1.06, -0.19 * gm), Vector3(-0.045, 1.06, -0.19 * gm), Vector3(-0.055, 1.4, -0.108), Vector3(0.055, 1.4, -0.108), d.camisa.darkened(0.12))
		m.quad(Vector3(0.018, 1.1, -0.198 * gm), Vector3(-0.018, 1.1, -0.198 * gm), Vector3(-0.012, 1.4, -0.114), Vector3(0.012, 1.4, -0.114), d.gravata)
		rigido.call(TRONCO)
	if d.has("colete"):
		var c: Color = d.colete
		tubo.call([
			[Vector3(0, 1.04, bz * 0.7), (ci + 0.03 + bar * 0.02) * gm, (0.125 + bar * 0.065) * gm, 1, 1, 0.0, c],
			[Vector3(0, 1.2, bz * 0.5), 0.17 * gm, (0.13 + bar * 0.035) * gm, 1, 1, 0.0, c],
			[Vector3(0, 1.3, 0), 0.175 * gm, 0.132, 1, 1, 0.0, c],
			[Vector3(0, 1.39, 0), 0.13 * gm, 0.108, 1, 1, 0.0, c],
			[Vector3(0, 1.42, 0), 0.1, 0.08, 1, 1, 0.0, c],
		], 12)
		m.caixa(Vector3(0, 1.17, -0.14 - bar * 0.045), Vector3(0.2, 0.035, 0.03), Color(0.92, 0.92, 0.88), 7)
		rigido.call(TRONCO)
	if d.has("cintura"):
		# macacao amarrado na cintura
		var c: Color = d.cintura
		m.bola(Vector3(0, 0.97, -0.13), Vector3(0.045, 0.035, 0.03), 7, 5, c)
		for s: float in [-1.0, 1.0]:
			m.tubo(Vector3(s * 0.02, 0.96, -0.135), Vector3(s * 0.08, 0.72, -0.15), 0.026, 6, c, 0.034)
		rigido.call(QUADRIL)

	m.suavizar(62.0)
	var arr := m.arrays()
	arr[Mesh.ARRAY_BONES] = ossos
	arr[Mesh.ARRAY_WEIGHTS] = pesos
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var skin := Skin.new()
	for i in JUNTAS.size():
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -JUNTAS[i]))
	am.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 2.9, 2.4))
	return [am, skin]


static func _cabeca(m: Malha, d: Dictionary, pele: Color) -> void:
	var o := Vector3(0, 1.635, -0.012)
	m.bola(o, Vector3(0.106, 0.128, 0.118), 14, 10, pele)
	m.bola(o + Vector3(0, -0.062, -0.022), Vector3(0.078, 0.072, 0.09), 12, 8, pele)
	m.bola(o + Vector3(0, -0.018, -0.118), Vector3(0.017, 0.026, 0.024), 7, 5, pele.lightened(0.05))
	for s: float in [-1.0, 1.0]:
		m.bola(o + Vector3(s * 0.106, -0.012, 0.012), Vector3(0.014, 0.03, 0.022), 7, 5, pele)
		m.bola(o + Vector3(s * 0.041, 0.016, -0.101), Vector3(0.021, 0.018, 0.013), 8, 6, Color(0.95, 0.94, 0.9))
		m.bola(o + Vector3(s * 0.039, 0.016, -0.1105), Vector3(0.0105, 0.012, 0.006), 7, 5, Color(0.07, 0.04, 0.03))
		m.xf = Transform3D(Basis(Vector3.BACK, s * -0.14), o + Vector3(s * 0.042, 0.047, -0.108))
		m.caixa(Vector3.ZERO, Vector3(0.042, 0.009, 0.012), (d.cor_cabelo as Color).darkened(0.2), 7)
		m.xf = Transform3D.IDENTITY
	m.bola(o + Vector3(0, -0.071, -0.103), Vector3(0.03, 0.0085, 0.011), 8, 5, pele.lerp(Color(0.55, 0.16, 0.14), 0.55))
	var c: Color = d.cor_cabelo
	if d.get("barba", false):
		m.bola(o + Vector3(0, -0.085, -0.03), Vector3(0.087, 0.066, 0.093), 11, 7, c)
		m.bola(o + Vector3(0, -0.067, -0.112), Vector3(0.03, 0.01, 0.014), 8, 5, pele.lerp(Color(0.55, 0.16, 0.14), 0.55))
	if d.get("bigode", false) or d.get("barba", false):
		for s: float in [-1.0, 1.0]:
			m.bola(o + Vector3(s * 0.022, -0.05, -0.115), Vector3(0.026, 0.0115, 0.013), 7, 5, c)
	var casco := func(cor: Color, inch: float) -> void:
		m.bola(o + Vector3(0, 0.03, 0.018), Vector3(0.112 + inch, 0.115 + inch, 0.117 + inch), 14, 9, cor)
	match d.cabelo:
		"curto":
			casco.call(c, 0.0)
		"cachos":
			casco.call(c, 0.0)
			for k in 26:
				var y := 0.13 - 0.2 * fmod(k * 0.618, 1.0)
				var a := k * 2.4
				if y < 0.07 and cos(a) > 0.25:
					continue
				var r := sqrt(maxf(0.02, 1.0 - pow(y / 0.16, 2.0))) * 0.118
				m.bola(o + Vector3(sin(a) * r, y + 0.035, -cos(a) * r + 0.022), Vector3.ONE * (0.042 + 0.008 * sin(k * 1.7)), 6, 5, c.lightened(0.05 * (k % 3)))
		"longo":
			casco.call(c, 0.005)
			m.bola(o + Vector3(0, -0.07, 0.06), Vector3(0.105, 0.17, 0.062), 11, 8, c)
			for s: float in [-1.0, 1.0]:
				m.bola(o + Vector3(s * 0.092, -0.06, 0.02), Vector3(0.026, 0.13, 0.055), 7, 6, c)
		"coque":
			casco.call(c, 0.003)
			m.bola(o + Vector3(0, 0.12, 0.09), Vector3.ONE * 0.058, 9, 7, c)
		"rabo":
			casco.call(c, 0.003)
			m.bola(o + Vector3(0, 0.05, 0.145), Vector3.ONE * 0.036, 8, 6, c)
			m.bola(o + Vector3(0, -0.05, 0.175), Vector3(0.036, 0.11, 0.036), 8, 7, c)
		"bone":
			casco.call(c, -0.002)
			var h: Color = d.cor_chapeu
			m.bola(o + Vector3(0, 0.055, 0.012), Vector3(0.12, 0.1, 0.126), 14, 8, h)
			m.bola(o + Vector3(0, 0.062, -0.13), Vector3(0.088, 0.012, 0.085), 11, 5, h.darkened(0.15))
		"quepe":
			casco.call(c, -0.002)
			var h: Color = d.cor_chapeu
			m.cilindro(o + Vector3(0, 0.055, 0.01), 0.118, 0.122, 0.05, 16, h.darkened(0.2))
			m.cilindro(o + Vector3(0, 0.1, 0.008), 0.122, 0.148, 0.045, 16, h)
			m.cilindro(o + Vector3(0, 0.145, 0.008), 0.148, 0.13, 0.012, 16, h)
			m.bola(o + Vector3(0, 0.055, -0.115), Vector3(0.082, 0.01, 0.055), 10, 4, Color(0.05, 0.05, 0.06))
			m.bola(o + Vector3(0, 0.115, -0.128), Vector3(0.022, 0.024, 0.01), 8, 5, Color(0.95, 0.78, 0.3))
		"capacete":
			casco.call(c, -0.002)
			var h: Color = d.cor_chapeu
			m.bola(o + Vector3(0, 0.065, 0.008), Vector3(0.133, 0.115, 0.142), 14, 9, h)
			m.cilindro(o + Vector3(0, 0.05, -0.012), 0.165, 0.14, 0.018, 18, h.darkened(0.08))
			m.caixa(o + Vector3(0, 0.166, 0.008), Vector3(0.035, 0.02, 0.2), h.lightened(0.15), 7)
		"fones":
			for k in 9:
				var z := -0.09 + k * 0.024
				m.bola(o + Vector3(0, 0.12 - absf(k - 3.0) * 0.007, z), Vector3(0.026, 0.055, 0.022), 6, 5, c.lightened(0.05 * (k % 2)))
			for k in 9:
				var a := PI * k / 8.0
				m.bola(o + Vector3(cos(a) * 0.125, sin(a) * 0.14, 0.01), Vector3.ONE * 0.014, 6, 4, Color(0.95, 0.35, 0.25))
			for s: float in [-1.0, 1.0]:
				m.bola(o + Vector3(s * 0.12, -0.01, 0.01), Vector3(0.025, 0.045, 0.042), 9, 6, Color(0.95, 0.35, 0.25))
		"careca":
			m.bola(o + Vector3(0, -0.005, 0.045), Vector3(0.112, 0.06, 0.088), 12, 6, c)
	if d.has("faixa"):
		m.cilindro(o + Vector3(0, 0.058, -0.004), 0.119, 0.113, 0.034, 16, d.faixa)
		m.bola(o + Vector3(0.05, 0.075, -0.112), Vector3(0.022, 0.018, 0.018), 7, 5, d.faixa)


## Roupa e pele molhadas: k de 0 (seca) a 1 (pingando), ate a altura h do corpo.
func molhar(k: float, h := 2.2) -> void:
	if k <= 0.0:
		if _mat_agua:
			corpo_mi.material_override = _mat
			_mat_agua = null
		return
	if _mat_agua == null:
		_mat_agua = _mat.duplicate()
		corpo_mi.material_override = _mat_agua
	_mat_agua.set_shader_parameter("agua", k)
	_mat_agua.set_shader_parameter("agua_y", h)


# --------------------------------------------------------------- animacao

func animar(dt: float) -> void:
	tempo += dt
	golpe = maxf(0.0, golpe - dt * 3.4)
	recuo_tiro = maxf(0.0, recuo_tiro - dt * 9.0)
	for i in alvo.size():
		alvo[i] = Vector3.ZERO
	alt_quadril = 0.0
	var rapido := 14.0
	match modo:
		"livre": _livre(dt)
		"moto": _na_moto()
		"ar": _no_ar()
		"nado": _nado(dt)
		"mole": _mole(); rapido = 20.0
		"caido": _caido(); rapido = 7.0
		"levanta": _levanta(); rapido = 5.0
		"mesa": _sentado()
		"fala": _fala()
		"danca": _danca()
		"filma":
			_livre(dt)
			alvo[BRACO_D] = Vector3(1.25, 0.25, 0)
			alvo[ANTE_D] = Vector3(0.75, 0, 0)
			alvo[BRACO_E] = Vector3(1.2, -0.3, 0)
			alvo[ANTE_E] = Vector3(0.8, 0, 0)
		"celular":
			_livre(dt)
			alvo[BRACO_D] = Vector3(0.75, 0.2, 0)
			alvo[ANTE_D] = Vector3(1.5, 0, 0)
			alvo[CABECA] = Vector3(-0.42, 0, 0)
		"conserta":
			_livre(dt)
			alvo[TRONCO].x = -0.75
			alvo[BRACO_D] = Vector3(1.1 + sin(tempo * 7.0) * 0.25, 0, 0)
			alvo[BRACO_E] = Vector3(1.2 - sin(tempo * 7.0) * 0.2, 0, 0)
		"toca":
			_danca()
			alvo[BRACO_D] = Vector3(0.75, -0.5, 0)
			alvo[ANTE_D] = Vector3(1.25 + sin(tempo * 13.0) * 0.3, 0, 0)
			alvo[BRACO_E] = Vector3(0.7, 0.2, -0.35)
			alvo[ANTE_E] = Vector3(1.5, 0, 0)
		"deitado":
			alvo[BRACO_E] = Vector3(2.7, 0, -0.4)
			alvo[ANTE_E].x = 1.0
			alvo[COXA_E].x = 0.7
			alvo[CANELA_E].x = -1.2
			alvo[CABECA].y = sin(tempo * 0.4) * 0.3
		"acena": _livre(dt); alvo[BRACO_D] = Vector3(0.2, 0, 2.6); alvo[ANTE_D] = Vector3(0, 0, 0.3 + sin(tempo * 9.0) * 0.4)
		"rende": _livre(dt); alvo[BRACO_D] = Vector3(0.1, 0, 2.5); alvo[ANTE_D] = Vector3(0, 0, 0.5); alvo[BRACO_E] = Vector3(0.1, 0, -2.5); alvo[ANTE_E] = Vector3(0, 0, -0.5)
	if armado and modo in ["livre", "ar", "moto"]:
		var r := recuo_tiro * 0.35
		alvo[BRACO_D] = Vector3(PI * 0.5 + mira + r, 0.12, 0)
		alvo[ANTE_D] = Vector3(0.05, 0, 0)
		if modo != "moto":
			alvo[BRACO_E] = Vector3(PI * 0.5 + mira + r, -0.62, 0)
			alvo[ANTE_E] = Vector3(0.25, 0, 0)
		alvo[CABECA] = Vector3(mira * 0.6, 0, 0)
		rapido = 22.0
	if golpe > 0.0:
		var f := sin(clampf(golpe, 0, 1) * PI)
		var bd := BRACO_D if golpe_lado > 0 else BRACO_E
		var bo := BRACO_E if golpe_lado > 0 else BRACO_D
		alvo[bd] = Vector3(0.5 + f * 1.15, golpe_lado * f * 0.3, 0)
		alvo[bd + 1] = Vector3(1.9 - f * 1.85, 0, 0)
		alvo[bo] = Vector3(0.75, 0, 0)
		alvo[bo + 1] = Vector3(1.9, 0, 0)
		alvo[TRONCO] = Vector3(-0.12, golpe_lado * f * 0.55, 0)
		rapido = 26.0
	var k := 1.0 - exp(-rapido * dt)
	alt_atual = lerpf(alt_atual, alt_quadril, k)
	esq.set_bone_pose_position(QUADRIL, JUNTAS[QUADRIL] + Vector3(0, alt_atual, 0))
	for i in alvo.size():
		atual[i] = atual[i].lerp(alvo[i], k)
		esq.set_bone_pose_rotation(i, Quaternion.from_euler(atual[i]))


func _livre(dt: float) -> void:
	var v := absf(vel)
	if v < 0.25:
		var r := sin(tempo * 1.7)
		alvo[TRONCO] = Vector3(r * 0.012, 0, 0)
		alvo[BRACO_E] = Vector3(0.04 + r * 0.015, 0, -0.09)
		alvo[BRACO_D] = Vector3(0.04 - r * 0.015, 0, 0.09)
		alvo[ANTE_E].x = 0.18
		alvo[ANTE_D].x = 0.18
		alvo[COXA_E].z = -0.05
		alvo[COXA_D].z = 0.05
		alvo[CABECA] = Vector3(0, sin(tempo * 0.6) * 0.25 * float(not armado), 0)
		return
	var corre := smoothstep(2.4, 5.5, v)
	fase = fmod(fase + dt * v * TAU / lerpf(1.45, 2.75, corre), TAU)
	var a := lerpf(0.5, 0.95, corre) * smoothstep(0.0, 1.0, v)
	for s: int in [0, 1]:
		var f := fase + PI * s
		var o := COXA_E if s == 0 else COXA_D
		var b := BRACO_E if s == 0 else BRACO_D
		alvo[o].x = sin(f) * a + corre * 0.16
		alvo[o + 1].x = -(0.12 + maxf(0.0, cos(f + 0.35)) * lerpf(0.75, 1.65, corre))
		alvo[o + 2].x = -sin(f) * 0.25
		alvo[b].x = -sin(f) * a * 0.85
		alvo[b].z = (-1.0 if s == 0 else 1.0) * lerpf(0.09, 0.16, corre)
		alvo[b + 1].x = lerpf(0.25, 1.55, corre) + maxf(0.0, -sin(f)) * 0.25
	alvo[TRONCO] = Vector3(-lerpf(0.03, 0.2, corre), sin(fase) * 0.13, 0)
	alvo[CABECA].x = lerpf(0.0, 0.14, corre)
	alt_quadril = -absf(sin(fase)) * lerpf(0.02, 0.05, corre) - corre * 0.02


func _na_moto() -> void:
	alvo[QUADRIL] = Vector3(-0.15, 0, 0)
	alvo[TRONCO] = Vector3(-0.28, 0, 0)
	alvo[CABECA] = Vector3(0.32, 0, -inclina * 0.5)
	for s: float in [-1.0, 1.0]:
		var o := COXA_E if s < 0 else COXA_D
		var b := BRACO_E if s < 0 else BRACO_D
		alvo[o] = Vector3(1.42, 0, s * 0.3)
		alvo[o + 1] = Vector3(-1.55, 0, 0)
		alvo[o + 2] = Vector3(0.15, 0, 0)
		alvo[b] = Vector3(1.18, 0, s * 0.22)
		alvo[b + 1] = Vector3(0.45, 0, 0)


func _no_ar() -> void:
	alvo[COXA_E].x = 0.75
	alvo[CANELA_E].x = -0.95
	alvo[COXA_D].x = -0.12
	alvo[CANELA_D].x = -0.5
	alvo[BRACO_E] = Vector3(0.4, 0, -0.85)
	alvo[BRACO_D] = Vector3(-0.2, 0, 0.85)
	alvo[ANTE_E].x = 0.6
	alvo[ANTE_D].x = 0.6


func _nado(dt: float) -> void:
	fase += dt * (3.0 + vel * 1.6)
	var a := clampf(vel * 0.6, 0.0, 1.0)
	alvo[QUADRIL].x = -1.25 * a
	alvo[CABECA].x = 0.95 * a
	alvo[BRACO_E].x = lerpf(1.0 + sin(fase) * 0.4, fmod(fase, TAU), a)
	alvo[BRACO_D].x = lerpf(1.0 - sin(fase) * 0.4, fmod(fase + PI, TAU), a)
	alvo[BRACO_E].z = -0.4 * (1.0 - a)
	alvo[BRACO_D].z = 0.4 * (1.0 - a)
	alvo[COXA_E].x = sin(fase * 2.0) * 0.35
	alvo[COXA_D].x = -sin(fase * 2.0) * 0.35
	alvo[CANELA_E].x = -0.3
	alvo[CANELA_D].x = -0.3
	if a > 0.5:
		for b: int in [BRACO_E, BRACO_D]:
			if absf(atual[b].x - alvo[b].x) > PI:
				atual[b].x = alvo[b].x


func _mole() -> void:
	for i in range(TRONCO, PE_D + 1):
		var t := tempo * 8.0 + i * 2.1
		alvo[i] = Vector3(sin(t) * 0.9, cos(t * 0.8) * 0.3, sin(t * 1.2) * 0.7)
	for o: int in [CANELA_E, CANELA_D]:
		alvo[o] = Vector3(-0.6 - 0.6 * absf(alvo[o].x), 0, 0)
	alvo[TRONCO] *= 0.3
	alvo[CABECA] *= 0.4


func _caido() -> void:
	alvo[BRACO_E] = Vector3(0.3, 0, -1.5)
	alvo[ANTE_E] = Vector3(0.9, 0, 0)
	alvo[BRACO_D] = Vector3(-0.1, 0, 0.9)
	alvo[ANTE_D] = Vector3(0.3, 0, 0)
	alvo[COXA_E] = Vector3(0.55, 0, -0.35)
	alvo[CANELA_E] = Vector3(-1.0, 0, 0)
	alvo[COXA_D] = Vector3(0.05, 0, 0.2)
	alvo[CABECA] = Vector3(0, 0.6, 0)


func _levanta() -> void:
	alvo[COXA_E].x = 1.5
	alvo[CANELA_E].x = -1.9
	alvo[COXA_D].x = 0.6
	alvo[CANELA_D].x = -1.7
	alvo[TRONCO].x = -0.5
	alvo[BRACO_D].x = 0.7
	alt_quadril = -0.35


func _sentado() -> void:
	alt_quadril = -0.42
	for o: int in [COXA_E, COXA_D]:
		alvo[o].x = 1.5
		alvo[o + 1].x = -1.45
	alvo[BRACO_E] = Vector3(0.5, 0, -0.1)
	alvo[ANTE_E].x = 1.0
	alvo[BRACO_D] = Vector3(0.7 + maxf(0.0, sin(tempo * 0.7)) * 0.7, 0, 0.1)
	alvo[ANTE_D].x = 1.1 + maxf(0.0, sin(tempo * 0.7)) * 0.7


func _fala() -> void:
	alvo[BRACO_D] = Vector3(0.55 + sin(tempo * 3.1) * 0.3, 0, 0.25)
	alvo[ANTE_D] = Vector3(1.2 + sin(tempo * 4.3) * 0.5, 0, 0)
	alvo[BRACO_E] = Vector3(0.3 + sin(tempo * 2.3) * 0.2, 0, -0.2)
	alvo[ANTE_E] = Vector3(0.9 + cos(tempo * 3.7) * 0.4, 0, 0)
	alvo[CABECA] = Vector3(sin(tempo * 5.0) * 0.07, sin(tempo * 1.3) * 0.12, 0)
	alvo[TRONCO].y = sin(tempo * 1.1) * 0.08


func _danca() -> void:
	var b := tempo * 6.6
	alvo[QUADRIL] = Vector3(0, sin(b * 0.5) * 0.25, sin(b) * 0.1)
	alvo[TRONCO] = Vector3(0, -sin(b * 0.5) * 0.3, -sin(b) * 0.12)
	alt_quadril = -0.05 - absf(sin(b)) * 0.05
	for s: float in [-1.0, 1.0]:
		var o := COXA_E if s < 0 else COXA_D
		var a := BRACO_E if s < 0 else BRACO_D
		alvo[o] = Vector3(0.25 + sin(b + s) * 0.2, 0, s * 0.12)
		alvo[o + 1].x = -0.5 - sin(b + s) * 0.25
		alvo[a] = Vector3(0.9 + sin(b + s * 1.5) * 0.5, 0, s * 0.5)
		alvo[a + 1].x = 1.3 + cos(b) * 0.3
