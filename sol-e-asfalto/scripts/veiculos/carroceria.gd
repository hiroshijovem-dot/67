class_name Carroceria
extends RefCounted
## Carrocerias geradas por codigo. UV.x marca o material (ver shaders/carro.gdshader).

enum { TRIM, PINTURA, VIDRO, FAROL, LANTERNA, CROMADO, GIRO_V, GIRO_A, PINTURA2 }

## perfil: pontos (z, altura do capo/cintura). cab: base do para-brisa, frente do teto, fim do teto, base do vidro traseiro.
const MODELOS := {
	"pitanga": {"nome": "Pitanga 1.0", "l": 3.7, "w": 1.62, "ent": 2.35, "r": 0.3, "teto": 1.46, "perfil": [[-1.85, 0.6], [-1.7, 0.78], [-0.95, 0.9], [1.6, 0.93], [1.85, 0.86]], "cab": [-0.95, -0.25, 1.15, 1.72],
		"massa": 900.0, "forca": 6200.0, "vmax": 36.0, "grip": 1.75, "valor": 900},
	"vereda": {"nome": "Vereda SL", "l": 4.5, "w": 1.76, "ent": 2.65, "r": 0.32, "teto": 1.42, "perfil": [[-2.25, 0.62], [-2.05, 0.78], [-1.05, 0.88], [1.3, 0.93], [2.1, 0.92], [2.25, 0.78]], "cab": [-1.0, -0.25, 1.0, 1.65],
		"massa": 1150.0, "forca": 8800.0, "vmax": 42.0, "grip": 1.85, "valor": 1500},
	"carcara": {"nome": "Carcará GT", "l": 4.4, "w": 1.9, "ent": 2.6, "r": 0.34, "teto": 1.2, "perfil": [[-2.2, 0.48], [-1.9, 0.6], [-0.8, 0.78], [0.9, 0.84], [2.0, 0.88], [2.2, 0.74]], "cab": [-0.75, 0.15, 0.75, 1.75],
		"massa": 1150.0, "forca": 14500.0, "vmax": 58.0, "grip": 2.35, "valor": 6500, "aerofolio": true},
	"mandacaru": {"nome": "Mandacaru 4x4", "l": 4.9, "w": 1.9, "ent": 2.95, "r": 0.4, "teto": 1.76, "alto": 0.12, "perfil": [[-2.45, 0.8], [-2.25, 1.0], [-1.25, 1.1], [0.55, 1.13], [0.62, 0.72], [2.45, 0.72]], "cab": [-1.2, -0.55, 0.42, 0.55],
		"massa": 1500.0, "forca": 12500.0, "vmax": 40.0, "grip": 1.95, "valor": 2200, "cacamba": [0.62, 2.45, 1.13]},
	"jangada": {"nome": "Jangada Carga", "l": 4.8, "w": 1.86, "ent": 2.7, "r": 0.34, "teto": 2.12, "perfil": [[-2.4, 0.7], [-2.25, 1.0], [-1.75, 1.12], [2.35, 1.12], [2.4, 1.05]], "cab": [-1.8, -1.25, 2.2, 2.36], "fechada": true,
		"massa": 1500.0, "forca": 8800.0, "vmax": 34.0, "grip": 1.65, "valor": 1300},
	"viatura": {"nome": "Viatura", "l": 4.6, "w": 1.8, "ent": 2.7, "r": 0.33, "teto": 1.46, "perfil": [[-2.3, 0.64], [-2.1, 0.8], [-1.1, 0.9], [1.3, 0.95], [2.15, 0.94], [2.3, 0.8]], "cab": [-1.05, -0.3, 1.0, 1.65],
		"massa": 1300.0, "forca": 13500.0, "vmax": 50.0, "grip": 2.2, "valor": 0, "policia": true},
	"taxi": {"nome": "Táxi Caju", "l": 4.5, "w": 1.76, "ent": 2.65, "r": 0.32, "teto": 1.44, "perfil": [[-2.25, 0.62], [-2.05, 0.8], [-1.05, 0.9], [1.3, 0.94], [2.1, 0.93], [2.25, 0.78]], "cab": [-1.0, -0.25, 1.0, 1.65],
		"massa": 1150.0, "forca": 9400.0, "vmax": 42.0, "grip": 1.9, "valor": 1500, "taxi": true},
	"caminhao": {"nome": "Colosso Pesado", "l": 7.4, "w": 2.35, "ent": 4.5, "r": 0.5, "teto": 2.55, "alto": 0.12, "perfil": [[-3.7, 1.0], [-3.6, 1.35], [-3.4, 1.45], [-1.95, 1.45], [-1.9, 0.95], [3.7, 0.95]], "cab": [-3.45, -3.1, -2.1, -1.95],
		"massa": 4200.0, "forca": 30000.0, "vmax": 30.0, "grip": 1.6, "valor": 3000, "bau": [-1.75, 3.7, 0.95, 3.05]},
	"mutuca": {"nome": "Mutuca 150", "l": 2.0, "w": 0.6, "ent": 1.32, "r": 0.31, "massa": 230.0, "forca": 2350.0, "vmax": 44.0, "grip": 2.0, "valor": 700, "moto": true, "teto": 1.05},
}

