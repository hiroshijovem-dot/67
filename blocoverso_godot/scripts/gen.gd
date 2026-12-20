class_name Gen
extends RefCounted
## Gerador de terreno: porta do game.js. Mesma semente, mesma ordem de contas,
## mesmos blocos. Qualquer mudanca aqui muda o mapa inteiro.

const CS := 16
const CH := 64
const SEA := 22
const DECK := 23
const CONT_R := 430.0
## Arquipelago: em vez de um continente, cada celula de ARCH_CELL blocos tem ou nao uma ilha.
## Desligado: o mundo e uma ilha grande e unica (continente de raio CONT_R no meio do mar).
const ARCHIPELAGO := false
const ARCH_CELL := 170.0
const LAVA_Y := 7
const BR_STEP := 120
const BR_OFF := 60
const FAV_Z := 64
const FAV_P := 8
const FAV_N := 7
## Favelas: poucas e espalhadas, nao um anel em volta da ilha. Cada zona de FAV_Z blocos tem uma
## favela com chance FAV_CHANCE, a uma distancia da praia entre FAV_BAND_LO e FAV_BAND_HI
## (perto ou longe, em qualquer lado da ilha).
const FAV_CHANCE := 0.08
const FAV_BAND_LO := 14
const FAV_BAND_HI := 170
const BIO_PLAINS := 0
const BIO_FOREST := 1
const BIO_DESERT := 2
const BIO_SNOW := 3
const BIO_NAME := ["Planície", "Floresta", "Deserto", "Neve"]
const TREE_CHANCE := [0.02, 0.07, 0.0, 0.02]
const ORE_CELL := 8
## [id do minerio, chance por celula, y minimo, y maximo, raio]
const ORES := [[23, 0.5, 2, 58, 2.1], [25, 0.38, 2, 40, 1.9], [26, 0.16, 2, 22, 1.6], [27, 0.07, 2, 12, 1.3], [33, 0.05, 30, 58, 1.2]]

static var fav_cache: Dictionary = {}
static var bridge_cache: Dictionary = {}
static var spawn_cache: Array = []
static var spawn_seed: int = -1
static var isle_cache: Dictionary = {}
## Trava dos caches que a thread de geracao (World) e o quadro principal compartilham.
static var cache_lock := Mutex.new()
## Modo de teste: uma ilha de areia no meio do mar (so areia e agua), para ajustar a agua.
static var island: bool = false
const ISLAND_R := 20.0


static func reset_caches() -> void:
	cache_lock.lock()
	fav_cache.clear()
	casa_cache.clear()
	bridge_cache.clear()
	spawn_cache = []
	spawn_seed = -1
	isle_cache.clear()
	cache_lock.unlock()


static func cidx(x: int, y: int, z: int) -> int:
	return (y * CS + z) * CS + x


# ---------------------------------------------------------------- continente e relevo
static func coast_r(x: float, z: float) -> float:
	var d: float = sqrt(x * x + z * z)
	if d == 0.0:
		d = 1.0
	var c: float = x / d
	var s: float = z / d
	return CONT_R + 95.0 * JsNoise.fbm(c * 1.2 + 31.0, s * 1.2 + 17.0, 4) + 35.0 * JsNoise.fbm(c * 3.4 + 5.0, s * 3.4 + 9.0, 3)


## Positivo = terra adentro, negativo = mar.
static func coast_dist(x: float, z: float) -> float:
	if not ARCHIPELAGO:
		return coast_r(x, z) - sqrt(x * x + z * z)
	return _arch_dist(x, z)


## Ilha da celula (i, j): [centro x, centro z, raio, semente da costa]. Vazio = mar aberto.
static func _isle(i: int, j: int) -> Array:
	var key: int = i * 100003 + j
	cache_lock.lock()
	var known: bool = isle_cache.has(key)
	var hit = isle_cache.get(key)
	cache_lock.unlock()
	if known:
		return hit
	var isl: Array = []
	if JsNoise.hash2(i * 7 + 3, j * 13 + 5) >= 0.25:
		var cx: float = (float(i) + 0.2 + 0.6 * JsNoise.hash2(i * 11 + 1, j * 17 + 2)) * ARCH_CELL
		var cz: float = (float(j) + 0.2 + 0.6 * JsNoise.hash2(i * 19 + 4, j * 23 + 6)) * ARCH_CELL
		var rr: float = 32.0 + 48.0 * JsNoise.hash2(i * 29 + 8, j * 31 + 9)
		isl = [cx, cz, rr, float(i * 1000 + j)]
	cache_lock.lock()
	isle_cache[key] = isl
	cache_lock.unlock()
	return isl


## Distancia com sinal a costa da ilha mais proxima (positivo = terra, negativo = mar).
## Abaixo de -40 vira -40: height_at ja satura o fundo do mar ali (max(-12, s*0.3)), entao e o mesmo resultado.
## A costa e um raio com ruido proprio por ilha; o ruido so entra longe do centro, para o interior ficar liso.
static func _arch_dist(x: float, z: float) -> float:
	var ci: int = floori(x / ARCH_CELL)
	var cj: int = floori(z / ARCH_CELL)
	var best: float = -40.0
	for j in range(cj - 1, cj + 2):
		for i in range(ci - 1, ci + 2):
			var isl: Array = _isle(i, j)
			if isl.is_empty():
				continue
			var dx: float = x - float(isl[0])
			var dz: float = z - float(isl[1])
			var d: float = sqrt(dx * dx + dz * dz)
			var rr: float = float(isl[2])
			# maior valor possivel desta ilha (fator do raio <= 1.3): se nao passa do melhor, ignora
			if rr * 1.35 - d <= best:
				continue
			var ang: float = atan2(dz, dx)
			var seed_off: float = float(isl[3]) * 0.37
			var n: float = JsNoise.fbm(cos(ang) * 1.5 + seed_off, sin(ang) * 1.5 + seed_off * 0.6, 3)
			var w: float = smoothstep(rr * 0.4, rr, d)
			best = maxf(best, rr * (0.8 + 0.5 * n * w) - d)
	return best


## Centro da ilha mais proxima da origem (o spawn nasce ali, na costa).
static func _nearest_isle() -> Vector2:
	var best := Vector2(0.0, 0.0)
	var bd: float = INF
	for j in range(-2, 3):
		for i in range(-2, 3):
			var isl: Array = _isle(i, j)
			if isl.is_empty():
				continue
			var c := Vector2(float(isl[0]), float(isl[1]))
			if c.length() < bd:
				bd = c.length()
				best = c
	return best


static func river_x(z: float) -> float:
	return 110.0 * JsNoise.fbm(z / 150.0 + 400.0, 3.7, 2)


static func height_at(x: float, z: float) -> int:
	var s: float = coast_dist(x, z)
	var h: float
	if s < 0.0:
		h = SEA + 0.5 + maxf(-12.0, s * 0.3) + JsNoise.fbm(x / 60.0 + 300.0, z / 60.0 + 300.0, 2) * 1.2
	elif s < 10.0:
		# praia: rampa suave; ruido de comprimento maior e amplitude menor, para nao criar degraus soltos
		h = SEA + 0.5 + s * 0.27 + JsNoise.fbm(x / 40.0 + 7.0, z / 40.0 + 7.0, 2) * 0.3
	else:
		var inl: float = minf(1.0, (s - 10.0) / 50.0)
		h = SEA + 4.5 + inl * 12.0 + JsNoise.fbm(x / 150.0, z / 150.0, 3) * 14.0 * inl + JsNoise.fbm(x / 45.0 + 100.0, z / 45.0 + 100.0, 4) * 6.0 * inl
		h += maxf(0.0, JsNoise.fbm(x / 90.0 + 500.0, z / 90.0 + 500.0, 3) - 0.12) * 62.0 * inl
		h = maxf(SEA + 4.5, h)
		# deserto: dunas, ondas de areia de uns 4 blocos (so no bioma deserto)
		if h > SEA + 4.5 and biome_at(x, z) == BIO_DESERT:
			h += (JsNoise.fbm(x / 40.0 + 900.0, z / 40.0 + 900.0, 2) - 0.5) * 6.0 * inl
	var rd: float = absf(x - river_x(z))
	if rd < 22.0 and h > SEA + 4.0:
		var w: float = clampf((22.0 - rd) / 12.0, 0.0, 1.0)
		h += (SEA + 4.0 - h) * w
	if rd < 9.0:
		var t: float = clampf((rd - 3.5) / 5.0, 0.0, 1.0)
		h = (SEA - 3.0) + (h - (SEA - 3.0)) * t
	return clampi(floori(h), 3, CH - 4)


