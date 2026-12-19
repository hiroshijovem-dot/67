class_name Mesher
extends RefCounted
## Malha de um chunk: faces visiveis, oclusao ambiente, luz do ceu e das lanternas,
## textura do atlas (UV igual ao buildMesh do site), lava que brilha e mar com tres biomas.

const AOB := [0.5, 0.66, 0.83, 1.0]
const FACE_N := [[-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0], [0, 0, -1], [0, 0, 1]]
const FACE_SLOT := [2, 2, 1, 0, 2, 2]
const FACE_SH := [0.86, 0.86, 0.6, 1.0, 0.76, 0.76]
## vertices de cada face: [x, y, z] (mesma ordem do FACES do game.js)
const FACE_C := [
	[[0, 1, 0], [0, 0, 0], [0, 1, 1], [0, 0, 1]],
	[[1, 1, 1], [1, 0, 1], [1, 1, 0], [1, 0, 0]],
	[[1, 0, 1], [0, 0, 1], [1, 0, 0], [0, 0, 0]],
	[[0, 1, 1], [1, 1, 1], [0, 1, 0], [1, 1, 0]],
	[[1, 0, 0], [0, 0, 0], [1, 1, 0], [0, 1, 0]],
	[[0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]],
]
## coordenadas de textura de cada vertice (u, v) no tile, como no FACES do site
const FACE_UV := [
	[[0, 1], [0, 0], [1, 1], [1, 0]],
	[[0, 1], [0, 0], [1, 1], [1, 0]],
	[[1, 0], [0, 0], [1, 1], [0, 1]],
	[[1, 1], [0, 1], [1, 0], [0, 0]],
	[[0, 0], [1, 0], [0, 1], [1, 1]],
	[[0, 0], [1, 0], [0, 1], [1, 1]],
]
## mar: cor rasa, cor funda e rugosidade por bioma (tropical, temperado, frio)
## tropical: turquesa clara; temperado: verde-azulado (kelp); frio: aco escuro
static var SEA_SH: Array = [Color(0.42, 0.92, 0.9), Color(0.3, 0.7, 0.62), Color(0.36, 0.5, 0.6)]
static var SEA_DP: Array = [Color(0.03, 0.32, 0.5), Color(0.04, 0.3, 0.32), Color(0.05, 0.12, 0.24)]
const SEA_ROUGH := [0.8, 1.0, 1.4]
static var face_ao: Array = []
## tabelas por id de bloco (0..255): opaco e folhagem, iguais a Blk.is_opaque e Blk.is_foliage
static var _OPQ := PackedByteArray()
static var _FOL := PackedByteArray()
## margens das copias usadas na montagem: blocos (3 blocos em volta) e nivel do mar (6 blocos em volta)
const PAD := 3
const PADW := 22       # Gen.CS + 2 * PAD
const SEA_PAD := 6
const SEA_W := 28      # Gen.CS + 2 * SEA_PAD


class Buf:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()   # textura do atlas (blocos opacos, vidro, lava, lanterna, alga)
	var wv := PackedVector2Array()   # agua: espuma (x) e rugosidade (y), para o shader
	var idx := PackedInt32Array()


## Copia dos blocos de um chunk e da sua vizinhanca, para ler vizinhos por indice (sem chamadas ao mundo).
class Ctx:
	var bx: int = 0
	var bz: int = 0
	var g := PackedByteArray()     # blocos com margem de PAD em x e z; y de 0 a CH-1
	var sea := PackedByteArray()   # 1 onde tem agua no nivel do mar, com margem de SEA_PAD em x e z


static func _build_ao() -> Array:
	var out: Array = []
	for fi in range(6):
		var nrm: Array = FACE_N[fi]
		var per: Array = []
		for k in range(4):
			var v: Array = FACE_C[fi][k]
			var axes: Array = []
			for i in range(3):
				if nrm[i] == 0:
					axes.append(i)
			var a: int = axes[0]
			var b: int = axes[1]
			var sa: int = 1 if v[a] != 0 else -1
			var sb: int = 1 if v[b] != 0 else -1
			var o1: Array = [nrm[0], nrm[1], nrm[2]]
			o1[a] += sa
			var o2: Array = [nrm[0], nrm[1], nrm[2]]
			o2[b] += sb
			var o3: Array = [nrm[0], nrm[1], nrm[2]]
			o3[a] += sa
			o3[b] += sb
			per.append([Vector3i(o1[0], o1[1], o1[2]), Vector3i(o2[0], o2[1], o2[2]), Vector3i(o3[0], o3[1], o3[2])])
		out.append(per)
	return out


