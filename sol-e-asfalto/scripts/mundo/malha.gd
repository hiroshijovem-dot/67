class_name Malha
extends RefCounted
## Construtor de malhas: vai acumulando vertices e no fim vira um ArrayMesh.
## Todo o visual do jogo (predios, carros, gente, arvores) passa por aqui.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var ix := PackedInt32Array()

## Transformacao aplicada em tudo que for adicionado.
var xf := Transform3D.IDENTITY
## Valor de UV2 padrao: (brilho, balanco do vento) no shader solido.
var extra := Vector2.ZERO
## Valor de UV padrao (o shader de carro usa UV.x como tipo de material).
var parte := Vector2.ZERO


func vazio() -> bool:
	return ix.is_empty()


## Quad com vertices em ordem anti-horaria vistos de fora.
func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, cor: Color) -> void:
	var i := v.size()
	var pa := xf * a
	var pb := xf * b
	var pd := xf * d
	var pe := xf * e
	var nn := (pb - pa).cross(pe - pa)
	if nn.length_squared() < 1e-10:
		nn = (pd - pb).cross(pe - pb)
	nn = nn.normalized()
	v.append(pa); v.append(pb); v.append(pd); v.append(pe)
	for _k in 4:
		n.append(nn); c.append(cor); uv.append(parte); uv2.append(extra)
	ix.append(i); ix.append(i + 2); ix.append(i + 1)
	ix.append(i); ix.append(i + 3); ix.append(i + 2)


## Quad com UV proprio nos quatro cantos (fachadas e ruas).
func quad_uv(a: Vector3, b: Vector3, d: Vector3, e: Vector3, cor: Color,
		ua: Vector2, ub: Vector2, ud: Vector2, ue: Vector2, u2: Vector2) -> void:
	var i := v.size()
	quad(a, b, d, e, cor)
	uv[i] = ua; uv[i + 1] = ub; uv[i + 2] = ud; uv[i + 3] = ue
	for k in 4:
		uv2[i + k] = u2


func tri(a: Vector3, b: Vector3, d: Vector3, cor: Color) -> void:
	var i := v.size()
	var pa := xf * a
	var pb := xf * b
	var pd := xf * d
	var nn := (pb - pa).cross(pd - pa).normalized()
	v.append(pa); v.append(pb); v.append(pd)
	for _k in 3:
		n.append(nn); c.append(cor); uv.append(parte); uv2.append(extra)
	ix.append(i); ix.append(i + 2); ix.append(i + 1)


## Caixa centrada em x/z, com a base em y. Mascara: 1 lados, 2 topo, 4 fundo.
func caixa(p: Vector3, t: Vector3, cor: Color, faces := 3, cor_topo := Color(0, 0, 0, 0)) -> void:
	var x := t.x * 0.5
	var z := t.z * 0.5
	var y0 := p.y
	var y1 := p.y + t.y
	var a := Vector3(p.x - x, y0, p.z + z)
	var b := Vector3(p.x + x, y0, p.z + z)
	var d := Vector3(p.x + x, y0, p.z - z)
	var e := Vector3(p.x - x, y0, p.z - z)
	var a1 := Vector3(a.x, y1, a.z)
	var b1 := Vector3(b.x, y1, b.z)
	var d1 := Vector3(d.x, y1, d.z)
	var e1 := Vector3(e.x, y1, e.z)
	if faces & 1:
		quad(a, b, b1, a1, cor)
		quad(b, d, d1, b1, cor)
		quad(d, e, e1, d1, cor)
		quad(e, a, a1, e1, cor)
	if faces & 2:
		quad(a1, b1, d1, e1, cor_topo if cor_topo.a > 0.0 else cor)
	if faces & 4:
		quad(e, d, b, a, cor)


## Cilindro/cone entre dois raios, base em p, eixo Y.
func cilindro(p: Vector3, r0: float, r1: float, h: float, seg: int, cor: Color, tampa := true) -> void:
	var base := v.size()
	for i in seg + 1:
		var a := TAU * i / seg
		var d := Vector3(cos(a), 0, -sin(a))
		var nn := (xf.basis * Vector3(d.x, (r0 - r1) / maxf(h, 0.001), d.z)).normalized()
		v.append(xf * (p + d * r0)); v.append(xf * (p + d * r1 + Vector3(0, h, 0)))
		for _k in 2:
			n.append(nn); c.append(cor); uv.append(parte); uv2.append(extra)
	for i in seg:
		var q := base + i * 2
		ix.append(q); ix.append(q + 1); ix.append(q + 2)
		ix.append(q + 2); ix.append(q + 1); ix.append(q + 3)
	if tampa and r1 > 0.01:
		disco(p + Vector3(0, h, 0), r1, seg, cor)