static func surface_block(h: int, bio: int) -> int:
	if h <= SEA + 3:
		return Blk.SAND
	if bio == BIO_DESERT:
		return Blk.SAND
	if bio == BIO_SNOW or h >= 50:
		return Blk.SNOW
	if h >= 40:
		return Blk.STONE
	return Blk.GRASS


static func biome_at(x: float, z: float) -> int:
	if coast_dist(x, z) < 10.0:
		return BIO_PLAINS
	var t: float = JsNoise.fbm(x / 240.0 + 700.0, z / 240.0 + 700.0, 3)
	var u: float = JsNoise.fbm(x / 210.0 + 1300.0, z / 210.0 + 1300.0, 3)
	if t < -0.3:
		return BIO_SNOW
	if t > 0.16 and u < 0.0:
		return BIO_DESERT
	if u > 0.1:
		return BIO_FOREST
	return BIO_PLAINS


static func tree_hash(x: int, z: int) -> float:
	return JsNoise.hash2(x * 7 + 13, z * 7 + 91)


static func palm_at(x: int, z: int) -> bool:
	return JsNoise.hash2(x * 11 + 5, z * 13 + 71) < 0.014


static func is_cave(x: float, y: float, z: float) -> bool:
	var a: float = JsNoise.n3(x * 0.04, y * 0.065, z * 0.04) - 0.5
	var b: float = JsNoise.n3(x * 0.04 + 57.3, y * 0.065 + 31.7, z * 0.04 + 91.1) - 0.5
	if a * a + b * b < 0.0045:
		return true
	return y < 30.0 and JsNoise.n3(x * 0.028 + 200.0, y * 0.05, z * 0.028 + 200.0) > 0.7


## Eixo de um campo de ruido: para cada i, o indice do reticulado (floor) e a fracao suavizada
## de w = (base + i) * s + off. Mesmas contas que JsNoise.n3, para dar o mesmo resultado bit a bit.
static func _axis(base: int, n: int, s: float, off: float, idx: PackedInt32Array, fr: PackedFloat64Array) -> void:
	for i in range(n):
		var w: float = float(base + i) * s + off
		var wf: float = floor(w)
		idx[i] = int(wf)
		var f: float = w - wf
		fr[i] = f * f * (3.0 - 2.0 * f)


## Valores de um campo de ruido (o mesmo que JsNoise.n3) para x em [bx, bx+CS), y em [y0, y0+ny)
## e z em [bz, bz+CS). Os vertices do reticulado sao calculados uma vez, cada bloco so interpola.
## Indice do resultado: (lx * ny + yi) * CS + lz.
static func _n3_field(bx: int, bz: int, y0: int, ny: int, sx: float, sy: float, sz: float, ox: float, oy: float, oz: float) -> PackedFloat64Array:
	var ix := PackedInt32Array()
	ix.resize(CS)
	var fx := PackedFloat64Array()
	fx.resize(CS)
	var iy := PackedInt32Array()
	iy.resize(ny)
	var fy := PackedFloat64Array()
	fy.resize(ny)
	var iz := PackedInt32Array()
	iz.resize(CS)
	var fz := PackedFloat64Array()
	fz.resize(CS)
	_axis(bx, CS, sx, ox, ix, fx)
	_axis(y0, ny, sy, oy, iy, fy)
	_axis(bz, CS, sz, oz, iz, fz)
	var x0: int = ix[0]
	var yl: int = iy[0]
	var z0: int = iz[0]
	var nx: int = ix[CS - 1] - x0 + 2
	var nyl: int = iy[ny - 1] - yl + 2
	var nz: int = iz[CS - 1] - z0 + 2
	var g := PackedFloat64Array()
	g.resize(nx * nyl * nz)
	for i in range(nx):
		for j in range(nyl):
			for k in range(nz):
				g[(i * nyl + j) * nz + k] = JsNoise.hash3(x0 + i, yl + j, z0 + k)
	var sxs: int = nyl * nz
	var out := PackedFloat64Array()
	out.resize(CS * ny * CS)
	for lx in range(CS):
		var px: int = ix[lx] - x0
		var tx: float = fx[lx]
		for yi in range(ny):
			var py: int = iy[yi] - yl
			var ty: float = fy[yi]
			for lz in range(CS):
				var pz: int = iz[lz] - z0
				var tz: float = fz[lz]
				var p: int = (px * nyl + py) * nz + pz
				var h000: float = g[p]
				var h100: float = g[p + sxs]
				var h010: float = g[p + nz]
				var h110: float = g[p + sxs + nz]
				var h001: float = g[p + 1]
				var h101: float = g[p + sxs + 1]
				var h011: float = g[p + nz + 1]
				var h111: float = g[p + sxs + nz + 1]
				var a00: float = h000 + (h100 - h000) * tx
				var a10: float = h010 + (h110 - h010) * tx
				var b00: float = h001 + (h101 - h001) * tx
				var b10: float = h011 + (h111 - h011) * tx
				var ya: float = a00 + (a10 - a00) * ty
				var yb: float = b00 + (b10 - b00) * ty
				out[(lx * ny + yi) * CS + lz] = ya + (yb - ya) * tz
	return out


## Cavernas do chunk: flags iguais a is_cave(bx + lx, y, bz + lz) para y em [3, ytop].
## Indexados por cidx(lx, y, lz). Fora desse intervalo ficam 0 (nao sao lidos).
static func _cave_flags(bx: int, bz: int, ytop: int) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(CS * CH * CS)
	var ny: int = ytop - 2
	if ny <= 0:
		return flags
	var va: PackedFloat64Array = _n3_field(bx, bz, 3, ny, 0.04, 0.065, 0.04, 0.0, 0.0, 0.0)
	var vb: PackedFloat64Array = _n3_field(bx, bz, 3, ny, 0.04, 0.065, 0.04, 57.3, 31.7, 91.1)
	var vc: PackedFloat64Array = _n3_field(bx, bz, 3, ny, 0.028, 0.05, 0.028, 200.0, 0.0, 200.0)
	for lx in range(CS):
		for yi in range(ny):
			var y: int = 3 + yi
			for lz in range(CS):
				var i: int = (lx * ny + yi) * CS + lz
				var a: float = va[i] - 0.5
				var b: float = vb[i] - 0.5
				var cave: bool = a * a + b * b < 0.0045
				if not cave and y < 30:
					cave = vc[i] > 0.7
				flags[cidx(lx, y, lz)] = 1 if cave else 0
	return flags


static func ore_at(x: int, y: int, z: int) -> int:
	var cx: int = floori(float(x) / ORE_CELL)
	var cy: int = floori(float(y) / ORE_CELL)
	var cz: int = floori(float(z) / ORE_CELL)
	for k in range(ORES.size()):
		var o: Array = ORES[k]
		if y < o[2] or y > o[3]:
			continue
		if JsNoise.hash2(cx * 131 + k * 7 + cy * 17, cz * 151 + k * 3 + 9) >= o[1]:
			continue
		var ox: float = cx * ORE_CELL + 1 + JsNoise.hash2(cx * 41 + k, cz * 37 + cy) * (ORE_CELL - 2)
		var oy: float = cy * ORE_CELL + 1 + JsNoise.hash2(cx * 43 + cy + k * 3, cz * 47 + 7) * (ORE_CELL - 2)
		var oz: float = cz * ORE_CELL + 1 + JsNoise.hash2(cx * 53 + 5, cz * 59 + cy * 2 + k) * (ORE_CELL - 2)
		var dx: float = x - ox
		var dy: float = (y - oy) * 1.2
		var dz: float = z - oz
		if dx * dx + dy * dy + dz * dz < o[4] * o[4]:
			return o[0]
	return 0


