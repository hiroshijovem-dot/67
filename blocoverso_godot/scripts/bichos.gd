class_name Bichos
extends Node3D
## Bichinhos de bloco que andam pelo mundo (so visual, sem colisao):
## porcos, ovelhas, vacas e galinhas na grama; coelhos na neve; camelos na areia do deserto.
## Nascem no bioma certo, perto do jogador, e somem quando ficam longe.
## Cada um tem corpo, cabeca e quatro patas: as patas balancam quando anda e a cabeca abaixa para pastar quando para.

const COUNT := 16
const NEAR_MIN := 10.0
const NEAR_MAX := 30.0
const FAR := 40.0
const VEL := 1.1
## tipos de bicho (indice em ESPECIES)
const PORCO := 0
const OVELHA := 1
const VACA := 2
const COELHO := 3
const CAMELO := 4
const GALINHA := 5
## medidas e cores de cada tipo. quadril/perna: altura e comprimento das patas;
## cabeca/cabeca_pos: tamanho e lugar da cabeca; pescoco/pescoco_pos: caixa do pescoco (zero = sem pescoco)
const ESPECIES: Array = [
	{"corpo": Vector3(0.7, 0.55, 1.0), "quadril": 0.42, "perna": 0.42,
		"cabeca": Vector3(0.5, 0.5, 0.5), "cabeca_pos": Vector3(0.0, 0.95, -0.62),
		"pescoco": Vector3.ZERO, "pescoco_pos": Vector3.ZERO,
		"orelhas": false, "corcova": false, "manchas": false,
		"cor_corpo": Color(1.0, 0.62, 0.66), "cor_cabeca": Color(1.0, 0.55, 0.6), "cor_pata": Color(0.9, 0.45, 0.5), "cor_manchas": Color(0.1, 0.08, 0.08)},
	{"corpo": Vector3(0.74, 0.6, 1.02), "quadril": 0.4, "perna": 0.4,
		"cabeca": Vector3(0.46, 0.46, 0.46), "cabeca_pos": Vector3(0.0, 0.95, -0.62),
		"pescoco": Vector3.ZERO, "pescoco_pos": Vector3.ZERO,
		"orelhas": false, "corcova": false, "manchas": false,
		"cor_corpo": Color(0.95, 0.95, 0.92), "cor_cabeca": Color(0.62, 0.56, 0.5), "cor_pata": Color(0.3, 0.3, 0.32), "cor_manchas": Color(0.1, 0.08, 0.08)},
	{"corpo": Vector3(0.78, 0.66, 1.1), "quadril": 0.44, "perna": 0.44,
		"cabeca": Vector3(0.5, 0.5, 0.5), "cabeca_pos": Vector3(0.0, 1.0, -0.66),
		"pescoco": Vector3.ZERO, "pescoco_pos": Vector3.ZERO,
		"orelhas": false, "corcova": false, "manchas": true,
		"cor_corpo": Color(0.97, 0.96, 0.94), "cor_cabeca": Color(0.42, 0.28, 0.18), "cor_pata": Color(0.2, 0.15, 0.12), "cor_manchas": Color(0.12, 0.1, 0.08)},
	{"corpo": Vector3(0.42, 0.34, 0.5), "quadril": 0.17, "perna": 0.17,
		"cabeca": Vector3(0.3, 0.3, 0.3), "cabeca_pos": Vector3(0.0, 0.5, -0.3),
		"pescoco": Vector3.ZERO, "pescoco_pos": Vector3.ZERO,
		"orelhas": true, "corcova": false, "manchas": false, "salto": 0.12,
		"cor_corpo": Color(0.6, 0.5, 0.42), "cor_cabeca": Color(0.62, 0.52, 0.44), "cor_pata": Color(0.45, 0.38, 0.32), "cor_manchas": Color(0.1, 0.08, 0.08)},
	{"corpo": Vector3(0.7, 0.62, 1.2), "quadril": 0.6, "perna": 0.6,
		"cabeca": Vector3(0.4, 0.42, 0.46), "cabeca_pos": Vector3(0.0, 1.55, -0.78),
		"pescoco": Vector3(0.3, 0.6, 0.3), "pescoco_pos": Vector3(0.0, 1.2, -0.62),
		"orelhas": false, "corcova": true, "manchas": false,
		"cor_corpo": Color(0.84, 0.7, 0.46), "cor_cabeca": Color(0.86, 0.72, 0.48), "cor_pata": Color(0.62, 0.48, 0.3), "cor_manchas": Color(0.1, 0.08, 0.08)},
	{"corpo": Vector3(0.36, 0.34, 0.42), "quadril": 0.2, "perna": 0.2,
		"cabeca": Vector3(0.24, 0.26, 0.24), "cabeca_pos": Vector3(0.0, 0.62, -0.26),
		"pescoco": Vector3.ZERO, "pescoco_pos": Vector3.ZERO,
		"orelhas": false, "corcova": false, "manchas": false, "crista": true, "bico": true, "salto": 0.08,
		"cor_corpo": Color(1.0, 0.99, 0.96), "cor_cabeca": Color(1.0, 0.99, 0.96), "cor_pata": Color(0.95, 0.6, 0.2), "cor_manchas": Color(0.1, 0.08, 0.08)},
]