## Monta a copia de blocos do chunk e da vizinhanca a partir do instantaneo. Mesmos valores que world.get_block daria.
static func _ctx(snap: Dictionary) -> Ctx:
	var c := Ctx.new()
	var CS: int = Gen.CS
	var CH: int = Gen.CH
	var nb: Dictionary = snap["nb"]
	c.bx = snap["cx"] * CS
	c.bz = snap["cz"] * CS
	c.g.resize(PADW * PADW * CH)
	for z in range(-PAD, CS + PAD):
		var czo: int = floori(float(z) / float(CS))
		var lz: int = z - czo * CS
		for x in range(-PAD, CS + PAD):
			var cxo: int = floori(float(x) / float(CS))
			var lx: int = x - cxo * CS
			var base: int = ((x + PAD) * PADW + (z + PAD)) * CH
			var o := Vector2i(cxo, czo)
			if not nb.has(o):
				for y in range(CH):
					c.g[base + y] = Blk.AIR
				continue
			var sd: PackedByteArray = nb[o]
			var col: int = lz * CS + lx
			for y in range(CH):
				c.g[base + y] = sd[y * CS * CS + col]
	# nivel do mar com margem maior, para a distancia da areia a agua
	c.sea.resize(SEA_W * SEA_W)
	for z in range(-SEA_PAD, CS + SEA_PAD):
		for x in range(-SEA_PAD, CS + SEA_PAD):
			c.sea[(x + SEA_PAD) * SEA_W + (z + SEA_PAD)] = 1 if _block_in(snap, c.bx + x, Gen.SEA, c.bz + z) == Blk.WATER else 0
	return c


## Bloco em coordenada absoluta, igual a World.get_block, mas lido do instantaneo (sem tocar no mundo).
static func _block_in(snap: Dictionary, x: int, y: int, z: int) -> int:
	if y < 0:
		return Blk.STONE
	if y >= Gen.CH:
		return Blk.AIR
	var nb: Dictionary = snap["nb"]
	var o := Vector2i((x >> 4) - snap["cx"], (z >> 4) - snap["cz"])
	if not nb.has(o):
		return Blk.AIR
	var sd: PackedByteArray = nb[o]
	return sd[Gen.cidx(x & 15, y, z & 15)]


## Bloco numa posicao local do chunk (aceita a margem). Y fora do mundo: pedra embaixo, ar em cima.
static func _g(c: Ctx, x: int, y: int, z: int) -> int:
	if y < 0:
		return Blk.STONE
	if y >= Gen.CH:
		return Blk.AIR
	return c.g[((x + PAD) * PADW + (z + PAD)) * Gen.CH + y]


## Profundidade da agua de uma coluna: blocos de agua a partir do nivel do mar, ate 10. 0 se nao tem agua.
static func _sea_depth(c: Ctx, cx: int, cz: int, dcache: Array) -> float:
	var inside: bool = cx >= 0 and cx < Gen.CS and cz >= 0 and cz < Gen.CS
	var ci: int = cz * Gen.CS + cx
	if inside and float(dcache[ci]) >= 0.0:
		return float(dcache[ci])
	var d: float = 0.0
	if _g(c, cx, Gen.SEA, cz) == Blk.WATER:
		var yy: int = Gen.SEA
		var n: int = 0
		while yy >= 0 and n < 10 and _g(c, cx, yy, cz) == Blk.WATER:
			n += 1
			yy -= 1
		d = float(n)
	if inside:
		dcache[ci] = d
	return d


## Distancia (em blocos) da coluna ate a agua do mar mais proxima, ate 6 blocos (wetOf do site).
static func _wet(c: Ctx, x: int, z: int) -> float:
	var best: int = 49
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			var d2: int = dx * dx + dz * dz
			if d2 < best and c.sea[(x + dx + SEA_PAD) * SEA_W + (z + dz + SEA_PAD)] == 1:
				best = d2
	return sqrt(float(best))


## Tabelas que a montagem le (anel de AO, opacidade e folhagem). Preparadas uma vez, antes das threads:
## depois disso a montagem so le, sem escrever em nada compartilhado.
static func prepare() -> void:
	if face_ao.is_empty():
		face_ao = _build_ao()
	if _OPQ.is_empty():
		_OPQ.resize(256)
		_FOL.resize(256)
		for i in range(256):
			_OPQ[i] = 1 if Blk.is_opaque(i) else 0
			_FOL[i] = 1 if Blk.is_foliage(i) else 0