## Mar: cada regiao da costa tem a sua agua. 0 tropical, 1 temperado, 2 frio.
static func sea_bio_at(x: float, z: float) -> int:
	var v: float = JsNoise.fbm(x / 170.0 + 2100.0, z / 170.0 + 2100.0, 2)
	if v > 0.1:
		return 0
	if v < -0.1:
		return 2
	return 1


# ---------------------------------------------------------------- favelas
static func favela_zone(zx: int, zz: int):
	var k := Vector2i(zx, zz)
	cache_lock.lock()
	var known: bool = fav_cache.has(k)
	var hit = fav_cache.get(k)
	cache_lock.unlock()
	if known:
		return hit
	var out = null
	if JsNoise.hash2(zx * 37 + 11, zz * 53 + 7) < FAV_CHANCE:
		var sd: float = coast_dist(zx * FAV_Z + FAV_Z / 2, zz * FAV_Z + FAV_Z / 2)
		if sd >= FAV_BAND_LO and sd <= FAV_BAND_HI:
			out = favela_lots(zx, zz)
	cache_lock.lock()
	fav_cache[k] = out
	cache_lock.unlock()
	return out


static func favela_lots(zx: int, zz: int) -> Dictionary:
	var grid: Array = []
	var lots: Array = []
	var links: Array = []
	# ruas: o chao livre entre duas casas vizinhas vira caminho de pedra
	var ruas: Array = []
	var x0: int = zx * FAV_Z + 3
	var z0: int = zz * FAV_Z + 3
	# raio da aldeia em casas (2.4 a 3.4): cada favela tem um tamanho diferente, sempre finito
	var raio: float = 2.4 + JsNoise.hash2(zx * 19 + 5, zz * 23 + 9)
	for i in range(FAV_N):
		var col: Array = []
		grid.append(col)
		for j in range(FAV_N):
			col.append(null)
			if Vector2(float(i) - 3.0, float(j) - 3.0).length() > raio:
				continue
			if JsNoise.hash2(zx * 131 + i * 17 + 3, zz * 97 + j * 29 + 5) < 0.2:
				continue
			var ox: int = x0 + i * FAV_P + floori(JsNoise.hash2(zx * 7 + i * 3, zz * 11 + j) * 2.0)
			var oz: int = z0 + j * FAV_P + floori(JsNoise.hash2(zx * 5 + j, zz * 13 + i * 7) * 2.0)
			var w: int = 4 + floori(JsNoise.hash2(ox + 1, oz * 3) * 3.0)
			var d: int = 4 + floori(JsNoise.hash2(ox * 5, oz + 2) * 3.0)
			var hmin: int = 999
			var hmax: int = -999
			var pts := [[ox, oz], [ox + w - 1, oz], [ox, oz + d - 1], [ox + w - 1, oz + d - 1], [ox + (w >> 1), oz + (d >> 1)]]
			for pt in pts:
				var hh: int = height_at(pt[0], pt[1])
				hmin = mini(hmin, hh)
				hmax = maxi(hmax, hh)
			if hmin < SEA + 1 or hmax - hmin > 9:
				continue
			var sd: float = coast_dist(ox + (w >> 1), oz + (d >> 1))
			if sd < FAV_BAND_LO or sd > FAV_BAND_HI:
				continue
			var pick: float = JsNoise.hash2(ox * 3 + 1, oz * 5 + 2)
			var wall: int
			if pick < 0.18:
				wall = Blk.PLANKS
			elif pick < 0.3:
				wall = Blk.TBLUE
			elif pick < 0.42:
				wall = Blk.TPINK
			elif pick < 0.54:
				wall = Blk.TYELLOW
			elif pick < 0.64:
				wall = Blk.TGREEN
			elif pick < 0.82:
				wall = Blk.BRICK
			else:
				wall = Blk.STONE
			var fl: int = 1 + floori(JsNoise.hash2(ox + 5, oz + 3) * 3.0)
			# casa que o telhado passaria do limite de altura do mundo sairia cortada: nao se poe
			if hmax + fl * 3 + 3 >= CH:
				continue
			var lot: Dictionary = {
				"i": i, "j": j, "ox": ox, "oz": oz, "w": w, "d": d, "base": hmax,
				"fl": fl,
				"wall": wall,
				# telhado colorido (ou de tijolo e madeira), sorteado por casa
				"roof": _telhado_cor(ox, oz),
				# tipo do teto: 0 laje (plana), 1 telhado de duas aguas em degraus, 2 piramide em degraus
				"kind": 0 if JsNoise.hash2(ox + 21, oz + 4) < 0.2 else (2 if JsNoise.hash2(ox + 23, oz + 6) < 0.3 else 1),
				"tank": JsNoise.hash2(ox + 13, oz + 1) < 0.35,
				"lamp": JsNoise.hash2(ox + 2, oz + 11) < 0.5,
				"chamine": JsNoise.hash2(ox + 31, oz + 9) < 0.5,
				# interior: cor da cama, parede com porta (casas com fundo de 6 ou mais), escada e moveis
				"cama": Blk.TBLUE if JsNoise.hash2(ox + 41, oz + 3) < 0.5 else Blk.TPINK,
				"pz": (d >> 1) if (d >= 6 and JsNoise.hash2(ox + 51, oz + 5) < 0.75) else -1,
				"pdoor": 1 + floori(JsNoise.hash2(ox + 53, oz + 8) * float(w - 2)),
				# escada em degraus, um lance por andar: casa de 2 andares tem 1; de 3 andares tem 2 (precisa de fundo 5 ou mais)
				"escada": w >= 5 and (fl == 2 or (fl == 3 and d >= 5)),
				"mesa": JsNoise.hash2(ox + 63, oz + 4) < 0.7,
				"fogao": JsNoise.hash2(ox + 65, oz + 6) < 0.6,
				"estante": JsNoise.hash2(ox + 67, oz + 1) < 0.5,
			}
			lot["top"] = hmax + fl * 3
			# casa de 2 andares com escada: a escada sobe ate a laje, que vira terraco plano (sem caixa d'agua)
			if bool(lot["escada"]) and fl == 2:
				lot["kind"] = 0
				lot["tank"] = false
			var plantas: Array = []
			for f in range(fl):
				plantas.append(_planta(lot, f))
			lot["planta"] = plantas
			lots.append(lot)
			col[j] = lot
	# passarelas: ligam telhados de casas vizinhas com a mesma altura; ruas: o chao livre entre elas
	for i in range(FAV_N):
		for j in range(FAV_N):
			var a = grid[i][j]
			if a == null:
				continue
			for dd in [[1, 0], [0, 1]]:
				var di: int = dd[0]
				var dj: int = dd[1]
				if i + di >= FAV_N or j + dj >= FAV_N:
					continue
				var b = grid[i + di][j + dj]
				if b == null:
					continue
				var rua = _gap(a, b, di)
				if rua == null:
					continue
				ruas.append(rua)
				if b["top"] != a["top"] or JsNoise.hash2(a["ox"] * 7 + di * 5, a["oz"] * 3 + dj * 9) < 0.45:
					continue
				# a passarela vai de um lado ao outro da faixa, no meio dela
				var lo: int = rua["z0"] if di == 1 else rua["x0"]
				var hi: int = rua["z1"] if di == 1 else rua["x1"]
				links.append({"alongX": di == 1, "a": rua["x0"] if di == 1 else rua["z0"], "b": rua["x1"] if di == 1 else rua["z1"], "c": lo + ((hi - lo) >> 1), "y": a["top"] + 1})
	return {"lots": lots, "links": links, "ruas": ruas}