var world
var nos: Array = []
var pernas: Array = []
var cabecas: Array = []
var pos := PackedVector3Array()
var dir := PackedFloat32Array()
var vivo := PackedByteArray()
var tipo := PackedInt32Array()
var espera := PackedFloat32Array()
var passo := PackedFloat32Array()
var _mats: Dictionary = {}


func _init(w) -> void:
	world = w


func _ready() -> void:
	pos.resize(COUNT)
	dir.resize(COUNT)
	vivo.resize(COUNT)
	tipo.resize(COUNT)
	espera.resize(COUNT)
	passo.resize(COUNT)
	for i in range(COUNT):
		tipo[i] = -1
		var no := Node3D.new()
		no.visible = false
		add_child(no)
		nos.append(no)
		pernas.append([])
		cabecas.append(null)


## Monta o bicho: corpo comprido, cabeca na frente (lado -Z), quatro patas em articulacoes no quadril.
## Devolve as patas (para balancar) e a cabeca (para abaixar ao pastar).
func _monta(no: Node3D, t: int) -> Dictionary:
	var e: Dictionary = ESPECIES[t]
	var corpo: Vector3 = e["corpo"]
	var quadril: float = e["quadril"]
	var perna: float = e["perna"]
	var cor_corpo: Color = e["cor_corpo"]
	var cor_cabeca: Color = e["cor_cabeca"]
	var cor_pata: Color = e["cor_pata"]
	var meio_corpo: float = quadril + corpo.y * 0.5
	var topo_corpo: float = quadril + corpo.y
	_caixa(no, Vector3(0.0, meio_corpo, 0.0), corpo, _material(cor_corpo))
	var pescoco: Vector3 = e["pescoco"]
	if pescoco != Vector3.ZERO:
		_caixa(no, e["pescoco_pos"], pescoco, _material(cor_corpo))
	if e["corcova"]:
		_caixa(no, Vector3(0.0, topo_corpo + 0.12, 0.15), Vector3(0.5, 0.26, 0.5), _material(cor_corpo))
	if e["manchas"]:
		for lado in [-1.0, 1.0]:
			_caixa(no, Vector3(lado * (corpo.x * 0.5 + 0.01), meio_corpo + 0.05, -0.1), Vector3(0.03, 0.3, 0.36), _material(e["cor_manchas"]))
	# cabeca num pivo proprio, para abaixar e levantar
	var cab := Node3D.new()
	cab.position = e["cabeca_pos"]
	no.add_child(cab)
	var tc: Vector3 = e["cabeca"]
	_caixa(cab, Vector3.ZERO, tc, _material(cor_cabeca))
	if e["orelhas"]:
		for lado in [-1.0, 1.0]:
			_caixa(cab, Vector3(lado * tc.x * 0.25, tc.y * 0.5 + 0.12, 0.02), Vector3(0.08, 0.26, 0.05), _material(cor_cabeca))
	if e.get("crista", false):
		_caixa(cab, Vector3(0.0, tc.y * 0.5 + 0.05, -0.02), Vector3(0.05, 0.1, 0.12), _material(Color(0.85, 0.12, 0.12)))
	if e.get("bico", false):
		_caixa(cab, Vector3(0.0, -0.02, -tc.z * 0.5 - 0.03), Vector3(0.08, 0.06, 0.06), _material(Color(1.0, 0.7, 0.2)))
	# patas em quatro quadris, cada uma com a sua articulacao
	var patas: Array = []
	var qx: float = corpo.x * 0.32
	var qz: float = corpo.z * 0.34
	var lw: float = corpo.x * 0.26
	for q in [Vector3(-qx, quadril, qz), Vector3(qx, quadril, qz), Vector3(-qx, quadril, -qz), Vector3(qx, quadril, -qz)]:
		var art := Node3D.new()
		art.position = q
		no.add_child(art)
		_caixa(art, Vector3(0.0, -perna * 0.5, 0.0), Vector3(lw, perna, lw), _material(cor_pata))
		patas.append(art)
	return {"patas": patas, "cabeca": cab}


