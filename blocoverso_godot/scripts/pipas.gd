class_name Pipas
extends Node3D
## Pipas no ceu das favelas: cada favela perto do jogador ganha 2 ou 3 pipas, presas por um fio a um
## telhado da favela. As pipas balancam devagar no vento; de noite somem. Quando o jogador se afasta,
## a favela perde as pipas (e elas voltam quando ele chega perto de novo). So visual: nao bate em nada.

## distancia (blocos) em que uma favela ganha pipas, e acima da qual ela perde
const ALCANCE := 150.0
const SOME := 190.0
## segundos entre as buscas por favelas perto do jogador
const REFRESH := 0.5
## abaixo desta luz (Dia.luz) as pipas nao aparecem
const LUZ_MIN := 0.25
## altura da pipa acima do telhado, e raio do passeio no ar
const ALT_MIN := 8.0
const ALT_MAX := 12.0
const RAIO_MIN := 2.5
const RAIO_MAX := 4.5
const CORES: Array = [
	Color(0.9, 0.15, 0.15),
	Color(1.0, 0.85, 0.1),
	Color(0.2, 0.5, 0.95),
	Color(0.2, 0.8, 0.3),
	Color(1.0, 0.45, 0.1),
	Color(0.95, 0.3, 0.7),
	Color(0.95, 0.95, 0.95),
]

var _t: float = 0.0
var _busca_t: float = 0.0
## Vector2i(zx, zz) -> Array de registros de pipa (vazio se a zona nao tem favela)
var _zonas: Dictionary = {}
var _mat: StandardMaterial3D = null
var _fio_mat: StandardMaterial3D = null
var _fios: ImmediateMesh = null
var _fio_no: MeshInstance3D = null


## materiais e a malha dos fios: criados na primeira vez (nao depende de _ready ter rodado)
func _prepara() -> void:
	if _fios != null:
		return
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fio_mat = StandardMaterial3D.new()
	_fio_mat.albedo_color = Color(0.13, 0.13, 0.13)
	_fio_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fios = ImmediateMesh.new()
	_fio_no = MeshInstance3D.new()
	_fio_no.mesh = _fios
	_fio_no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fio_no)


## Chamada todo quadro com a posicao do jogador (x, z), o delta e a luz do dia (0 noite .. 1 dia).
func update(px: float, pz: float, dt: float, luz: float) -> void:
	_prepara()
	_t += dt
	_busca_t -= dt
	if _busca_t <= 0.0:
		_busca_t = REFRESH
		_procura(px, pz)
	visible = luz > LUZ_MIN
	if not visible:
		return
	_anima()


## Cria as pipas das favelas que entraram no alcance e tira as das que ficaram longe.
func _procura(px: float, pz: float) -> void:
	var zr: float = float(Gen.FAV_Z)
	var zlo_x: int = floori((px - ALCANCE) / zr)
	var zhi_x: int = floori((px + ALCANCE) / zr)
	var zlo_z: int = floori((pz - ALCANCE) / zr)
	var zhi_z: int = floori((pz + ALCANCE) / zr)
	for zz in range(zlo_z, zhi_z + 1):
		for zx in range(zlo_x, zhi_x + 1):
			var k := Vector2i(zx, zz)
			if _zonas.has(k):
				continue
			var c: Vector2 = _centro(zx, zz)
			if c.distance_to(Vector2(px, pz)) > ALCANCE:
				continue
			_zonas[k] = _cria_zona(zx, zz)
	for k in _zonas.keys():
		var c2: Vector2 = _centro(k.x, k.y)
		if c2.distance_to(Vector2(px, pz)) > SOME:
			for r in _zonas[k]:
				(r["no"] as MeshInstance3D).queue_free()
			_zonas.erase(k)


func _centro(zx: int, zz: int) -> Vector2:
	var zr: int = Gen.FAV_Z
	return Vector2(zx * zr + zr / 2.0, zz * zr + zr / 2.0)