## Cor do telhado da casa: tijolo, madeira ou um dos blocos coloridos.
static func _telhado_cor(ox: int, oz: int) -> int:
	var h: float = JsNoise.hash2(ox + 8, oz + 2)
	if h < 0.25:
		return Blk.BRICK
	if h < 0.45:
		return Blk.PLANKS
	if h < 0.6:
		return Blk.TBLUE
	if h < 0.72:
		return Blk.TPINK
	if h < 0.84:
		return Blk.TYELLOW
	return Blk.TGREEN


## Chave de um bloco de dentro da casa: (dx, dz) na planta e r3 = 0 piso, 1 altura da cabeca, 2 teto.
static func _chave(dx: int, dz: int, r3: int) -> int:
	return (dx * 32 + dz) * 4 + r3


## Planta de um andar: o que fica em cada bloco de dentro (paredes, escada, moveis, lampadas).
## Bloco que nao esta na planta fica ar (ou laje de teto, nos andares de baixo).
static func _planta(L: Dictionary, f: int) -> Dictionary:
	var p: Dictionary = {}
	var w: int = L["w"]
	var d: int = L["d"]
	var pz: int = L["pz"]
	var escada: bool = bool(L["escada"]) and f < int(L["fl"]) - 1
	# parede entre o quarto e a sala, com uma porta
	if pz >= 0:
		for dx in range(1, w - 1):
			if dx == int(L["pdoor"]):
				continue
			p[_chave(dx, pz, 0)] = Blk.PLANKS
			p[_chave(dx, pz, 1)] = Blk.PLANKS
	# escada em degraus, um lance por andar. Terreo: sobe pela fileira 1 (x de 1 a 3), o teto fica aberto ali.
	# 1o andar (casas de 3): sobe pela fileira 2, no sentido contrario, para nao tapar a chegada do lance de baixo.
	if escada:
		if f == 0:
			p[_chave(1, 1, 0)] = Blk.PLANKS
			p[_chave(2, 1, 0)] = Blk.PLANKS
			p[_chave(2, 1, 1)] = Blk.PLANKS
			p[_chave(3, 1, 0)] = Blk.PLANKS
			p[_chave(3, 1, 1)] = Blk.PLANKS
			p[_chave(3, 1, 2)] = Blk.PLANKS
			p[_chave(1, 1, 2)] = Blk.AIR
			p[_chave(1, 1, 1)] = Blk.AIR
			p[_chave(2, 1, 2)] = Blk.AIR
		else:
			p[_chave(3, 2, 0)] = Blk.PLANKS
			p[_chave(2, 2, 0)] = Blk.PLANKS
			p[_chave(2, 2, 1)] = Blk.PLANKS
			p[_chave(1, 2, 0)] = Blk.PLANKS
			p[_chave(1, 2, 1)] = Blk.PLANKS
			p[_chave(1, 2, 2)] = Blk.PLANKS
			p[_chave(3, 2, 2)] = Blk.AIR
			p[_chave(3, 2, 1)] = Blk.AIR
			p[_chave(2, 2, 2)] = Blk.AIR
	# passagem livre do lance que chega neste andar: nenhum movel nos degraus de chegada e na cabeca de quem sobe
	if bool(L["escada"]) and f >= 1:
		var chegada: Array = [[1, 1], [2, 1], [3, 1]] if f == 1 else [[3, 2], [2, 2], [1, 2]]
		for c in chegada:
			for r in [0, 1]:
				p[_chave(int(c[0]), int(c[1]), r)] = Blk.AIR
	# cama no quarto (fundo da casa): dois blocos coloridos
	p[_chave(1, d - 2, 0)] = int(L["cama"])
	p[_chave(2, d - 2, 0)] = int(L["cama"])
	var fr_ini: int = 1
	var fr_fim: int = pz - 1 if pz >= 0 else d - 2
	var fu_ini: int = pz + 1 if pz >= 0 else 1
	var fu_fim: int = d - 2
	# mesa na sala (no meio, se a casa nao tem parede)
	if bool(L["mesa"]):
		var mx: int = 2 if pz >= 0 else maxi(1, w - 3)
		var mz: int = fr_fim if pz >= 0 else 2
		if _cabe(p, w, d, mx, mz, [0, 1]):
			p[_chave(mx, mz, 0)] = Blk.LOG
			p[_chave(mx, mz, 1)] = Blk.PLANKS
	# fogao (pedra) no canto da sala; uma linha pra dentro, para nao tapar a chegada da escada
	if bool(L["fogao"]) and _cabe(p, w, d, w - 2, fr_ini + 1, [0]):
		p[_chave(w - 2, fr_ini + 1, 0)] = Blk.STONE
	# estante de madeira no canto do quarto
	if bool(L["estante"]) and _cabe(p, w, d, w - 2, fu_fim, [0, 1]):
		p[_chave(w - 2, fu_fim, 0)] = Blk.LOG
		p[_chave(w - 2, fu_fim, 1)] = Blk.LOG
	# uma lampada por comodo, na altura da cabeca
	_luz(p, w, d, [[w >> 1, fr_fim], [w >> 1, fr_ini + 1], [w - 2, fr_fim]])
	if pz >= 0:
		_luz(p, w, d, [[w >> 1, fu_fim], [w >> 1, fu_ini], [1, fu_fim]])
	# casa de 2 andares com escada: o lance do 2o andar sobe pela fileira 2 ate a laje.
	# Escrito por ultimo, para a mobilia nao tapar os degraus nem a cabeca de quem sobe.
	if bool(L["escada"]) and int(L["fl"]) == 2 and f == 1:
		p[_chave(3, 2, 0)] = Blk.PLANKS
		p[_chave(2, 2, 0)] = Blk.PLANKS
		p[_chave(2, 2, 1)] = Blk.PLANKS
		p[_chave(1, 2, 0)] = Blk.PLANKS
		p[_chave(1, 2, 1)] = Blk.PLANKS
		p[_chave(1, 2, 2)] = Blk.PLANKS
		p[_chave(3, 2, 1)] = Blk.AIR
		p[_chave(3, 2, 2)] = Blk.AIR
		p[_chave(2, 2, 2)] = Blk.AIR
	return p


## Vê se o bloco (dx, dz) esta dentro da casa e livre nas alturas dadas (r3 da planta).
static func _cabe(p: Dictionary, w: int, d: int, dx: int, dz: int, alturas: Array) -> bool:
	if dx < 1 or dx > w - 2 or dz < 1 or dz > d - 2:
		return false
	for r in alturas:
		if p.has(_chave(dx, dz, int(r))):
			return false
	return true


## Poe uma lampada na primeira posicao livre da lista (pares [dx, dz]).
static func _luz(p: Dictionary, w: int, d: int, cands: Array) -> void:
	for c in cands:
		if _cabe(p, w, d, int(c[0]), int(c[1]), [1]):
			p[_chave(int(c[0]), int(c[1]), 1)] = Blk.LAMP
			return


## Faixa livre entre a casa a e a vizinha b (di = 1: b esta a leste; di = 0: b esta ao sul). Null se nao ha.
static func _gap(a: Dictionary, b: Dictionary, di: int):
	if di == 1:
		var g: int = b["ox"] - (a["ox"] + a["w"])
		var zlo: int = maxi(a["oz"], b["oz"])
		var zhi: int = mini(a["oz"] + a["d"], b["oz"] + b["d"]) - 1
		if g >= 1 and g <= 4 and zhi >= zlo:
			return {"x0": a["ox"] + a["w"], "x1": b["ox"] - 1, "z0": zlo, "z1": zhi}
		return null
	var g2: int = b["oz"] - (a["oz"] + a["d"])
	var xlo: int = maxi(a["ox"], b["ox"])
	var xhi: int = mini(a["ox"] + a["w"], b["ox"] + b["w"]) - 1
	if g2 >= 1 and g2 <= 4 and xhi >= xlo:
		return {"x0": xlo, "x1": xhi, "z0": a["oz"] + a["d"], "z1": b["oz"] - 1}
	return null