## Monta as 5 superficies do chunk (opaco, vidro, agua, algas e folhagem) a partir de um instantaneo
## (World._snapshot). Nao toca no mundo: pode rodar numa thread.
static func build(snap: Dictionary) -> Array:
	prepare()
	var c: Ctx = _ctx(snap)
	var bx: int = snap["cx"] * Gen.CS
	var bz: int = snap["cz"] * Gen.CS
	var data: PackedByteArray = snap["data"]
	var bio_arr: PackedByteArray = snap["bio"]
	var top: int = mini(Gen.CH - 1, int(snap["max_y"]) + 1)
	var bo := Buf.new()
	var bt := Buf.new()
	var bw := Buf.new()
	var ba := Buf.new()
	var bl := Buf.new()
	var lamps: Array = []
	for li in range(data.size()):
		if data[li] == Blk.LAMP:
			lamps.append(Vector3i(li % Gen.CS, li / (Gen.CS * Gen.CS), (li % (Gen.CS * Gen.CS)) / Gen.CS))
	var col_top := PackedInt32Array()
	col_top.resize(Gen.CS * Gen.CS)
	# bioma do mar de cada coluna, com 1 coluna de margem em volta do chunk. A rugosidade e a cor da agua
	# sao medias das 4 colunas em volta de cada vertice: os blocos que dividem uma quina recebem o mesmo
	# valor, senao a onda abre fenda na borda entre biomas
	var sea_type := PackedByteArray()
	sea_type.resize((Gen.CS + 2) * (Gen.CS + 2))
	for z in range(-1, Gen.CS + 1):
		for x in range(-1, Gen.CS + 1):
			sea_type[(x + 1) * (Gen.CS + 2) + (z + 1)] = Gen.sea_bio_at(bx + x, bz + z)
	for z in range(Gen.CS):
		for x in range(Gen.CS):
			var yy: int = top
			# folhagem nao faz sombra no chao: a copa deixava tudo embaixo escuro demais. So bloco solido conta
			while yy > 0 and (not Blk.is_opaque(data[Gen.cidx(x, yy, z)]) or Blk.is_foliage(data[Gen.cidx(x, yy, z)])):
				yy -= 1
			col_top[z * Gen.CS + x] = yy + 1
	# cache de umidade da areia: calculado so quando a coluna tem areia (-1 = ainda nao calculado)
	var wet: Array = []
	wet.resize(Gen.CS * Gen.CS)
	wet.fill(-1.0)
	# cache da profundidade da agua por coluna (-1 = ainda nao calculado)
	var dcache: Array = []
	dcache.resize(Gen.CS * Gen.CS)
	dcache.fill(-1.0)
	# vizinhos de cada bloco lidos direto da copia (sem chamadas), e tabelas de opacidade e folhagem por id
	var g: PackedByteArray = c.g
	var sx: int = PADW * Gen.CH
	var sz: int = Gen.CH
	var ch: int = Gen.CH
	var nbs := PackedInt32Array()
	nbs.resize(6)
	for y in range(0, top + 1):
		for z in range(Gen.CS):
			for x in range(Gen.CS):
				var id: int = data[Gen.cidx(x, y, z)]
				if id == 0:
					continue
				if id == Blk.ALGA:
					_algae(ba, bx, bz, x, y, z)
					continue
				var gi: int = ((x + PAD) * PADW + (z + PAD)) * ch + y
				nbs[0] = g[gi - sx]
				nbs[1] = g[gi + sx]
				nbs[2] = Blk.STONE if y == 0 else g[gi - 1]
				nbs[3] = Blk.AIR if y == ch - 1 else g[gi + 1]
				nbs[4] = g[gi - sz]
				nbs[5] = g[gi + sz]
				var opaque: bool = _OPQ[id] == 1
				var foliage: bool = _FOL[id] == 1
				var B: Buf = bl if foliage else (bo if opaque else (bw if id == Blk.WATER else bt))
				for fi in range(6):
					var nid: int = nbs[fi]
					if opaque:
						# so o solido comum esconde a face; folhagem nao esconde o que esta atras dos furos
						if _OPQ[nid] == 1 and _FOL[nid] == 0:
							continue
						# folha contra folha: so o casco de fora
						if foliage and _FOL[nid] == 1:
							continue
					elif id == Blk.WATER:
						if nid != Blk.AIR:
							continue
					else:
						if nid == id or _OPQ[nid] == 1:
							continue
					_face(c, x, y, z, id, fi, B, col_top, lamps, bio_arr, sea_type, wet, dcache)
	return [bo, bt, bw, ba, bl]


