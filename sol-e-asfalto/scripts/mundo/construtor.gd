class_name Construtor
extends Node3D
## Ergue a cidade inteira a partir da planta (Cidade): chao, predios, casas, morro,
## praia, porto e objetos de rua. Tudo deterministico: mesma semente, mesma cidade.

signal progresso(fracao: float, texto: String)

const TIJOLO := Color(0.66, 0.34, 0.22)
const CONCRETO := Color(0.62, 0.6, 0.56)
const CORES_CASA: Array[Color] = [
	Color(0.93, 0.76, 0.42), Color(0.86, 0.45, 0.35), Color(0.45, 0.7, 0.68), Color(0.92, 0.87, 0.76),
	Color(0.55, 0.68, 0.46), Color(0.9, 0.62, 0.55), Color(0.4, 0.55, 0.72), Color(0.95, 0.68, 0.3),
]
const CORES_MORRO: Array[Color] = [
	Color(0.95, 0.55, 0.2), Color(0.15, 0.62, 0.62), Color(0.93, 0.33, 0.36), Color(0.98, 0.8, 0.25),
	Color(0.35, 0.45, 0.75), Color(0.55, 0.72, 0.3), Color(0.88, 0.5, 0.65), Color(0.9, 0.88, 0.8),
]
const CORES_TORRE: Array[Color] = [
	Color(0.72, 0.68, 0.6), Color(0.55, 0.62, 0.66), Color(0.8, 0.72, 0.58), Color(0.5, 0.42, 0.36),
	Color(0.82, 0.8, 0.76), Color(0.62, 0.45, 0.36), Color(0.35, 0.55, 0.6),
]
const CORES_ORLA: Array[Color] = [
	Color(0.95, 0.92, 0.86), Color(0.96, 0.82, 0.7), Color(0.75, 0.88, 0.86), Color(0.97, 0.88, 0.6), Color(0.93, 0.7, 0.66),
]
## Tamanho de uma janela x andar, em metros, por estilo de fachada.
const BAIA: Array[Vector2] = [
	Vector2(3.1, 3.1), Vector2(3.6, 3.5), Vector2(1.7, 3.5), Vector2(3.8, 3.1),
	Vector2(6.5, 7.0), Vector2(2.9, 2.8), Vector2(4.6, 4.2), Vector2(4.0, 3.2), Vector2(2.5, 2.6),
]

var cidade: Cidade
var rng := RandomNumberGenerator.new()
var mat_solido: ShaderMaterial
var mat_fachada: ShaderMaterial
var mat_chao: ShaderMaterial
var mat_agua: ShaderMaterial
var mat_clarao: ShaderMaterial

var chao := Malha.new()
var chao_col := PackedVector3Array()
var fach: Malha            # malha de fachadas do quarteirao atual
var sol: Malha             # malha solida do quarteirao atual
var corpo: StaticBody3D
var pegadas: Array = []    # poligonos para desenhar o mapa
var locais := {}           # pontos importantes: nome -> Vector3
var frentes := {}          # direcao da rua em cada local
var instancias := {}       # tipo -> Array[{t, cor}]
var quebraveis := {}       # celula -> lista de objetos que carro derruba
var moldes := {}           # tipo -> ArrayMesh
var vagas: Array = []      # vagas de estacionamento {pos, yaw}
var forma_tronco := CylinderShape3D.new()
var rampas: Array = []
var lojas: Array[Dictionary] = []
var predios: Array[Dictionary] = []   # todo predio em que da para entrar: ver _predio e interior.gd
var corpo_chao: StaticBody3D
var corpos_volume: Array = []         # volumes de cima do predio atual: {p, tam, pe, corpo}, com andares que abrem
var separa := false
var _tu: Array[float] = []       # grade do terreno (u, v) e alturas, para casar o mar com a praia
var _tv: Array[float] = []
var _tg: Array = []

## Quarteiroes que ganham loja de verdade (da para entrar). (i, j): [tipo, nome]
const LOJAS := {
	Vector2i(3, 1): ["farmacia", "DROGARIA ALÍVIO"], Vector2i(5, 1): ["eletronicos", "ELETRO JACARÉ"],
	Vector2i(3, 2): ["roupas", "BRECHÓ MARÉ"], Vector2i(5, 2): ["joias", "JOIAS AURORA"],
	Vector2i(2, 3): ["mercado", "MERCADINHO BOA HORA"], Vector2i(5, 3): ["loterica", "LOTÉRICA TREVO"],
	Vector2i(4, 4): ["armas", "FERRAGENS DO NONATO"], Vector2i(0, 4): ["padaria", "PADARIA PÃO QUENTE"],
	Vector2i(6, 4): ["mercado", "EMPÓRIO GOIABA"], Vector2i(1, 5): ["conveniencia", "CORUJA 24 HORAS"],
	Vector2i(5, 5): ["roupas", "SAL & SURF"], Vector2i(8, 4): ["penhor", "PENHOR DO BIGODE"],
	Vector2i(0, 0): ["mercado", "VENDINHA DO MORRO"],
}


func _mat(caminho: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(caminho)
	return m


func construir(cid: Cidade) -> void:
	cidade = cid
	rng.seed = 6767
	mat_solido = _mat("res://shaders/solido.gdshader")
	mat_fachada = _mat("res://shaders/fachada.gdshader")
	mat_chao = _mat("res://shaders/chao.gdshader")
	mat_agua = _mat("res://shaders/agua.gdshader")
	mat_clarao = _mat("res://shaders/clarao.gdshader")
	forma_tronco.radius = 0.24
	forma_tronco.height = 5.0
	_novo_corpo()
	progresso.emit(0.04, "Asfaltando as ruas")
	await get_tree().process_frame
	_ruas()
	_bordas()
	for q in cidade.quarteiroes:
		_piso_quarteirao(q)
	progresso.emit(0.12, "Espalhando areia na praia")
	await get_tree().process_frame
	_terreno()
	_mar()
	var total := cidade.quarteiroes.size()
	for i in total:
		var q: Dictionary = cidade.quarteiroes[i]
		rng.seed = 6767 + i * 131
		fach = Malha.new()
		sol = Malha.new()
		match q.tipo:
			"M": _q_morro(q)
			"R": _q_casas(q)
			"C": _q_centro(q)
			"O": _q_orla(q)
			"P": _q_porto(q)
			"I": _q_vila(q)
			"K": _q_parque(q)
			"F": _q_campo(q)
			"X": _q_obra(q)
			"B": _q_largo(q)
		_fechar_malha("q%d" % i)
		if i % 4 == 0:
			progresso.emit(0.18 + 0.6 * i / total, "Levantando " + Cidade.NOMES[q.tipo])
			await get_tree().process_frame
	rng.seed = 4242
	fach = Malha.new()
	sol = Malha.new()
	_farol()
	_cais()
	_mirante()
	_praia()
	_fechar_malha("marcos")
	progresso.emit(0.82, "Plantando coqueiros")
	await get_tree().process_frame
	_mobiliario()
	_semaforos()
	_fios()
	_finalizar_chao()
	progresso.emit(0.9, "Acendendo os postes")
	await get_tree().process_frame
	_multimalhas()
	_novo_corpo()
	corpo.free()
	corpo = null


func _fechar_malha(nome: String) -> void:
	if fach.vazio() and sol.vazio():
		return
	var am := ArrayMesh.new()
	fach.malha(mat_fachada, am)
	sol.malha(mat_solido, am)
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = am
	add_child(mi)
	_novo_corpo()


## Cada quarteirao tem seu corpo solido, posto no mundo so depois de pronto:
## juntar milhares de formas num corpo ja ativo obriga a fisica a refazer tudo a cada uma.
func _novo_corpo() -> void:
	if corpo and corpo.get_parent() == null:
		if corpo.get_child_count() > 0:
			add_child(corpo)
		else:
			corpo.free()
	corpo = StaticBody3D.new()
	corpo.name = "corpo"
	corpo.collision_layer = 1
	corpo.collision_mask = 0


# ------------------------------------------------------------------ chao

func _v(p: Vector2, dy := 0.0) -> Vector3:
	return Cidade.p3(p, dy)


func _chao_quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, tipo: float, cor := Color.BLACK,
		ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO, ue := Vector2.ZERO, comp := 0.0, colide := true) -> void:
	chao.quad_uv(a, b, d, e, cor, ua, ub, ud, ue, Vector2(tipo, comp))
	if colide:
		chao_col.append_array([a, d, b, a, e, d])


func _ruas() -> void:
	for e in cidade.arestas:
		var a: Vector2 = cidade.nos[e.a]
		var b: Vector2 = cidade.nos[e.b]
		var d := (b - a).normalized()
		var lado := Vector2(-d.y, d.x)
		var p0 := a + d * cidade.recuo(e, e.a)
		var p1 := b - d * cidade.recuo(e, e.b)
		var comp := p0.distance_to(p1)
		var m: float = e.larg * 0.5
		var qt := maxi(1, roundi(comp / 8.0))
		var cor := Color(1, 0, 0) if e.larg > 14.0 else Color(0, 0, 0)
		for i in qt:
			var y0 := comp * i / qt
			var y1 := comp * (i + 1) / qt
			for s: float in [-1.0, 0.0]:
				var x0: float = m * s
				var x1: float = m * (s + 1.0)
				_chao_quad(_v(p0 + d * y0 + lado * x1), _v(p0 + d * y1 + lado * x1), _v(p0 + d * y1 + lado * x0), _v(p0 + d * y0 + lado * x0),
					8.0, cor, Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1), Vector2(x0, y0), comp)
	for k in cidade.nos.size():
		var h := cidade.largura_no(k) * 0.5
		var o: Vector2 = cidade.nos[k]
		_chao_quad(_v(o + Vector2(-h.x, h.y)), _v(o + h), _v(o + Vector2(h.x, -h.y)), _v(o - h), 7.0)


func _faixa_calcada(a: Vector2, b: Vector2, fora: Vector2, tipo: float) -> void:
	# tira reta de calcada; a->b anda com a rua do lado oposto a "fora"
	var comp := a.distance_to(b)
	var qt := maxi(1, roundi(comp / 8.0))
	var g := fora.length()
	var up := Cidade.MEIO_FIO
	for i in qt:
		var p := a.lerp(b, float(i) / qt)
		var q := a.lerp(b, float(i + 1) / qt)
		var y0 := comp * i / qt
		var y1 := comp * (i + 1) / qt
		_chao_quad(_v(p + fora, up), _v(q + fora, up), _v(q, up), _v(p, up), tipo, Color.BLACK,
			Vector2(g, y0), Vector2(g, y1), Vector2(0, y1), Vector2(0, y0))
		_meio_fio(q, p, -fora.normalized())


func _meio_fio(p: Vector2, q: Vector2, rua: Vector2) -> void:
	var up := Cidade.MEIO_FIO
	var a := _v(p, -0.25)
	var b := _v(q, -0.25)
	var cor := Color.BLACK
	chao.quad_uv(a, b, _v(q, up), _v(p, up), cor, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(5, 0))
	# colisao em rampinha para ninguem travar no meio-fio
	var ra := _v(p + rua * 0.4, -0.02)
	var rb := _v(q + rua * 0.4, -0.02)
	var ta := _v(p, up)
	var tb := _v(q, up)
	chao_col.append_array([ra, tb, rb, ra, ta, tb])


func _bordas() -> void:
	var l := Cidade.limite()
	var x0: float = Cidade.XL[0] - Cidade.XW[0] * 0.5
	var x1: float = Cidade.XL[-1] + Cidade.XW[-1] * 0.5
	var z0: float = Cidade.ZL[0] - Cidade.ZW[0] * 0.5
	var z1: float = Cidade.ZL[-1] + Cidade.ZW[-1] * 0.5
	_faixa_calcada(Vector2(x1, z0), Vector2(x0, z0), Vector2(0, -4), 0.0)
	_faixa_calcada(Vector2(x0, z1), Vector2(x1, z1), Vector2(0, 9), 1.0)
	_faixa_calcada(Vector2(x0, z0), Vector2(x0, z1), Vector2(-4, 0), 0.0)
	_faixa_calcada(Vector2(x1, z1), Vector2(x1, z0), Vector2(4, 0), 0.0)
	for c: Array in [[l.position, Vector2(x0, z0)], [Vector2(x1, l.position.y), Vector2(l.end.x, z0)],
			[Vector2(l.position.x, z1), Vector2(x0, l.end.y)], [Vector2(x1, z1), l.end]]:
		var a: Vector2 = c[0]
		var b: Vector2 = c[1]
		var u := Cidade.MEIO_FIO
		_chao_quad(_v(Vector2(a.x, b.y), u), _v(b, u), _v(Vector2(b.x, a.y), u), _v(a, u), 0.0)


func _tipo_chao(q: Dictionary, p: Vector2) -> float:
	var r: Rect2 = q.r
	var c := r.get_center()
	match q.tipo:
		"R": return 2.0
		"M": return 4.0 if absf(sin(p.x * 0.31) + cos(p.y * 0.23)) < 1.1 else 5.0
		"K":
			var d := p - c
			return 0.0 if absf(d.x) < 4.5 or absf(d.y) < 4.5 or absf(d.length() - 24.0) < 5.0 else 2.0
		"F": return 4.0 if absf(p.x - c.x) < 32.0 and absf(p.y - c.y) < 24.0 else 2.0
		"X": return 4.0
		"B": return 0.0
	return 5.0


func _piso_quarteirao(q: Dictionary) -> void:
	var r: Rect2 = q.r
	var i := r.grow(-Cidade.CALCADA)
	var up := Cidade.MEIO_FIO
	var raio := 5.0
	var nx := maxi(2, roundi(i.size.x / 8.0))
	var nz := maxi(2, roundi(i.size.y / 8.0))
	# contorno externo (com cantos redondos) e interno, ponto a ponto, no sentido horario do mapa
	var fora := PackedVector2Array()
	var dentro := PackedVector2Array()
	var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var ci := [i.position, Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y)]
	var dd := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	for k in 4:
		var d: Vector2 = dd[k]
		var ant: Vector2 = dd[(k + 3) % 4]
		var canto: Vector2 = cs[k]
		var ctr: Vector2 = canto + d * raio - ant * raio
		var leque := PackedVector3Array([_v(canto)])
		for s in 6:
			var a := (PI * 0.5) * s / 5.0
			var p := ctr - d * cos(a) * raio + ant * sin(a) * raio
			fora.append(p)
			dentro.append(ci[k])
			leque.append(_v(p))
		for s in range(1, leque.size() - 1):
			var t0 := leque[0]
			chao.extra = Vector2(7, 0)
			chao.tri(t0, leque[s], leque[s + 1], Color.BLACK)
			chao_col.append_array([t0, leque[s], leque[s + 1]])
		var cn: Vector2 = ci[(k + 1) % 4]
		var fn: Vector2 = cs[(k + 1) % 4]
		var ns := nx if k % 2 == 0 else nz
		for s in range(1, ns):
			var pi: Vector2 = (ci[k] as Vector2).lerp(cn, float(s) / ns)
			var t := clampf((pi - canto).dot(d), raio, canto.distance_to(fn) - raio)
			fora.append(canto + d * t)
			dentro.append(pi)
	var m := fora.size()
	for s in m:
		var t := (s + 1) % m
		if dentro[s].is_equal_approx(dentro[t]):
			var a := _v(dentro[s], up)
			var b := _v(fora[s], up)
			var c := _v(fora[t], up)
			chao.extra = Vector2(0, 0)
			chao.tri(a, c, b, Color.BLACK)
			chao_col.append_array([a, b, c])
		else:
			_chao_quad(_v(fora[t], up), _v(fora[s], up), _v(dentro[s], up), _v(dentro[t], up), 0.0)
		if fora[s].distance_to(fora[t]) > 0.01:
			var dir := (fora[t] - fora[s]).normalized()
			_meio_fio(fora[t], fora[s], Vector2(dir.y, -dir.x))
	var cel := Vector2(i.size.x / nx, i.size.y / nz)
	for a in nx:
		for b in nz:
			var p := i.position + Vector2(cel.x * a, cel.y * b)
			_chao_quad(_v(p + Vector2(0, cel.y), up), _v(p + cel, up), _v(p + Vector2(cel.x, 0), up), _v(p, up), _tipo_chao(q, p + cel * 0.5))