static func _put(data: PackedByteArray, lx: int, y: int, lz: int, id: int) -> void:
	if lx < 0 or lx >= CS or lz < 0 or lz >= CS or y < 0 or y >= CH:
		return
	data[cidx(lx, y, lz)] = id


## Altura do teto acima do topo da parede, na coluna (dx, dz) do lote. Laje = 0; as outras sobem em degraus
## ate a cumeeira (duas aguas, cumeeira no lado mais comprido) ou ate o topo (piramide).
static func _altura_telhado(L: Dictionary, dx: int, dz: int, w: int, d: int) -> int:
	var kind: int = int(L["kind"])
	if kind == 0:
		return 0
	if kind == 1:
		if w >= d:
			return mini(dz, d - 1 - dz)
		return mini(dx, w - 1 - dx)
	return mini(mini(dx, w - 1 - dx), mini(dz, d - 1 - dz))


static func place_favelas(data: PackedByteArray, bx: int, bz: int) -> int:
	var max_top: int = 0
	for zz in range(floori(float(bz) / FAV_Z), floori(float(bz + CS - 1) / FAV_Z) + 1):
		for zx in range(floori(float(bx) / FAV_Z), floori(float(bx + CS - 1) / FAV_Z) + 1):
			var zone = favela_zone(zx, zz)
			if zone == null:
				continue
			for L in zone["lots"]:
				var lox: int = L["ox"]
				var loz: int = L["oz"]
				var lw: int = L["w"]
				var ld: int = L["d"]
				var lbase: int = L["base"]
				var ltop: int = L["top"]
				var lfl: int = L["fl"]
				if lox + lw <= bx or lox >= bx + CS or loz + ld <= bz or loz >= bz + CS:
					continue
				for dz in range(ld):
					for dx in range(lw):
						var gx: int = lox + dx
						var gz: int = loz + dz
						var lx: int = gx - bx
						var lz: int = gz - bz
						if lx < 0 or lx >= CS or lz < 0 or lz >= CS:
							continue
						var ht: int = height_at(gx, gz)
						var perim: bool = dx == 0 or dz == 0 or dx == lw - 1 or dz == ld - 1
						var corner: bool = (dx == 0 or dx == lw - 1) and (dz == 0 or dz == ld - 1)
						for y in range(lbase + 1, maxi(ht, ltop + 2) + 1):
							_put(data, lx, y, lz, Blk.AIR)
						for y in range(ht + 1, lbase + 1):
							_put(data, lx, y, lz, Blk.STONE)
						for rel in range(1, lfl * 3 + 1):
							var f: int = (rel - 1) / 3
							var r3: int = (rel - 1) % 3
							var id: int = Blk.AIR
							if perim:
								id = int(L["wall"])
								if r3 == 1 and not corner and (dx + dz) % 2 == 1:
									id = Blk.GLASS
								if dx == 0 and dz == 1 and f == 0:
									id = Blk.LAMP if r3 == 2 else Blk.AIR
							else:
								# dentro: o plano do andar diz o que fica (paredes, escada, moveis); o resto e ar, ou laje no teto
								var dflt: int = Blk.PLANKS if (r3 == 2 and f < lfl - 1) else Blk.AIR
								id = int(L["planta"][f].get(_chave(dx, dz, r3), dflt))
							_put(data, lx, lbase + rel, lz, id)
						# teto em degraus: cada coluna sobe ate a altura dela; a laje tem so 1 bloco
						var e: int = _altura_telhado(L, dx, dz, lw, ld)
						# o lance de escada do 2o andar sobe pela laje: nessas duas colunas o teto fica aberto
						if bool(L["escada"]) and lfl == 2 and dz == 2 and (dx == 1 or dx == 2):
							continue
						for k in range(e + 1):
							_put(data, lx, ltop + 1 + k, lz, int(L["roof"]))
							# chaminé de tijolo saindo do telhado (so casas com telhado inclinado)
							if bool(L["chamine"]) and int(L["kind"]) != 0 and dx == 1 and dz == 1:
								for c in range(e + 1, e + 4):
									_put(data, lx, ltop + 1 + c, lz, Blk.BRICK)
								max_top = maxi(max_top, ltop + 4 + e)
						if L["kind"] == 0:
							if dx == 1 and dz == 1 and L["tank"]:
								_put(data, lx, ltop + 2, lz, Blk.STONE)
							if dx == lw - 2 and dz == ld - 2 and L["lamp"]:
								_put(data, lx, ltop + 2, lz, Blk.LAMP)
						max_top = maxi(max_top, ltop + 2 + e)
			# ruas de pedra entre as casas (so onde o chao esta acima do mar)
			for R in zone["ruas"]:
				for gz3 in range(R["z0"], R["z1"] + 1):
					for gx3 in range(R["x0"], R["x1"] + 1):
						var lx4: int = gx3 - bx
						var lz4: int = gz3 - bz
						if lx4 < 0 or lx4 >= CS or lz4 < 0 or lz4 >= CS:
							continue
						var ht4: int = height_at(gx3, gz3)
						if ht4 > SEA:
							_put(data, lx4, ht4, lz4, Blk.STONE)
			for P in zone["links"]:
				var pa: int = P["a"]
				var pb: int = P["b"]
				var pc: int = P["c"]
				var py: int = P["y"]
				var along: bool = P["alongX"]
				for t in range(pa, pb + 1):
					var gx2: int = t if along else pc
					var gz2: int = pc if along else t
					var lx2: int = gx2 - bx
					var lz2: int = gz2 - bz
					if lx2 < 0 or lx2 >= CS or lz2 < 0 or lz2 >= CS:
						continue
					var ht2: int = height_at(gx2, gz2)
					for y in range(py + 1, maxi(ht2, py + 1) + 1):
						_put(data, lx2, y, lz2, Blk.AIR)
					for y in range(ht2 + 1, py):
						_put(data, lx2, y, lz2, Blk.STONE)
					_put(data, lx2, py, lz2, Blk.PLANKS)
					if (t - pa) % 3 == 1:
						_put(data, lx2, py + 1, lz2, Blk.LAMP)
					elif (t - pa) % 3 == 2:
						_put(data, lx2, py - 1, lz2, Blk.TPINK if (t + pc) % 2 != 0 else Blk.TBLUE)
				max_top = maxi(max_top, py + 1)
	return max_top


# ---------------------------------------------------------------- pontes
static func river_bridge(bzn: int):
	cache_lock.lock()
	var known: bool = bridge_cache.has(bzn)
	var hit = bridge_cache.get(bzn)
	cache_lock.unlock()
	if known:
		return hit
	var rx: int = JsNoise.jround(river_x(bzn))
	var nb: Array = [height_at(rx - 13, bzn), height_at(rx + 13, bzn)]
	var ok: bool = JsNoise.hash2(bzn * 3 + 1, 9) < 0.8 and height_at(rx, bzn) < SEA and absi(nb[0] - DECK) <= 8 and absi(nb[1] - DECK) <= 8 and coast_dist(rx, bzn) > 14.0
	var v = {"rx": rx, "nb": nb} if ok else null
	cache_lock.lock()
	bridge_cache[bzn] = v
	cache_lock.unlock()
	return v


