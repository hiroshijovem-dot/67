class_name Bichos
extends Node3D
## Bichinhos de bloco que andam pelo mundo (so visual, sem colisao):
## porcos, ovelhas, vacas e galinhas na grama; coelhos na neve; camelos na areia do deserto.
## Nascem no bioma certo, perto do jogador, e somem quando ficam longe.
## Cada bicho e montado com caixas de textura (estilo Minecraft): cada especie tem a sua
## textura gerada aqui no codigo, com olhos, focinho, manchas, orelhas e asas pintados.
## As patas balancam quando anda, a cabeca abaixa para pastar quando para, e alguns pulam ou batem asas.

const COUNT := 16
const NEAR_MIN := 10.0
const NEAR_MAX := 30.0
const FAR := 40.0
const VEL := 1.1
## tamanho de um pixel de modelo em blocos (16 pixels = 1 bloco)
const PX := 0.0625
## lado da textura de cada especie, em pixels
const TS := 128
## tipos de bicho (indice nas listas de especie)
const PORCO := 0
const OVELHA := 1
const VACA := 2
const COELHO := 3
const CAMELO := 4
const GALINHA := 5
## altura do pulo a cada passo (blocos); 0 = nao pula
const SALTO: Array = [0.0, 0.0, 0.0, 0.12, 0.0, 0.08]

var world
var nos: Array = []
var pernas: Array = []
var cabecas: Array = []
var caudas: Array = []
var asas: Array = []
var pos := PackedVector3Array()
var dir := PackedFloat32Array()
var vivo := PackedByteArray()
var tipo := PackedInt32Array()
var espera := PackedFloat32Array()
var passo := PackedFloat32Array()
## cache por especie: material (textura) e pecas (definicao + malha)
var _especies: Dictionary = {}


## Uma tela de textura: reserva areas para as caixas e pinta as faces.
class Tela:
	var img: Image
	var tam: int
	var cx := 0
	var cy := 0
	var linha := 0
	var rng := RandomNumberGenerator.new()

	func _init(t: int, semente: int) -> void:
		tam = t
		img = Image.create(t, t, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.0, 0.0, 0.0, 0.0))
		rng.seed = semente

	## Reserva a area de uma caixa w x h x d (pixels) e devolve a origem (canto de cima, a esquerda).
	func reserva(w: int, h: int, d: int) -> Vector2i:
		var fw := 2 * d + 2 * w
		var fh := d + h
		if cx + fw > tam:
			cx = 0
			cy += linha
			linha = 0
		var o := Vector2i(cx, cy)
		cx += fw
		linha = maxi(linha, fh)
		return o

	## Pinta uma face com a cor, com um pouco de variacao de pixel a pixel (aspecto de textura).
	func pinta(r: Rect2i, cor: Color, ruido: float) -> void:
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x):
				var k := 1.0 + (rng.randf() * 2.0 - 1.0) * ruido
				img.set_pixel(xx, yy, Color(clampf(cor.r * k, 0.0, 1.0), clampf(cor.g * k, 0.0, 1.0), clampf(cor.b * k, 0.0, 1.0), 1.0))

	## Pinta um retangulo dentro de uma face, em coordenadas da face (sem variacao).
	func ponto(r: Rect2i, x: int, y: int, w: int, h: int, cor: Color) -> void:
		for yy in range(y, y + h):
			for xx in range(x, x + w):
				if xx >= 0 and yy >= 0 and xx < r.size.x and yy < r.size.y:
					img.set_pixel(r.position.x + xx, r.position.y + yy, cor)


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
		caudas.append(null)
		asas.append([])


## Faces de uma caixa no layout do Minecraft, a partir da origem (u, v) da textura.
func _faces(o: Vector2i, w: int, h: int, d: int) -> Dictionary:
	return {
		"cima": Rect2i(o.x + d, o.y, w, d),
		"baixo": Rect2i(o.x + d + w, o.y, w, d),
		"direita": Rect2i(o.x, o.y + d, d, h),
		"frente": Rect2i(o.x + d, o.y + d, w, h),
		"esquerda": Rect2i(o.x + d + w, o.y + d, d, h),
		"tras": Rect2i(o.x + 2 * d + w, o.y + d, w, h),
	}