func _terreno() -> void:
	var l := Cidade.limite()
	var us: Array[float] = []
	var vs: Array[float] = []
	for k in range(17, 0, -1): us.append(l.position.x - k * 10.0)
	us.append(l.position.x + 0.8)
	for k in range(1, 72): us.append(lerpf(l.position.x, l.end.x, k / 72.0))
	us.append(l.end.x - 0.8)
	for k: float in [10.0, 22.0, 33.9, 34.3, 45.0, 62.0, 90.0, 130.0, 170.0]: us.append(l.end.x + k)
	for k in range(17, 0, -1): vs.append(l.position.y - k * 9.5)
	vs.append(l.position.y + 0.8)
	for k in range(1, 48): vs.append(lerpf(l.position.y, l.end.y, k / 48.0))
	vs.append(l.end.y - 0.8)
	for k: float in [6.0, 14.0, 24.0, 34.0, 44.0, 54.0, 66.0, 80.0, 100.0, 130.0, 165.0]: vs.append(l.end.y + k)
	var gr := []
	_tu = us
	_tv = vs
	_tg = gr
	for vv in vs:
		var li := PackedVector3Array()
		for uu in us:
			var p := Vector2(uu, vv)
			var w := Cidade.warp(p)
			li.append(Vector3(w.x, Cidade.terreno(p), w.y))
		gr.append(li)
	var m := Malha.new()
	var dentro := l.grow(-1.0)
	for j in vs.size() - 1:
		for i in us.size() - 1:
			var c := Vector2((us[i] + us[i + 1]) * 0.5, (vs[j] + vs[j + 1]) * 0.5)
			if dentro.has_point(c) and dentro.has_point(Vector2(us[i], vs[j])) and dentro.has_point(Vector2(us[i + 1], vs[j + 1])):
				continue
			var a: Vector3 = gr[j + 1][i]
			var b: Vector3 = gr[j + 1][i + 1]
			var d: Vector3 = gr[j][i + 1]
			var e: Vector3 = gr[j][i]
			var nn := (b - a).cross(e - a).normalized()
			var t := 2.0
			if c.y > l.end.y: t = 3.0
			elif c.x > l.end.x and c.y > l.position.y: t = 5.0
			elif nn.y < 0.82 or a.y < 0.0: t = 6.0
			m.extra = Vector2(t, 0)
			m.quad(a, b, d, e, Color.BLACK)
			chao_col.append_array([a, d, b, a, e, d])
	m.suavizar(35.0)
	var mi := MeshInstance3D.new()
	mi.name = "terreno"
	mi.mesh = m.malha(mat_chao)
	add_child(mi)


## Altura da malha do terreno (a que aparece na tela), fora da cidade. Recebe uv.
func altura_malha(p: Vector2) -> float:
	if p.x <= _tu[0] or p.y <= _tv[0] or p.x >= _tu[-1] or p.y >= _tv[-1]:
		return -10.0
	var i := maxi(0, _tu.bsearch(p.x) - 1)
	var j := maxi(0, _tv.bsearch(p.y) - 1)
	var fx := (p.x - _tu[i]) / (_tu[i + 1] - _tu[i])
	var fy := (p.y - _tv[j]) / (_tv[j + 1] - _tv[j])
	var a: float = _tg[j][i].y
	var b: float = _tg[j][i + 1].y
	var c: float = _tg[j + 1][i].y
	var d: float = _tg[j + 1][i + 1].y
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## O mar passa por baixo da areia: quem desenha a beira e o encontro dos dois, sem degrau.
func _mar() -> void:
	var m := Malha.new()
	var ls: Array[float] = [-2600.0, -1500.0, -900.0, -780.0]
	var x := -704.0
	while x <= 704.0:
		ls.append(x)
		x += 8.0
	ls.append_array([780.0, 900.0, 1500.0, 2600.0])
	var qt := ls.size()
	var fundo := PackedFloat32Array()
	var l := Cidade.limite().grow(-30.0)
	for z in ls:
		for xx in ls:
			var t := -10.0
			if absf(xx) < 720.0 and absf(z) < 720.0:
				var p := Cidade.unwarp(Vector2(xx, z))
				t = 5.0 if l.has_point(p) else altura_malha(p)
			fundo.append(Cidade.MAR - t)
			m.v.append(Vector3(xx, Cidade.MAR, z))
			m.n.append(Vector3.UP)
			# 0.2 = linha d'agua; abaixo disso e areia seca
			m.c.append(Color(clampf(0.2 + (Cidade.MAR - t) / 9.0 * 0.8, 0.0, 1.0), 0, 0))
	for j in qt - 1:
		for i in qt - 1:
			var q := j * qt + i
			if maxf(maxf(fundo[q], fundo[q + 1]), maxf(fundo[q + qt], fundo[q + qt + 1])) < -0.9:
				continue
			m.ix.append_array([q, q + 1, q + qt, q + 1, q + qt + 1, q + qt])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m.v
	a[Mesh.ARRAY_NORMAL] = m.n
	a[Mesh.ARRAY_COLOR] = m.c
	a[Mesh.ARRAY_INDEX] = m.ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(0, mat_agua)
	var mi := MeshInstance3D.new()
	mi.name = "mar"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _finalizar_chao() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "chao"
	mi.mesh = chao.malha(mat_chao)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var f := ConcavePolygonShape3D.new()
	f.backface_collision = true
	f.set_faces(chao_col)
	var cs := CollisionShape3D.new()
	cs.shape = f
	var b := StaticBody3D.new()
	b.name = "chao_colisao"
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_child(cs)
	add_child(b)
	corpo_chao = b


# ------------------------------------------------------------------ pecas

## Altura do chao (em coordenadas do lote) embaixo de um ponto do lote.
func _solo(t: Transform3D, p: Vector3) -> float:
	var w := t * p
	return Cidade.altura(Vector2(w.x, w.z)) + Cidade.MEIO_FIO - t.origin.y


## Poe o lote na altura exata da soleira da porta.
func _nivelar(t: Transform3D, px: float, zf: float) -> Transform3D:
	t.origin.y += _solo(t, Vector3(px, 0, zf + 0.5))
	return t


## Registra um predio com porta: corpo solido proprio (some quando o interior aparece), folha da
## porta, batente e lampada. Devolve o vao que a parede da frente precisa deixar aberto.
func _predio(tipo: String, t: Transform3D, p: Vector3, tam: Vector3, cor: Color, px: float, pl: float, ph: float, extra := {}) -> Rect2:
	var c := StaticBody3D.new()
	c.collision_layer = 1
	c.collision_mask = 0
	c.name = "predio%d" % predios.size()
	var b := BoxShape3D.new()
	b.size = tam + Vector3(0, 6, 0)
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position = p + Vector3(0, tam.y * 0.5 - 3.0, 0)
	c.add_child(cs)
	add_child(c)
	c.transform = t
	var zf := p.z + tam.z * 0.5
	var d := {"id": predios.size(), "tipo": tipo, "t": t, "p": p, "tam": tam, "cor": cor, "px": px, "pl": pl, "ph": ph, "zf": zf, "corpo": c,
		"frente": t * Vector3(px, 0.1, zf + 1.1), "soleira": t * Vector3(px, 0.1, zf - 0.9), "folhas": [],
		"vols": [{"p": p, "tam": tam, "pe": extra.get("pe", tam.y), "corpo": c}]}
	d.merge(extra)
	predios.append(d)
	var folha: String = {"galpao": "portao", "torre": "porta_vidro", "orla": "porta_vidro", "sobrado": "porta_vidro", "boteco": "porta_vidro"}.get(tipo, "porta")
	var cf := CORES_MORRO[absi(hash(d.id * 31)) % CORES_MORRO.size()].darkened(0.25) if tipo in ["casa", "barraco"] else Color.WHITE
	if tipo == "igreja": cf = Color(0.12, 0.34, 0.36)
	_inst(folha, t * Transform3D(Basis.from_scale(Vector3(pl, ph, 1)), Vector3(px, p.y, zf - 0.05)), cf)
	instancias[folha][-1]["predio"] = d.id
	_inst("fundo", t * Transform3D(Basis.from_scale(Vector3(pl, ph, 1)), Vector3(px, p.y, zf - 0.35)), cor)
	instancias["fundo"][-1]["predio"] = d.id
	# batente e luz da porta
	sol.xf = t
	var cb := cor.lightened(0.45)
	for s: float in [-1.0, 1.0]:
		sol.caixa(Vector3(px + s * (pl * 0.5 + 0.08), p.y - 0.4, zf), Vector3(0.18, ph + 0.4, 0.3), cb)
	sol.caixa(Vector3(px, p.y + ph, zf), Vector3(pl + 0.34, 0.2, 0.34), cb, 7)
	if tipo != "igreja":
		sol.caixa(Vector3(px, p.y + ph + 0.24, zf + 0.12), Vector3(minf(0.5, pl * 0.3), 0.14, 0.16), Color(1.0, 0.86, 0.55, 0.0), 7)
	# degrau que emenda a soleira com a calcada inclinada
	sol.caixa(Vector3(px, p.y - 0.8, zf + 0.35), Vector3(pl + 0.3, 0.83, 0.75), CONCRETO)
	sol.xf = Transform3D.IDENTITY
	return Rect2(px - pl * 0.5, p.y, pl, ph)


const RAMOS := {
	"lanchonete": ["LANCHONETE", "PASTELARIA", "CANTINA"], "barbearia": ["BARBEARIA", "SALÃO DA NENA"], "academia": ["ACADEMIA", "FERRO & SUOR"],
	"lanhouse": ["LAN HOUSE", "CYBER CAJU"], "escritorio": ["CONTÁBIL", "CARTÓRIO", "DESPACHANTE"], "sebo": ["SEBO", "LIVRARIA"], "lavanderia": ["LAVANDERIA", "LAVA E SECA"],
}


func _baia_porta(w: float) -> float:
	var n := maxi(1, roundi(w / BAIA[6].x))
	return -w * 0.5 + w / n * (n / 2 + 0.5)


## Corpo solido so deste volume, para poder abrir quando alguem entra num dos andares.
func _corpo_volume(t: Transform3D, p: Vector3, tam: Vector3) -> void:
	var c := StaticBody3D.new()
	c.collision_mask = 0
	var b := BoxShape3D.new()
	b.size = tam
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position = p + Vector3(0, tam.y * 0.5, 0)
	c.add_child(cs)
	add_child(c)
	c.transform = t
	corpos_volume.append({"p": p, "tam": tam, "pe": tam.y, "corpo": c})


## Fecha o registro do predio: andares de cima (pe = altura de cada andar) e saida na laje.
func _alto(t: Transform3D, pe: float, topo: Vector3, extra := {}) -> void:
	var d: Dictionary = predios[-1]
	for v: Dictionary in corpos_volume:
		v.pe = pe
		d.vols.append(v)
	d["topo"] = t * topo
	d.merge(extra)
	corpos_volume.clear()
	separa = false
	# casinha da escada na laje
	var c := topo + Vector3(0, -0.1, -1.5)
	sol.xf = t
	sol.caixa(c, Vector3(1.7, 2.4, 1.5), CONCRETO.lightened(0.15))
	sol.caixa(c + Vector3(0, 2.4, 0.1), Vector3(2.0, 0.14, 1.9), CONCRETO.darkened(0.2), 7)
	sol.caixa(c + Vector3(0, 0, 0.75), Vector3(0.95, 2.05, 0.08), Color(0.62, 0.24, 0.16))
	sol.xf = Transform3D.IDENTITY
	_colide(t, c, Vector3(1.7, 2.4, 1.5))


## Muro que acompanha o terreno. Vai de a ate b, reto em x ou em z.
func _muro(t: Transform3D, a: Vector3, b: Vector3, h: float, cor: Color) -> void:
	var comp := a.distance_to(b)
	var qt := maxi(1, ceili(comp / 2.4))
	for k in qt:
		var c := a.lerp(b, (k + 0.5) / qt)
		c.y = _solo(t, c) - 1.2
		var tam := Vector3(comp / qt + 0.02, h + 1.2, 0.2) if absf(b.x - a.x) > absf(b.z - a.z) else Vector3(0.2, h + 1.2, comp / qt + 0.02)
		sol.xf = t
		sol.caixa(c, tam, cor)
		sol.xf = Transform3D.IDENTITY
		_colide(t, c, tam)

func _colide(t: Transform3D, p: Vector3, tam: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = tam
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.transform = t * Transform3D(Basis.IDENTITY, p + Vector3(0, tam.y * 0.5, 0))
	cs.set_meta("tam", tam)
	corpo.add_child(cs)


## alt = altura do predio; bico = altura do telhado de quatro aguas (0 = laje).
func _pegada(t: Transform3D, p: Vector3, tam: Vector3, cor: Color, alt: float, bico := 0.0, cor3 := Color(0, 0, 0, 0)) -> void:
	var pts := PackedVector2Array()
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var w := t * (p + Vector3(s.x * tam.x * 0.5, 0, s.y * tam.z * 0.5))
		pts.append(Vector2(w.x, w.z))
	pegadas.append([pts, cor, (t * p).y, alt, bico, cor3 if cor3.a > 0.0 else cor])


## Quatro paredes com janelas alinhadas. p = centro da base.
func _paredes(t: Transform3D, p: Vector3, tam: Vector3, estilo: int, cor: Color, sem: float, y_andar := 0, vao := Rect2()) -> void:
	var b := BAIA[estilo]
	var nx := float(maxi(1, roundi(tam.x / b.x)))
	var nz := float(maxi(1, roundi(tam.z / b.x)))
	var ny := float(maxi(1, roundi(tam.y / b.y)))
	fach.xf = t
	var x := tam.x * 0.5
	var z := tam.z * 0.5
	var y0 := p.y
	var y1 := p.y + tam.y
	var c := [Vector3(p.x - x, y0, p.z + z), Vector3(p.x + x, y0, p.z + z), Vector3(p.x + x, y0, p.z - z), Vector3(p.x - x, y0, p.z - z)]
	var a0 := float(y_andar)
	for k in 4:
		var a: Vector3 = c[k]
		var d: Vector3 = c[(k + 1) % 4]
		var q := nx if k % 2 == 0 else nz
		var o := k * 40.0
		if k == 0 and vao.size.x > 0.0:
			for r: Array in [[a.x, vao.position.x, y0, y1], [vao.end.x, d.x, y0, y1], [vao.position.x, vao.end.x, vao.end.y, y1]]:
				var u0: float = o + q * (r[0] - a.x) / tam.x
				var u1: float = o + q * (r[1] - a.x) / tam.x
				var v0: float = a0 + ny * (r[2] - y0) / tam.y
				var v1: float = a0 + ny * (r[3] - y0) / tam.y
				fach.quad_uv(Vector3(r[0], r[2], a.z), Vector3(r[1], r[2], a.z), Vector3(r[1], r[3], a.z), Vector3(r[0], r[3], a.z), cor,
					Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), Vector2(sem, estilo))
			continue
		fach.quad_uv(a, d, Vector3(d.x, y1, d.z), Vector3(a.x, y1, a.z), cor,
			Vector2(o, a0), Vector2(o + q, a0), Vector2(o + q, a0 + ny), Vector2(o, a0 + ny), Vector2(sem, estilo))
	fach.xf = Transform3D.IDENTITY