func disco(p: Vector3, r: float, seg: int, cor: Color) -> void:
	var base := v.size()
	var up := (xf.basis * Vector3.UP).normalized()
	v.append(xf * p); n.append(up); c.append(cor); uv.append(parte); uv2.append(extra)
	for i in seg + 1:
		var a := TAU * i / seg
		v.append(xf * (p + Vector3(cos(a) * r, 0, -sin(a) * r)))
		n.append(up); c.append(cor); uv.append(parte); uv2.append(extra)
	for i in seg:
		ix.append(base); ix.append(base + i + 2); ix.append(base + i + 1)


## Disco virado para baixo (luminarias, tetos redondos).
func disco_baixo(p: Vector3, r: float, seg: int, cor: Color) -> void:
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		tri(p, p + Vector3(cos(a) * r, 0, sin(a) * r), p + Vector3(cos(b) * r, 0, sin(b) * r), cor)


## Elipsoide (copas de arvore, cabecas, frutas...). ruido deforma a superficie.
func bola(p: Vector3, r: Vector3, seg: int, an: int, cor: Color, ruido := 0.0, cor2 := Color(0, 0, 0, 0)) -> void:
	var base := v.size()
	for j in an + 1:
		var fi := PI * j / an
		for i in seg + 1:
			var a := TAU * i / seg
			var d := Vector3(sin(fi) * cos(a), cos(fi), -sin(fi) * sin(a))
			var k := 1.0
			if ruido > 0.0:
				k += ruido * (sin(d.x * 5.1 + p.x) * cos(d.z * 4.3 + p.z) + 0.6 * sin(d.y * 7.0 + d.x * 3.0))
			v.append(xf * (p + d * r * k))
			n.append((xf.basis * (d / r)).normalized())
			c.append(cor if cor2.a == 0.0 else cor2.lerp(cor, clampf(d.y * 0.6 + 0.5, 0, 1)))
			uv.append(parte); uv2.append(extra)
	for j in an:
		for i in seg:
			var q := base + j * (seg + 1) + i
			var w := q + seg + 1
			if j > 0:
				ix.append(q); ix.append(q + 1); ix.append(w)
			if j < an - 1:
				ix.append(q + 1); ix.append(w + 1); ix.append(w)


## Tubo reto entre dois pontos (postes, fios, guindastes).
func tubo(a: Vector3, b: Vector3, r: float, seg: int, cor: Color, r2 := -1.0) -> void:
	var d := b - a
	var h := d.length()
	if h < 0.0001:
		return
	var y := d / h
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var velho := xf
	xf = xf * Transform3D(Basis(x, y, z), a)
	cilindro(Vector3.ZERO, r, r if r2 < 0.0 else r2, h, seg, cor)
	xf = velho


## Superficie por aneis: aneis = Array de PackedVector3Array com o mesmo tamanho.
## fechado = o anel da a volta. Usado em carrocerias.
func aneis(lista: Array, cor: Color, fechado := true) -> void:
	for j in lista.size() - 1:
		var a: PackedVector3Array = lista[j]
		var b: PackedVector3Array = lista[j + 1]
		var q := a.size()
		for i in (q if fechado else q - 1):
			var k := (i + 1) % q
			quad(a[i], a[k], b[k], b[i], cor)


func leque(pts: PackedVector3Array, cor: Color) -> void:
	for i in range(1, pts.size() - 1):
		tri(pts[0], pts[i], pts[i + 1], cor)


## Suaviza normais entre faces com angulo menor que o limite (em graus).
func suavizar(ang := 45.0) -> void:
	var lim := cos(deg_to_rad(ang))
	var mapa := {}
	for i in v.size():
		var k := Vector3i((v[i] * 500.0).round())
		if mapa.has(k):
			mapa[k].append(i)
		else:
			mapa[k] = PackedInt32Array([i])
	var nova := n.duplicate()
	for k: Vector3i in mapa:
		var l: PackedInt32Array = mapa[k]
		if l.size() < 2:
			continue
		for i in l:
			var s := Vector3.ZERO
			for j in l:
				if n[i].dot(n[j]) >= lim:
					s += n[j]
			if s.length_squared() > 0.0001:
				nova[i] = s.normalized()
	n = nova


func junta(o: Malha, t := Transform3D.IDENTITY) -> void:
	var base := v.size()
	var tt := xf * t
	for i in o.v.size():
		v.append(tt * o.v[i])
		n.append((tt.basis * o.n[i]).normalized())
	c.append_array(o.c)
	uv.append_array(o.uv)
	uv2.append_array(o.uv2)
	for i in o.ix:
		ix.append(base + i)


func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = ix
	return a


func malha(mat: Material = null, em: ArrayMesh = null) -> ArrayMesh:
	var m := em if em else ArrayMesh.new()
	if ix.is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	if mat:
		m.surface_set_material(m.get_surface_count() - 1, mat)
	return m


## Triangulos soltos para colisao.
func faces() -> PackedVector3Array:
	var f := PackedVector3Array()
	f.resize(ix.size())
	for i in ix.size():
		f[i] = v[ix[i]]
	return f
