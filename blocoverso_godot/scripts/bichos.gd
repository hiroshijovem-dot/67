class_name Bichos
extends Node3D
## Bichinhos de bloco que andam pela grama (so visual, sem colisao): porcos, ovelhas e vacas.
## Nascem na grama perto do jogador, nas planicies e florestas, e somem quando ficam longe.
## Cada um tem corpo, cabeca e quatro patas; as patas balancam quando ele anda.

const COUNT := 14
const NEAR_MIN := 10.0
const NEAR_MAX := 30.0
const FAR := 40.0
const VEL := 1.1
## cores por tipo: 0 porco, 1 ovelha, 2 vaca
const CORES_CORPO: Array = [Color(1.0, 0.62, 0.66), Color(0.95, 0.95, 0.92), Color(0.97, 0.96, 0.94)]
const CORES_CABECA: Array = [Color(1.0, 0.55, 0.6), Color(0.62, 0.56, 0.5), Color(0.42, 0.28, 0.18)]
const CORES_PATA: Array = [Color(0.9, 0.45, 0.5), Color(0.3, 0.3, 0.32), Color(0.2, 0.15, 0.12)]

var world
var nos: Array = []
var pernas: Array = []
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
		tipo[i] = i % 3
		var no := Node3D.new()
		no.visible = false
		add_child(no)
		nos.append(no)
		pernas.append(_monta(no, tipo[i]))


## Monta o bicho: corpo comprido, cabeca na frente (lado -Z), quatro patas em articulacoes no quadril.
func _monta(no: Node3D, t: int) -> Array:
	_caixa(no, Vector3(0.0, 0.7, 0.0), Vector3(0.7, 0.55, 1.0), _material(CORES_CORPO[t]))
	_caixa(no, Vector3(0.0, 0.95, -0.62), Vector3(0.5, 0.5, 0.5), _material(CORES_CABECA[t]))
	var patas: Array = []
	var quadris: Array = [Vector3(-0.22, 0.42, 0.34), Vector3(0.22, 0.42, 0.34), Vector3(-0.22, 0.42, -0.34), Vector3(0.22, 0.42, -0.34)]
	for q in quadris:
		var art := Node3D.new()
		art.position = q
		no.add_child(art)
		_caixa(art, Vector3(0.0, -0.2, 0.0), Vector3(0.18, 0.4, 0.18), _material(CORES_PATA[t]))
		patas.append(art)
	return patas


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


func update(dt: float, px: float, py: float, pz: float) -> void:
	var me := Vector3(px, py, pz)
	for i in range(COUNT):
		if vivo[i] == 0 or Vector2(pos[i].x - px, pos[i].z - pz).length() > FAR:
			_nasce(i, me)
		if vivo[i] == 1:
			_anda(i, dt)


## Procura um lugar de grama perto do jogador (planicie ou floresta) e poe o bicho la.
func _nasce(i: int, me: Vector3) -> void:
	vivo[i] = 0
	nos[i].visible = false
	for k in range(12):
		var a: float = randf() * TAU
		var r: float = randf_range(NEAR_MIN, NEAR_MAX)
		var x: int = floori(me.x + cos(a) * r)
		var z: int = floori(me.z + sin(a) * r)
		var bio: int = Gen.biome_at(x, z)
		if bio != Gen.BIO_PLAINS and bio != Gen.BIO_FOREST:
			continue
		var g: int = _grama(x, z, floori(me.y))
		if g < 0:
			continue
		pos[i] = Vector3(x + 0.5, g + 1.0, z + 0.5)
		dir[i] = randf() * TAU
		espera[i] = randf_range(0.0, 2.0)
		passo[i] = 0.0
		vivo[i] = 1
		nos[i].visible = true
		return


## Altura (y do bloco de grama) de um ponto, procurando perto da altura do jogador. -1 se nao tem grama livre.
func _grama(x: int, z: int, y0: int) -> int:
	for y in range(y0 + 10, y0 - 11, -1):
		if world.get_block(x, y, z) == Blk.GRASS and world.get_block(x, y + 1, z) == Blk.AIR:
			return y
	return -1


## Anda na direcao do bicho; ao bater numa parede, de degrau alto ou agua, vira e espera um pouco.
func _anda(i: int, dt: float) -> void:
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
				var g: int = _chao_ao(ix, iz, floori(p.y))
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
	nos[i].position = pos[i]
	nos[i].rotation.y = dir[i]


## Grama livre (com ar em cima) que o bicho pode pisar, de no maximo 3 blocos abaixo a 2 acima do pe.
func _chao_ao(x: int, z: int, y0: int) -> int:
	for y in range(y0 + 2, y0 - 4, -1):
		if world.get_block(x, y, z) == Blk.GRASS and world.get_block(x, y + 1, z) == Blk.AIR:
			return y
	return -1
