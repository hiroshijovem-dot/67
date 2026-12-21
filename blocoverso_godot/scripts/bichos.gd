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
const VIDA_BICHO := 6.0          # dano que um bicho aguenta (com 4 de dano, dois golpes)
const MORTO_ESPERA := 8.0        # segundos depois de morrer ate outro bicho nascer perto
const CARNE_MIN := 1             # carne que cai ao morrer
const CARNE_MAX := 3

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
var vida := PackedFloat32Array()     # vida de cada bicho (tira com os golpes do jogador)
var morto_t := PackedFloat32Array()  # segundos que faltam para nascer outro, quando o bicho morreu
var ultimo_drops: Array = []         # [id, quantidade] que o ultimo bicho morto soltou alem da carne
## cache por especie: material (textura) e pecas (definicao + malha)
var _especies: Dictionary = {}
## Cliente da party: nao simula, so mostra o que o host manda. Cada bicho desliza ate alvo_pos.
var cliente: bool = false
var alvo_pos := PackedVector3Array()
var alvo_dir := PackedFloat32Array()
var andando_cli := PackedFloat32Array()


func _init(w) -> void:
	world = w


func _ready() -> void:
	pos.resize(COUNT)
	dir.resize(COUNT)
	vivo.resize(COUNT)
	tipo.resize(COUNT)
	espera.resize(COUNT)
	passo.resize(COUNT)
	vida.resize(COUNT)
	morto_t.resize(COUNT)
	alvo_pos.resize(COUNT)
	alvo_dir.resize(COUNT)
	andando_cli.resize(COUNT)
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


## Monta a textura e as malhas de uma especie (uma vez; depois reusa).
func _especie(t: int) -> Dictionary:
	if _especies.has(t):
		return _especies[t]
	var r: Dictionary = Modelo.constroi(_definicoes(t), 1000 + t * 77, TS)
	_especies[t] = r
	return r


## Troca o tipo do bicho: tira as partes antigas e monta as da nova especie.
func _troca_tipo(i: int, t: int) -> void:
	var no: Node3D = nos[i]
	for c in no.get_children():
		no.remove_child(c)
		c.queue_free()
	var m: Dictionary = Modelo.monta(no, _especie(t))
	pernas[i] = m["perna"]
	cabecas[i] = m["cabeca"]
	caudas[i] = m["cauda"]
	asas[i] = m["asa"]
	tipo[i] = t


## alvos: [{"id", "pos"}] dos jogadores no mundo. Bicho nasce perto de um deles e some longe de todos.
func update(dt: float, alvos: Array) -> void:
	if cliente:
		_anima_cliente(dt)
		return
	for i in range(COUNT):
		if vivo[i] == 2:
			# bicho morto: some e, depois de um tempo, outro nasce perto de um jogador
			morto_t[i] -= dt
			if morto_t[i] <= 0.0:
				_nasce(i, _alvo_sorteado(alvos))
			continue
		if vivo[i] == 0 or _longe_de_todos(pos[i], alvos):
			_nasce(i, _alvo_sorteado(alvos))
		if vivo[i] == 1:
			_anda(i, dt)


func _alvo_sorteado(alvos: Array) -> Vector3:
	if alvos.is_empty():
		return Vector3.ZERO
	return alvos[randi() % alvos.size()]["pos"]


func _longe_de_todos(p: Vector3, alvos: Array) -> bool:
	for a in alvos:
		var q: Vector3 = a["pos"]
		if Vector2(p.x - q.x, p.z - q.z).length() <= FAR:
			return false
	return true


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
		vida[i] = VIDA_BICHO
		vivo[i] = 1
		nos[i].visible = true
		return


## Bicho vivo na frente do olhar, a ate alcance blocos: o mais perto, ou -1. So mira, nao da golpe.
func mira(olho: Vector3, direcao: Vector3, alcance: float = 3.6) -> int:
	var melhor := -1
	var md := alcance
	for i in range(COUNT):
		if vivo[i] != 1:
			continue
		var v: Vector3 = pos[i] + Vector3(0.0, 0.5, 0.0) - olho
		var d: float = v.length()
		if d > 0.01 and d < md and v.normalized().dot(direcao) > 0.93:
			md = d
			melhor = i
	return melhor