static var _cache := {}
static var _rodas := {}


static func malha(tipo: String) -> ArrayMesh:
	if not _cache.has(tipo):
		_cache[tipo] = _moto() if MODELOS[tipo].get("moto", false) else _carro(MODELOS[tipo])
	return _cache[tipo]


static func roda(tipo: String) -> ArrayMesh:
	var d: Dictionary = MODELOS[tipo]
	var moto: bool = d.get("moto", false)
	var k := "%s_%s" % [d.r, moto]
	if not _rodas.has(k):
		_rodas[k] = _roda(d.r, 0.13 if moto else (0.34 if tipo == "caminhao" else 0.23), moto)
	return _rodas[k]


static func _p(m: Malha, parte: int) -> void:
	m.parte = Vector2(parte, 0)


static func _interp(perfil: Array, z: float) -> float:
	if z <= perfil[0][0]:
		return perfil[0][1]
	for i in perfil.size() - 1:
		var a: Array = perfil[i]
		var b: Array = perfil[i + 1]
		if z <= b[0]:
			var t: float = (z - a[0]) / maxf(b[0] - a[0], 0.001)
			return lerpf(a[1], b[1], t * t * (3.0 - 2.0 * t) if b[0] - a[0] > 0.3 else sqrt(t))
	return perfil[-1][1]


static func _carro(d: Dictionary) -> ArrayMesh:
	var m := Malha.new()
	var L: float = d.l
	var W: float = d.w * 0.5
	var r: float = d.r
	var alto: float = d.get("alto", 0.0)
	var yb := 0.21 + alto
	var R := r * 1.22
	var eixos: Array[float] = [-d.ent * 0.5, d.ent * 0.5]
	# estacoes ao longo do comprimento
	var zs: Array = []
	var q := 30
	for i in q + 1:
		var z := -L * 0.5 + L * i / q
		var perto := false
		for e in eixos:
			if absf(z - e) < R + 0.05:
				perto = true
		if not perto:
			zs.append([z, yb])
	for e in eixos:
		zs.append([e - R - 0.001, yb])
		zs.append([e + R + 0.001, yb])
		for k in 9:
			var a := PI * k / 8.0
			zs.append([e - cos(a) * R, r + sin(a) * R * 0.98])
	for p: Array in d.perfil:
		var ok := true
		for z: Array in zs:
			if absf(z[0] - p[0]) < 0.03:
				ok = false
		var perto := false
		for e in eixos:
			if absf(p[0] - e) < R + 0.05:
				perto = true
		if ok and not perto:
			zs.append([p[0], yb])
	zs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var an := []
	for z: Array in zs:
		var zz: float = z[0]
		var yt := _interp(d.perfil, zz)
		var ponta := clampf((absf(zz) - (L * 0.5 - 0.55)) / 0.55, 0.0, 1.0)
		var w := W * (1.0 - 0.16 * ponta * ponta)
		var y0: float = minf(z[1] + 0.08 * ponta, yt - 0.1)
		var ys := yt - minf(0.16, (yt - y0) * 0.4)
		var meio := lerpf(y0, ys, 0.5)
		var lado := [Vector3(w - 0.1, y0, zz), Vector3(w - 0.025, y0 + 0.03, zz), Vector3(w, meio, zz), Vector3(w - 0.025, ys, zz), Vector3(w - 0.1, yt - 0.02, zz), Vector3(w * 0.55, yt + 0.012, zz)]
		var pts := PackedVector3Array([Vector3(0, y0, zz)])
		for v: Vector3 in lado:
			pts.append(v)
		pts.append(Vector3(0, yt + 0.022, zz))
		for i in range(lado.size() - 1, -1, -1):
			pts.append(Vector3(-lado[i].x, lado[i].y, zz))
		an.append(pts)
	var np: int = an[0].size()
	for j in an.size() - 1:
		var a: PackedVector3Array = an[j]
		var b: PackedVector3Array = an[j + 1]
		for i in np:
			var k := (i + 1) % np
			var baixo := i <= 1 or i >= np - 2
			_p(m, TRIM if baixo else PINTURA)
			m.quad(a[i], a[k], b[k], b[i], Color(0.06, 0.06, 0.07))
	_p(m, PINTURA)
	var fr: PackedVector3Array = an[0].duplicate()
	fr.reverse()
	m.leque(fr, Color.WHITE)
	m.leque(an[-1], Color.WHITE)
	# cavidade das rodas
	_p(m, TRIM)
	for e in eixos:
		m.caixa(Vector3(0, r * 0.7, e), Vector3((W - 0.27) * 2.0, r * 1.5, R * 1.9), Color(0.03, 0.03, 0.035), 5)
	m.suavizar(38.0)
	_cabine(m, d, W)
	_detalhes(m, d, W, L, yb)
	var am := m.malha()
	am.custom_aabb = AABB(Vector3(-1.5, -0.3, -L * 0.5 - 0.5), Vector3(3, 4, L + 1))
	return am