## Volume completo: paredes + laje + platibanda + colisao.
func _volume(t: Transform3D, p: Vector3, tam: Vector3, estilo: int, cor: Color, topo := Color(0.5, 0.48, 0.45), beiral := 0.7, vao := Rect2()) -> void:
	_paredes(t, p, tam, estilo, cor, rng.randf() * 50.0, 0, vao)
	sol.xf = t
	var y := p.y + tam.y
	sol.caixa(Vector3(p.x, y - 0.02, p.z), Vector3(tam.x, 0.02, tam.z), topo, 2)
	if beiral > 0.0:
		var e := 0.28
		var cb := cor.lerp(Color.WHITE, 0.25)
		sol.caixa(Vector3(p.x, y, p.z + tam.z * 0.5 - e * 0.5 + 0.06), Vector3(tam.x + 0.12, beiral, e), cb)
		sol.caixa(Vector3(p.x, y, p.z - tam.z * 0.5 + e * 0.5 - 0.06), Vector3(tam.x + 0.12, beiral, e), cb)
		sol.caixa(Vector3(p.x + tam.x * 0.5 - e * 0.5 + 0.06, y, p.z), Vector3(e, beiral, tam.z), cb)
		sol.caixa(Vector3(p.x - tam.x * 0.5 + e * 0.5 - 0.06, y, p.z), Vector3(e, beiral, tam.z), cb)
	sol.xf = Transform3D.IDENTITY
	if vao.size.x > 0.0:
		return
	if separa:
		_corpo_volume(t, p, tam)
	else:
		_colide(t, p, tam)


func _caixa_dagua(t: Transform3D, p: Vector3) -> void:
	sol.xf = t
	sol.caixa(p, Vector3(1.5, 0.35, 1.5), CONCRETO)
	sol.cilindro(p + Vector3(0, 0.35, 0), 0.6, 0.78, 1.0, 10, Color(0.12, 0.36, 0.66))
	sol.cilindro(p + Vector3(0, 1.35, 0), 0.84, 0.5, 0.25, 10, Color(0.16, 0.42, 0.72))
	sol.xf = Transform3D.IDENTITY
	_colide(t, p, Vector3(1.4, 1.5, 1.4))


func _tralha_telhado(t: Transform3D, p: Vector3, tam: Vector3) -> void:
	sol.xf = t
	for _k in rng.randi_range(2, 5):
		var q := p + Vector3(rng.randf_range(-0.34, 0.34) * tam.x, 0, rng.randf_range(-0.34, 0.34) * tam.z)
		var tt := Vector3(rng.randf_range(1.2, 2.6), rng.randf_range(0.8, 1.6), rng.randf_range(1.2, 2.2))
		if Vector2(q.x - p.x - tam.x * 0.32, q.z - p.z - tam.z * 0.3).length() < 3.0:
			continue
		sol.caixa(q, tt, Color(0.66, 0.66, 0.64))
		_colide(t, q, tt)
	sol.xf = Transform3D.IDENTITY
	if rng.randf() < 0.6:
		_caixa_dagua(t, p + Vector3(tam.x * 0.25, 0, -tam.z * 0.25))


## Telhado de duas aguas em telha de barro, cumeeira no eixo X.
func _telhado(t: Transform3D, p: Vector3, tam: Vector3, h: float, cor: Color, aba := 0.6) -> void:
	sol.xf = t
	var x := tam.x * 0.5 + aba
	var z := tam.z * 0.5 + aba
	var a := Vector3(p.x - x, p.y - 0.15, p.z + z)
	var b := Vector3(p.x + x, p.y - 0.15, p.z + z)
	var c := Vector3(p.x + x, p.y - 0.15, p.z - z)
	var d := Vector3(p.x - x, p.y - 0.15, p.z - z)
	var e := Vector3(p.x - x, p.y + h, p.z)
	var f := Vector3(p.x + x, p.y + h, p.z)
	var qt := maxi(3, int(tam.x / 1.1))
	for i in qt:
		var k0 := float(i) / qt
		var k1 := float(i + 1) / qt
		var cc := cor.lightened(0.09) if i % 2 == 0 else cor.darkened(0.07)
		sol.quad(a.lerp(b, k0), a.lerp(b, k1), e.lerp(f, k1), e.lerp(f, k0), cc)
		sol.quad(c.lerp(d, k0), c.lerp(d, k1), f.lerp(e, k1), f.lerp(e, k0), cc)
	sol.quad(d, c, b, a, cor.darkened(0.45))
	var xi := tam.x * 0.5
	for s: float in [-1.0, 1.0]:
		var g := Vector3(p.x + xi * s, p.y - 0.05, p.z + tam.z * 0.5 * s)
		var g2 := Vector3(p.x + xi * s, p.y - 0.05, p.z - tam.z * 0.5 * s)
		sol.tri(g, g2, Vector3(p.x + xi * s, p.y + h * 0.9, p.z), Color(0.88, 0.84, 0.76))
	sol.xf = Transform3D.IDENTITY


func _placa(t: Transform3D, p: Vector3, texto: String, tam: float, cor: Color, fundo := Color(0, 0, 0, 0), larg := 0.0) -> void:
	if fundo.a > 0.0:
		sol.xf = t
		sol.caixa(p + Vector3(0, -tam * 0.75, -0.12), Vector3(larg, tam * 1.5, 0.2), Color(fundo, 0.7))
		sol.xf = Transform3D.IDENTITY
	var lb := Label3D.new()
	lb.text = texto
	lb.font = load("res://fontes/bungee.woff2")
	lb.font_size = 64
	lb.pixel_size = tam / 64.0
	lb.modulate = cor
	lb.outline_size = 0
	lb.shaded = false
	lb.double_sided = false
	lb.visibility_range_end = 170.0
	lb.transform = t * Transform3D(Basis.IDENTITY, p)
	add_child(lb)


func _toldo(t: Transform3D, p: Vector3, larg: float, cor: Color) -> void:
	sol.xf = t
	var qt := maxi(2, int(larg / 0.8))
	for i in qt:
		var x0 := p.x - larg * 0.5 + larg * i / qt
		var x1 := x0 + larg / qt
		var c := cor if i % 2 == 0 else Color(0.95, 0.93, 0.88)
		sol.quad(Vector3(x0, p.y - 0.6, p.z + 1.7), Vector3(x1, p.y - 0.6, p.z + 1.7), Vector3(x1, p.y, p.z), Vector3(x0, p.y, p.z), c)
		sol.quad(Vector3(x0, p.y - 0.85, p.z + 1.7), Vector3(x1, p.y - 0.85, p.z + 1.7), Vector3(x1, p.y - 0.6, p.z + 1.7), Vector3(x0, p.y - 0.6, p.z + 1.7), c)
		sol.quad(Vector3(x1, p.y - 0.62, p.z + 1.7), Vector3(x0, p.y - 0.62, p.z + 1.7), Vector3(x0, p.y - 0.02, p.z), Vector3(x1, p.y - 0.02, p.z), c.darkened(0.4))
	sol.xf = Transform3D.IDENTITY


## Pequeno objeto repetido (vai para MultiMesh).
func _inst(tipo: String, t: Transform3D, cor := Color.WHITE) -> void:
	if not instancias.has(tipo):
		instancias[tipo] = []
	instancias[tipo].append({"t": t, "cor": cor})


func _tr(p: Vector3, yaw := 0.0, esc := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * esc), p)


func _arvore(p: Vector3, tipo := "arvore", esc := 1.0) -> void:
	_inst(tipo, _tr(p, rng.randf() * TAU, esc * rng.randf_range(0.85, 1.2)), Color.from_hsv(0, 0, rng.randf_range(0.82, 1.0)))
	var cs := CollisionShape3D.new()
	cs.shape = forma_tronco
	cs.position = p + Vector3(0, 2.4, 0)
	corpo.add_child(cs)


# ------------------------------------------------------------------ lotes

## Rotacao da rua leste-oeste naquele ponto.
static func giro_x(p: Vector2) -> float:
	return -atan((Cidade.f_z(p.x + 1.0) - Cidade.f_z(p.x - 1.0)) * 0.5)


static func giro_z(p: Vector2) -> float:
	return atan((Cidade.f_x(p.y + 1.0) - Cidade.f_x(p.y - 1.0)) * 0.5)


## Divide o miolo do quarteirao em fileiras de lotes. Cada lote: t = transform no centro, frente = +Z.
func _lotes(q: Dictionary, larg_min: float, larg_max: float, fileiras := 2, folga := 1.0) -> Array:
	var r := (q.r as Rect2).grow(-Cidade.CALCADA - 0.5)
	var saida := []
	var prof := r.size.y / fileiras
	for f in fileiras:
		var qt := maxi(1, int(r.size.x / rng.randf_range(larg_min, larg_max)))
		var pesos: Array[float] = []
		var soma := 0.0
		for _k in qt:
			var w := rng.randf_range(0.82, 1.18)
			pesos.append(w)
			soma += w
		var x := r.position.x
		for k in qt:
			var w := r.size.x * pesos[k] / soma
			var norte := f < fileiras / 2 or (fileiras == 1 and rng.randf() < 0.5)
			var c := Vector2(x + w * 0.5, r.position.y + prof * (f + 0.5))
			var d := prof - 2.0
			var reservado: bool = LOJAS.has(Vector2i(q.i, q.j)) and not norte and f == fileiras - 1 and k == mini(1, qt - 1)
			var yaw := giro_x(c) + (PI if norte else 0.0)
			var frente := c + Vector2(0, (-0.5 if norte else 0.5) * d)
			# a rua lateral e curva: encolhe o lote da ponta ate nenhum canto sair do quarteirao
			var lw := w
			var lim := (q.r as Rect2).grow(-Cidade.CALCADA + 0.3)
			for _n in 14:
				var w0 := Cidade.warp(c)
				var ac := false
				for sx: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var cc := Cidade.unwarp(w0 + Vector2(sx * (lw - folga) * 0.5, sz * d * 0.5).rotated(-giro_x(c)))
						if cc.x < lim.position.x or cc.x > lim.end.x:
							lw -= 0.35
							c.x += 0.175 if cc.x < lim.position.x else -0.175
							ac = true
				if not ac:
					break
			var o := _v(c)
			o.y = _v(frente).y + Cidade.MEIO_FIO
			if reservado:
				var lj: Array = LOJAS[Vector2i(q.i, q.j)]
				_loja(Transform3D(Basis(Vector3.UP, yaw), o), minf(lw - 0.6, 14.0), d, lj[0], lj[1], q.tipo)
			else:
				saida.append({"t": Transform3D(Basis(Vector3.UP, yaw), o), "w": lw - folga, "d": d, "uv": c, "f": f, "k": k,
					"ponta": k == 0 or k == qt - 1, "norte": norte})
			x += w
	return saida


## Loja com salao aberto para a rua: balcao, prateleiras, cofre e porta de aco.
func _loja(t: Transform3D, w: float, d: float, tipo: String, nome: String, bairro: String) -> void:
	var pr := minf(9.6, d - 1.0)
	var zf := d * 0.5 - 0.4            # linha da fachada
	var zc := zf - pr * 0.5
	var alt := 3.7
	var tema: Color = {"farmacia": Color(0.2, 0.62, 0.45), "eletronicos": Color(0.25, 0.4, 0.75), "roupas": Color(0.9, 0.45, 0.5), "joias": Color(0.5, 0.35, 0.6),
		"mercado": Color(0.92, 0.45, 0.18), "loterica": Color(0.2, 0.55, 0.3), "armas": Color(0.45, 0.42, 0.4), "padaria": Color(0.9, 0.66, 0.3), "conveniencia": Color(0.15, 0.45, 0.6), "penhor": Color(0.62, 0.48, 0.2)}[tipo]
	var par := Color(tema.lerp(Color(0.95, 0.92, 0.86), 0.75), 0.86)   # alfa < 1: paredes acendem a noite
	sol.xf = t
	sol.caixa(Vector3(0, -6, zc), Vector3(w, 6.04, pr), CONCRETO, 3, Color(0.78, 0.74, 0.68, 0.9))
	sol.caixa(Vector3(0, 0, zc - pr * 0.5 + 0.1), Vector3(w, alt, 0.2), par)
	for s: float in [-1.0, 1.0]:
		sol.caixa(Vector3(s * (w * 0.5 - 0.1), 0, zc), Vector3(0.2, alt, pr), par)
		sol.caixa(Vector3(s * (w * 0.5 - 0.25), 0, zf - 0.2), Vector3(0.5, alt, 0.5), tema.darkened(0.2))
	sol.caixa(Vector3(0, alt - 0.02, zc), Vector3(w, 0.3, pr), Color(0.92, 0.9, 0.86, 0.85), 7)
	for k in 3:
		sol.caixa(Vector3(-w * 0.3 + k * w * 0.3, alt - 0.1, zc), Vector3(0.25, 0.06, pr * 0.6), Color(1, 0.97, 0.88, 0.0), 7)
	sol.xf = Transform3D.IDENTITY
	for c: Array in [[Vector3(0, 0, zc - pr * 0.5 + 0.1), Vector3(w, alt, 0.2)], [Vector3(-w * 0.5 + 0.1, 0, zc), Vector3(0.2, alt, pr)], [Vector3(w * 0.5 - 0.1, 0, zc), Vector3(0.2, alt, pr)], [Vector3(0, -2, zc), Vector3(w, 2.04, pr)]]:
		_colide(t, c[0], c[1])
	# andar de cima
	var h := 3.1 * (1 if bairro in ["M", "R"] else rng.randi_range(2, 3))
	_volume(t, Vector3(0, alt + 0.25, zc), Vector3(w, h, pr), 0, tema.lerp(Color(0.95, 0.9, 0.82), 0.55))
	_tralha_telhado(t, Vector3(0, alt + 0.25 + h, zc), Vector3(w, 0, pr))
	_placa(t, Vector3(0, alt + 0.55, zf + 0.34), nome, 0.8 if nome.length() < 15 else 0.66, Color(1, 0.98, 0.9), tema.darkened(0.25), w * 0.96)
	_toldo(t, Vector3(0, alt - 0.35, zf + 0.05), w * 0.96, tema)
	_pegada(t, Vector3(0, 0, zc), Vector3(w, 0, pr), Color(0.98, 0.74, 0.2), alt + 0.25 + h, 0.0, tema.lightened(0.15))
	# balcao em L no fundo, com caixa registradora
	var zb := zc - pr * 0.5 + 2.3
	var xb := w * 0.5 - 2.6
	sol.xf = t
	sol.caixa(Vector3(xb, 0.04, zb), Vector3(4.4, 1.0, 0.7), tema.darkened(0.1))
	sol.caixa(Vector3(xb, 1.04, zb), Vector3(4.6, 0.07, 0.85), Color(0.93, 0.9, 0.84, 0.9), 7)
	sol.caixa(Vector3(xb - 0.9, 1.11, zb), Vector3(0.5, 0.26, 0.42), Color(0.2, 0.22, 0.24), 7)
	sol.caixa(Vector3(xb - 0.9, 1.37, zb - 0.08), Vector3(0.36, 0.2, 0.06), Color(0.35, 0.85, 0.6, 0.3), 7)
	# cofre no canto
	var xc := -w * 0.5 + 0.95
	var zz := zc - pr * 0.5 + 0.8
	sol.caixa(Vector3(xc, 0.04, zz), Vector3(1.0, 1.2, 0.9), Color(0.27, 0.32, 0.33))
	sol.xf = t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xc, 0.7, zz + 0.46))
	sol.disco(Vector3.ZERO, 0.2, 14, Color(0.75, 0.72, 0.62))
	sol.xf = t
	_colide(t, Vector3(xb, 0, zb), Vector3(4.4, 1.1, 0.7))
	_colide(t, Vector3(xc, 0, zz), Vector3(1.0, 1.24, 0.9))
	# prateleiras com produtos do ramo
	var cores: Array = {"farmacia": [Color(0.95, 0.95, 0.95), Color(0.35, 0.7, 0.6), Color(0.4, 0.6, 0.85)], "joias": [Color(0.98, 0.82, 0.35, 0.5), Color(0.9, 0.9, 0.95, 0.5), Color(0.8, 0.4, 0.5, 0.5)],
		"armas": [Color(0.4, 0.42, 0.44), Color(0.75, 0.3, 0.15), Color(0.85, 0.65, 0.2)], "padaria": [Color(0.85, 0.6, 0.3), Color(0.7, 0.45, 0.2), Color(0.95, 0.85, 0.65)]}.get(tipo, [Color(0.9, 0.3, 0.2), Color(0.95, 0.75, 0.2), Color(0.25, 0.55, 0.7), Color(0.4, 0.65, 0.35)])
	var estantes := [Vector3(-w * 0.5 + 0.6, 0, zf - 3.4), Vector3(-w * 0.12, 0, zf - 3.6)]
	if w > 11.0:
		estantes.append(Vector3(w * 0.22, 0, zf - 3.6))
	for e: Vector3 in estantes:
		var roupa := tipo == "roupas"
		if roupa:
			sol.tubo(e + Vector3(0, 0, -1.4), e + Vector3(0, 1.6, -1.4), 0.035, 6, Color(0.8, 0.8, 0.8))
			sol.tubo(e + Vector3(0, 0, 1.4), e + Vector3(0, 1.6, 1.4), 0.035, 6, Color(0.8, 0.8, 0.8))
			sol.tubo(e + Vector3(0, 1.6, -1.4), e + Vector3(0, 1.6, 1.4), 0.03, 6, Color(0.8, 0.8, 0.8))
			for k in 13:
				sol.caixa(e + Vector3(0, 0.75, -1.25 + k * 0.21), Vector3(0.5, 0.8, 0.09), Color.from_hsv(fmod(k * 0.17 + e.x, 1.0), 0.55, 0.88), 7)
		else:
			sol.caixa(e, Vector3(0.7, 0.18, 3.2), Color(0.6, 0.58, 0.55))
			for a in 4:
				var y := 0.18 + a * 0.45
				sol.caixa(e + Vector3(0, y, 0), Vector3(0.7, 0.04, 3.2), Color(0.86, 0.84, 0.8), 7)
				for k in 11:
					if rng.randf() < 0.88:
						var alt2 := rng.randf_range(0.14, 0.33)
						sol.caixa(e + Vector3(0, y + 0.04, -1.45 + k * 0.29), Vector3(0.6, alt2, 0.21), (cores[rng.randi() % cores.size()] as Color).lightened(rng.randf() * 0.15))
			sol.caixa(e + Vector3(0, 1.98, 0), Vector3(0.7, 0.05, 3.2), tema, 7)
		_colide(t, e, Vector3(0.7, 1.7, 3.2))
	sol.xf = Transform3D.IDENTITY
	lojas.append({"tipo": tipo, "nome": nome, "t": t, "w": w, "bairro": bairro, "alt": alt, "tema": tema, "zf": zf,
		"balcao": t * Vector3(xb - 0.6, 0.06, zb + 1.0), "atende": t * Vector3(xb - 0.5, 0.06, zb - 0.85), "cofre": t * Vector3(xc + 0.2, 0.06, zz + 1.15),
		"entrada": t * Vector3(w * 0.5 - 2.4, 0.06, zf + 1.2), "corredor": t * Vector3(w * 0.5 - 1.4, 0.06, zf - 3.4), "centro": t * Vector3(0, 1.0, zc), "raio": maxf(w, pr) * 0.62,
		"estantes": estantes.map(func(e: Vector3) -> Vector3: return t * (e + Vector3(1.0, 0.06, 0.4)))})