static func _face(c: Ctx, x: int, y: int, z: int, id: int, fi: int, B: Buf, col_top: PackedInt32Array, lamps: Array, bio_arr: PackedByteArray, sea_type: PackedByteArray, wet: Array, dcache: Array) -> void:
	var fc: Array = FACE_C[fi]
	var nrm: Array = FACE_N[fi]
	var slot: int = FACE_SLOT[fi]
	var shade: float = FACE_SH[fi]
	var opaque: bool = Blk.is_opaque(id)
	# tronco: a copa em cima nao escurece o tronco (folha so faz sombra no chao e nas outras coisas)
	var tronco: bool = id == Blk.LOG
	var tile: int = Blk.tiles_of(id)[slot]
	var base: int = B.p.size()
	var sky: float = 1.0
	var glow: float = 0.0
	var lamp: float = 0.0
	if opaque and id != Blk.LAVA:
		var fy: int = y + nrm[1]
		var fx: int = clampi(x + nrm[0], 0, Gen.CS - 1)
		var fz: int = clampi(z + nrm[2], 0, Gen.CS - 1)
		var ct: int = col_top[fz * Gen.CS + fx]
		if fy < ct and not tronco:
			sky = maxf(0.22, 1.0 - float(ct - fy) * 0.16)
		for L in lamps:
			var dl: float = Vector3(L.x - (x + nrm[0]), L.y - (y + nrm[1]), L.z - (z + nrm[2])).length()
			if dl < 3.5:
				lamp = maxf(lamp, 1.0 - dl / 3.5)
		# brilho da lava: so as lavas numa caixa de 2 blocos em volta da face
		if y <= 12:
			var ox: int = x + nrm[0]
			var oy: int = y + nrm[1]
			var oz: int = z + nrm[2]
			var g: PackedByteArray = c.g
			for dx in range(-2, 3):
				for dz in range(-2, 3):
					var col: int = ((ox + dx + PAD) * PADW + (oz + dz + PAD)) * Gen.CH
					for dy in range(-2, 3):
						var yy: int = oy + dy
						if yy < 0 or yy >= Gen.CH:
							continue
						if g[col + yy] == Blk.LAVA:
							glow = maxf(glow, 1.0 - sqrt(float(dx * dx + dy * dy + dz * dz)) / 3.2)
	var lower: bool = false
	if id == Blk.WATER:
		lower = _g(c, x, y + 1, z) != Blk.WATER
	var col_i: int = z * Gen.CS + x
	var aoA: Array = [0, 0, 0, 0]
	for k in range(4):
		var v: Array = fc[k]
		var yv: float = float(y + v[1]) - (0.12 if (lower and v[1] == 1) else 0.0)
		B.p.append(Vector3(float(c.bx + x + v[0]), yv, float(c.bz + z + v[2])))
		B.n.append(Vector3(nrm[0], nrm[1], nrm[2]))
		var offs: Array = face_ao[fi][k]
		var o0: Vector3i = offs[0]
		var o1: Vector3i = offs[1]
		var o2: Vector3i = offs[2]
		var ao: int = 3
		if opaque:
			# tronco: folha ao redor nao conta como sombra da quina
			var n0: int = _g(c, x + o0.x, y + o0.y, z + o0.z)
			var n1: int = _g(c, x + o1.x, y + o1.y, z + o1.z)
			var n2: int = _g(c, x + o2.x, y + o2.y, z + o2.z)
			var s1: int = 1 if (Blk.is_opaque(n0) and not (tronco and Blk.is_foliage(n0))) else 0
			var s2: int = 1 if (Blk.is_opaque(n1) and not (tronco and Blk.is_foliage(n1))) else 0
			var cn: int = 1 if (Blk.is_opaque(n2) and not (tronco and Blk.is_foliage(n2))) else 0
			ao = 0 if (s1 == 1 and s2 == 1) else 3 - (s1 + s2 + cn)
		aoA[k] = ao
		if id == Blk.WATER:
			var foam: float = 0.0
			if fi == 3:
				var a1: int = 1 if Blk.is_opaque(_g(c, x + o0.x, y, z + o0.z)) else 0
				var a2: int = 1 if Blk.is_opaque(_g(c, x + o1.x, y, z + o1.z)) else 0
				var a3: int = 1 if Blk.is_opaque(_g(c, x + o2.x, y, z + o2.z)) else 0
				foam = minf(1.0, float(a1 + a2 + a3) * 0.65)
			# profundidade suavizada: media das 4 colunas em volta do vertice, sem degraus no fundo
			var dsum: float = 0.0
			var rsum: float = 0.0
			var sh: Color = Color(0.0, 0.0, 0.0)
			var dp: Color = Color(0.0, 0.0, 0.0)
			for ox2 in [-1, 0]:
				for oz2 in [-1, 0]:
					var ax: int = x + v[0] + ox2
					var az: int = z + v[2] + oz2
					dsum += _sea_depth(c, ax, az, dcache)
					var s: int = sea_type[(ax + 1) * (Gen.CS + 2) + (az + 1)]
					rsum += SEA_ROUGH[s]
					sh += (SEA_SH[s] as Color)
					dp += (SEA_DP[s] as Color)
			var dd: float = minf(1.0, dsum / 4.0 / 6.0)
			var sh2: float = 1.0 if fi == 3 else 0.82
			var colr: Color = (sh * 0.25).lerp(dp * 0.25, dd) * sh2
			B.c.append(Color(colr.r, colr.g, colr.b, dd))
			B.wv.append(Vector2(foam, rsum * 0.25))
		else:
			var uvc: Array = FACE_UV[fi][k]
			B.uv.append(Atlas.tile_uv(tile, uvc[0], uvc[1]))
			if id == Blk.LAVA:
				B.c.append(Color(1.3, 1.2, 1.1, 1.0))
			elif id == Blk.LAMP:
				B.c.append(Color(1.25, 1.12, 0.8, 1.0))
			else:
				# a textura ja traz a cor do bloco; aqui so entram a luz, a tinta do bioma e a umidade da areia
				var c2: float = shade * AOB[ao]
				var tr: float = 1.0
				var tg: float = 1.0
				var tb: float = 1.0
				if id == Blk.GRASS and slot == 0 and bio_arr[col_i] == Gen.BIO_FOREST:
					tr = 0.72
					tg = 0.94
					tb = 0.7
				if id == Blk.SAND or id == Blk.SANDW:
					if wet[col_i] < 0.0:
						wet[col_i] = _wet(c, x, z)
					var t: float = minf(1.0, float(wet[col_i]) / 6.0)
					var sm: float = t * t * (3.0 - 2.0 * t)
					tr = 0.42 + 0.61 * sm
					tg = 0.38 + 0.62 * sm
					tb = 0.32 + 0.5 * sm
				B.c.append(Color(
					c2 * sky * tr + glow * 0.9 + lamp * 1.0,
					c2 * sky * tg + glow * 0.38 + lamp * 0.85,
					c2 * sky * tb + glow * 0.08 + lamp * 0.45, 1.0))
	# dois triangulos por face; a orientacao de cada um e conferida contra a normal (frente = horario no Godot)
	var n3 := Vector3(nrm[0], nrm[1], nrm[2])
	if aoA[0] + aoA[3] > aoA[1] + aoA[2]:
		_tri(B, base, base + 1, base + 3, n3)
		_tri(B, base, base + 3, base + 2, n3)
	else:
		_tri(B, base, base + 1, base + 2, n3)
		_tri(B, base + 2, base + 1, base + 3, n3)


