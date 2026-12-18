class_name Mesher
extends RefCounted
## Malha de um chunk: faces visiveis, oclusao ambiente, luz do ceu e das lanternas,
## lava que brilha e mar com tres biomas (cor, rugosidade e profundidade para o shader).

const AOB := [0.5, 0.66, 0.83, 1.0]
const FACE_N := [[-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0], [0, 0, -1], [0, 0, 1]]
const FACE_SLOT := [2, 2, 1, 0, 2, 2]
const FACE_SH := [0.86, 0.86, 0.6, 1.0, 0.76, 0.76]
## vertices de cada face: [x, y, z] (os dois ultimos valores do JS, de UV, nao sao usados)
const FACE_C := [
	[[0, 1, 0], [0, 0, 0], [0, 1, 1], [0, 0, 1]],
	[[1, 1, 1], [1, 0, 1], [1, 1, 0], [1, 0, 0]],
	[[1, 0, 1], [0, 0, 1], [1, 0, 0], [0, 0, 0]],
	[[0, 1, 1], [1, 1, 1], [0, 1, 0], [1, 1, 0]],
	[[1, 0, 0], [0, 0, 0], [1, 1, 0], [0, 1, 0]],
	[[0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]],
]
## mar: cor rasa, cor funda e rugosidade por bioma (tropical, temperado, frio)
static var SEA_SH: Array = [Color(0.52, 1.06, 1.0), Color(0.44, 0.82, 0.86), Color(0.66, 0.86, 0.9)]
static var SEA_DP: Array = [Color(0.16, 0.78, 0.92), Color(0.08, 0.4, 0.6), Color(0.32, 0.5, 0.62)]
const SEA_ROUGH := [0.8, 1.0, 1.4]
static var face_ao: Array = []


class Buf:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var idx := PackedInt32Array()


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


static func _blk(world, data: PackedByteArray, bx: int, bz: int, x: int, y: int, z: int) -> int:
	if x >= 0 and x < Gen.CS and z >= 0 and z < Gen.CS and y >= 0 and y < Gen.CH:
		return data[Gen.cidx(x, y, z)]
	return world.get_block(bx + x, y, bz + z)


## Monta as 4 superficies do chunk: opaco, vidro, agua e algas.
static func build(world, cd: ChunkData) -> Array:
	if face_ao.is_empty():
		face_ao = _build_ao()
	var bx: int = cd.cx * Gen.CS
	var bz: int = cd.cz * Gen.CS
	var data: PackedByteArray = cd.data
	var bio_arr: PackedByteArray = cd.bio
	var top: int = mini(Gen.CH - 1, cd.max_y + 1)
	var bo := Buf.new()
	var bt := Buf.new()
	var bw := Buf.new()
	var ba := Buf.new()
	var lamps: Array = []
	for li in range(data.size()):
		if data[li] == Blk.LAMP:
			lamps.append(Vector3i(li % Gen.CS, li / (Gen.CS * Gen.CS), (li % (Gen.CS * Gen.CS)) / Gen.CS))
	var col_top := PackedInt32Array()
	col_top.resize(Gen.CS * Gen.CS)
	var sea_type := PackedByteArray()
	sea_type.resize(Gen.CS * Gen.CS)
	for z in range(Gen.CS):
		for x in range(Gen.CS):
			var yy: int = top
			while yy > 0 and not Blk.is_opaque(data[Gen.cidx(x, yy, z)]):
				yy -= 1
			col_top[z * Gen.CS + x] = yy + 1
			sea_type[z * Gen.CS + x] = Gen.sea_bio_at(bx + x, bz + z)
	for y in range(0, top + 1):
		for z in range(Gen.CS):
			for x in range(Gen.CS):
				var id: int = data[Gen.cidx(x, y, z)]
				if id == 0:
					continue
				if id == Blk.ALGA:
					_algae(ba, bx, bz, x, y, z)
					continue
				var opaque: bool = Blk.is_opaque(id)
				var B: Buf = bo if opaque else (bw if id == Blk.WATER else bt)
				for fi in range(6):
					var nrm: Array = FACE_N[fi]
					var nid: int = _blk(world, data, bx, bz, x + nrm[0], y + nrm[1], z + nrm[2])
					if opaque:
						if Blk.is_opaque(nid):
							continue
					elif id == Blk.WATER:
						if nid != Blk.AIR:
							continue
					else:
						if nid == id or Blk.is_opaque(nid):
							continue
					_face(world, data, bx, bz, x, y, z, id, fi, B, col_top, lamps, bio_arr, sea_type)
	return [bo, bt, bw, ba]