func _q_centro(q: Dictionary) -> void:
	var lt := _lotes(q, 20.0, 27.0)
	for l in lt:
		var t: Transform3D = l.t
		var w: float = l.w
		var d: float = l.d
		var cor: Color = CORES_TORRE[rng.randi() % CORES_TORRE.size()]
		var alto := rng.randf()
		var pr := minf(d, 27.0)
		var z := (d - pr) * 0.5
		if alto < 0.34:
			_sobrado(t, w, pr, z, rng.randi_range(2, 4))
			continue
		var terreo := 4.4
		var tam := Vector3(w, terreo, pr)
		var px := _baia_porta(w)
		t = _nivelar(t, px, z + pr * 0.5)
		_volume(t, Vector3(0, 0, z), tam, 6, cor.lerp(Color(0.8, 0.78, 0.74), 0.4), CONCRETO, 0.5, _predio("torre", t, Vector3(0, 0, z), tam, cor, px, 2.4, 2.6))
		separa = true
		_fundacao(t, Vector3(0, 0, z), tam, cor)
		var est: int = [0, 1, 2, 2, 3, 1][rng.randi() % 6]
		if est == 2:
			cor = [Color(0.25, 0.5, 0.58), Color(0.3, 0.42, 0.6), Color(0.6, 0.5, 0.36), Color(0.28, 0.5, 0.44)][rng.randi() % 4]
		var andares := rng.randi_range(7, 13) if alto < 0.75 else rng.randi_range(14, 24)
		var ht := andares * BAIA[est].y
		var tw := w * rng.randf_range(0.76, 0.92)
		var td := pr * rng.randf_range(0.72, 0.9)
		var p := Vector3(0, terreo, z)
		if andares > 13 and rng.randf() < 0.7:
			# torre escalonada
			var h1 := roundf(andares * 0.62) * BAIA[est].y
			_volume(t, p, Vector3(tw, h1, td), est, cor)
			_volume(t, p + Vector3(0, h1, 0), Vector3(tw * 0.72, ht - h1, td * 0.72), est, cor)
			_nervuras(t, p, Vector3(tw, h1, td), cor, est)
			p.y += ht
			tw *= 0.72
			td *= 0.72
		else:
			_volume(t, p, Vector3(tw, ht, td), est, cor)
			if est == 3:
				_sacadas(t, p, Vector3(tw, ht, td), cor)
			else:
				_nervuras(t, p, Vector3(tw, ht, td), cor, est)
			p.y += ht
		_tralha_telhado(t, p, Vector3(tw, 0, td))
		if rng.randf() < 0.4:
			sol.xf = t
			sol.caixa(p, Vector3(tw * 0.4, 3.2, td * 0.4), cor.darkened(0.15))
			sol.tubo(p + Vector3(0, 3.2, 0), p + Vector3(0, rng.randf_range(9, 15), 0), 0.12, 5, Color(0.7, 0.2, 0.15))
			sol.xf = Transform3D.IDENTITY
		_alto(t, BAIA[est].y, Vector3(tw * 0.32, p.y + 0.1, z + td * 0.3), {"escritorio": est != 3})
		_pegada(t, Vector3(0, 0, z), tam, Color(0.62, 0.6, 0.56), p.y, 0.0, cor)


## Pilares verticais salientes: quebram a chapa lisa da torre.
func _nervuras(t: Transform3D, p: Vector3, tam: Vector3, cor: Color, est: int) -> void:
	sol.xf = t
	var c := cor.lightened(0.12) if est != 2 else Color(0.75, 0.75, 0.73)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		sol.caixa(p + Vector3(s.x * tam.x * 0.5, 0, s.y * tam.z * 0.5), Vector3(0.7, tam.y + 0.8, 0.7), c)
	if est == 0 or est == 1:
		var qt := int(tam.x / 7.2)
		for i in range(1, qt):
			var x := -tam.x * 0.5 + tam.x * i / qt
			for s: float in [-1.0, 1.0]:
				sol.caixa(p + Vector3(x, 0, s * tam.z * 0.5), Vector3(0.45, tam.y, 0.5), c)
	sol.xf = Transform3D.IDENTITY


func _sacadas(t: Transform3D, p: Vector3, tam: Vector3, cor: Color) -> void:
	sol.xf = t
	var qt := roundi(tam.y / BAIA[3].y)
	var c := cor.lightened(0.2)
	var vidro := Color(0.42, 0.6, 0.6)
	var guarda := vidro if rng.randf() < 0.5 else cor.lerp(Color.WHITE, 0.5)
	for i in qt:
		var y := p.y + tam.y * i / qt
		for s: float in [-1.0, 1.0]:
			var z := p.z + s * (tam.z * 0.5 + 0.7)
			sol.caixa(Vector3(p.x, y - 0.12, z), Vector3(tam.x * 0.94, 0.2, 1.4), c, 7)
			sol.caixa(Vector3(p.x, y + 0.08, z + s * 0.64), Vector3(tam.x * 0.94, 0.85, 0.08), guarda, 7)
	sol.xf = Transform3D.IDENTITY


func _fundacao(t: Transform3D, p: Vector3, tam: Vector3, cor: Color) -> void:
	sol.xf = t
	sol.caixa(p + Vector3(0, -6, 0), Vector3(tam.x, 6.02, tam.z), cor.darkened(0.3), 1)
	sol.xf = Transform3D.IDENTITY


## Predinho antigo: loja embaixo, moradia em cima.
func _sobrado(t: Transform3D, w: float, d: float, z: float, andares: int, nome := "", cor := Color(0, 0, 0, 0)) -> void:
	if cor.a == 0.0:
		cor = CORES_CASA[rng.randi() % CORES_CASA.size()]
	var pr := minf(d, 17.0)
	var zz := z + (d - pr) * 0.5
	var px := _baia_porta(w)
	t = _nivelar(t, px, zz + pr * 0.5)
	var ramo: String = "boteco" if nome != "" else RAMOS.keys()[rng.randi() % RAMOS.size()]
	_volume(t, Vector3(0, 0, zz), Vector3(w, 4.2, pr), 6, cor, CONCRETO, 0.0, _predio("boteco" if nome != "" else "sobrado", t, Vector3(0, 0, zz), Vector3(w, 4.2, pr), cor, px, 1.8, 2.45, {"ramo": ramo}))
	if nome == "":
		_placa(t, Vector3(px, 3.5, zz + pr * 0.5 + 0.2), RAMOS[ramo][rng.randi() % RAMOS[ramo].size()], 0.44, Color(1, 0.98, 0.9), CORES_MORRO[rng.randi() % CORES_MORRO.size()].darkened(0.35), minf(4.4, w * 0.3))
	separa = true
	_fundacao(t, Vector3(0, 0, zz), Vector3(w, 4.2, pr), cor)
	var h := andares * 3.1
	_volume(t, Vector3(0, 4.2, zz), Vector3(w, h, pr), 0, cor)
	_alto(t, 3.1, Vector3(w * 0.32, 4.2 + h + 0.1, zz + pr * 0.24), {"escada": true})
	sol.xf = t
	sol.caixa(Vector3(0, 4.05, zz + pr * 0.5 + 0.15), Vector3(w + 0.1, 0.3, 0.4), cor.lightened(0.35), 7)
	# frontao
	var y := 4.2 + h + 0.7
	sol.caixa(Vector3(0, y, zz + pr * 0.5 - 0.2), Vector3(w * 0.5, 0.8, 0.3), cor.lightened(0.25))
	sol.caixa(Vector3(0, y + 0.8, zz + pr * 0.5 - 0.2), Vector3(w * 0.25, 0.5, 0.3), cor.lightened(0.25))
	sol.xf = Transform3D.IDENTITY
	_toldo(t, Vector3(w * 0.18, 3.35, zz + pr * 0.5 + 0.02), w * 0.45, CORES_MORRO[rng.randi() % CORES_MORRO.size()])
	_tralha_telhado(t, Vector3(0, 4.2 + h, zz), Vector3(w, 0, pr))
	_pegada(t, Vector3(0, 0, zz), Vector3(w, 0, pr), cor.lerp(Color(0.62, 0.6, 0.56), 0.6), 4.2 + h, 0.0, cor)
	if nome != "":
		_placa(t, Vector3(0, 4.9, zz + pr * 0.5 + 0.32), nome, 1.05, Color(1, 0.95, 0.8), Color(0.6, 0.12, 0.1), w * 0.86)


func _q_orla(q: Dictionary) -> void:
	for l in _lotes(q, 17.0, 23.0):
		var t: Transform3D = l.t
		var cor: Color = CORES_ORLA[rng.randi() % CORES_ORLA.size()]
		var w: float = l.w
		var pr := minf(l.d, 22.0)
		var z: float = (l.d - pr) * 0.5
		var px := _baia_porta(w)
		t = _nivelar(t, px, z + pr * 0.5)
		_volume(t, Vector3(0, 0, z), Vector3(w, 4.4, pr), 6, cor, CONCRETO, 0.4, _predio("orla", t, Vector3(0, 0, z), Vector3(w, 4.4, pr), cor, px, 2.4, 2.6))
		separa = true
		_fundacao(t, Vector3(0, 0, z), Vector3(w, 4.4, pr), cor)
		var andares := rng.randi_range(4, 7) if l.norte else rng.randi_range(6, 13)
		var tam := Vector3(w * 0.9, andares * 3.1, pr * 0.84)
		_volume(t, Vector3(0, 4.4, z), tam, 3, cor)
		_alto(t, 3.1, Vector3(tam.x * 0.32, 4.4 + tam.y + 0.1, z + tam.z * 0.3))
		_sacadas(t, Vector3(0, 4.4, z), tam, cor)
		_tralha_telhado(t, Vector3(0, 4.4 + tam.y, z), tam)
		if rng.randf() < 0.5:
			_toldo(t, Vector3(0, 3.5, z + pr * 0.5), w * 0.6, Color(0.1, 0.55, 0.55))
		if not l.norte and rng.randf() < 0.3:
			_placa(t, Vector3(0, 4.4 + tam.y + 1.8, z + tam.z * 0.5), ["HOTEL SARGAÇO", "MARÉ MANSA", "HOTEL BRISA", "FLAT CORAL"][rng.randi() % 4], 1.5, Color(1.0, 0.45, 0.35))
		_pegada(t, Vector3(0, 0, z), Vector3(w, 0, pr), Color(0.72, 0.66, 0.58), 4.4 + tam.y, 0.0, cor)


func _q_casas(q: Dictionary) -> void:
	for l in _lotes(q, 13.0, 17.0, 2, 0.0):
		_casa(l)