static func _cabine(m: Malha, d: Dictionary, W: float) -> void:
	var c: Array = d.cab
	var yt: float = d.teto
	var ya := _interp(d.perfil, c[0]) - 0.02
	var yd := _interp(d.perfil, c[3]) - 0.02
	if d.has("cacamba"):
		yd = d.cacamba[2] - 0.02
	var wb := W - 0.085
	var wt := W - (0.27 if yt < 1.6 else 0.17)
	var P := func(z: float, y: float, w: float, s: float) -> Vector3: return Vector3(w * s, y, z)
	var A := [P.call(c[0], ya, wb * 0.96, -1.0), P.call(c[0], ya, wb * 0.96, 1.0)]
	var B := [P.call(c[1], yt - 0.05, wt, -1.0), P.call(c[1], yt - 0.05, wt, 1.0)]
	var C := [P.call(c[2], yt - 0.05, wt, -1.0), P.call(c[2], yt - 0.05, wt, 1.0)]
	var D := [P.call(c[3], yd, wb * 0.95, -1.0), P.call(c[3], yd, wb * 0.95, 1.0)]
	var i0 := m.v.size()
	_p(m, VIDRO)
	m.quad(A[1], A[0], B[0], B[1], Color.BLACK)
	m.quad(D[0], D[1], C[1], C[0], Color.BLACK)
	var fechada: bool = d.get("fechada", false)
	for s: int in [0, 1]:
		var fim: float = c[2]
		if fechada:
			# van: so a porta da frente tem vidro
			var zc := -0.35
			var e1: Vector3 = P.call(zc, yt - 0.05, wt, -1.0 if s == 0 else 1.0)
			var e0: Vector3 = P.call(zc, ya, wb, -1.0 if s == 0 else 1.0)
			_lado(m, A[s], e0, e1, B[s], s)
			_p(m, PINTURA)
			_lado(m, e0, D[s], C[s], e1, s)
			_p(m, VIDRO)
		else:
			_lado(m, A[s], D[s], C[s], B[s], s)
		fim += 0.0
	# teto abaulado
	_p(m, PINTURA)
	var nz := 5
	var nx := 6
	var gr := []
	for j in nz + 1:
		var li := PackedVector3Array()
		var z := lerpf(c[1] - 0.05, c[2] + 0.06, float(j) / nz)
		for i in nx + 1:
			var u := float(i) / nx * 2.0 - 1.0
			var vv := float(j) / nz * 2.0 - 1.0
			li.append(Vector3(u * (wt + 0.025), yt - 0.055 + 0.075 * (1.0 - u * u * u * u) * (1.0 - vv * vv * vv * vv * 0.8), z))
		gr.append(li)
	for j in nz:
		for i in nx:
			m.quad(gr[j + 1][i], gr[j + 1][i + 1], gr[j][i + 1], gr[j][i], Color.WHITE)
	# colunas
	for s: int in [0, 1]:
		m.tubo(A[s], B[s], 0.035, 6, Color.WHITE)
		m.tubo(D[s], C[s], 0.05, 6, Color.WHITE)
		m.tubo(B[s], C[s], 0.036, 6, Color.WHITE)
		if not fechada:
			_p(m, TRIM)
			var t := 0.47
			var pb := (A[s] as Vector3).lerp(D[s], t)
			var pt := (B[s] as Vector3).lerp(C[s], t)
			m.tubo(pb, pt, 0.032, 5, Color(0.05, 0.05, 0.06))
			_p(m, PINTURA)
	i0 += 0