func _caixa(pai: Node3D, centro: Vector3, tam: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = mat
	mi.position = centro
	pai.add_child(mi)


func _material(c: Color) -> StandardMaterial3D:
	if _mats.has(c):
		return _mats[c]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	_mats[c] = m
	return m


## Troca o tipo do bicho: tira as partes antigas e monta as da nova especie.
func _troca_tipo(i: int, t: int) -> void:
	var no: Node3D = nos[i]
	for c in no.get_children():
		no.remove_child(c)
		c.queue_free()
	var m: Dictionary = _monta(no, t)
	pernas[i] = m["patas"]
	cabecas[i] = m["cabeca"]
	tipo[i] = t


func update(dt: float, px: float, py: float, pz: float) -> void:
	var me := Vector3(px, py, pz)
	for i in range(COUNT):
		if vivo[i] == 0 or Vector2(pos[i].x - px, pos[i].z - pz).length() > FAR:
			_nasce(i, me)
		if vivo[i] == 1:
			_anda(i, dt)


## Procura um lugar perto do jogador num bioma que tenha bicho e poe um bicho da especie certa la.
func _nasce(i: int, me: Vector3) -> void:
	vivo[i] = 0
	nos[i].visible = false
	for k in range(12):
		var a: float = randf() * TAU
		var r: float = randf_range(NEAR_MIN, NEAR_MAX)
		var x: int = floori(me.x + cos(a) * r)
		var z: int = floori(me.z + sin(a) * r)
		var t: int = _escolhe_tipo(Gen.biome_at(x, z))
		if t < 0:
			continue
		var g: int = _chao_livre(x, z, floori(me.y), _chao_do(t))
		if g < 0:
			continue
		if tipo[i] != t:
			_troca_tipo(i, t)
		pos[i] = Vector3(x + 0.5, g + 1.0, z + 0.5)
		dir[i] = randf() * TAU
		espera[i] = randf_range(0.0, 2.0)
		passo[i] = 0.0
		vivo[i] = 1
		nos[i].visible = true
		return


## Que especie pode nascer em cada bioma. -1: bioma sem bicho.
func _escolhe_tipo(bio: int) -> int:
	if bio == Gen.BIO_SNOW:
		return COELHO
	if bio == Gen.BIO_DESERT:
		return CAMELO
	if bio != Gen.BIO_PLAINS and bio != Gen.BIO_FOREST:
		return -1
	var s: float = randf()
	if s < 0.3:
		return PORCO
	if s < 0.55:
		return OVELHA
	if s < 0.75:
		return VACA
	return GALINHA


## Bloco onde cada especie anda: grama, neve ou areia.
func _chao_do(t: int) -> int:
	if t == COELHO:
		return Blk.SNOW
	if t == CAMELO:
		return Blk.SAND
	return Blk.GRASS


## Altura (y do bloco) de um ponto do chao certo, procurando perto da altura do jogador. -1 se nao tem chao livre.
func _chao_livre(x: int, z: int, y0: int, bloco: int) -> int:
	for y in range(y0 + 10, y0 - 11, -1):
		if world.get_block(x, y, z) == bloco and world.get_block(x, y + 1, z) == Blk.AIR:
			return y
	return -1


## Anda na direcao do bicho; ao bater numa parede, de degrau alto ou agua, vira e espera um pouco.
func _anda(i: int, dt: float) -> void:
	var chao: int = _chao_do(tipo[i])
	if espera[i] > 0.0:
		espera[i] -= dt
	else:
		if randf() < dt * 0.25:
			espera[i] = randf_range(1.0, 3.0)
		else:
			var p: Vector3 = pos[i]
			var nx: float = p.x - sin(dir[i]) * VEL * dt
			var nz: float = p.z - cos(dir[i]) * VEL * dt
			var ix: int = floori(nx)
			var iz: int = floori(nz)
			var ny: float = p.y
			var ok: bool = true
			if ix != floori(p.x) or iz != floori(p.z):
				var g: int = _chao_ao(ix, iz, floori(p.y), chao)
				if g < 0 or absf(float(g) + 1.0 - p.y) > 1.2:
					ok = false
				else:
					ny = float(g) + 1.0
			if ok:
				pos[i] = Vector3(nx, ny, nz)
				passo[i] += dt * 6.0
			else:
				dir[i] += randf_range(1.5, 2.8)
				espera[i] = 0.4
	# patas: a diagonal anda junto; parado, as patas ficam paradas
	var balanco: float = sin(passo[i]) * 0.6 if espera[i] <= 0.0 else 0.0
	var pe: Array = pernas[i]
	pe[0].rotation.x = balanco
	pe[3].rotation.x = balanco
	pe[1].rotation.x = -balanco
	pe[2].rotation.x = -balanco
	# cabeca: abaixa para pastar quando para, levanta quando anda
	var cab: Node3D = cabecas[i]
	var alvo: float = -0.55 if espera[i] > 0.0 else 0.0
	cab.rotation.x = lerpf(cab.rotation.x, alvo, minf(1.0, dt * 4.0))
	# coelho e galinha pulam um pouco a cada passo
	var salto: float = float(ESPECIES[tipo[i]].get("salto", 0.0))
	var sobe: float = absf(sin(passo[i])) * salto if espera[i] <= 0.0 else 0.0
	nos[i].position = pos[i] + Vector3(0.0, sobe, 0.0)
	nos[i].rotation.y = dir[i]


## Chao certo (com ar em cima) que o bicho pode pisar, de no maximo 3 blocos abaixo a 2 acima do pe.
func _chao_ao(x: int, z: int, y0: int, bloco: int) -> int:
	for y in range(y0 + 2, y0 - 4, -1):
		if world.get_block(x, y, z) == bloco and world.get_block(x, y + 1, z) == Blk.AIR:
			return y
	return -1