static func place_bridges(data: PackedByteArray, bx: int, bz: int) -> int:
	var used: int = 0
	for lz in range(CS):
		for lx in range(CS):
			var gx: int = bx + lx
			var gz: int = bz + lz
			var bzn: int = JsNoise.jround(float(gz - BR_OFF) / BR_STEP) * BR_STEP + BR_OFF
			if absi(gz - bzn) > 1:
				continue
			var info = river_bridge(bzn)
			if info == null:
				continue
			var nb: Array = info["nb"]
			var rxb: int = info["rx"]
			var rise: int = nb[1 if gx >= rxb else 0] - DECK
			var dxr: int = absi(gx - rxb)
			if dxr > 12 + absi(rise):
				continue
			var tdeck: int = DECK if dxr < 9 else DECK + signi(rise) * mini(absi(rise), dxr - 8)
			var ht: int = height_at(gx, gz)
			for y in range(tdeck + 1, maxi(ht, tdeck + 1) + 1):
				data[cidx(lx, y, lz)] = Blk.AIR
			for y in range(ht + 1, tdeck):
				data[cidx(lx, y, lz)] = Blk.WATER if y <= SEA else Blk.STONE
			data[cidx(lx, tdeck, lz)] = Blk.PLANKS
			used = maxi(used, tdeck)
			if dxr == 6 and gz != bzn:
				for y in range(SEA - 2, DECK):
					var i: int = cidx(lx, y, lz)
					if data[i] == Blk.AIR or data[i] == Blk.WATER:
						data[i] = Blk.LOG
	return used


# ---------------------------------------------------------------- arvores e plantas
static func _setv(data: PackedByteArray, bx: int, bz: int, x: int, y: int, z: int, id: int, force: bool) -> void:
	var lx: int = x - bx
	var lz: int = z - bz
	if lx < 0 or lx >= CS or lz < 0 or lz >= CS or y >= CH:
		return
	var i: int = cidx(lx, y, lz)
	if force or data[i] == Blk.AIR:
		data[i] = id


## Pedregulho: base de 2x2 no chao (so onde o terreno esta nivelado) com 1 ou 2 blocos de altura.
static func _pedregulho(data: PackedByteArray, bx: int, bz: int, tx: int, tz: int, gh: int, id: int) -> void:
	for dz in range(2):
		for dx in range(2):
			if height_at(tx + dx, tz + dz) != gh:
				return
	var alt: int = 1 + floori(JsNoise.hash2(tx + 41, tz + 3) * 2.0)
	for dz in range(2):
		for dx in range(2):
			for k in range(1, alt + 1):
				_setv(data, bx, bz, tx + dx, gh + k, tz + dz, id, false)


## Arbusto: uma copa baixa de folhas (3x3, com as pontas soltas) e um miolo mais alto.
static func _arbusto(data: PackedByteArray, bx: int, bz: int, tx: int, tz: int, gh: int) -> void:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if absi(dx) == 1 and absi(dz) == 1 and JsNoise.hash2(tx + dx * 13, tz + dz * 29) < 0.5:
				continue
			_setv(data, bx, bz, tx + dx, gh + 1, tz + dz, Blk.LEAVES, false)
	_setv(data, bx, bz, tx, gh + 2, tz, Blk.LEAVES, false)


# ---------------------------------------------------------------- casinhas
## Casinha de madeira 5x5 de paredes, com porta, janelas, lampada e telhado de tijolo. Uma zona de
## CASA_Z blocos sorteia (ou nao) uma casinha; so nasce em planicie ou floresta, longe da praia e
## sem encostar numa favela. A casa cabe numa zona, entao cada chunk so precisa olhar as zonas em volta.
const CASA_Z := 40
const CASA_CHANCE := 0.14
const CASA_BAND_LO := 20
const CASA_LADO := 5
static var casa_cache: Dictionary = {}


static func casa_zone(zx: int, zz: int):
	var k := Vector2i(zx, zz)
	cache_lock.lock()
	var known: bool = casa_cache.has(k)
	var hit = casa_cache.get(k)
	cache_lock.unlock()
	if known:
		return hit
	var out = null
	if JsNoise.hash2(zx * 41 + 17, zz * 59 + 3) < CASA_CHANCE:
		out = _casa_em(zx, zz)
	cache_lock.lock()
	casa_cache[k] = out
	cache_lock.unlock()
	return out


## Acha o lugar da casinha da zona: terreno parecido nas 25 colunas, longe da praia e de favelas.
static func _casa_em(zx: int, zz: int):
	var span: int = CASA_Z - CASA_LADO - 8
	var ox: int = zx * CASA_Z + 4 + floori(JsNoise.hash2(zx * 13 + 1, zz * 7 + 5) * float(span))
	var oz: int = zz * CASA_Z + 4 + floori(JsNoise.hash2(zx * 3 + 9, zz * 11 + 2) * float(span))
	var lado: int = CASA_LADO
	if coast_dist(float(ox + 2), float(oz + 2)) < CASA_BAND_LO:
		return null
	var bio: int = biome_at(float(ox + 2), float(oz + 2))
	if bio != BIO_PLAINS and bio != BIO_FOREST:
		return null
	# a base fica na coluna mais alta; a diferenca de altura entre as colunas nao pode ser grande
	var hmin: int = 999
	var hmax: int = -999
	for dz in range(lado):
		for dx in range(lado):
			var h: int = height_at(ox + dx, oz + dz)
			hmin = mini(hmin, h)
			hmax = maxi(hmax, h)
	if hmax - hmin > 3 or hmin < SEA + 4 or hmax >= CH - 12:
		return null
	for fz in range(floori(float(oz) / FAV_Z), floori(float(oz + lado - 1) / FAV_Z) + 1):
		for fx in range(floori(float(ox) / FAV_Z), floori(float(ox + lado - 1) / FAV_Z) + 1):
			if favela_zone(fx, fz) != null:
				return null
	return {"ox": ox, "oz": oz, "base": hmax, "lado": lado, "porta": floori(JsNoise.hash2(zx * 23 + 4, zz * 17 + 8) * 4.0)}


## Poe as casinhas que tocam este chunk. Cada parte escreve so o que cai dentro do chunk.
static func place_casas(data: PackedByteArray, bx: int, bz: int) -> void:
	for zz in range(floori(float(bz - CASA_LADO - 2) / CASA_Z), floori(float(bz + CS + 2) / CASA_Z) + 1):
		for zx in range(floori(float(bx - CASA_LADO - 2) / CASA_Z), floori(float(bx + CS + 2) / CASA_Z) + 1):
			var c = casa_zone(zx, zz)
			if c != null:
				_casa_no_chunk(data, bx, bz, c)


static func _casa_no_chunk(data: PackedByteArray, bx: int, bz: int, c: Dictionary) -> void:
	var ox: int = c["ox"]
	var oz: int = c["oz"]
	var base: int = c["base"]
	var n: int = c["lado"]
	if ox + n <= bx or ox >= bx + CS or oz + n <= bz or oz >= bz + CS:
		return
	var m: int = n - 1
	var centro: int = m >> 1
	# porta no meio de um dos quatro lados: 0 norte, 1 sul, 2 oeste, 3 leste
	var porta: int = c["porta"]
	var dxp: int = centro if porta < 2 else (0 if porta == 2 else m)
	var dzp: int = (0 if porta == 0 else m) if porta < 2 else centro
	for dz in range(n):
		for dx in range(n):
			var gx: int = ox + dx
			var gz: int = oz + dz
			# fundacao: o terreno abaixo do piso sobe ate o nivel da casa, e o piso fica em base
			var gh: int = height_at(gx, gz)
			for y in range(gh + 1, base + 1):
				_setv(data, bx, bz, gx, y, gz, Blk.STONE, true)
			_setv(data, bx, bz, gx, base, gz, Blk.PLANKS, true)
			var perim: bool = dx == 0 or dz == 0 or dx == m or dz == m
			var canto: bool = (dx == 0 or dx == m) and (dz == 0 or dz == m)
			var porta_aqui: bool = dx == dxp and dz == dzp
			for h in range(1, 4):
				var id: int = Blk.AIR
				if perim:
					if canto:
						id = Blk.LOG
					elif porta_aqui:
						id = Blk.PLANKS if h == 3 else Blk.AIR
					elif h == 2 and (dx == centro or dz == centro):
						id = Blk.GLASS
					else:
						id = Blk.PLANKS
				elif h == 3 and dx == centro and dz == centro:
					id = Blk.LAMP
				_setv(data, bx, bz, gx, base + h, gz, id, true)
			_setv(data, bx, bz, gx, base + 4, gz, Blk.BRICK, true)
			if dx >= 1 and dx <= m - 1 and dz >= 1 and dz <= m - 1:
				_setv(data, bx, bz, gx, base + 5, gz, Blk.BRICK, true)