static func _lado(m: Malha, a: Vector3, d: Vector3, c: Vector3, b: Vector3, s: int) -> void:
	if s == 1:
		m.quad(d, a, b, c, Color.BLACK)
	else:
		m.quad(a, d, c, b, Color.BLACK)


static func _detalhes(m: Malha, d: Dictionary, W: float, L: float, yb: float) -> void:
	var zf := -L * 0.5
	var zt := L * 0.5
	var yf: float = _interp(d.perfil, zf + 0.12)
	var yr: float = _interp(d.perfil, zt - 0.05)
	var w := W * 0.86
	# para-choques
	_p(m, TRIM)
	var pc := Color(0.09, 0.09, 0.1)
	m.caixa(Vector3(0, yb + 0.03, zf + 0.02), Vector3(w * 2.0, 0.17, 0.16), pc, 7)
	m.caixa(Vector3(0, yb + 0.05, zt - 0.02), Vector3(w * 2.0, 0.17, 0.16), pc, 7)
	# grade
	m.caixa(Vector3(0, yf - 0.24, zf + 0.0), Vector3(w * 0.95, 0.13, 0.05), Color(0.04, 0.04, 0.05), 7)
	_p(m, CROMADO)
	m.caixa(Vector3(0, yf - 0.185, zf - 0.02), Vector3(0.12, 0.05, 0.03), Color.WHITE, 7)
	# placas
	_p(m, TRIM)
	m.caixa(Vector3(0, yb + 0.07, zf - 0.07), Vector3(0.4, 0.12, 0.02), Color(0.9, 0.9, 0.86), 7)
	m.caixa(Vector3(0, yr - 0.32, zt + 0.0), Vector3(0.4, 0.12, 0.03), Color(0.9, 0.9, 0.86), 7)
	for s: float in [-1.0, 1.0]:
		_p(m, FAROL)
		m.bola(Vector3(s * (w - 0.17), yf - 0.17, zf + 0.035), Vector3(0.16, 0.075, 0.07), 10, 7, Color.WHITE)
		_p(m, LANTERNA)
		if d.has("cacamba") or d.has("bau"):
			m.caixa(Vector3(s * (w - 0.06), yr - 0.2, zt - 0.0), Vector3(0.13, 0.26, 0.05), Color.WHITE, 7)
		elif d.get("fechada", false):
			m.caixa(Vector3(s * (w - 0.03), 0.78, zt - 0.0), Vector3(0.14, 0.4, 0.06), Color.WHITE, 7)
		else:
			m.bola(Vector3(s * (w - 0.17), yr - 0.15, zt - 0.02), Vector3(0.19, 0.06, 0.05), 10, 6, Color.WHITE)
		# retrovisor
		var zr: float = d.cab[0] + 0.28
		var yy: float = _interp(d.perfil, zr) + 0.13
		_p(m, PINTURA)
		m.bola(Vector3(s * (W + 0.07), yy, zr), Vector3(0.09, 0.065, 0.055), 8, 6, Color.WHITE)
		# frisos das portas
		_p(m, TRIM)
		var ytopo: float = d.perfil[2][1] - 0.13
		for zp: float in ([d.cab[0] + 0.22, -0.35] if d.get("fechada", false) else [d.cab[0] + 0.3, lerpf(d.cab[0], d.cab[3], 0.47)]):
			m.caixa(Vector3(s * (W - 0.008), yb + 0.12, zp), Vector3(0.02, ytopo - yb - 0.12, 0.018), Color(0.03, 0.03, 0.03), 7)
		m.caixa(Vector3(s * (W + 0.0), yb + 0.03, 0), Vector3(0.04, 0.08, d.ent - d.r * 2.7), pc, 7)
		_p(m, CROMADO)
		m.caixa(Vector3(s * (W + 0.004), ytopo - 0.06, lerpf(d.cab[0], d.cab[3], 0.4)), Vector3(0.03, 0.03, 0.15), Color.WHITE, 7)
	_p(m, TRIM)
	m.tubo(Vector3(W * 0.5, yb + 0.02, zt - 0.2), Vector3(W * 0.5, yb + 0.02, zt + 0.08), 0.035, 7, Color(0.3, 0.3, 0.3))
	if d.get("aerofolio", false):
		_p(m, PINTURA)
		m.caixa(Vector3(0, 1.08, zt - 0.22), Vector3(W * 1.75, 0.035, 0.3), Color.WHITE, 7)
		_p(m, TRIM)
		for s: float in [-0.6, 0.6]:
			m.caixa(Vector3(s, 0.86, zt - 0.22), Vector3(0.05, 0.24, 0.16), pc, 7)
		_p(m, PINTURA2)
		for s: float in [-0.2, 0.2]:
			for k in 22:
				var z0 := zf + 0.22 + k * 0.062
				var y0 := _interp(d.perfil, z0) + 0.034
				var y1 := _interp(d.perfil, z0 + 0.062) + 0.034
				m.quad(Vector3(s - 0.09, y1, z0 + 0.062), Vector3(s + 0.09, y1, z0 + 0.062), Vector3(s + 0.09, y0, z0), Vector3(s - 0.09, y0, z0), Color.WHITE)
	if d.has("cacamba"):
		var cb: Array = d.cacamba
		_p(m, PINTURA)
		var h: float = cb[2] - 0.7
		for s: float in [-1.0, 1.0]:
			m.caixa(Vector3(s * (W - 0.07), 0.68, (cb[0] + cb[1]) * 0.5), Vector3(0.1, h, cb[1] - cb[0]), Color.WHITE, 7)
		m.caixa(Vector3(0, 0.68, cb[1] - 0.05), Vector3(W * 2 - 0.12, h, 0.09), Color.WHITE, 7)
		_p(m, TRIM)
		m.caixa(Vector3(0, 0.74, (cb[0] + cb[1]) * 0.5), Vector3(W * 2 - 0.2, 0.02, cb[1] - cb[0]), Color(0.08, 0.08, 0.09), 2)
		_p(m, CROMADO)
		m.tubo(Vector3(-W + 0.12, 1.1, cb[0] + 0.12), Vector3(-W + 0.2, 1.78, cb[0] + 0.12), 0.035, 6, Color.WHITE)
		m.tubo(Vector3(W - 0.12, 1.1, cb[0] + 0.12), Vector3(W - 0.2, 1.78, cb[0] + 0.12), 0.035, 6, Color.WHITE)
		m.tubo(Vector3(-W + 0.2, 1.78, cb[0] + 0.12), Vector3(W - 0.2, 1.78, cb[0] + 0.12), 0.035, 6, Color.WHITE)
	if d.has("bau"):
		var b: Array = d.bau
		_p(m, PINTURA2)
		m.caixa(Vector3(0, b[2], (b[0] + b[1]) * 0.5), Vector3(W * 2 + 0.06, b[3] - b[2], b[1] - b[0]), Color.WHITE, 7)
		_p(m, PINTURA)
		m.caixa(Vector3(0, b[2] + 0.5, (b[0] + b[1]) * 0.5), Vector3(W * 2 + 0.09, 0.35, b[1] - b[0] + 0.02), Color.WHITE, 7)
	if d.get("policia", false):
		_p(m, PINTURA2)
		for s: float in [-1.0, 1.0]:
			m.caixa(Vector3(s * (W + 0.002), 0.5, 0.25), Vector3(0.012, 0.2, 2.3), Color.WHITE, 7)
		_p(m, TRIM)
		m.caixa(Vector3(0, d.teto + 0.02, 0.3), Vector3(1.1, 0.05, 0.26), pc, 7)
		_p(m, GIRO_V)
		m.caixa(Vector3(-0.3, d.teto + 0.07, 0.3), Vector3(0.46, 0.11, 0.22), Color.WHITE, 7)
		_p(m, GIRO_A)
		m.caixa(Vector3(0.3, d.teto + 0.07, 0.3), Vector3(0.46, 0.11, 0.22), Color.WHITE, 7)
	if d.get("taxi", false):
		_p(m, FAROL)
		m.caixa(Vector3(0, d.teto + 0.03, 0.3), Vector3(0.5, 0.16, 0.18), Color.WHITE, 7)
		_p(m, PINTURA2)
		for s: float in [-1.0, 1.0]:
			for k in 12:
				m.caixa(Vector3(s * (W + 0.002), 0.62 + (k % 2) * 0.07, -0.85 + k * 0.17), Vector3(0.012, 0.07, 0.17), Color.WHITE, 7)