func _casa(l: Dictionary) -> void:
	var t: Transform3D = l.t
	var w: float = l.w
	var d: float = l.d
	var cor: Color = CORES_CASA[rng.randi() % CORES_CASA.size()]
	var dois := rng.randf() < 0.35
	var cw := w - rng.randf_range(3.6, 5.0)
	var cd := rng.randf_range(9.0, 12.0)
	var h := 6.1 if dois else 3.1
	var z := d * 0.5 - cd * 0.5 - rng.randf_range(5.0, 7.0)
	var x := -w * 0.5 + cw * 0.5 + 0.6
	var tam := Vector3(cw, h, cd)
	t = _nivelar(t, x - cw * 0.2, z + cd * 0.5)
	_paredes(t, Vector3(x, 0, z), tam, 0, cor, rng.randf() * 50.0, 0, _predio("casa", t, Vector3(x, 0, z), tam, cor, x - cw * 0.2, 1.15, 2.15, {"pe": 3.05 if dois else 3.1}))
	_fundacao(t, Vector3(x, 0, z), tam, cor)
	var telha := Color(0.7, 0.33, 0.2).lerp(Color(0.55, 0.27, 0.19), rng.randf())
	_telhado(t, Vector3(x, h, z), tam, rng.randf_range(1.5, 2.2), telha)
	sol.xf = t
	# varanda
	var zf := z + cd * 0.5
	sol.caixa(Vector3(x, -1.5, zf + 1.2), Vector3(cw * 0.8, 1.54, 2.4), Color(0.6, 0.3, 0.24))
	for s: float in [-0.38, 0.0, 0.38]:
		sol.caixa(Vector3(x + cw * s, -1.0, zf + 2.2), Vector3(0.22, 3.6, 0.22), Color(0.95, 0.93, 0.88))
		_colide(t, Vector3(x + cw * s, -1.0, zf + 2.2), Vector3(0.24, 3.6, 0.24))
	sol.quad(Vector3(x - cw * 0.44, 2.45, zf + 2.7), Vector3(x + cw * 0.44, 2.45, zf + 2.7), Vector3(x + cw * 0.44, 3.05, zf), Vector3(x - cw * 0.44, 3.05, zf), telha)
	sol.quad(Vector3(x + cw * 0.44, 2.43, zf + 2.7), Vector3(x - cw * 0.44, 2.43, zf + 2.7), Vector3(x - cw * 0.44, 3.03, zf), Vector3(x + cw * 0.44, 3.03, zf), Color(0.8, 0.76, 0.68))
	# muro com portao
	var cm := cor.lerp(Color(0.92, 0.9, 0.85), 0.6)
	var zm := d * 0.5
	var pt := 3.6
	var zc := zm - 0.0
	sol.xf = Transform3D.IDENTITY
	# deixa passagem para a porta da frente
	var xd := x - cw * 0.2
	if xd - 0.9 > -w * 0.5 + 0.4:
		_muro(t, Vector3(-w * 0.5, 0, zc), Vector3(xd - 0.9, 0, zc), 1.15, cm)
	_muro(t, Vector3(xd + 0.9, 0, zc), Vector3(w * 0.5 - pt, 0, zc), 1.15, cm)
	_muro(t, Vector3(-w * 0.5 + 0.1, 0, zc), Vector3(-w * 0.5 + 0.1, 0, zm - d), 1.5, cm.darkened(0.05))
	var pg := Vector3(w * 0.5 - pt, 0, zm)
	pg.y = _solo(t, pg) - 0.5
	_colide(t, pg, Vector3(0.35, 2.0, 0.35))
	sol.xf = t
	sol.caixa(pg, Vector3(0.35, 2.0, 0.35), cm.lightened(0.3))
	# entrada de carro, colada no terreno
	for k in 5:
		var q := []
		for c: Vector2 in [Vector2(w * 0.5 - pt + 0.2, zm - k * 1.8), Vector2(w * 0.5 - 0.1, zm - k * 1.8), Vector2(w * 0.5 - 0.1, zm - (k + 1) * 1.8), Vector2(w * 0.5 - pt + 0.2, zm - (k + 1) * 1.8)]:
			q.append(Vector3(c.x, _solo(t, Vector3(c.x, 0, c.y)) + 0.05, c.y))
		sol.quad(q[0], q[1], q[2], q[3], Color(0.55, 0.52, 0.48))
	sol.xf = Transform3D.IDENTITY
	if rng.randf() < 0.55:
		vagas.append({"t": t * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 - pt * 0.5, _solo(t, Vector3(w * 0.5 - pt * 0.5, 0, zm - 4.5)) + 0.35, zm - 4.5))})
	if rng.randf() < 0.7:
		var pa := Vector3(rng.randf_range(-w * 0.35, w * 0.1), 0, -d * 0.38)
		pa.y = _solo(t, pa) - 0.05
		_arvore(t * pa, "arvore", 0.85)
	if rng.randf() < 0.5:
		var pb := Vector3(-w * 0.44, 0, zm - 1.5)
		pb.y = _solo(t, pb)
		_inst("arbusto", _tr(t * pb, rng.randf() * 6.0, 0.8))
	if not dois and rng.randf() < 0.4:
		_caixa_dagua(t, Vector3(x + cw * 0.5 + 0.9, 2.6, z - cd * 0.3))
		sol.xf = t
		sol.caixa(Vector3(x + cw * 0.5 + 0.9, -3, z - cd * 0.3), Vector3(1.3, 5.6, 1.3), cor.darkened(0.1))
		sol.xf = Transform3D.IDENTITY
		_colide(t, Vector3(x + cw * 0.5 + 0.9, -3, z - cd * 0.3), Vector3(1.3, 5.6, 1.3))
	_pegada(t, Vector3(x, 0, z), tam, Color(0.78, 0.5, 0.38), tam.y, 2.2, cor)


func _q_morro(q: Dictionary) -> void:
	for l in _lotes(q, 7.5, 10.0, 6, 0.4):
		if rng.randf() < 0.07:
			_arvore(l.t * Vector3.ZERO, "arvore", 0.8)
			continue
		_barraco(l)


func _barraco(l: Dictionary) -> void:
	var t: Transform3D = l.t
	var fila: int = l.f
	if fila % 2 == 1 and rng.randf() < 0.5:
		t = t * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	t = t * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.09, 0.09)), Vector3(0, 0.05, 0))
	var w: float = l.w
	var d: float = minf(l.d, 11.0)
	var y := 0.0
	var andares := rng.randi_range(1, 3)
	var cor := Color.WHITE
	var topo := Vector3(w * 0.3, 2.98, d * 0.26)
	for k in andares:
		var cw := (w if k == 0 else maxf(6.0, w * rng.randf_range(0.8, 1.06)))
		var cd := (d if k == 0 else maxf(7.9, d * rng.randf_range(0.8, 1.05)))
		var x := 0.0 if k == 0 else rng.randf_range(-0.4, 0.4)
		var z := 0.0 if k == 0 else (d - cd) * 0.5 * (1.0 if rng.randf() < 0.6 else -1.0)
		var tijolo := rng.randf() < 0.36
		cor = TIJOLO.lerp(Color(0.72, 0.42, 0.28), rng.randf()) if tijolo else CORES_MORRO[rng.randi() % CORES_MORRO.size()]
		var tam := Vector3(cw, 2.8, cd)
		var vao := Rect2()
		if k == 0:
			t = _nivelar(t, cw * 0.2, cd * 0.5)
			vao = _predio("barraco", t, Vector3(x, y, z), tam, cor, cw * 0.2, 1.1, 2.1)
		else:
			_corpo_volume(t, Vector3(x, y, z), tam)
			topo = Vector3(x + cw * 0.3, y + 2.98, z + cd * 0.26)
		_paredes(t, Vector3(x, y, z), tam, 5 if tijolo else 0, cor, rng.randf() * 50.0, 0, vao)
		sol.xf = t
		sol.caixa(Vector3(x, y + 2.8, z), Vector3(cw + 0.25, 0.18, cd + 0.25), CONCRETO, 7)
		if k == 0:
			sol.caixa(Vector3(x, y - 6, z), Vector3(cw, 6.0, cd), cor.darkened(0.35), 1)
		sol.xf = Transform3D.IDENTITY
		y += 2.98
	_alto(t, 2.8, topo + Vector3(0, 0.02, 0), {"escada": true})
	_pegada(t, Vector3.ZERO, Vector3(w, 0, d), cor.lerp(Color(0.6, 0.45, 0.36), 0.4), y, 0.0, cor)
	# laje: caixa d'agua, vergalhao, varal
	var o := rng.randf()
	if o < 0.55:
		_caixa_dagua(t, Vector3(rng.randf_range(-1.8, -0.4), y, -d * 0.2))
	sol.xf = t
	if o > 0.35:
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var pp := Vector3(s.x * w * 0.36, y, s.y * d * 0.34)
			sol.caixa(pp, Vector3(0.24, 0.7, 0.24), CONCRETO)
	if o > 0.6:
		var a := Vector3(-w * 0.34, y + 1.5, -d * 0.05)
		var b := Vector3(w * 0.34, y + 1.5, -d * 0.05)
		sol.tubo(a - Vector3(0, 1.5, 0), a, 0.04, 4, Color(0.5, 0.4, 0.3))
		sol.tubo(b - Vector3(0, 1.5, 0), b, 0.04, 4, Color(0.5, 0.4, 0.3))
		sol.extra = Vector2(0, 0.35)
		for i in 4:
			var pp := a.lerp(b, (i + 0.7) / 5.0)
			var cc: Color = CORES_MORRO[rng.randi() % CORES_MORRO.size()]
			var m := rng.randf_range(0.6, 0.95)
			sol.quad(pp + Vector3(-0.35, -m, 0), pp + Vector3(0.35, -m, 0), pp + Vector3(0.35, 0, 0), pp + Vector3(-0.35, 0, 0), cc)
			sol.quad(pp + Vector3(0.35, -m, 0), pp + Vector3(-0.35, -m, 0), pp + Vector3(-0.35, 0, 0), pp + Vector3(0.35, 0, 0), cc)
		sol.extra = Vector2.ZERO
	sol.xf = Transform3D.IDENTITY


func _galpao(t: Transform3D, w: float, d: float, z: float, h: float, cor: Color, nome := "") -> void:
	var tam := Vector3(w, h, d)
	t = _nivelar(t, -w * 0.2, z + d * 0.5)
	_paredes(t, Vector3(0, 0, z), tam, 4, cor, rng.randf() * 50.0, 0, _predio("galpao", t, Vector3(0, 0, z), tam, cor, -w * 0.2, 4.6, minf(4.2, h - 1.5)))
	_fundacao(t, Vector3(0, 0, z), tam, cor)
	sol.xf = t
	var x := w * 0.5 + 0.4
	var zf := z + d * 0.5 + 0.4
	var zt := z - d * 0.5 - 0.4
	var ct := Color(0.62, 0.6, 0.57).lerp(Color(0.6, 0.4, 0.28), rng.randf() * 0.7)
	var hh := w * 0.13
	sol.quad(Vector3(-x, h - 0.1, zf), Vector3(0, h + hh, zf), Vector3(0, h + hh, zt), Vector3(-x, h - 0.1, zt), ct)
	sol.quad(Vector3(0, h + hh, zf), Vector3(x, h - 0.1, zf), Vector3(x, h - 0.1, zt), Vector3(0, h + hh, zt), ct.darkened(0.08))
	sol.tri(Vector3(-w * 0.5, h, z + d * 0.5), Vector3(w * 0.5, h, z + d * 0.5), Vector3(0, h + hh, z + d * 0.5), cor.lightened(0.1))
	sol.tri(Vector3(w * 0.5, h, z - d * 0.5), Vector3(-w * 0.5, h, z - d * 0.5), Vector3(0, h + hh, z - d * 0.5), cor.lightened(0.1))
	sol.xf = Transform3D.IDENTITY
	_pegada(t, Vector3(0, 0, z), tam, Color(0.52, 0.54, 0.55), h, hh, cor)
	if nome != "":
		_placa(t, Vector3(0, h - 0.7, z + d * 0.5 + 0.3), nome, 1.1, Color(1, 0.95, 0.85), Color(0.12, 0.35, 0.4), w * 0.75)


func _conteiner(t: Transform3D, p: Vector3, cor: Color) -> void:
	var tam := Vector3(2.5, 2.6, 6.6)
	_paredes(t, p, tam, 8, cor, 3.0)
	sol.xf = t
	sol.caixa(p + Vector3(0, 2.58, 0), Vector3(2.5, 0.02, 6.6), cor.darkened(0.12), 2)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		sol.caixa(p + Vector3(s.x * 1.22, 0, s.y * 3.27), Vector3(0.16, 2.62, 0.16), cor.darkened(0.3))
	sol.xf = Transform3D.IDENTITY


func _q_porto(q: Dictionary) -> void:
	var r := (q.r as Rect2).grow(-7.0)
	var c := r.get_center()
	var yaw := giro_x(c)
	var cores: Array[Color] = [Color(0.72, 0.26, 0.16), Color(0.14, 0.4, 0.5), Color(0.85, 0.6, 0.18), Color(0.3, 0.45, 0.32), Color(0.7, 0.68, 0.62), Color(0.42, 0.3, 0.45)]
	var ox := _v(c, Cidade.MEIO_FIO)
	var t := Transform3D(Basis(Vector3.UP, yaw), ox)
	var grande := r.size.x > 100.0
	_galpao(t * Transform3D(Basis.IDENTITY, Vector3(-r.size.x * 0.5 + 15, 0, 0)), 26, r.size.y * 0.72, 0, 9.0, Color(0.55, 0.6, 0.62), "ARMAZÉM " + str(rng.randi_range(2, 19)))
	var x0 := -r.size.x * 0.5 + 36.0
	var nx := int((r.size.x - 42.0) / (6.2 if grande else 5.6))
	for i in nx:
		for j in int(r.size.y / 8.4):
			if rng.randf() < 0.2 or (grande and absi(i - nx / 2) < 3):
				continue
			var p := Vector3(x0 + i * (6.2 if grande else 5.6), 0, -r.size.y * 0.5 + 6 + j * 8.4)
			var alt := rng.randi_range(1, 4)
			for k in alt:
				_conteiner(t, p + Vector3(0, k * 2.6, 0), cores[rng.randi() % cores.size()])
			_colide(t, p, Vector3(2.5, 2.6 * alt, 6.6))
			_pegada(t, p, Vector3(2.5, 0, 6.6), cores[rng.randi() % cores.size()], 2.6 * alt)
	if grande:
		_rampa(t * Transform3D(Basis.IDENTITY, Vector3(x0 + nx * 3.1, 0, 6)), 5.0, 11.0, 2.9)
		if q.j == 2:
			locais["patio"] = t * Vector3(x0 + nx * 3.1, 0.3, -r.size.y * 0.5 + 9)
	for k in 5:
		_inst("barril", _tr(t * Vector3(-r.size.x * 0.5 + 30 + rng.randf() * 2, 0, rng.randf_range(-20, 20)), 0), [Color(0.2, 0.5, 0.6), Color(0.8, 0.35, 0.15)][k % 2])


## Rampa de salto, subindo na direcao -Z.
func _rampa(t: Transform3D, w: float, comp: float, h: float) -> void:
	sol.xf = t
	var a := Vector3(-w * 0.5, 0.02, comp * 0.5)
	var b := Vector3(w * 0.5, 0.02, comp * 0.5)
	var c := Vector3(w * 0.5, h, -comp * 0.5)
	var d := Vector3(-w * 0.5, h, -comp * 0.5)
	for i in 6:
		var k0 := i / 6.0
		var k1 := (i + 1) / 6.0
		sol.quad(a.lerp(d, k0), b.lerp(c, k0), b.lerp(c, k1), a.lerp(d, k1), Color(0.95, 0.65, 0.1) if i % 2 == 0 else Color(0.16, 0.15, 0.15))
	var c0 := Vector3(c.x, 0, c.z)
	var d0 := Vector3(d.x, 0, d.z)
	sol.quad(c0, d0, d, c, Color(0.4, 0.38, 0.36))
	sol.tri(b, c0, c, Color(0.4, 0.38, 0.36))
	sol.tri(d0, a, d, Color(0.4, 0.38, 0.36))
	sol.xf = Transform3D.IDENTITY
	var f := ConvexPolygonShape3D.new()
	f.points = PackedVector3Array([a, b, c, d, c0, d0])
	var cs := CollisionShape3D.new()
	cs.shape = f
	cs.transform = t
	corpo.add_child(cs)
	rampas.append(t)