## Golpe do jogador no bicho da mira. Devolve -1 se nao tinha bicho na frente, 0 se acertou e ele
## ficou vivo (ele foge do jogador), ou a quantidade de carne que caiu se o bicho morreu.
func acerta(olho: Vector3, direcao: Vector3, dano: float, alcance: float = 3.6) -> int:
	var i := mira(olho, direcao, alcance)
	if i < 0:
		return -1
	return _golpe(i, dano, olho)


## Golpe de um cliente da party, pelo indice do bicho (so o host chama). Mesmo resultado de acerta.
## Exige o bicho vivo e perto de quem bateu; senao devolve -1.
func golpe_indice(i: int, dano: float, olho: Vector3) -> int:
	if i < 0 or i >= COUNT or vivo[i] != 1 or pos[i].distance_to(olho) > 6.0:
		return -1
	return _golpe(i, dano, olho)


func _golpe(i: int, dano: float, olho: Vector3) -> int:
	vida[i] -= dano
	# anda para longe de quem bateu: a direcao de andar e (-sin dir, -cos dir)
	var fuga := Vector2(pos[i].x - olho.x, pos[i].z - olho.z)
	if fuga.length() > 0.01:
		dir[i] = atan2(-fuga.x, -fuga.y)
		espera[i] = 0.0
	if vida[i] > 0.0:
		return 0
	vivo[i] = 2
	morto_t[i] = MORTO_ESPERA
	nos[i].visible = false
	ultimo_drops = []
	for d in _drops_de(tipo[i]):
		var n: int = randi_range(d[1], d[2])
		if n > 0:
			ultimo_drops.append([d[0], n])
	return randi_range(CARNE_MIN, CARNE_MAX)


## Itens que cada especie solta alem da carne: [id, minimo, maximo]. Porco so solta carne.
func _drops_de(t: int) -> Array:
	match t:
		OVELHA:
			return [[Blk.LA, 1, 3]]
		VACA:
			return [[Blk.COURO, 1, 2]]
		COELHO:
			return [[Blk.PELE, 1, 1]]
		CAMELO:
			return [[Blk.PELO_CAMELO, 1, 3]]
		GALINHA:
			return [[Blk.PENA, 1, 2], [Blk.OVO, 0, 1]]
	return []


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
	_anima_bicho(i, espera[i] <= 0.0, dt)


## Pernas, cabeca, cauda, asas, pulo e posicao do no de um bicho. Igual no host e no cliente.
func _anima_bicho(i: int, andando: bool, dt: float) -> void:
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


## Snapshot para os clientes: 8 numeros por bicho (vivo, tipo, x, y, z, dir, passo, andando).
func snapshot() -> PackedFloat32Array:
	var r := PackedFloat32Array()
	for i in range(COUNT):
		var anda: float = 1.0 if (vivo[i] == 1 and espera[i] <= 0.0) else 0.0
		for v in [float(vivo[i]), float(tipo[i]), pos[i].x, pos[i].y, pos[i].z, dir[i], passo[i], anda]:
			r.append(v)
	return r


## Cliente: guarda o que o host mandou. O bicho desliza ate a posicao nova a cada quadro.
func aplica(dados: PackedFloat32Array) -> void:
	if dados.size() < COUNT * 8:
		return
	for i in range(COUNT):
		var k: int = i * 8
		var v: int = int(dados[k])
		var t: int = int(dados[k + 1])
		if v == 1 and t >= 0 and t != tipo[i]:
			_troca_tipo(i, t)
		vivo[i] = v
		nos[i].visible = v == 1
		alvo_pos[i] = Vector3(dados[k + 2], dados[k + 3], dados[k + 4])
		alvo_dir[i] = dados[k + 5]
		andando_cli[i] = dados[k + 7]
		if v == 1 and pos[i].distance_to(alvo_pos[i]) > 4.0:
			# bicho novo ou que pulou de lugar: aparece direto, sem deslizar pelo mapa
			pos[i] = alvo_pos[i]
			dir[i] = alvo_dir[i]
			passo[i] = dados[k + 6]


func _anima_cliente(dt: float) -> void:
	var f: float = minf(1.0, dt * 10.0)
	for i in range(COUNT):
		if vivo[i] != 1:
			continue
		pos[i] = pos[i].lerp(alvo_pos[i], f)
		dir[i] = lerp_angle(dir[i], alvo_dir[i], f)
		var andando: bool = andando_cli[i] > 0.5
		if andando:
			passo[i] += dt * 6.0
		_anima_bicho(i, andando, dt)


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