static func _face(world, data: PackedByteArray, bx: int, bz: int, x: int, y: int, z: int, id: int, fi: int, B: Buf, col_top: PackedInt32Array, lamps: Array, bio_arr: PackedByteArray, sea_type: PackedByteArray) -> void:
	var fc: Array = FACE_C[fi]
	var nrm: Array = FACE_N[fi]
	var slot: int = FACE_SLOT[fi]
	var shade: float = FACE_SH[fi]
	var opaque: bool = Blk.is_opaque(id)
	var base: int = B.p.size()
	var sky: float = 1.0
	var glow: float = 0.0
	var lamp: float = 0.0
	if opaque and id != Blk.LAVA:
		var fy: int = y + nrm[1]
		var fx: int = clampi(x + nrm[0], 0, Gen.CS - 1)
		var fz: int = clampi(z + nrm[2], 0, Gen.CS - 1)
		var ct: int = col_top[fz * Gen.CS + fx]
		if fy < ct:
			sky = maxf(0.22, 1.0 - float(ct - fy) * 0.16)
		for L in lamps:
			var dl: float = Vector3(L.x - (x + nrm[0]), L.y - (y + nrm[1]), L.z - (z + nrm[2])).length()
			if dl < 3.5:
				lamp = maxf(lamp, 1.0 - dl / 3.5)
		if y <= 12:
			var ox: int = x + nrm[0]
			var oy: int = y + nrm[1]
			var oz: int = z + nrm[2]
			for dy in range(-2, 3):
				for dz in range(-2, 3):
					for dx in range(-2, 3):
						if _blk(world, data, bx, bz, ox + dx, oy + dy, oz + dz) == Blk.LAVA:
							glow = maxf(glow, 1.0 - sqrt(float(dx * dx + dy * dy + dz * dz)) / 3.2)
	var wdepth: int = 0
	var lower: bool = false
	if id == Blk.WATER:
		lower = _blk(world, data, bx, bz, x, y + 1, z) != Blk.WATER
		var yy: int = y - 1
		wdepth = 1
		while yy >= 0 and wdepth < 10 and _blk(world, data, bx, bz, x, yy, z) == Blk.WATER:
			wdepth += 1
			yy -= 1
	var sea: int = sea_type[z * Gen.CS + x]
	var aoA: Array = [0, 0, 0, 0]
	for k in range(4):
		var v: Array = fc[k]
		var yv: float = float(y + v[1]) - (0.12 if (lower and v[1] == 1) else 0.0)
		B.p.append(Vector3(float(bx + x + v[0]), yv, float(bz + z + v[2])))
		B.n.append(Vector3(nrm[0], nrm[1], nrm[2]))
		var offs: Array = face_ao[fi][k]
		var o0: Vector3i = offs[0]
		var o1: Vector3i = offs[1]
		var o2: Vector3i = offs[2]
		var ao: int = 3
		if opaque:
			var s1: int = 1 if Blk.is_opaque(_blk(world, data, bx, bz, x + o0.x, y + o0.y, z + o0.z)) else 0
			var s2: int = 1 if Blk.is_opaque(_blk(world, data, bx, bz, x + o1.x, y + o1.y, z + o1.z)) else 0
			var cn: int = 1 if Blk.is_opaque(_blk(world, data, bx, bz, x + o2.x, y + o2.y, z + o2.z)) else 0
			ao = 0 if (s1 == 1 and s2 == 1) else 3 - (s1 + s2 + cn)
		aoA[k] = ao
		if id == Blk.WATER:
			var foam: float = 0.0
			if fi == 3:
				var a1: int = 1 if Blk.is_opaque(_blk(world, data, bx, bz, x + o0.x, y, z + o0.z)) else 0
				var a2: int = 1 if Blk.is_opaque(_blk(world, data, bx, bz, x + o1.x, y, z + o1.z)) else 0
				var a3: int = 1 if Blk.is_opaque(_blk(world, data, bx, bz, x + o2.x, y, z + o2.z)) else 0
				foam = minf(1.0, float(a1 + a2 + a3) * 0.65)
			var dd: float = minf(1.0, float(wdepth) / 8.0)
			var sh2: float = 1.0 if fi == 3 else 0.82
			var colr: Color = (SEA_SH[sea] as Color).lerp(SEA_DP[sea] as Color, dd) * sh2
			B.c.append(Color(colr.r, colr.g, colr.b, dd))
			B.u.append(Vector2(foam, SEA_ROUGH[sea]))
		elif id == Blk.LAVA:
			B.c.append(Color(1.3, 1.2, 1.1, 1.0))
		elif id == Blk.LAMP:
			B.c.append(Color(1.25, 1.12, 0.8, 1.0))
		else:
			var c: float = shade * AOB[ao]
			var tint: Color = Blk.color_of(id, slot)
			if id == Blk.GRASS and slot == 0 and bio_arr[z * Gen.CS + x] == Gen.BIO_FOREST:
				tint = tint * Color(0.72, 0.94, 0.7, 1.0)
			B.c.append(Color(
				c * sky * tint.r + glow * 0.9 + lamp * 1.0,
				c * sky * tint.g + glow * 0.38 + lamp * 0.85,
				c * sky * tint.b + glow * 0.08 + lamp * 0.45, 1.0))
	# dois triangulos por face; a ordem invertida e a do lado frontal do Godot (horario)
	if aoA[0] + aoA[3] > aoA[1] + aoA[2]:
		B.idx.append_array([base, base + 3, base + 1, base, base + 2, base + 3])
	else:
		B.idx.append_array([base, base + 2, base + 1, base + 2, base + 3, base + 1])


## Alga: dois planos cruzados por bloco (sem balanco por enquanto).
static func _algae(B: Buf, bx: int, bz: int, x: int, y: int, z: int) -> void:
	var x0: float = float(bx + x)
	var z0: float = float(bz + z)
	var y0: float = float(y)
	var y1: float = float(y + 1)
	var col := Color(0.25, 0.6, 0.35, 1.0)
	var quads := [[x0, z0, x0 + 1.0, z0 + 1.0], [x0 + 1.0, z0, x0, z0 + 1.0]]
	for q in quads:
		var b: int = B.p.size()
		B.p.append(Vector3(q[0], y0, q[1]))
		B.p.append(Vector3(q[2], y0, q[3]))
		B.p.append(Vector3(q[2], y1, q[3]))
		B.p.append(Vector3(q[0], y1, q[1]))
		for k in range(4):
			B.n.append(Vector3.UP)
			B.c.append(col)
		B.idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