## Acrescenta um triangulo com a frente virada para fora: no Godot a frente e horaria, entao o produto
## vetorial (b - a) x (c - a) tem que apontar para dentro (contra a normal). Se nao, troca b e c.
static func _tri(B: Buf, a: int, b: int, c: int, n: Vector3) -> void:
	var pa: Vector3 = B.p[a]
	var cr: Vector3 = (B.p[b] - pa).cross(B.p[c] - pa)
	if cr.dot(n) > 0.0:
		B.idx.append_array([a, c, b])
	else:
		B.idx.append_array([a, b, c])


## Alga: dois planos cruzados por bloco, com a textura do tile 31 (cinza) tingida por mancha de cor.
# cores das algas (tons multiplicados pela textura cinza)
const ALGA_TINT := [
	Color(0.55, 1.0, 0.4),   # verde
	Color(0.3, 0.95, 0.85),  # verde-azulada
	Color(1.0, 0.3, 0.22),   # vermelha
	Color(1.0, 0.35, 0.75),  # rosa
	Color(0.62, 0.35, 1.0),  # roxa
	Color(1.0, 0.92, 0.3),   # amarela
	Color(1.0, 0.55, 0.2),   # laranja
	Color(0.35, 0.6, 1.0),   # azul
]

static func _algae(B: Buf, bx: int, bz: int, x: int, y: int, z: int) -> void:
	var x0: float = float(bx + x)
	var z0: float = float(bz + z)
	var y0: float = float(y)
	var wx: int = bx + x
	var wz: int = bz + z
	var shade: float = 0.8 + JsNoise.hash2(wx * 3 + 1, wz * 5 + 7) * 0.3
	# cor por mancha (4x4 blocos): cada trecho de alga tem a sua cor
	var pk: int = mini(ALGA_TINT.size() - 1, floori(JsNoise.hash2(floori(float(wx) / 4.0) * 5 + 3, floori(float(wz) / 4.0) * 7 + 1) * float(ALGA_TINT.size())))
	var tint: Color = ALGA_TINT[pk]
	var col := Color(shade * tint.r, shade * tint.g, shade * tint.b, 1.0)
	# forma por bloco (4 variantes): cruz, mata de 3 faixas, tufo solto e leque.
	# Cada uma tem altura do topo e posicao proprias, e a textura pode ser espelhada.
	var kind: int = mini(3, floori(JsNoise.hash2(wx * 13 + 5, wz * 17 + 3) * 4.0))
	var top: float = y0 + 0.6 + 0.4 * JsNoise.hash2(wx * 7 + 9, wz * 3 + 11)
	var cx: float = x0 + 0.5 + (JsNoise.hash2(wx * 19 + 2, wz * 23 + 4) - 0.5) * 0.3
	var cz: float = z0 + 0.5 + (JsNoise.hash2(wx * 29 + 6, wz * 31 + 8) - 0.5) * 0.3
	var ang: float = JsNoise.hash2(wx * 43 + 3, wz * 47 + 9) * TAU
	var flip: bool = JsNoise.hash2(wx * 37 + 1, wz * 41 + 5) < 0.5
	match kind:
		0:
			_vquad(B, x0, z0, x0 + 1.0, z0 + 1.0, y0, top, col, flip)
			_vquad(B, x0 + 1.0, z0, x0, z0 + 1.0, y0, top, col, not flip)
		1:
			for k in range(3):
				var a: float = ang + float(k) * PI / 3.0
				_vquad_c(B, cx, cz, a, 0.5, y0, top, col, flip)
		2:
			_vquad_c(B, cx, cz, ang, 0.42, y0, top * 0.85, col, flip)
		3:
			_vquad_c(B, cx, cz, ang, 0.36, y0, top, col, flip)
			_vquad_c(B, cx, cz, ang + 0.9, 0.36, y0, top, col, not flip)