func _q_vila(q: Dictionary) -> void:
	var especial := ""
	if q.i == 7 and q.j == 3: especial = "oficina"
	var lt := _lotes(q, 18.0, 24.0)
	for l in lt:
		var t: Transform3D = l.t
		var pr := minf(l.d, 26.0)
		var z: float = (l.d - pr) * 0.5
		if especial == "oficina" and not l.norte and l.k == 1:
			_oficina(t, l.w, l.d)
		elif rng.randf() < 0.5:
			_galpao(t, l.w, pr, z, rng.randf_range(5.5, 8.0), [Color(0.5, 0.62, 0.62), Color(0.72, 0.62, 0.48), Color(0.62, 0.42, 0.34), Color(0.66, 0.68, 0.66)][rng.randi() % 4],
				["", "", "FRETES GOMES", "TINTAS IARA", "AUTOPEÇAS JB", "GELO POLAR"][rng.randi() % 6])
		else:
			_sobrado(t, l.w, pr, z, rng.randi_range(1, 2))


func _oficina(t: Transform3D, w: float, d: float) -> void:
	var z := d * 0.5 - 11.0
	var cor := Color(0.12, 0.45, 0.48)
	# tres paredes, frente aberta
	for c: Array in [[Vector3(0, 0, z - 7), Vector3(w, 5.2, 0.4)], [Vector3(-w * 0.5 + 0.2, 0, z), Vector3(0.4, 5.2, 14)], [Vector3(w * 0.5 - 0.2, 0, z), Vector3(0.4, 5.2, 14)]]:
		_paredes(t, c[0], c[1], 4, cor, 1.0)
		_colide(t, c[0], c[1])
	sol.xf = t
	sol.caixa(Vector3(0, 5.2, z), Vector3(w + 0.6, 0.4, 14.6), Color(0.85, 0.82, 0.74), 7)
	sol.caixa(Vector3(0, 5.6, z + 7), Vector3(w + 0.6, 1.7, 0.4), Color(0.95, 0.72, 0.16), 7)
	sol.caixa(Vector3(0, 0.0, z), Vector3(w - 0.8, 0.06, 14), Color(0.3, 0.3, 0.32), 2)
	sol.caixa(Vector3(-w * 0.5 + 1.2, 0, z - 4), Vector3(1.2, 1.0, 5), Color(0.75, 0.2, 0.14))
	sol.caixa(Vector3(-w * 0.5 + 1.0, 1.6, z - 4), Vector3(0.5, 2.0, 5), Color(0.4, 0.4, 0.42))
	for k in 5:
		sol.cilindro(Vector3(w * 0.5 - 1.3, k * 0.26, z - 5), 0.42, 0.42, 0.24, 12, Color(0.09, 0.09, 0.1))
	sol.xf = Transform3D.IDENTITY
	_colide(t, Vector3(0, 5.2, z), Vector3(w + 0.6, 0.4, 14.6))
	_placa(t, Vector3(0, 6.45, z + 7.25), "OFICINA DO TIÃO", 1.15, Color(0.1, 0.16, 0.18))
	_pegada(t, Vector3(0, 0, z), Vector3(w, 0, 14), Color(0.1, 0.55, 0.56), 5.6)
	locais["oficina"] = t * Vector3(0, 0.1, z)
	locais["oficina_frente"] = t * Vector3(3.5, 0.1, d * 0.5 - 1.0)
	frentes["oficina"] = t.basis.z


func _q_parque(q: Dictionary) -> void:
	var r := (q.r as Rect2).grow(-6.0)
	var c := r.get_center()
	var o := _v(c, Cidade.MEIO_FIO)
	var t := Transform3D(Basis(Vector3.UP, giro_x(c)), o)
	sol.xf = t
	sol.cilindro(Vector3.ZERO, 9.0, 9.0, 0.6, 28, Color(0.75, 0.7, 0.6), false)
	sol.extra = Vector2(1, 0)
	sol.disco(Vector3(0, 0.42, 0), 8.6, 28, Color(0.1, 0.5, 0.52))
	sol.extra = Vector2.ZERO
	sol.cilindro(Vector3(0, 0.3, 0), 1.6, 1.2, 1.4, 14, Color(0.8, 0.75, 0.66))
	sol.cilindro(Vector3(0, 1.7, 0), 0.5, 3.0, 0.5, 18, Color(0.8, 0.75, 0.66))
	# garca de concreto
	sol.tubo(Vector3(0, 2.2, 0), Vector3(0, 3.6, 0), 0.09, 6, Color(0.95, 0.93, 0.9))
	sol.bola(Vector3(0, 4.0, 0), Vector3(0.4, 0.42, 0.95), 10, 7, Color(0.95, 0.93, 0.9))
	sol.tubo(Vector3(0, 4.1, -0.7), Vector3(0, 5.2, -1.0), 0.14, 6, Color(0.95, 0.93, 0.9), 0.1)
	sol.tubo(Vector3(0, 5.2, -1.0), Vector3(0, 5.0, -1.9), 0.13, 6, Color(0.95, 0.6, 0.1), 0.02)
	sol.xf = Transform3D.IDENTITY
	var cil := CylinderShape3D.new()
	cil.radius = 9.0
	cil.height = 1.2
	var cs := CollisionShape3D.new()
	cs.shape = cil
	cs.position = o
	corpo.add_child(cs)
	locais["parque"] = t * Vector3(0, 0.1, 24)
	for _k in 90:
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var d := p - c
		if absf(d.x) < 6.0 or absf(d.y) < 6.0 or absf(d.length() - 24.0) < 7.0 or d.length() < 24.0:
			continue
		if rng.randf() < 0.6:
			_arvore(_v(p, Cidade.MEIO_FIO), ["arvore", "arvore", "ipe", "coqueiro"][rng.randi() % 4], 1.1)
		else:
			_inst("arbusto", _tr(_v(p, Cidade.MEIO_FIO), rng.randf() * 6.0, rng.randf_range(0.8, 1.5)))
	for k in 12:
		var a := TAU * (k + 0.5) / 12
		_inst("banco", t * _tr(Vector3(cos(a) * 19.5, 0, sin(a) * 19.5), PI * 0.5 - a + PI))


func _q_campo(q: Dictionary) -> void:
	var c := (q.r as Rect2).get_center()
	var t := Transform3D(Basis(Vector3.UP, giro_x(c)), _v(c, Cidade.MEIO_FIO))
	sol.xf = t
	var bc := Color(0.92, 0.9, 0.85)
	var L := 27.0
	var H := 18.0
	for s: float in [-1.0, 1.0]:
		sol.caixa(Vector3(0, 0.0, s * H), Vector3(L * 2, 0.04, 0.16), bc, 2)
		sol.caixa(Vector3(s * L, 0.0, 0), Vector3(0.16, 0.04, H * 2), bc, 2)
		for z: float in [-3.0, 3.0]:
			sol.tubo(Vector3(s * L, 0, z), Vector3(s * L, 2.2, z), 0.07, 6, bc)
			sol.tubo(Vector3(s * (L + 1.4), 0, z), Vector3(s * L, 2.2, z), 0.04, 5, bc)
		sol.tubo(Vector3(s * L, 2.2, -3), Vector3(s * L, 2.2, 3), 0.07, 6, bc)
		for k in 9:
			sol.tubo(Vector3(s * (L + 1.4), 0, -3 + k * 0.75), Vector3(s * L, 2.2, -3 + k * 0.75), 0.015, 3, bc)
	sol.caixa(Vector3(0, 0, 0), Vector3(0.16, 0.04, H * 2), bc, 2)
	# arquibancada
	for k in 5:
		sol.caixa(Vector3(0, 0, -H - 4 - k * 1.1), Vector3(40, 0.5 + k * 0.5, 1.1), [Color(0.9, 0.35, 0.2), Color(0.95, 0.78, 0.25)][k % 2])
		_colide(t, Vector3(0, 0, -H - 4 - k * 1.1), Vector3(40, 0.5 + k * 0.5, 1.1))
	sol.xf = Transform3D.IDENTITY
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_inst("refletor", t * _tr(Vector3(s.x * 33, 0, s.y * 24), atan2(s.x * 33, s.y * 24) + PI))
	for k in 14:
		_arvore(t * Vector3(-34 + k * 5.2, 0, 29), "ipe" if k % 3 == 0 else "arvore", 0.9)
	locais["campinho"] = t * Vector3(0, 0.2, 0)


## Obra da Construtora Colosso: esqueleto de predio com rampas que da para subir de carro.
func _q_obra(q: Dictionary) -> void:
	var c := (q.r as Rect2).get_center()
	var t := Transform3D(Basis(Vector3.UP, giro_x(c)), _v(c, Cidade.MEIO_FIO))
	var W := 34.0
	var D := 30.0
	var ALT := 4.4
	var niveis := 5
	var cz := Color(0.66, 0.64, 0.6)
	for k in range(1, niveis + 1):
		var y := k * ALT
		sol.xf = t
		sol.caixa(Vector3(0, y - 0.35, 0), Vector3(W, 0.35, D), cz, 7)
		sol.xf = Transform3D.IDENTITY
		_colide(t, Vector3(0, y - 0.35, 0), Vector3(W, 0.35, D))
		# rampa alternando o lado
		var s := 1.0 if k % 2 == 1 else -1.0
		var a := Vector3(s * (W * 0.5 + 3.5), y - ALT, 13.0 * s)
		var b := Vector3(s * (W * 0.5 + 3.5), y, -9.0 * s)
		_rampa_laje(t, a, b, 7.0, cz.darkened(0.1))
		sol.xf = t
		sol.caixa(Vector3(s * (W * 0.5 + 3.5), y - 0.35, -12.0 * s), Vector3(7.0, 0.35, 6.0), cz, 7)
		if k < niveis:
			sol.caixa(Vector3(s * (W * 0.5 + 3.5), y - 0.35, 14.0 * -s * -1.0), Vector3(7.0, 0.001, 0.001), cz)
		sol.xf = Transform3D.IDENTITY
		_colide(t, Vector3(s * (W * 0.5 + 3.5), y - 0.35, -12.0 * s), Vector3(7.0, 0.35, 6.0))
		if k < niveis:
			# patamar de onde sai a proxima rampa
			var s2 := -s
			sol.xf = t
			sol.caixa(Vector3(s2 * (W * 0.5 + 3.5), y - 0.35, 14.5 * s2), Vector3(7.0, 0.35, 3.4), cz, 7)
			sol.xf = Transform3D.IDENTITY
			_colide(t, Vector3(s2 * (W * 0.5 + 3.5), y - 0.35, 14.5 * s2), Vector3(7.0, 0.35, 3.4))
	for k in niveis + 1:
		for i in 5:
			for j in 4:
				var p := Vector3(-W * 0.5 + 1 + i * (W - 2) / 4.0, k * ALT, -D * 0.5 + 1 + j * (D - 2) / 3.0)
				var h := ALT - 0.35 if k < niveis else 1.3
				sol.xf = t
				sol.caixa(p, Vector3(0.7, h, 0.7), cz.lightened(0.05))
				if k == niveis:
					for m: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, 0.2), Vector2(-0.2, 0.2), Vector2(0.2, -0.2)]:
						sol.tubo(p + Vector3(m.x, h, m.y), p + Vector3(m.x * 1.4, h + 1.1, m.y * 1.4), 0.03, 3, Color(0.5, 0.26, 0.15))
				sol.xf = Transform3D.IDENTITY
				if k < niveis:
					_colide(t, p, Vector3(0.7, h, 0.7))
	_grua(t, Vector3(-W * 0.5 - 9, 0, -D * 0.5 - 2), 42.0, 34.0)
	# tapume
	var r := (q.r as Rect2).grow(-Cidade.CALCADA - 0.6)
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	for lado: Array in [[Vector3(-hx * 0.5 - 4, 0, hz), Vector3(hx - 8, 2.6, 0.2)], [Vector3(hx * 0.5 + 4, 0, hz), Vector3(hx - 8, 2.6, 0.2)],
			[Vector3(0, 0, -hz), Vector3(hx * 2, 2.6, 0.2)], [Vector3(-hx, 0, 0), Vector3(0.2, 2.6, hz * 2)], [Vector3(hx, 0, 0), Vector3(0.2, 2.6, hz * 2)]]:
		sol.xf = t
		sol.caixa(lado[0], lado[1], Color(0.12, 0.2, 0.34))
		sol.caixa(lado[0] + Vector3(0, 2.6, 0), lado[1] * Vector3(1, 0, 1) + Vector3(0.06, 0.18, 0.06), Color(0.95, 0.7, 0.12))
		sol.xf = Transform3D.IDENTITY
		_colide(t, lado[0], lado[1])
	_placa(t, Vector3(-hx * 0.5 - 4, 1.5, hz + 0.2), "COLOSSO", 1.5, Color(1.0, 0.78, 0.2))
	_placa(t, Vector3(hx * 0.5 + 4, 1.5, hz + 0.2), "O FUTURO É NOSSO", 0.95, Color(0.95, 0.95, 0.95))
	_placa(t, Vector3(0, niveis * ALT - 1.6, D * 0.5 + 0.1), "TORRE COLOSSO", 2.6, Color(1.0, 0.78, 0.2), Color(0.1, 0.17, 0.3), 30.0)
	sol.xf = t
	for k in 6:
		sol.caixa(Vector3(hx - 7, k * 0.32, hz - 12), Vector3(3 - k * 0.2, 0.3, 5 - k * 0.3), Color(0.68, 0.36, 0.24) if k % 2 == 0 else Color(0.75, 0.42, 0.28))
	sol.xf = Transform3D.IDENTITY
	_volume(t, Vector3(-hx + 9, 0, hz - 8), Vector3(7, 2.8, 4.0), 7, Color(0.9, 0.9, 0.86), Color(0.8, 0.8, 0.78), 0.0, _predio("obra", t, Vector3(-hx + 9, 0, hz - 8), Vector3(7, 2.8, 4.0), Color(0.9, 0.9, 0.86), -hx + 10.5, 1.1, 2.1))
	for k in 10:
		_inst("cone", _tr(t * Vector3(-7 + k * 1.6, 0, hz + 1.2 + (k % 2) * 0.4), 0))
	_pegada(t, Vector3.ZERO, Vector3(W, 0, D), Color(0.85, 0.66, 0.25), niveis * ALT)
	locais["obra"] = t * Vector3(0, 0.2, hz - 5)
	locais["obra_centro"] = t * Vector3(0, 0.3, 0)
	locais["obra_topo"] = t * Vector3(0, niveis * ALT + 0.1, 0)
	frentes["obra"] = t.basis.z
	frentes["obra_x"] = t.basis.x


func _rampa_laje(t: Transform3D, a: Vector3, b: Vector3, w: float, cor: Color) -> void:
	var h := Vector3(w * 0.5, 0, 0)
	var e := Vector3(0, -0.35, 0)
	var s := 1.0 if a.z > b.z else -1.0
	var l := -h * s
	var r := h * s
	sol.xf = t
	sol.quad(a + l, a + r, b + r, b + l, cor)
	sol.quad(b + l + e, b + r + e, a + r + e, a + l + e, cor.darkened(0.3))
	sol.quad(a + r + e, b + r + e, b + r, a + r, cor.darkened(0.15))
	sol.quad(b + l + e, a + l + e, a + l, b + l, cor.darkened(0.15))
	sol.xf = Transform3D.IDENTITY
	var f := ConvexPolygonShape3D.new()
	f.points = PackedVector3Array([a + l, a + r, b + r, b + l, a + l + e, a + r + e, b + r + e, b + l + e])
	var cs := CollisionShape3D.new()
	cs.shape = f
	cs.transform = t
	corpo.add_child(cs)