## Pipas de uma zona: 2 ou 3, cada uma presa ao telhado de uma casa sorteada da favela.
## O sorteio usa a zona como semente, entao a mesma favela tem sempre as mesmas pipas.
func _cria_zona(zx: int, zz: int) -> Array:
	var recs: Array = []
	var zona = Gen.favela_zone(zx, zz)
	if zona == null or (zona["lots"] as Array).is_empty():
		return recs
	var lots: Array = zona["lots"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(zx, zz))
	var n: int = 2 + rng.randi_range(0, 1)
	for k in range(n):
		var L: Dictionary = lots[rng.randi_range(0, lots.size() - 1)]
		var ancora := Vector3(float(L["ox"]) + float(L["w"]) * 0.5, float(L["top"]) + 3.0, float(L["oz"]) + float(L["d"]) * 0.5)
		var no := MeshInstance3D.new()
		var a: Color = CORES[rng.randi_range(0, CORES.size() - 1)]
		var b: Color = CORES[rng.randi_range(0, CORES.size() - 1)]
		no.mesh = _malha_pipa(a, b)
		no.material_override = _mat
		no.scale = Vector3.ONE * 1.5
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)
		var sentido: float = 1.0 if rng.randf() < 0.5 else -1.0
		recs.append({
			"no": no,
			"ancora": ancora,
			"raio": rng.randf_range(RAIO_MIN, RAIO_MAX),
			"vel": sentido * rng.randf_range(0.35, 0.6),
			"fase": rng.randf() * TAU,
			"alt": rng.randf_range(ALT_MIN, ALT_MAX),
		})
	return recs


## Movimento: cada pipa anda numa elipse acima do telhado, sobe e desce um pouco, e o fio vai do telhado a ela.
func _anima() -> void:
	var linhas: Array = []
	for zona in _zonas.values():
		for r in zona:
			var fase: float = r["fase"]
			var ang: float = fase + _t * float(r["vel"])
			var ancora: Vector3 = r["ancora"]
			var raio: float = r["raio"]
			var pos := Vector3(
				ancora.x + cos(ang) * raio,
				ancora.y + float(r["alt"]) + sin(_t * 0.9 + fase) * 1.2,
				ancora.z + sin(ang) * raio * 0.6)
			var no: MeshInstance3D = r["no"]
			no.position = pos
			no.rotation = Vector3(-0.3 + sin(_t * 1.7 + fase) * 0.12, -ang, sin(_t * 1.3 + fase) * 0.2)
			linhas.append(ancora)
			linhas.append(pos)
	_fios.clear_surfaces()
	if linhas.is_empty():
		return
	_fios.surface_begin(Mesh.PRIMITIVE_LINES, _fio_mat)
	for p in linhas:
		_fios.surface_add_vertex(p)
	_fios.surface_end()


## Malha de uma pipa: losango com as metades de duas cores, e um rabo de faixas que pende de baixo.
## Fica no plano XY, de frente para +Z (o material nao tem lado, entao da para ver dos dois lados).
static func _malha_pipa(a: Color, b: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var topo := Vector3(0.0, 0.55, 0.0)
	var esq := Vector3(-0.38, 0.1, 0.0)
	var dir := Vector3(0.38, 0.1, 0.0)
	var baixo := Vector3(0.0, -0.72, 0.0)
	var meio := Vector3(0.0, 0.1, 0.0)
	_tri(st, a, topo, esq, meio)
	_tri(st, a, esq, baixo, meio)
	_tri(st, b, topo, meio, dir)
	_tri(st, b, meio, dir, baixo)
	# rabo: 4 faixas, alternando a cor da pipa e branco
	var y: float = -0.72
	for k in range(4):
		var y2: float = y - 0.28
		var c: Color = a if k % 2 == 0 else Color(1.0, 1.0, 1.0)
		_tri(st, c, Vector3(-0.06, y, 0.0), Vector3(-0.06, y2, 0.0), Vector3(0.06, y, 0.0))
		_tri(st, c, Vector3(0.06, y, 0.0), Vector3(-0.06, y2, 0.0), Vector3(0.06, y2, 0.0))
		y = y2
	return st.commit()


static func _tri(st: SurfaceTool, c: Color, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.set_color(c)
	st.add_vertex(p1)
	st.set_color(c)
	st.add_vertex(p2)
	st.set_color(c)
	st.add_vertex(p3)