static func _roda(r: float, larg: float, moto: bool) -> ArrayMesh:
	var m := Malha.new()
	m.xf = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	_p(m, TRIM)
	var h := larg * 0.5
	var bo := Color(0.045, 0.045, 0.05)
	var ri := r * (0.74 if moto else 0.64)
	m.cilindro(Vector3(0, -h, 0), r * 0.92, r, larg * 0.22, 18, bo, false)
	m.cilindro(Vector3(0, -h * 0.56, 0), r, r, larg * 0.56, 18, bo, false)
	m.cilindro(Vector3(0, h * 0.56, 0), r, r * 0.92, larg * 0.22, 18, bo, false)
	for s: float in [-1.0, 1.0]:
		for i in 18:
			var a := TAU * i / 18.0
			var b := TAU * (i + 1) / 18.0
			var pa := Vector3(cos(a), 0, -sin(a))
			var pb := Vector3(cos(b), 0, -sin(b))
			var y := Vector3(0, s * h, 0)
			if s > 0:
				m.quad(pa * r * 0.92 + y, pb * r * 0.92 + y, pb * ri + y, pa * ri + y, bo)
			else:
				m.quad(pb * r * 0.92 + y, pa * r * 0.92 + y, pa * ri + y, pb * ri + y, bo)
	if moto:
		for i in 8:
			var a := TAU * i / 8.0
			m.tubo(Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * ri, 0.012, 4, Color(0.6, 0.6, 0.6))
	else:
		m.cilindro(Vector3(0, -h * 0.6, 0), ri, ri, larg * 0.6, 14, Color(0.05, 0.05, 0.06))
		m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
		m.disco(Vector3(0, h * 0.6, 0), ri, 14, Color(0.05, 0.05, 0.06))
		m.xf = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	_p(m, CROMADO)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			var a := TAU * i / 5.0
			var v := m.xf
			m.xf = v * Transform3D(Basis(Vector3.UP, a), Vector3(0, s * h * 0.72, 0))
			if not moto:
				m.caixa(Vector3(ri * 0.5, -0.012, 0), Vector3(ri, 0.024, ri * 0.3), Color.WHITE, 7)
			m.xf = v
		m.cilindro(Vector3(0, s * h * 0.72 - 0.02, 0), r * 0.17, r * 0.17, 0.05, 9, Color.WHITE)
	return m.malha()