func _trelica(a: Vector3, b: Vector3, g: float, cor: Color) -> void:
	var d := (b - a)
	var qt := maxi(2, int(d.length() / (g * 1.3)))
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized() * g * 0.5
	var z := y.cross(x)
	var cs := [x + z, x - z, -x - z, -x + z]
	for c: Vector3 in cs:
		sol.tubo(a + c, b + c, 0.07, 4, cor)
	for i in qt:
		var p := a + d * i / qt
		var q := a + d * (i + 1) / qt
		for k in 4:
			sol.tubo(p + cs[k], q + cs[(k + 1) % 4], 0.04, 3, cor)


func _grua(t: Transform3D, p: Vector3, h: float, braco: float) -> void:
	sol.xf = t
	var c := Color(0.96, 0.7, 0.1)
	_trelica(p, p + Vector3(0, h, 0), 1.7, c)
	_trelica(p + Vector3(-10, h, 0), p + Vector3(braco, h, 0), 1.3, c)
	sol.caixa(p + Vector3(-9, h - 1.8, 0), Vector3(3, 2.2, 2), CONCRETO, 7)
	sol.caixa(p + Vector3(1.4, h - 2.2, 1.2), Vector3(1.6, 2.0, 1.6), Color(0.85, 0.87, 0.85), 7)
	sol.tubo(p + Vector3(0, h, 0), p + Vector3(0, h + 6, 0), 0.2, 4, c)
	sol.tubo(p + Vector3(0, h + 6, 0), p + Vector3(braco * 0.8, h + 0.6, 0), 0.05, 3, Color(0.2, 0.2, 0.2))
	sol.tubo(p + Vector3(0, h + 6, 0), p + Vector3(-9, h + 0.6, 0), 0.05, 3, Color(0.2, 0.2, 0.2))
	sol.tubo(p + Vector3(braco * 0.6, h, 0), p + Vector3(braco * 0.6, h - 14, 0), 0.05, 3, Color(0.2, 0.2, 0.2))
	sol.caixa(p + Vector3(braco * 0.6, h - 15, 0), Vector3(3.5, 1, 1.2), Color(0.5, 0.27, 0.16), 7)
	sol.bola(p + Vector3(0, h + 6.2, 0), Vector3.ONE * 0.3, 6, 4, Color(1, 0.1, 0.05, 0.0))
	sol.xf = Transform3D.IDENTITY
	_colide(t, p, Vector3(2, h, 2))


## Largo da Matriz: igreja, boteco da Zuleide e a garagem da Faisca.
func _q_largo(q: Dictionary) -> void:
	var r := (q.r as Rect2).grow(-Cidade.CALCADA - 0.5)
	var c := r.get_center()
	var y := giro_x(c)
	var o := _v(c, Cidade.MEIO_FIO)
	var t := Transform3D(Basis(Vector3.UP, y), o)
	var hz := r.size.y * 0.5
	var hx := r.size.x * 0.5
	# igreja ao fundo, de frente para o largo
	var ig := t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz + 14))
	var br := Color(0.95, 0.92, 0.84)
	var oc := Color(0.86, 0.6, 0.22)
	ig = _nivelar(ig, 0.0, 12.0)
	_paredes(ig, Vector3(0, 0, 0), Vector3(12, 9, 24), 7, br, 1.0, 0, _predio("igreja", ig, Vector3.ZERO, Vector3(12, 9, 24), br, 0.0, 2.8, 3.9))
	_telhado(ig * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), Vector3(0, 9, 0), Vector3(24, 0, 12), 3.6, Color(0.68, 0.32, 0.2), 0.3)
	_colide(ig, Vector3(0, 9, 0), Vector3(9, 2.4, 24))
	for s: float in [-1.0, 1.0]:
		_paredes(ig, Vector3(s * 7.4, 0, 10.5), Vector3(4, 15, 4), 7, br, 1.0)
		_colide(ig, Vector3(s * 7.4, 0, 10.5), Vector3(4, 15, 4))
		sol.xf = ig
		for k: float in [0.0, 9.2, 14.7]:
			sol.caixa(Vector3(s * 7.4, k, 10.5), Vector3(4.4, 0.4, 4.4), oc, 7)
		sol.caixa(Vector3(s * 7.4, 11, 12.45), Vector3(1.4, 2.4, 0.2), Color(0.2, 0.16, 0.14))
		sol.bola(Vector3(s * 7.4, 15.1, 10.5), Vector3(2.0, 2.3, 2.0), 12, 8, Color(0.2, 0.42, 0.52))
		sol.tubo(Vector3(s * 7.4, 17, 10.5), Vector3(s * 7.4, 18.6, 10.5), 0.08, 5, oc)
		sol.xf = Transform3D.IDENTITY
	sol.xf = ig
	sol.caixa(Vector3(0, 4.4, 12.0), Vector3(3.8, 0.4, 0.5), oc, 7)
	for s: float in [-1.0, 1.0]:
		sol.caixa(Vector3(s * 3.6, 5.6, 12.0), Vector3(1.2, 2.2, 0.2), Color(0.16, 0.26, 0.4))
	sol.cilindro(Vector3(0, 7.8, 12.05), 0.01, 0.01, 0.01, 3, oc)
	sol.xf = ig * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 7.6, 12.0))
	sol.disco(Vector3(0, 0.16, 0), 1.1, 16, Color(0.9, 0.55, 0.2, 0.75))
	sol.xf = Transform3D.IDENTITY
	_pegada(ig, Vector3.ZERO, Vector3(12, 0, 24), Color(0.92, 0.86, 0.7), 10.0, 4.0)
	# boteco (lado oeste) virado para leste
	var bt := t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hx + 8, 0, hz - 16))
	_sobrado(bt, 15, 15, 0, 1, "BOTECO DA ZULEIDE", Color(0.95, 0.72, 0.3))
	for i in 3:
		for j in 2:
			_inst("mesa", bt * _tr(Vector3(-5 + i * 4.2, 0, 11 + j * 3.6), 0), [Color(0.95, 0.75, 0.1), Color(0.9, 0.2, 0.15)][(i + j) % 2])
	locais["boteco"] = bt * Vector3(2.5, 0.1, 9.3)
	locais["boteco_rua"] = _v(Vector2(c.x - 20, r.end.y + Cidade.CALCADA + 4.0), 0.2)
	frentes["boteco"] = bt.basis.z
	# garagem da Faisca (lado leste) virada para oeste
	var gt := t * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(hx - 8, 0, hz - 16))
	gt = _nivelar(gt, 4.5, 7.0)
	_volume(gt, Vector3.ZERO, Vector3(15, 4.2, 14), 7, Color(0.16, 0.5, 0.5), CONCRETO, 0.3, _predio("garagem", gt, Vector3.ZERO, Vector3(15, 4.2, 14), Color(0.16, 0.5, 0.5), 4.5, 1.25, 2.3))
	_volume(gt, Vector3(2.5, 4.2, -1), Vector3(9, 3.1, 10), 0, Color(0.93, 0.5, 0.3))
	sol.xf = gt
	sol.caixa(Vector3(-2.5, 0, 7.0), Vector3(6, 3.3, 0.16), Color(0.85, 0.82, 0.75))
	for k in 7:
		sol.caixa(Vector3(-2.5, 0.35 + k * 0.42, 7.05), Vector3(6, 0.05, 0.16), Color(0.55, 0.53, 0.5))
	sol.xf = Transform3D.IDENTITY
	_caixa_dagua(gt, Vector3(5, 7.3, -3))
	_placa(gt, Vector3(-2.5, 3.75, 7.2), "FAÍSCA MOTOS", 0.75, Color(1, 0.85, 0.3))
	_pegada(gt, Vector3.ZERO, Vector3(15, 0, 14), Color(0.95, 0.5, 0.25), 7.3)
	locais["casa"] = gt * Vector3(4.5, 0.1, 9.0)
	locais["casa_vaga"] = gt * Vector3(-2.5, 0.3, 12.0)
	frentes["casa"] = gt.basis.z
	# coreto e jardim no meio
	var ct := t * Transform3D(Basis.IDENTITY, Vector3(0, 0, hz - 14))
	sol.xf = ct
	sol.cilindro(Vector3.ZERO, 3.6, 3.6, 0.8, 8, Color(0.85, 0.8, 0.7))
	for k in 8:
		var a := TAU * k / 8.0
		sol.tubo(Vector3(cos(a) * 3.2, 0.8, sin(a) * 3.2), Vector3(cos(a) * 3.2, 3.8, sin(a) * 3.2), 0.09, 6, Color(0.95, 0.95, 0.9))
	sol.cilindro(Vector3(0, 3.8, 0), 4.1, 0.2, 1.9, 8, Color(0.14, 0.46, 0.46))
	sol.xf = Transform3D.IDENTITY
	_colide(ct, Vector3.ZERO, Vector3(5.6, 0.8, 5.6))
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		_arvore(ct * Vector3(cos(a) * 11, 0, sin(a) * 9), "ipe" if k % 2 == 0 else "coqueiro", 0.9)
		_inst("banco", ct * _tr(Vector3(cos(a) * 7, 0, sin(a) * 6), PI * 0.5 - a))


# ------------------------------------------------------------------ marcos

func _farol() -> void:
	var p := Vector2(Cidade.limite().position.x - 30.0, 60.0)
	var w := Cidade.warp(p)
	var o := Vector3(w.x, Cidade.terreno(p) - 0.4, w.y)
	var t := Transform3D(Basis.IDENTITY, o)
	t = Transform3D(Basis(Vector3.UP, PI * 0.5), o)
	sol.xf = t
	sol.cilindro(Vector3(0, -3, 0), 5.6, 5.5, 3.2, 20, Color(0.55, 0.5, 0.44))
	var claro := Color(0.95, 0.93, 0.88)
	var agua := Color(0.1, 0.5, 0.52)
	# primeiro anel com o vao da porta virado para a cidade
	var nq := 24
	for k in nq:
		var a0 := TAU * (k - 0.5) / nq
		var a1 := TAU * (k + 0.5) / nq
		var base := 2.3 if k == 0 or k == 1 or k == nq - 1 else 0.2
		var pa := Vector3(sin(a0) * 3.3, base, cos(a0) * 3.3)
		var pb := Vector3(sin(a1) * 3.3, base, cos(a1) * 3.3)
		sol.quad(pa, pb, Vector3(pb.x * 0.97, 3.4, pb.z * 0.97), Vector3(pa.x * 0.97, 3.4, pa.z * 0.97), claro)
	var r0 := 3.2
	for k in range(1, 8):
		var r1 := lerpf(3.2, 2.0, k / 7.0)
		sol.cilindro(Vector3(0, 0.2 + k * 3.2, 0), r0, r1, 3.2, 20, claro if k % 2 == 0 else agua, false)
		r0 = r1
	sol.cilindro(Vector3(0, 25.8, 0), 3.4, 3.4, 0.4, 20, Color(0.3, 0.3, 0.32))
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		sol.tubo(Vector3(cos(a) * 3.25, 26.2, sin(a) * 3.25), Vector3(cos(a) * 3.25, 27.2, sin(a) * 3.25), 0.04, 4, Color(0.3, 0.3, 0.32))
		sol.tubo(Vector3(cos(a) * 3.25, 27.2, sin(a) * 3.25), Vector3(cos(b) * 3.25, 27.2, sin(b) * 3.25), 0.05, 4, Color(0.3, 0.3, 0.32))
	sol.cilindro(Vector3(0, 26.2, 0), 1.5, 1.5, 2.6, 12, Color(1.0, 0.85, 0.5, 0.1))
	sol.cilindro(Vector3(0, 28.8, 0), 2.1, 0.2, 1.6, 14, Color(0.85, 0.3, 0.16))
	for s: float in [-1.0, 1.0]:
		sol.caixa(Vector3(s * 1.02, 0.2, 3.06), Vector3(0.75, 2.2, 0.2), claro)
	sol.xf = Transform3D.IDENTITY
	_predio("farol", t, Vector3(0, 0.2, 0), Vector3(5.6, 3.2, 6.3), claro, 0.0, 1.2, 2.1)
	predios[-1]["topo"] = t * Vector3(0, 26.3, 2.4)
	predios[-1]["escada"] = true
	for c: Array in [[3.2, 3.4, 25.8], [3.4, 25.8, 26.2], [1.5, 26.2, 28.8]]:
		var cil := CylinderShape3D.new()
		cil.radius = c[0]
		cil.height = c[2] - c[1]
		var cs := CollisionShape3D.new()
		cs.shape = cil
		cs.position = o + Vector3(0, (c[1] + c[2]) * 0.5, 0)
		corpo.add_child(cs)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		_colide(t * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO), Vector3(0, 26.2, 3.35), Vector3(1.35, 1.0, 0.1))
	locais["farol"] = o + Vector3(0, 28.0, 0)
	locais["farol_base"] = Vector3(o.x + 9, o.y + 0.9, o.z)
	_pegada(t, Vector3.ZERO, Vector3(8, 0, 8), Color(0.95, 0.4, 0.25), 27.0, 2.0)


func _cais() -> void:
	var l := Cidade.limite()
	for v: float in [-200.0, -90.0]:
		var p := Vector2(l.end.x + 22.0, v)
		var w := Cidade.warp(p)
		var t := Transform3D(Basis(Vector3.UP, giro_z(p)), Vector3(w.x, Cidade.terreno(p), w.y))
		sol.xf = t
		var c := Color(0.8, 0.3, 0.14)
		for s: Vector2 in [Vector2(-7, -8), Vector2(7, -8), Vector2(7, 8), Vector2(-7, 8)]:
			_trelica(Vector3(s.x, 0, s.y), Vector3(s.x, 24, s.y), 1.1, c)
		for s: float in [-8.0, 8.0]:
			sol.caixa(Vector3(0, 13, s), Vector3(15, 0.8, 0.8), c, 7)
			sol.caixa(Vector3(0, 24, s), Vector3(15, 1.0, 1.0), c, 7)
		_trelica(Vector3(-14, 25.5, -2), Vector3(38, 25.5, -2), 1.6, c)
		_trelica(Vector3(-14, 25.5, 2), Vector3(38, 25.5, 2), 1.6, c)
		sol.caixa(Vector3(-4, 25, 0), Vector3(7, 4, 5), Color(0.86, 0.84, 0.78), 7)
		sol.tubo(Vector3(24, 25, 0), Vector3(24, 12, 0), 0.08, 4, Color(0.2, 0.2, 0.2))
		sol.caixa(Vector3(24, 9.4, 0), Vector3(2.5, 2.6, 6.6), Color(0.14, 0.4, 0.5), 7)
		sol.xf = Transform3D.IDENTITY
		for s: Vector2 in [Vector2(-7, -8), Vector2(7, -8), Vector2(7, 8), Vector2(-7, 8)]:
			_colide(t, Vector3(s.x, 0, s.y), Vector3(1.6, 24, 1.6))
	# cargueiro atracado
	var p := Vector2(l.end.x + 52.0, -145.0)
	var w := Cidade.warp(p)
	var t := Transform3D(Basis(Vector3.UP, giro_z(p)), Vector3(w.x, Cidade.MAR, w.y))
	sol.xf = t
	var cas := Color(0.14, 0.2, 0.26)
	var an := []
	for k in 12:
		var z := lerpf(-52, 46, k / 11.0)
		var b := 9.0 * (1.0 - pow(clampf((k - 7) / 4.0, 0, 1), 2.0) * 0.96)
		an.append(PackedVector3Array([Vector3(-b * 0.8, -2, z), Vector3(b * 0.8, -2, z), Vector3(b, 6.0 + maxf(0, k - 8) * 0.6, z), Vector3(-b, 6.0 + maxf(0, k - 8) * 0.6, z)]))
	an.reverse()
	sol.aneis(an, cas)
	sol.quad(Vector3(-7.2, -2, -52), Vector3(-9, 6, -52), Vector3(9, 6, -52), Vector3(7.2, -2, -52), cas)
	sol.quad(Vector3(7.2, -2, -52), Vector3(9, 6, -52), Vector3(-9, 6, -52), Vector3(-7.2, -2, -52), cas)
	sol.caixa(Vector3(0, 6, -42), Vector3(15, 11, 9), Color(0.92, 0.9, 0.84))
	sol.caixa(Vector3(0, 17, -42), Vector3(17, 2.4, 7), Color(0.92, 0.9, 0.84), 7)
	sol.cilindro(Vector3(0, 19, -44), 1.8, 1.5, 5, 12, Color(0.85, 0.35, 0.16))
	sol.xf = Transform3D.IDENTITY
	var cores: Array[Color] = [Color(0.72, 0.26, 0.16), Color(0.14, 0.4, 0.5), Color(0.85, 0.6, 0.18), Color(0.3, 0.45, 0.32)]
	for i in 6:
		for j in 7:
			for k in rng.randi_range(1, 3):
				_conteiner(t, Vector3(-6.5 + i * 2.6, 6 + k * 2.6 - 2.6, -30 + j * 7), cores[rng.randi() % 4])
	_colide(t, Vector3(0, -4, -3), Vector3(17, 10, 98))