## Malha de uma caixa centrada na origem, com as faces mapeadas nas areas da textura.
## A frente (-Z, lado da cabeca) fica com a textura de frente para fora.
func _malha(tam: Vector3, fac: Dictionary, ts: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var meio := tam * (PX * 0.5)
	var lados := [
		["cima", Vector3.UP, Vector3(0, 0, -1)],
		["baixo", Vector3.DOWN, Vector3(0, 0, -1)],
		["direita", Vector3.RIGHT, Vector3.UP],
		["frente", Vector3(0, 0, -1), Vector3.UP],
		["esquerda", Vector3.LEFT, Vector3.UP],
		["tras", Vector3(0, 0, 1), Vector3.UP],
	]
	for lado in lados:
		var r: Rect2i = fac[lado[0]]
		var n: Vector3 = lado[1]
		var up: Vector3 = lado[2]
		var rv: Vector3 = (-n).cross(up)
		var cf := Vector3(n.x * meio.x, n.y * meio.y, n.z * meio.z)
		var hw := absf(rv.x) * meio.x + absf(rv.y) * meio.y + absf(rv.z) * meio.z
		var hh := absf(up.x) * meio.x + absf(up.y) * meio.y + absf(up.z) * meio.z
		var tl := cf - rv * hw + up * hh
		var tr := cf + rv * hw + up * hh
		var br := cf + rv * hw - up * hh
		var bl := cf - rv * hw - up * hh
		var u0 := float(r.position.x) / ts
		var u1 := float(r.end.x) / ts
		var v0 := float(r.position.y) / ts
		var v1 := float(r.end.y) / ts
		for v in [[tl, Vector2(u0, v0)], [tr, Vector2(u1, v0)], [br, Vector2(u1, v1)], [tl, Vector2(u0, v0)], [br, Vector2(u1, v1)], [bl, Vector2(u0, v1)]]:
			st.set_normal(n)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


## Monta a textura e as malhas de uma especie (uma vez; depois reusa).
func _especie(t: int) -> Dictionary:
	if _especies.has(t):
		return _especies[t]
	var defs: Array = _definicoes(t)
	var tela := Tela.new(TS, 1000 + t * 77)
	var pecas: Array = []
	for d in defs:
		var tam: Vector3 = d["tam"]
		var w := int(tam.x)
		var h := int(tam.y)
		var dd := int(tam.z)
		var o := tela.reserva(w, h, dd)
		var fac := _faces(o, w, h, dd)
		var ruido: float = d.get("ruido", 0.03)
		for nome in fac:
			tela.pinta(fac[nome], d["cor"], ruido)
		for op in d.get("ops", []):
			tela.ponto(fac[op[0]], op[1], op[2], op[3], op[4], op[5])
		pecas.append({"def": d, "malha": _malha(tam, fac, TS)})
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(tela.img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var r := {"mat": mat, "pecas": pecas}
	_especies[t] = r
	return r


## Cria uma peca (malha) num no. centro em pixels, relativo ao no pai.
func _peca(pai: Node3D, centro: Vector3, malha: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = mat
	mi.position = centro * PX
	pai.add_child(mi)


## Monta o bicho na raiz "no". Devolve as patas, a cabeca, a cauda e as asas (para animar).
func _monta(no: Node3D, t: int) -> Dictionary:
	var sp: Dictionary = _especie(t)
	var mat: Material = sp["mat"]
	var nos_p: Dictionary = {}
	var patas: Array = []
	var asas_t: Array = []
	var cabeca: Node3D = null
	var cauda: Node3D = null
	for p in sp["pecas"]:
		var d: Dictionary = p["def"]
		var malha: ArrayMesh = p["malha"]
		var centro: Vector3 = d["centro"]
		var papel: String = d.get("papel", "")
		var pai: Node3D = no
		if d.has("pai"):
			pai = nos_p[d["pai"]]
		if d.has("pivs"):
			for q in d["pivs"]:
				var pv := Node3D.new()
				pv.position = q * PX
				pai.add_child(pv)
				_peca(pv, centro, malha, mat)
				if papel == "perna":
					patas.append(pv)
				elif papel == "asa":
					asas_t.append(pv)
		elif d.has("piv"):
			var pv := Node3D.new()
			pv.position = d["piv"] * PX
			pai.add_child(pv)
			nos_p[d["nome"]] = pv
			_peca(pv, centro, malha, mat)
			if papel == "cabeca":
				cabeca = pv
			elif papel == "cauda":
				cauda = pv
		else:
			_peca(pai, centro, malha, mat)
			if d.get("espelho", false):
				_peca(pai, Vector3(-centro.x, centro.y, centro.z), malha, mat)
	return {"patas": patas, "cabeca": cabeca, "cauda": cauda, "asas": asas_t}


## Troca o tipo do bicho: tira as partes antigas e monta as da nova especie.
func _troca_tipo(i: int, t: int) -> void:
	var no: Node3D = nos[i]
	for c in no.get_children():
		no.remove_child(c)
		c.queue_free()
	var m: Dictionary = _monta(no, t)
	pernas[i] = m["patas"]
	cabecas[i] = m["cabeca"]
	caudas[i] = m["cauda"]
	asas[i] = m["asas"]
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
	var andando: bool = espera[i] <= 0.0
	# patas: a diagonal anda junto (pares 0-3 e 1-2; galinha tem so duas); parado, as patas ficam paradas
	var balanco: float = sin(passo[i]) * 0.6 if andando else 0.0
	var pe: Array = pernas[i]
	for k in range(pe.size()):
		pe[k].rotation.x = balanco * (1.0 if (k == 0 or k == 3) else -1.0)
	# cabeca: abaixa para pastar quando para, levanta quando anda
	var cab: Node3D = cabecas[i]
	var alvo: float = -0.55 if not andando else 0.0
	cab.rotation.x = lerpf(cab.rotation.x, alvo, minf(1.0, dt * 4.0))
	# cauda balanca quando anda
	var cau = caudas[i]
	if cau != null:
		cau.rotation.y = sin(passo[i] * 0.5) * 0.3 if andando else 0.0
	# asas da galinha batem quando anda
	var bate: float = sin(passo[i] * 2.0) * 0.35 if andando else 0.0
	var asa: Array = asas[i]
	for k in range(asa.size()):
		asa[k].rotation.z = bate * (-1.0 if k == 0 else 1.0)
	# coelho e galinha pulam um pouco a cada passo
	var salto: float = float(SALTO[tipo[i]])
	var sobe: float = absf(sin(passo[i])) * salto if andando else 0.0
	nos[i].position = pos[i] + Vector3(0.0, sobe, 0.0)
	nos[i].rotation.y = dir[i]


## Chao certo (com ar em cima) que o bicho pode pisar, de no maximo 3 blocos abaixo a 2 acima do pe.
func _chao_ao(x: int, z: int, y0: int, bloco: int) -> int:
	for y in range(y0 + 2, y0 - 4, -1):
		if world.get_block(x, y, z) == bloco and world.get_block(x, y + 1, z) == Blk.AIR:
			return y
	return -1


## Medidas (pixels de modelo, origem no chao, cabeca para -Z), cores e pinturas de cada especie.
## tam: caixa; centro: onde fica (relativo ao pivo, se tiver "piv"/"pivs", ou ao pai, ou a raiz);
## piv: pivo de articulacao (cabeca, cauda); pivs: varios pivos iguais (patas, asas);
## pai: nome da peca em que esta presa; espelho: faz tambem o lado oposto;
## ops: pinturas [face, x, y, larg, alt, cor] por cima da cor base.
func _definicoes(t: int) -> Array:
	match t:
		PORCO:
			return _def_porco()
		OVELHA:
			return _def_ovelha()
		VACA:
			return _def_vaca()
		COELHO:
			return _def_coelho()
		CAMELO:
			return _def_camelo()
		GALINHA:
			return _def_galinha()
	return []


func _def_porco() -> Array:
	var rosa := Color8(240, 170, 176)
	var focinho := Color8(232, 142, 152)
	var escuro := Color8(30, 22, 24)
	var narina := Color8(120, 60, 70)
	return [
		{"nome": "corpo", "tam": Vector3(10, 8, 16), "centro": Vector3(0, 10, 0), "cor": rosa, "papel": "corpo"},
		{"nome": "cabeca", "tam": Vector3(8, 8, 8), "centro": Vector3(0, 0, -4), "piv": Vector3(0, 12, -8), "cor": rosa, "papel": "cabeca",
			"ops": [["frente", 1, 2, 1, 1, escuro], ["frente", 6, 2, 1, 1, escuro]]},
		{"nome": "focinho", "pai": "cabeca", "tam": Vector3(4, 3, 2), "centro": Vector3(0, -1, -9), "cor": focinho,
			"ops": [["frente", 1, 1, 1, 1, narina], ["frente", 2, 1, 1, 1, narina]]},
		{"nome": "orelha", "pai": "cabeca", "espelho": true, "tam": Vector3(2, 2, 1), "centro": Vector3(3, 5, -2), "cor": focinho},
		{"nome": "pata", "tam": Vector3(4, 6, 4), "centro": Vector3(0, -3, 0), "papel": "perna", "cor": Color8(226, 140, 148),
			"pivs": [Vector3(-3, 6, -5), Vector3(3, 6, -5), Vector3(-3, 6, 5), Vector3(3, 6, 5)]},
		{"nome": "rabinho", "tam": Vector3(1, 2, 1), "centro": Vector3(0, 11.5, 8.5), "cor": rosa},
	]


func _def_ovelha() -> Array:
	var la := Color8(238, 236, 230)
	var cara := Color8(120, 108, 98)
	var escuro := Color8(30, 26, 24)
	var perna := Color8(70, 66, 64)
	return [
		{"nome": "corpo", "tam": Vector3(9, 9, 14), "centro": Vector3(0, 14.5, 0), "cor": la, "papel": "corpo", "ruido": 0.07},
		{"nome": "cabeca", "tam": Vector3(6, 6, 6), "centro": Vector3(0, 0, -3), "piv": Vector3(0, 16, -7), "cor": cara, "papel": "cabeca",
			"ops": [["frente", 1, 2, 1, 1, escuro], ["frente", 4, 2, 1, 1, escuro], ["cima", 0, 0, 6, 2, la]]},
		{"nome": "pata", "tam": Vector3(3, 10, 3), "centro": Vector3(0, -5, 0), "papel": "perna", "cor": perna,
			"pivs": [Vector3(-2.5, 10, -4.5), Vector3(2.5, 10, -4.5), Vector3(-2.5, 10, 4.5), Vector3(2.5, 10, 4.5)]},
	]


func _def_vaca() -> Array:
	var branco := Color8(240, 236, 228)
	var marrom := Color8(92, 62, 40)
	var focinho := Color8(232, 178, 168)
	var escuro := Color8(30, 22, 20)
	var rosa := Color8(236, 168, 168)
	return [
		{"nome": "corpo", "tam": Vector3(12, 10, 18), "centro": Vector3(0, 17, 0), "cor": branco, "papel": "corpo",
			"ops": [["direita", 3, 2, 5, 4, marrom], ["esquerda", 2, 4, 5, 3, marrom], ["cima", 2, 3, 6, 6, marrom]]},
		{"nome": "cabeca", "tam": Vector3(8, 8, 6), "centro": Vector3(0, 0, -3), "piv": Vector3(0, 22, -9), "cor": branco, "papel": "cabeca",
			"ops": [["frente", 1, 2, 2, 2, escuro], ["frente", 5, 2, 2, 2, escuro], ["cima", 2, 0, 4, 2, marrom]]},
		{"nome": "focinho", "pai": "cabeca", "tam": Vector3(6, 4, 2), "centro": Vector3(0, -1, -7), "cor": focinho,
			"ops": [["frente", 1, 1, 1, 1, marrom], ["frente", 4, 1, 1, 1, marrom]]},
		{"nome": "chifre", "pai": "cabeca", "espelho": true, "tam": Vector3(1, 2, 1), "centro": Vector3(3.5, 5, -3), "cor": Color8(230, 224, 200)},
		{"nome": "ubere", "tam": Vector3(3, 2, 3), "centro": Vector3(0, 11, 3), "cor": rosa},
		{"nome": "cauda", "tam": Vector3(1, 8, 1), "centro": Vector3(0, -4, 0), "piv": Vector3(0, 21, 9), "cor": marrom, "papel": "cauda"},
		{"nome": "pata", "tam": Vector3(4, 12, 4), "centro": Vector3(0, -6, 0), "papel": "perna", "cor": branco,
			"pivs": [Vector3(-4, 12, -6), Vector3(4, 12, -6), Vector3(-4, 12, 6), Vector3(4, 12, 6)]},
	]


func _def_coelho() -> Array:
	var pelo := Color8(166, 128, 90)
	var escuro := Color8(28, 20, 18)
	var rosa := Color8(232, 150, 150)
	var branco := Color8(240, 236, 228)
	return [
		{"nome": "corpo", "tam": Vector3(5, 5, 7), "centro": Vector3(0, 5.5, 0), "cor": pelo, "papel": "corpo"},
		{"nome": "cabeca", "tam": Vector3(4, 4, 5), "centro": Vector3(0, 0.5, -2.5), "piv": Vector3(0, 8, -3.5), "cor": pelo, "papel": "cabeca",
			"ops": [["frente", 0, 1, 1, 1, escuro], ["frente", 3, 1, 1, 1, escuro], ["frente", 1, 2, 2, 1, rosa]]},
		{"nome": "orelha", "pai": "cabeca", "espelho": true, "tam": Vector3(2, 6, 1), "centro": Vector3(1, 5.5, -2), "cor": pelo,
			"ops": [["frente", 0, 1, 2, 4, rosa]]},
		{"nome": "rabinho", "tam": Vector3(2, 2, 2), "centro": Vector3(0, 6, 4.5), "cor": branco},
		{"nome": "pata", "tam": Vector3(2, 3, 2), "centro": Vector3(0, -1.5, 0), "papel": "perna", "cor": Color8(128, 94, 66),
			"pivs": [Vector3(-1.5, 3, -2.5), Vector3(1.5, 3, -2.5), Vector3(-1.5, 3, 2.5), Vector3(1.5, 3, 2.5)]},
	]


func _def_camelo() -> Array:
	var bege := Color8(214, 176, 112)
	var escuro := Color8(30, 22, 18)
	var claro := Color8(236, 212, 164)
	return [
		{"nome": "corpo", "tam": Vector3(12, 10, 20), "centro": Vector3(0, 19, 0), "cor": bege, "papel": "corpo"},
		{"nome": "bossa", "tam": Vector3(6, 5, 8), "centro": Vector3(0, 26.5, 1), "cor": bege},
		{"nome": "pescoco", "tam": Vector3(5, 10, 4), "centro": Vector3(0, 22, -12), "cor": bege},
		{"nome": "cabeca", "tam": Vector3(6, 6, 8), "centro": Vector3(0, 0, -4), "piv": Vector3(0, 27, -14), "cor": bege, "papel": "cabeca",
			"ops": [["frente", 1, 2, 1, 1, escuro], ["frente", 4, 2, 1, 1, escuro]]},
		{"nome": "focinho", "pai": "cabeca", "tam": Vector3(4, 3, 3), "centro": Vector3(0, -1, -9.5), "cor": claro},
		{"nome": "pata", "tam": Vector3(4, 14, 4), "centro": Vector3(0, -7, 0), "papel": "perna", "cor": Color8(190, 150, 90),
			"pivs": [Vector3(-4, 14, -7), Vector3(4, 14, -7), Vector3(-4, 14, 7), Vector3(4, 14, 7)]},
		{"nome": "cauda", "tam": Vector3(1, 6, 1), "centro": Vector3(0, -3, 0), "piv": Vector3(0, 23, 10), "cor": Color8(120, 90, 60), "papel": "cauda"},
	]


func _def_galinha() -> Array:
	var branco := Color8(250, 250, 246)
	var amarelo := Color8(240, 182, 60)
	var vermelho := Color8(218, 40, 40)
	var laranja := Color8(236, 156, 40)
	var escuro := Color8(20, 16, 14)
	return [
		{"nome": "corpo", "tam": Vector3(6, 6, 8), "centro": Vector3(0, 8, 0), "cor": branco, "papel": "corpo"},
		{"nome": "cabeca", "tam": Vector3(4, 4, 4), "centro": Vector3(0, 1, -2), "piv": Vector3(0, 10, -4), "cor": branco, "papel": "cabeca",
			"ops": [["direita", 1, 1, 1, 1, escuro], ["esquerda", 1, 1, 1, 1, escuro]]},
		{"nome": "bico", "pai": "cabeca", "tam": Vector3(2, 1, 2), "centro": Vector3(0, 1, -5), "cor": amarelo},
		{"nome": "crista", "pai": "cabeca", "tam": Vector3(1, 2, 3), "centro": Vector3(0, 4, -2), "cor": vermelho},
		{"nome": "barbela", "pai": "cabeca", "tam": Vector3(1, 2, 1), "centro": Vector3(0, -1, -4.5), "cor": vermelho},
		{"nome": "perna", "tam": Vector3(1, 5, 1), "centro": Vector3(0, -2.5, 0), "papel": "perna", "cor": laranja,
			"pivs": [Vector3(-1.5, 5, 0), Vector3(1.5, 5, 0)]},
		{"nome": "asa", "tam": Vector3(1, 4, 5), "centro": Vector3(0, -1, 0), "papel": "asa", "cor": branco,
			"pivs": [Vector3(-3, 8, 0), Vector3(3, 8, 0)]},
	]