# faixa vertical entre (ax, az) e (bx, bz), da altura y0 a y1, com a textura da alga
static func _vquad(B: Buf, ax: float, az: float, bx: float, bz: float, y0: float, y1: float, col: Color, flip: bool) -> void:
	var b: int = B.p.size()
	B.p.append(Vector3(ax, y0, az))
	B.p.append(Vector3(bx, y0, bz))
	B.p.append(Vector3(bx, y1, bz))
	B.p.append(Vector3(ax, y1, az))
	var u0: float = 1.0 if flip else 0.0
	var u1: float = 0.0 if flip else 1.0
	B.uv.append(Atlas.tile_uv(31, u0, 0.0))
	B.uv.append(Atlas.tile_uv(31, u1, 0.0))
	B.uv.append(Atlas.tile_uv(31, u1, 1.0))
	B.uv.append(Atlas.tile_uv(31, u0, 1.0))
	for k in range(4):
		B.n.append(Vector3.UP)
		B.c.append(col)
	B.idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])


# faixa centrada em (cx, cz), com angulo a e meia largura h
static func _vquad_c(B: Buf, cx: float, cz: float, a: float, h: float, y0: float, y1: float, col: Color, flip: bool) -> void:
	var dx: float = cos(a) * h
	var dz: float = sin(a) * h
	_vquad(B, cx - dx, cz - dz, cx + dx, cz + dz, y0, y1, col, flip)