func _mirante() -> void:
	var n := Vector2(-330, -240)
	var o := _v(n + Vector2(13, 13), Cidade.MEIO_FIO)
	var t := Transform3D(Basis(Vector3.UP, giro_x(n)), o)
	sol.xf = t
	_trelica(Vector3(0, 0, 0), Vector3(0, 30, 0), 1.6, Color(0.9, 0.9, 0.88))
	for k in 3:
		sol.bola(Vector3(0.9, 14 + k * 5, 0.9), Vector3(1.0, 1.0, 0.35), 10, 6, Color(0.93, 0.93, 0.9))
	sol.bola(Vector3(0, 30.4, 0), Vector3.ONE * 0.4, 8, 5, Color(1, 0.12, 0.05, 0.0))
	sol.xf = Transform3D.IDENTITY
	_colide(t, Vector3.ZERO, Vector3(1.9, 30, 1.9))
	locais["mirante"] = _v(n, 0.3)
	locais["radio"] = t * Vector3(-3, 0.2, -3)


func _praia() -> void:
	var l := Cidade.limite()
	var u := l.position.x + 12.0
	while u < l.end.x - 10.0:
		var p := Vector2(u + rng.randf_range(-2, 2), l.end.y - 1.6)
		_arvore(_v(p, Cidade.MEIO_FIO), "coqueiro", 1.1)
		if rng.randf() < 0.6:
			var p2 := Vector2(u + rng.randf_range(2, 9), l.end.y + rng.randf_range(4, 16))
			var w2 := Cidade.warp(p2)
			_arvore(Vector3(w2.x, Cidade.terreno(p2) - 0.1, w2.y), "coqueiro", 1.0)
		for _k in 2:
			if rng.randf() < 0.75:
				var p3 := Vector2(u + rng.randf_range(-5, 12), l.end.y + rng.randf_range(16, 38))
				var w3 := Cidade.warp(p3)
				var o := Vector3(w3.x, Cidade.terreno(p3), w3.y)
				_inst("guardasol", _tr(o, rng.randf() * TAU), CORES_MORRO[rng.randi() % CORES_MORRO.size()])
				_inst("cadeira", _tr(o + Vector3(1.3, 0, 0.5), PI + rng.randf_range(-0.4, 0.4)), CORES_MORRO[rng.randi() % CORES_MORRO.size()])
		u += 15.0
	for k in 7:
		var p := Vector2(-370 + k * 125, l.end.y + 5.0)
		var w := Cidade.warp(p)
		var t := Transform3D(Basis(Vector3.UP, giro_x(p) + PI), Vector3(w.x, Cidade.terreno(p) - 0.1, w.y))
		_quiosque(t, k)
	# trapiche
	var q := Vector2(-60, l.end.y + 20.0)
	for k in 12:
		var a := Vector2(q.x, q.y + k * 7.0)
		var w := Cidade.warp(a)
		var t := Transform3D(Basis(Vector3.UP, giro_z(a)), Vector3(w.x, 0.3, w.y))
		sol.xf = t
		for i in 7:
			sol.caixa(Vector3(0, 0, -3 + i * 1.0), Vector3(5, 0.18, 0.88), Color(0.52, 0.38, 0.26) if i % 2 == 0 else Color(0.47, 0.34, 0.23), 7)
		for s: float in [-2.3, 2.3]:
			sol.cilindro(Vector3(s, -6, 0), 0.18, 0.18, 7.1, 7, Color(0.36, 0.26, 0.19))
			sol.caixa(Vector3(s, 1.0, 0), Vector3(0.1, 0.1, 7), Color(0.85, 0.8, 0.7), 7)
		sol.xf = Transform3D.IDENTITY
		_colide(t, Vector3(0, -0.2, 0), Vector3(5, 0.38, 7.1))
	var tp := Vector3(Cidade.warp(q + Vector2(0, 74)).x, 0.6, Cidade.warp(q + Vector2(0, 74)).y)
	locais["trapiche"] = tp
	locais["orla"] = _v(Vector2(-60, Cidade.ZL[-1]), 0.3)


func _quiosque(t: Transform3D, k: int) -> void:
	var cor: Color = CORES_MORRO[k % CORES_MORRO.size()]
	sol.xf = t
	sol.caixa(Vector3(0, 0, 0), Vector3(6, 1.1, 4), cor, 1)
	sol.caixa(Vector3(0, 1.1, 0), Vector3(6.4, 0.12, 4.5), Color(0.9, 0.86, 0.76), 7)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		sol.caixa(Vector3(s.x * 2.8, 1.1, s.y * 1.8), Vector3(0.18, 1.7, 0.18), Color(0.42, 0.28, 0.18))
	sol.cilindro(Vector3(0, 2.7, 0), 4.9, 0.3, 1.9, 10, Color(0.66, 0.5, 0.28), false)
	sol.cilindro(Vector3(0, 2.45, 0), 5.1, 4.9, 0.3, 10, Color(0.56, 0.42, 0.24), false)
	sol.xf = Transform3D.IDENTITY
	_colide(t, Vector3.ZERO, Vector3(6, 2.8, 4))
	_placa(t, Vector3(0, 2.15, 2.35), ["COCO GELADO", "PASTEL", "CALDO DE CANA", "AÇAÍ", "TAPIOCA", "PEIXE FRITO", "SUCOS"][k % 7], 0.55, Color(1, 1, 0.95), cor.darkened(0.35), 5.4)
	for i in 2:
		_inst("mesa", t * _tr(Vector3(-3.5 + i * 7.0, 0, 5.5), 0), cor)
	_pegada(t, Vector3.ZERO, Vector3(7, 0, 6), cor, 2.7, 1.9)


# ------------------------------------------------------------------ mobiliario urbano

func _mobiliario() -> void:
	for ei in cidade.arestas.size():
		var e: Dictionary = cidade.arestas[ei]
		var a: Vector2 = cidade.nos[e.a]
		var b: Vector2 = cidade.nos[e.b]
		var d := (b - a).normalized()
		var lado := Vector2(-d.y, d.x)
		var p0 := a + d * (cidade.recuo(e, e.a) + 8.0)
		var comp := p0.distance_to(b - d * (cidade.recuo(e, e.b) + 8.0))
		var m: float = e.larg * 0.5
		for s: float in [-1.0, 1.0]:
			var meio := (a + b) * 0.5 + lado * s * (m + 3.0)
			var tipo := "C"
			for q in cidade.quarteiroes:
				if (q.r as Rect2).has_point(meio):
					tipo = q.tipo
					break
			var x := 4.0 + (14.0 if s > 0 else 0.0)
			while x < comp:
				var p := p0 + d * x + lado * s * (m + 0.7)
				var w := _v(p, Cidade.MEIO_FIO)
				var w_rua := _v(p - lado * s * 2.0)
				var yaw := atan2(w_rua.x - w.x, w_rua.z - w.z)
				_inst("poste", _tr(w, yaw))
				var mancha := _v(p - lado * s * 2.6, 0.07)
				var fr := (_v(p - lado * s * 2.6 + d, 0.07) - _v(p - lado * s * 2.6 - d, 0.07)).normalized()
				var dx := (_v(p, 0.0) - _v(p - lado * s * 4.0, 0.0)).normalized()
				_inst("mancha", Transform3D(Basis(dx, fr.cross(dx).normalized() if fr.cross(dx).y > 0 else -fr.cross(dx).normalized(), fr).scaled_local(Vector3(15, 1, 15)), mancha), Color(1.0, 0.72, 0.4))
				# coisas entre os postes
				for k in 2:
					var pp := p + d * (6.5 + k * 8.0)
					if p0.distance_to(pp) > comp:
						continue
					var wp := _v(pp, Cidade.MEIO_FIO)
					var o := rng.randf()
					if tipo in ["C", "O", "K", "B"] and o < 0.42:
						_arvore(wp, "coqueiro" if tipo == "O" else ("ipe" if rng.randf() < 0.25 else "arvore"), 0.8)
					elif tipo == "R" and o < 0.3:
						_arvore(wp, "arvore", 0.75)
					elif o < 0.5: _inst("lixeira", _tr(wp, yaw), Color(0.95, 0.5, 0.12))
					elif o < 0.56: _inst("hidrante", _tr(wp, yaw), Color(0.9, 0.16, 0.12))
					elif o < 0.63: _inst("telefone", _tr(wp, yaw + PI), Color(0.1, 0.5, 0.75))
					elif o < 0.7: _inst("banca", _tr(_v(pp + lado * s * 0.7, Cidade.MEIO_FIO), yaw), CORES_MORRO[rng.randi() % 8])
					elif o < 0.76: _inst("saco", _tr(wp, rng.randf() * 6.0))
				x += 30.0
			# carros estacionados junto ao meio-fio das ruas pequenas
			if e.faixas == 1 and tipo in ["R", "C", "I", "O"]:
				for _k in 2:
					if rng.randf() < 0.45:
						var xx := rng.randf_range(6.0, comp - 6.0)
						var pv := p0 + d * xx + lado * s * (m - 1.05)
						var dir := d * s
						var w1 := _v(pv - dir)
						var w2 := _v(pv + dir)
						vagas.append({"t": Transform3D(Basis.looking_at(w2 - w1, Vector3.UP), _v(pv, 0.35))})


func _semaforos() -> void:
	for no in cidade.nos.size():
		if not cidade.tem_semaforo(no):
			continue
		for ei: int in cidade.vizinhos[no]:
			var e: Dictionary = cidade.arestas[ei]
			var a: Vector2 = cidade.nos[no]
			var d := ((cidade.nos[cidade.outro(e, no)] as Vector2) - a).normalized()
			var vem := -d
			var dir := Vector2(-vem.y, vem.x)
			var p: Vector2 = a + d * (cidade.recuo(e, no) + 5.6) + dir * (e.larg * 0.5 + 0.6)
			var w := _v(p, Cidade.MEIO_FIO)
			var fr := _v(p + d) - _v(p)
			var yaw := atan2(fr.x, fr.z)
			_inst("semaforo", _tr(w, yaw))
			for k in 3:
				var t := _tr(w, yaw) * Transform3D(Basis.IDENTITY, Vector3(-3.3, 5.95 - k * 0.42, 0.23))
				_inst("lente", t, Color(cidade.defasagem(no), 1.0 if e.horiz else 0.0, 2 - k))


func _fios() -> void:
	sol = Malha.new()
	fach = Malha.new()
	var cor := Color(0.07, 0.07, 0.08)
	for e in cidade.arestas:
		var a: Vector2 = cidade.nos[e.a]
		var b: Vector2 = cidade.nos[e.b]
		var q := cidade.quarteirao_em(Cidade.warp((a + b) * 0.5 + Vector2(6, 6)))
		if not (q.get("tipo", "") in ["R", "M", "I", "P"]) or e.larg > 14.0:
			continue
		var d := (b - a).normalized()
		var lado := Vector2(-d.y, d.x)
		var p0: Vector2 = a + d * 12.0 + lado * (e.larg * 0.5 + 1.1)
		var comp := a.distance_to(b) - 24.0
		var qt := maxi(1, roundi(comp / 27.0))
		var tops := []
		for i in qt + 1:
			var w := _v(p0 + d * comp * i / qt, Cidade.MEIO_FIO)
			var yaw := atan2(d.x, d.y)
			_inst("poste_fio", _tr(w, yaw))
			tops.append(w)
		for i in qt:
			for k in 3:
				var off := Vector3(lado.x, 0, lado.y) * (-0.8 + k * 0.8) + Vector3(0, 8.05 if k < 2 else 7.1, 0)
				var pa: Vector3 = tops[i] + off
				var pb: Vector3 = tops[i + 1] + off
				var ant := pa
				for s in range(1, 6):
					var f := s / 5.0
					var pt := pa.lerp(pb, f) - Vector3(0, sin(f * PI) * 0.75, 0)
					var g := Vector3(0, 0.035, 0)
					sol.quad(ant - g, pt - g, pt + g, ant + g, cor)
					sol.quad(pt - g, ant - g, ant + g, pt + g, cor)
					ant = pt
	_fechar_malha("fios")


func _multimalhas() -> void:
	moldes = Objetos.criar_todos()
	var mat_lente := _mat("res://shaders/semaforo.gdshader")
	for tipo: String in instancias:
		var grupos := {}
		for it in instancias[tipo]:
			var o: Vector3 = it.t.origin
			var k := Vector2i(floori(o.x / 240.0), floori(o.z / 240.0))
			if not grupos.has(k):
				grupos[k] = []
			grupos[k].append(it)
		for k: Vector2i in grupos:
			var l: Array = grupos[k]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = tipo != "lente"
			mm.use_custom_data = tipo == "lente"
			mm.mesh = moldes[tipo]
			mm.instance_count = l.size()
			for i in l.size():
				mm.set_instance_transform(i, l[i].t)
				if tipo == "lente":
					mm.set_instance_custom_data(i, l[i].cor)
				else:
					mm.set_instance_color(i, l[i].cor)
				if l[i].has("predio"):
					predios[l[i].predio].folhas.append({"mm": mm, "i": i, "t": l[i].t, "tipo": tipo})
				if tipo in Objetos.QUEBRAVEIS:
					var o: Vector3 = l[i].t.origin
					var c := Vector2i(floori(o.x / 12.0), floori(o.z / 12.0))
					if not quebraveis.has(c):
						quebraveis[c] = []
					quebraveis[c].append({"tipo": tipo, "mm": mm, "i": i, "p": o, "vivo": true, "t": l[i].t, "cor": l[i].cor})
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d_%d" % [tipo, k.x, k.y]
			mi.multimesh = mm
			if tipo == "mancha":
				mi.material_override = mat_clarao
			elif tipo == "lente":
				mi.material_override = mat_lente
			else:
				mi.material_override = mat_solido
			if tipo in ["mancha", "lente", "cadeira", "saco", "mesa"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var alc: float = Objetos.ALCANCE.get(tipo, 0.0)
			if alc > 0.0:
				mi.visibility_range_end = alc + 170.0
			add_child(mi)
	instancias.clear()