static func top_y(data: PackedByteArray) -> int:
	for y in range(CH - 1, -1, -1):
		var base: int = y * CS * CS
		for i in range(CS * CS):
			if data[base + i] != 0:
				return y
	return 0


# ---------------------------------------------------------------- chunk completo
## Altura da ilha: cupula de areia no centro, que desce suave ate o fundo arenoso do mar.
static func island_h(x: float, z: float) -> int:
	var d: float = sqrt(x * x + z * z)
	var h: float
	if d <= ISLAND_R:
		var t: float = d / ISLAND_R
		h = float(SEA + 5) - 6.0 * t * t
	else:
		h = float(SEA - 1) - 0.5 * (d - ISLAND_R)
	return maxi(12, floori(h))


static func _gen_island(cx: int, cz: int, edits: Dictionary) -> ChunkData:
	var data := PackedByteArray()
	data.resize(CS * CH * CS)
	var bx: int = cx * CS
	var bz: int = cz * CS
	var bio_arr := PackedByteArray()
	bio_arr.resize(CS * CS)
	for z in range(CS):
		for x in range(CS):
			var h: int = island_h(float(bx + x), float(bz + z))
			bio_arr[z * CS + x] = BIO_PLAINS
			for y in range(h + 1):
				var id: int = Blk.STONE
				if y == h:
					id = Blk.SANDW if h <= SEA + 1 else Blk.SAND
				elif y >= h - 3:
					id = Blk.SAND
				data[cidx(x, y, z)] = id
			for y in range(h + 1, SEA + 1):
				data[cidx(x, y, z)] = Blk.WATER
			# algas no fundo (ver algae_height)
			var ah: int = algae_height(bx + x, bz + z, h)
			for y in range(h + 1, mini(SEA - 1, h + ah) + 1):
				data[cidx(x, y, z)] = Blk.ALGA
	var e = edits.get(str(cx) + "," + str(cz))
	if e != null:
		for k in e:
			data[int(k)] = int(e[k])
	var cd := ChunkData.new()
	cd.cx = cx
	cd.cz = cz
	cd.data = data
	cd.bio = bio_arr
	cd.max_y = top_y(data)
	return cd


## Algas no fundo: manchas de plantas presas na areia. Devolve quantos blocos de alga sobem
## a partir do fundo (0 = sem alga nessa coluna). Mesma regra para o mundo normal e a ilha.
static func algae_height(wx: int, wz: int, h: int) -> int:
	if h >= SEA - 1:
		return 0
	# clareiras de areia: zonas grandes do fundo sem alga
	if JsNoise.vnoise(float(wx) * 0.018 + 50.0, float(wz) * 0.018 + 50.0) < 0.55:
		return 0
	if JsNoise.vnoise(float(wx) * 0.09 + 300.0, float(wz) * 0.09 + 300.0) <= 0.42:
		return 0
	if JsNoise.hash2(wx + 911, wz + 37) >= 0.75:
		return 0
	return 1 + floori(JsNoise.hash2(wx * 3, wz * 5) * 4.0)