static func _moto() -> ArrayMesh:
	var m := Malha.new()
	var ch := Color(0.12, 0.12, 0.13)
	_p(m, TRIM)
	# quadro e motor
	m.tubo(Vector3(0, 0.78, -0.36), Vector3(0, 0.36, -0.12), 0.03, 6, ch)
	m.tubo(Vector3(0, 0.74, -0.3), Vector3(0, 0.66, 0.5), 0.032, 6, ch)
	m.tubo(Vector3(0, 0.36, -0.12), Vector3(0, 0.34, 0.22), 0.03, 6, ch)
	m.caixa(Vector3(0, 0.3, 0.02), Vector3(0.24, 0.27, 0.32), Color(0.32, 0.32, 0.34), 7)
	for k in 4:
		m.caixa(Vector3(0, 0.5 + k * 0.035, -0.06), Vector3(0.26, 0.012, 0.2), Color(0.45, 0.45, 0.46), 7)
	for s: float in [-1.0, 1.0]:
		m.tubo(Vector3(s * 0.09, 0.34, 0.22), Vector3(s * 0.09, 0.31, 0.66), 0.022, 5, ch)
		m.tubo(Vector3(s * 0.1, 0.64, 0.42), Vector3(s * 0.1, 0.36, 0.62), 0.02, 6, Color(0.9, 0.75, 0.15))
	# banco
	m.bola(Vector3(0, 0.79, 0.28), Vector3(0.14, 0.07, 0.4), 10, 6, Color(0.07, 0.06, 0.06))
	# garfo e guidao
	_p(m, CROMADO)
	for s: float in [-1.0, 1.0]:
		m.tubo(Vector3(s * 0.095, 0.31, -0.66), Vector3(s * 0.085, 0.9, -0.4), 0.022, 6, Color.WHITE)
		m.tubo(Vector3(s * 0.06, 0.92, -0.39), Vector3(s * 0.33, 1.0, -0.26), 0.014, 5, Color.WHITE)
		m.tubo(Vector3(s * 0.2, 0.97, -0.34), Vector3(s * 0.27, 1.14, -0.36), 0.008, 4, Color.WHITE)
		m.bola(Vector3(s * 0.28, 1.17, -0.36), Vector3(0.055, 0.035, 0.015), 7, 5, Color.WHITE)
	m.tubo(Vector3(0.14, 0.34, -0.1), Vector3(0.15, 0.3, 0.3), 0.024, 6, Color.WHITE)
	m.tubo(Vector3(0.15, 0.3, 0.3), Vector3(0.16, 0.4, 0.78), 0.042, 8, Color.WHITE)
	_p(m, TRIM)
	for s: float in [-1.0, 1.0]:
		m.tubo(Vector3(s * 0.25, 0.975, -0.3), Vector3(s * 0.35, 1.005, -0.25), 0.02, 6, Color(0.05, 0.05, 0.05))
		m.tubo(Vector3(s * 0.08, 0.32, 0.12), Vector3(s * 0.23, 0.32, 0.12), 0.014, 5, ch)
	# tanque, rabeta, para-lamas
	_p(m, PINTURA)
	m.bola(Vector3(0, 0.84, -0.16), Vector3(0.15, 0.12, 0.27), 12, 8, Color.WHITE)
	m.bola(Vector3(0, 0.76, 0.62), Vector3(0.11, 0.07, 0.24), 10, 6, Color.WHITE)
	for s: float in [-1.0, 1.0]:
		m.bola(Vector3(s * 0.1, 0.62, 0.22), Vector3(0.035, 0.1, 0.18), 8, 6, Color.WHITE)
	for e: float in [-0.66, 0.66]:
		for k in 5:
			var a0 := deg_to_rad(35.0 + k * 24.0)
			var a1 := deg_to_rad(35.0 + (k + 1) * 24.0)
			var rr := 0.355
			var pa := Vector3(0, 0.31 + sin(a0) * rr, e - cos(a0) * rr)
			var pb := Vector3(0, 0.31 + sin(a1) * rr, e - cos(a1) * rr)
			var x := Vector3(0.08, 0, 0)
			m.quad(pa - x, pa + x, pb + x, pb - x, Color.WHITE)
			m.quad(pb - x, pb + x, pa + x, pa - x, Color.WHITE)
	_p(m, FAROL)
	m.bola(Vector3(0, 0.85, -0.52), Vector3(0.095, 0.095, 0.07), 10, 7, Color.WHITE)
	_p(m, LANTERNA)
	m.bola(Vector3(0, 0.78, 0.85), Vector3(0.07, 0.035, 0.03), 8, 5, Color.WHITE)
	# bau de entrega
	_p(m, PINTURA2)
	m.caixa(Vector3(0, 0.86, 0.66), Vector3(0.44, 0.4, 0.42), Color.WHITE, 7)
	_p(m, TRIM)
	m.caixa(Vector3(0, 1.14, 0.66), Vector3(0.45, 0.02, 0.43), Color(0.1, 0.1, 0.1), 7)
	m.suavizar(40.0)
	return m.malha()