static func gen_chunk(cx: int, cz: int, edits: Dictionary) -> ChunkData:
	if island:
		return _gen_island(cx, cz, edits)
	var data := PackedByteArray()
	data.resize(CS * CH * CS)
	var bx: int = cx * CS
	var bz: int = cz * CS
	var bio_arr := PackedByteArray()
	bio_arr.resize(CS * CS)
	# alturas primeiro: o teto das cavernas do chunk depende da coluna mais alta
	var hcol := PackedInt32Array()
	hcol.resize(CS * CS)
	var hmax: int = 0
	for z in range(CS):
		for x in range(CS):
			var hh: int = height_at(bx + x, bz + z)
			hcol[z * CS + x] = hh
			hmax = maxi(hmax, hh)
	var cave: PackedByteArray = _cave_flags(bx, bz, hmax - 3)
	for z in range(CS):
		for x in range(CS):
			var h: int = hcol[z * CS + x]
			var bio: int = biome_at(bx + x, bz + z)
			bio_arr[z * CS + x] = bio
			var top: int = surface_block(h, bio)
			# manchas de cascalho na areia da praia e do fundo do mar
			if top == Blk.SAND and h <= SEA + 3 and JsNoise.fbm(float(bx + x) / 9.0 + 300.0, float(bz + z) / 9.0 + 300.0, 2) > 0.12:
				top = Blk.GRAVEL
			for y in range(h + 1):
				var id: int = Blk.STONE
				if y == h:
					id = Blk.SANDW if (top == Blk.SAND and h <= SEA + 1) else top
				elif y >= h - 3:
					id = Blk.SAND if top == Blk.SAND else (Blk.DIRT if top == Blk.GRASS else Blk.STONE)
				data[cidx(x, y, z)] = id
			for y in range(3, h - 3 + 1):
				if cave[cidx(x, y, z)] == 1:
					data[cidx(x, y, z)] = Blk.LAVA if y <= LAVA_Y else Blk.AIR
			# piso de pedra sob a lava das cavernas vira obsidiana (lava que esfriou)
			for y in range(4, LAVA_Y + 1):
				if data[cidx(x, y, z)] == Blk.LAVA and data[cidx(x, y - 1, z)] == Blk.STONE and JsNoise.hash2(bx + x + 13, bz + z + y * 7) < 0.6:
					data[cidx(x, y - 1, z)] = Blk.OBSIDIAN
			for y in range(3, mini(60, h - 4) + 1):
				var i: int = cidx(x, y, z)
				if data[i] == Blk.STONE:
					var o: int = ore_at(bx + x, y, bz + z)
					if o != 0:
						data[i] = o
			for y in range(h + 1, SEA + 1):
				data[cidx(x, y, z)] = Blk.WATER
			# algas no fundo (ver algae_height)
			var ah: int = algae_height(bx + x, bz + z, h)
			for y in range(h + 1, mini(SEA - 1, h + ah) + 1):
				data[cidx(x, y, z)] = Blk.ALGA
			# vida do mar por bioma: so kelp no temperado (sem icebergs)
			var wx: int = bx + x
			var wz: int = bz + z
			var sb: int = sea_bio_at(wx, wz)
			if h < SEA and sb == 1 and h <= SEA - 3 and JsNoise.vnoise(wx * 0.04 + 150.0, wz * 0.04 + 150.0) > 0.58 and JsNoise.hash2(wx * 11 + 2, wz * 5 + 8) < 0.45:
				var kh: int = mini(SEA - 2 - h, 5 + floori(JsNoise.hash2(wx + 3, wz + 17) * 7.0))
				for k in range(1, kh + 1):
					data[cidx(x, h + k, z)] = Blk.ALGA
	# arvores (deterministicas, atravessam bordas de chunk)
	for tz in range(bz - 2, bz + CS + 2):
		for tx in range(bx - 2, bx + CS + 2):
			var th0: float = tree_hash(tx, tz)
			if th0 >= 0.05:
				continue
			var tbio: int = biome_at(tx, tz)
			if not (th0 < TREE_CHANCE[tbio]):
				continue
			var gh: int = height_at(tx, tz)
			var want: int = Blk.SNOW if tbio == BIO_SNOW else Blk.GRASS
			if surface_block(gh, tbio) != want:
				continue
			var pine: bool = tbio == BIO_SNOW
			var trunk: int = (6 if pine else (5 if tbio == BIO_FOREST else 4)) + floori(JsNoise.hash2(tx, tz + 5) * 2.0)
			for y in range(gh + 1, gh + trunk + 1):
				_setv(data, bx, bz, tx, y, tz, Blk.LOG, true)
			if pine:
				# pinheiro: copa em camadas que afunilam ate o topo
				for ly in range(gh + trunk + 1, gh + 1, -1):
					var k: int = gh + trunk + 1 - ly
					var r: int = 0 if k == 0 else mini(3, 1 + (k - 1) / 2)
					for dz in range(-r, r + 1):
						for dx in range(-r, r + 1):
							if absi(dx) == r and absi(dz) == r and r > 1 and JsNoise.hash2(tx + dx * 31, tz + dz * 17 + ly) < 0.5:
								continue
							_setv(data, bx, bz, tx + dx, ly, tz + dz, Blk.PINE, false)
				continue
			for ly in range(gh + trunk - 2, gh + trunk + 2):
				var r2: int = 1 if ly >= gh + trunk else 2
				for dz in range(-r2, r2 + 1):
					for dx in range(-r2, r2 + 1):
						if absi(dx) == r2 and absi(dz) == r2 and (r2 == 2 or ly == gh + trunk + 1) and JsNoise.hash2(tx + dx * 31, tz + dz * 17 + ly) < 0.6:
							continue
						if dx == 0 and dz == 0 and ly <= gh + trunk:
							continue
						_setv(data, bx, bz, tx + dx, ly, tz + dz, Blk.LEAVES, false)
	# pedregulhos (planicie: pedra; neve: gelo) e arbustos (floresta): pequenos e deterministicos
	for tz in range(bz - 3, bz + CS + 3):
		for tx in range(bx - 3, bx + CS + 3):
			var dh: float = JsNoise.hash2(tx * 19 + 5, tz * 23 + 7)
			if dh > 0.03:
				continue
			var dbio: int = biome_at(tx, tz)
			var dgh: int = height_at(tx, tz)
			var dsup: int = surface_block(dgh, dbio)
			if dgh < SEA + 4 or (dsup != Blk.GRASS and dsup != Blk.SNOW):
				continue
			if dh < 0.012 and dbio == BIO_PLAINS and dsup == Blk.GRASS:
				_pedregulho(data, bx, bz, tx, tz, dgh, Blk.STONE)
			elif dh < 0.012 and dbio == BIO_SNOW:
				_pedregulho(data, bx, bz, tx, tz, dgh, Blk.GELO)
			elif dbio == BIO_FOREST and dsup == Blk.GRASS:
				_arbusto(data, bx, bz, tx, tz, dgh)
	# cactos no deserto
	for tz in range(bz, bz + CS):
		for tx in range(bx, bx + CS):
			if JsNoise.hash2(tx * 5 + 3, tz * 9 + 1) > 0.03 or bio_arr[(tz - bz) * CS + (tx - bx)] != BIO_DESERT:
				continue
			var gh2: int = height_at(tx, tz)
			if gh2 < SEA + 4:
				continue
			var hc: int = 2 + floori(JsNoise.hash2(tx + 7, tz + 2) * 4.0)
			for y in range(gh2 + 1, mini(gh2 + hc + 1, CH)):
				data[cidx(tx - bx, y, tz - bz)] = Blk.CACTUS
	# palmeiras nas praias
	for tz in range(bz - 6, bz + CS + 6):
		for tx in range(bx - 6, bx + CS + 6):
			if not palm_at(tx, tz):
				continue
			var gh3: int = height_at(tx, tz)
			if gh3 < SEA + 2 or gh3 > SEA + 3:
				continue
			var hh: int = 5 + floori(JsNoise.hash2(tx + 3, tz) * 3.0)
			var lean: int = floori(JsNoise.hash2(tx, tz + 9) * 4.0)
			var ldx: int = [1, -1, 0, 0][lean]
			var ldz: int = [0, 0, 1, -1][lean]
			var px: int = tx
			var pz: int = tz
			var py: int = gh3
			for i in range(1, hh + 1):
				py = gh3 + i
				if i > 2 and i % 2 == 1:
					px += ldx
					pz += ldz
				_setv(data, bx, bz, px, py, pz, Blk.LOG, true)
			_setv(data, bx, bz, px, py + 1, pz, Blk.LEAVES, false)
			var yoff := [1, 1, 0, -1]
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				for k2 in range(1, 5):
					_setv(data, bx, bz, px + d[0] * k2, py + yoff[k2 - 1], pz + d[1] * k2, Blk.LEAVES, false)
			for d in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
				_setv(data, bx, bz, px + d[0], py, pz + d[1], Blk.LEAVES, false)
				_setv(data, bx, bz, px + d[0] * 2, py - 1, pz + d[1] * 2, Blk.LEAVES, false)
	place_favelas(data, bx, bz)
	place_casas(data, bx, bz)
	place_bridges(data, bx, bz)
	# edicoes do jogador (salvas por chunk, por indice)
	var e = edits.get(str(cx) + "," + str(cz))
	if e != null:
		for k in e:
			data[int(k)] = int(e[k])
	var cd := ChunkData.new()
	cd.cx = cx
	cd.cz = cz
	cd.data = data
	cd.bio = bio_arr
	cd.max_y = top_y(data)
	return cd


# ---------------------------------------------------------------- spawn na praia
static func find_spawn() -> Array:
	if island:
		return [0, island_h(0.0, 0.0), 0, 0.0]
	if not spawn_cache.is_empty() and spawn_seed == JsNoise.seed:
		return spawn_cache
	var v: Array = []
	var ang0: float = float(JsNoise.seed % 6283) / 1000.0
	var dxa: float = cos(ang0)
	var dza: float = sin(ang0)
	# arquipelago: parte do centro da ilha mais proxima da origem
	var c0: Vector2 = _nearest_isle() if ARCHIPELAGO else Vector2.ZERO
	for band in [6.0, 9.0, 14.0]:
		if not v.is_empty():
			break
		if ARCHIPELAGO:
			# espirala a partir do centro: anel a anel, o primeiro ponto valido e o mais perto do centro
			for r in range(0, 160):
				var nk: int = 1 if r == 0 else maxi(8, floori(TAU * r))
				for k in range(nk):
					var a: float = TAU * float(k) / float(nk)
					v = _spawn_at(jround_(c0.x + cos(a) * r), jround_(c0.y + sin(a) * r), band)
					if not v.is_empty():
						break
				if not v.is_empty():
					break
		else:
			for r in range(900):
				v = _spawn_at(jround_(dxa * r), jround_(dza * r), band)
				if not v.is_empty():
					break
	if v.is_empty():
		var fx: int = jround_(c0.x)
		var fz: int = jround_(c0.y)
		v = [fx, maxi(height_at(float(fx), float(fz)), SEA), fz, 0.0]
	spawn_cache = v
	spawn_seed = JsNoise.seed
	return v


## Ponto valido de spawn: terra a no maximo `band` da costa, com agua perto. Vazio = nao serve.
static func _spawn_at(x: int, z: int, band: float) -> Array:
	if coast_dist(x, z) > band:
		return []
	var h: int = height_at(x, z)
	if h < SEA + 1:
		return []
	var best = null
	for k in range(16):
		var aa: float = k * PI / 8.0
		var cxr: float = cos(aa)
		var czr: float = sin(aa)
		for dd in range(1, 15):
			if height_at(jround_(x + cxr * dd), jround_(z + czr * dd)) < SEA:
				if best == null or dd < best["d"]:
					best = {"d": dd, "dx": cxr, "dz": czr}
				break
	if best == null:
		return []
	return [x, h, z, atan2(-best["dx"], -best["dz"])]


static func jround_(v: float) -> int:
	return JsNoise.jround(v)
