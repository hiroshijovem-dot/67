class_name Interior
extends Node3D
## Um andar por dentro: paredes, moveis com colisao, luz, moradores e coisas para mexer.
## Nasce quando o jogador chega perto da porta e some quando ele vai embora. A semente e o numero
## do predio e do andar, entao a mesma casa tem sempre os mesmos moveis.

const TECIDOS: Array[Color] = [Color(0.78, 0.3, 0.22), Color(0.16, 0.45, 0.5), Color(0.86, 0.64, 0.24), Color(0.36, 0.42, 0.6), Color(0.42, 0.55, 0.32), Color(0.62, 0.36, 0.48), Color(0.72, 0.66, 0.56)]
const PAREDES: Array[Color] = [Color(0.93, 0.89, 0.8), Color(0.74, 0.86, 0.84), Color(0.95, 0.84, 0.68), Color(0.84, 0.87, 0.74), Color(0.9, 0.78, 0.72), Color(0.86, 0.86, 0.9)]
const MADEIRAS: Array[Color] = [Color(0.62, 0.43, 0.28), Color(0.5, 0.34, 0.24), Color(0.74, 0.56, 0.38), Color(0.87, 0.84, 0.78)]
const BRANCO := Color(0.94, 0.94, 0.92)
const ACO := Color(0.66, 0.68, 0.7)
const ESCURO := Color(0.2, 0.2, 0.23)

var d: Dictionary              # registro do predio, ver Construtor._predio
var andar := 0
var vol: Dictionary            # volume solido que este andar ocupa
var lar := false               # casa ou apartamento de alguem
var r := RandomNumberGenerator.new()
var x0 := 0.0                  # retangulo util, em coordenadas do lote
var x1 := 0.0
var z0 := 0.0
var z1 := 0.0
var y0 := 0.0
var y1 := 0.0
var moveis := {}               # nome -> quantos; os testes conferem se a casa esta completa
var pontos: Array[Dictionary] = []   # {p, raio, txt, faz, t (segurar)}
var gente: Array[Pedestre] = []
var chegada := Transform3D.IDENTITY  # onde a pessoa aparece ao vir de escada ou elevador
var corpo := StaticBody3D.new()
var m := Malha.new()
var vidro := Malha.new()
var porta: Node3D
var porta_forma: CollisionShape3D
var porta_k := 0.0
var porta_alvo := 0.0
var trancada := false
var madeira: Color
var tecido: Color
var parede: Color
# lar: eixo que cruza a casa a partir da porta (u) espelhado conforme o lado maior
var s := 1.0
var px := 0.0
var tv: MeshInstance3D
var tv_ligada := false
# reacao a intruso
var susto := 0.0
var aviso := 0
var t_alerta := 0.0
var achado := 0


func montar(reg: Dictionary, n: int) -> void:
	d = reg
	andar = n
	r.seed = hash(int(d.id) * 97 + n * 13 + 5)
	madeira = MADEIRAS[r.randi() % MADEIRAS.size()]
	tecido = TECIDOS[r.randi() % TECIDOS.size()]
	parede = PAREDES[r.randi() % PAREDES.size()]
	transform = d.t
	var k := n
	for v: Dictionary in d.vols:
		var q := maxi(1, roundi(v.tam.y / v.pe))
		if k < q:
			vol = v
			y0 = v.p.y + k * v.pe + (0.04 if n == 0 else 0.08)
			y1 = v.p.y + (k + 1) * v.pe - 0.12
			break
		k -= q
	if d.tipo in ["casa", "igreja"] and n == Interiores.pisos(d) - 1:
		y1 -= 0.3        # o forro do telhado desce um pouco
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	px = d.px
	lar = d.tipo in ["casa", "barraco"] or (n > 0 and not d.get("escritorio", false))
	if lar:
		_retangulo(10.6, 10.4)
		_lar(d.tipo != "casa" or n == 0)
	elif n > 0:
		_retangulo(16.0, 13.0)
		_escritorio()
	else:
		match d.tipo:
			"torre", "orla": _retangulo(13.0, 10.5); _portaria()
			"sobrado", "boteco": _retangulo(12.0, 10.5); _comercio()
			"galpao": _retangulo(26.0, 24.0); _galpao()
			"igreja": _retangulo(10.3, 23.4); _igreja()
			"garagem": _retangulo(14.4, 10.8); _garagem()
			"obra": _retangulo(6.4, 3.5); _obra()
			"farol": _farol()
	m.xf = Transform3D.IDENTITY
	var mi := MeshInstance3D.new()
	mi.mesh = m.malha()
	mi.material_override = Interiores.mat_dentro()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if not vidro.vazio():
		var g := MeshInstance3D.new()
		g.mesh = vidro.malha()
		g.material_override = Interiores.mat_vidro()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
	add_child(corpo)


# ------------------------------------------------------------------ casca

func _retangulo(lmax: float, pmax: float) -> void:
	var mg := 0.25 if andar == 0 or d.tipo == "barraco" or d.tipo == "casa" else 0.45
	var a: float = vol.p.x - vol.tam.x * 0.5 + mg
	var b: float = vol.p.x + vol.tam.x * 0.5 - mg
	z1 = vol.p.z + vol.tam.z * 0.5 - mg
	z0 = maxf(vol.p.z - vol.tam.z * 0.5 + mg, z1 - pmax)
	if andar > 0:
		# em cima nao tem porta da rua: o plano fica no meio do andar
		var w := minf(b - a, lmax)
		x0 = vol.p.x - w * 0.5
		x1 = x0 + w
		s = 1.0 if r.randf() < 0.5 or d.tipo in ["casa", "barraco"] else -1.0
		px = x0 + w * 0.32 if s > 0.0 else x1 - w * 0.32
		if d.tipo in ["casa", "barraco"]:
			s = 1.0 if d.px < d.p.x else -1.0
			px = x0 + w * 0.32 if s > 0.0 else x1 - w * 0.32
		return
	s = 1.0 if b - px > px - a else -1.0
	var perto := minf(px - a if s > 0.0 else b - px, lmax * (0.33 if lar else 0.5))
	var longe := minf(b - px if s > 0.0 else px - a, lmax - perto)
	x0 = px - (perto if s > 0.0 else longe)
	x1 = px + (longe if s > 0.0 else perto)


## Forma de colisao, em coordenadas do lote (ou do movel que esta sendo desenhado).
func _cx(p: Vector3, tam: Vector3, xf := Transform3D.IDENTITY) -> CollisionShape3D:
	var b := BoxShape3D.new()
	b.size = tam.max(Vector3.ONE * 0.02)
	var c := CollisionShape3D.new()
	c.shape = b
	c.transform = xf * Transform3D(Basis.IDENTITY, p + Vector3(0, tam.y * 0.5, 0))
	corpo.add_child(c)
	return c


func _entre(ax: float, bx: float, ay: float, by: float, az: float, bz: float) -> void:
	if bx - ax > 0.01 and by - ay > 0.01 and bz - az > 0.01:
		_cx(Vector3((ax + bx) * 0.5, ay, (az + bz) * 0.5), Vector3(bx - ax, by - ay, bz - az))


## Preenche o volume do predio em volta da sala, para ninguem atravessar por fora nem por dentro.
func _cercar(com_porta: bool) -> void:
	var a: Vector3 = vol.p - Vector3(vol.tam.x * 0.5, 3.0 if andar == 0 else 0.0, vol.tam.z * 0.5)
	var b: Vector3 = vol.p + Vector3(vol.tam.x * 0.5, vol.tam.y, vol.tam.z * 0.5)
	_entre(a.x, b.x, a.y, y0, a.z, b.z)
	_entre(a.x, b.x, y1, b.y, a.z, b.z)
	_entre(a.x, x0, y0, y1, a.z, b.z)
	_entre(x1, b.x, y0, y1, a.z, b.z)
	_entre(x0, x1, y0, y1, a.z, z0)
	if com_porta:
		var p0: float = px - d.pl * 0.5
		var p1: float = px + d.pl * 0.5
		_entre(x0, p0, y0, y1, z1, b.z)
		_entre(p1, x1, y0, y1, z1, b.z)
		_entre(p0, p1, vol.p.y + d.ph, y1, z1, b.z)
	else:
		_entre(x0, x1, y0, y1, z1, b.z)


## Parede vista do lado de dentro, de a ate b (x, z), com vaos [ini, fim, y baixo, y alto] medidos a partir de a.
func _pano(a: Vector2, b: Vector2, ya: float, yb: float, cor: Color, vaos: Array = []) -> void:
	var comp := a.distance_to(b)
	var dir := (b - a) / comp
	var q := func(u0: float, u1: float, h0: float, h1: float) -> void:
		if u1 - u0 < 0.01 or h1 - h0 < 0.01:
			return
		var p := a + dir * u0
		var o := a + dir * u1
		m.quad(Vector3(p.x, h0, p.y), Vector3(o.x, h0, o.y), Vector3(o.x, h1, o.y), Vector3(p.x, h1, p.y), cor)
	var u := 0.0
	for v: Array in vaos:
		q.call(u, v[0], ya, yb)
		q.call(v[0], v[1], ya, v[2])
		q.call(v[0], v[1], v[3], yb)
		u = v[1]
	q.call(u, comp, ya, yb)


func _casca(com_porta: bool, piso_a: Color, piso_b: Color, lado := 0.9, janelas: Array = [], teto := Color(0.95, 0.94, 0.9)) -> void:
	_cercar(com_porta)
	var n := Vector2(x0, z1)
	_pano(n, Vector2(x0, z0), y0, y1, parede)
	_pano(Vector2(x0, z0), Vector2(x1, z0), y0, y1, parede)
	_pano(Vector2(x1, z0), Vector2(x1, z1), y0, y1, parede)
	# parede da frente: a fachada so existe do lado de fora, entao pelo vao da janela da para ver a rua
	var vs: Array = []
	for j: Array in janelas:
		vs.append([x1 - j[1], x1 - j[0], y0 + j[2], y0 + j[3]])
		_janela(j[0], j[1], y0 + j[2], y0 + j[3])
	var zf: float = vol.p.z + vol.tam.z * 0.5
	if com_porta:
		vs.append([x1 - px - d.pl * 0.5, x1 - px + d.pl * 0.5, y0, vol.p.y + d.ph])
		for l: float in [-1.0, 1.0]:
			m.caixa(Vector3(px + l * (d.pl * 0.5 + 0.05), y0, (z1 + zf) * 0.5), Vector3(0.1, d.ph - y0 + vol.p.y, zf - z1 + 0.04), BRANCO)
		m.caixa(Vector3(px, vol.p.y + d.ph, (z1 + zf) * 0.5), Vector3(d.pl + 0.2, 0.1, zf - z1 + 0.04), BRANCO, 7)
		m.quad(Vector3(px - d.pl * 0.5, y0, zf), Vector3(px + d.pl * 0.5, y0, zf), Vector3(px + d.pl * 0.5, y0, z1), Vector3(px - d.pl * 0.5, y0, z1), piso_a.darkened(0.2))
	vs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_pano(Vector2(x1, z1), Vector2(x0, z1), y0, y1, parede, vs)
	# rodape
	var rp := parede.darkened(0.45)
	m.caixa(Vector3((x0 + x1) * 0.5, y0, z0 + 0.015), Vector3(x1 - x0, 0.1, 0.03), rp)
	for x: float in [x0 + 0.015, x1 - 0.015]:
		m.caixa(Vector3(x, y0, (z0 + z1) * 0.5), Vector3(0.03, 0.1, z1 - z0), rp)
	_piso(x0, x1, z0, z1, piso_a, piso_b, lado, 0.0)
	m.quad(Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), teto)


func _piso(ax: float, bx: float, az: float, bz: float, ca: Color, cb: Color, lado: float, dy: float) -> void:
	var nx := maxi(1, roundi((bx - ax) / lado))
	var nz := maxi(1, roundi((bz - az) / lado))
	m.xf = Transform3D.IDENTITY
	m.extra = Vector2(0.08, 0)
	for i in nx:
		for j in nz:
			var a := lerpf(ax, bx, float(i) / nx)
			var b := lerpf(ax, bx, float(i + 1) / nx)
			var c := lerpf(az, bz, float(j) / nz)
			var e := lerpf(az, bz, float(j + 1) / nz)
			var y := y0 + dy
			m.quad(Vector3(a, y, e), Vector3(b, y, e), Vector3(b, y, c), Vector3(a, y, c), ca if (i + j) % 2 == 0 else cb)
	m.extra = Vector2.ZERO


func _janela(a: float, b: float, ya: float, yb: float) -> void:
	var z := z1 + 0.06
	var c := BRANCO
	for y: float in [ya - 0.05, yb]:
		m.caixa(Vector3((a + b) * 0.5, y, z), Vector3(b - a + 0.14, 0.06, 0.2), c, 7)
	var n := maxi(2, roundi((b - a) / 1.2))
	for k in n + 1:
		m.caixa(Vector3(lerpf(a, b, float(k) / n), ya, z), Vector3(0.05, yb - ya, 0.12), c)
	vidro.quad(Vector3(b, ya, z), Vector3(a, ya, z), Vector3(a, yb, z), Vector3(b, yb, z), Color(0.75, 0.9, 0.95))
	if lar:
		for k: float in [a - 0.12, b + 0.12]:
			m.caixa(Vector3(k, maxf(y0 + 0.1, ya - 0.35), z1 - 0.07), Vector3(0.36, yb - maxf(y0 + 0.1, ya - 0.35) + 0.15, 0.07), tecido.lightened(0.25))
		m.tubo(Vector3(a - 0.35, yb + 0.17, z1 - 0.07), Vector3(b + 0.35, yb + 0.17, z1 - 0.07), 0.018, 5, madeira)


func _luz(x: float, z: float, alcance := 7.0, forca := 1.5, cor := Color(1.0, 0.9, 0.74)) -> void:
	m.xf = Transform3D.IDENTITY
	m.cilindro(Vector3(x, y1 - 0.09, z), 0.2, 0.2, 0.09, 12, Color(1.0, 0.94, 0.8, 0.25))
	m.disco_baixo(Vector3(x, y1 - 0.09, z), 0.2, 12, Color(1.0, 0.94, 0.8, 0.1))
	var l := OmniLight3D.new()
	l.light_color = cor
	l.light_energy = forca
	l.omni_range = alcance
	l.omni_attenuation = 0.9
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 26.0
	l.distance_fade_length = 8.0
	l.position = Vector3(x, y1 - 0.55, z)
	add_child(l)


# ------------------------------------------------------------------ moveis: origem no chao, encostados em z = 0, de frente para +z

func _poe(nome: String, x: float, z: float, yaw := 0.0, dy := 0.0) -> void:
	m.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y0 + dy, z))
	if nome != "":
		moveis[nome] = moveis.get(nome, 0) + 1


func _b(p: Vector3, tam: Vector3, cor: Color, faces := 3, topo := Color(0, 0, 0, 0)) -> void:
	if topo.a > 0.0:
		m.caixa(p, tam, cor, faces & ~2)
		m.caixa(p, tam, topo, 2)
	else:
		m.caixa(p, tam, cor, faces)


func _solido(p: Vector3, tam: Vector3) -> void:
	_cx(p, tam, m.xf)


func _ponto(txt: String, faz: Callable, local := Vector3(0, 0, 0.8), raio := 1.1, segurar := 0.0) -> Dictionary:
	var q := {"p": (d.t as Transform3D) * (m.xf * local), "raio": raio, "txt": txt, "faz": faz, "t": segurar}
	pontos.append(q)
	return q


func sofa(x: float, z: float, yaw: float, larg := 2.0) -> void:
	_poe("sofa", x, z, yaw)
	var c := tecido
	_b(Vector3(0, 0.08, 0.47), Vector3(larg, 0.34, 0.86), c.darkened(0.15))
	_b(Vector3(0, 0.3, 0.13), Vector3(larg, 0.52, 0.22), c)
	for k: float in [-1.0, 1.0]:
		_b(Vector3(k * (larg * 0.5 - 0.09), 0.08, 0.47), Vector3(0.18, 0.54, 0.88), c)
	var n := maxi(1, roundi(larg / 0.9))
	for i in n:
		var w := (larg - 0.4) / n
		_b(Vector3(-larg * 0.5 + 0.2 + w * (i + 0.5), 0.42, 0.52), Vector3(w - 0.03, 0.1, 0.7), c.lightened(0.08))
	m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(larg * 0.3, 0.52, 0.34))
	_b(Vector3.ZERO, Vector3(0.38, 0.36, 0.1), TECIDOS[r.randi() % TECIDOS.size()].lightened(0.2), 7)
	m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(larg * 0.3, 0.52, 0.34)).affine_inverse()
	_solido(Vector3(0, 0, 0.45), Vector3(larg, 0.6, 0.86))


func televisao(x: float, z: float, yaw: float) -> void:
	_poe("tv", x, z, yaw)
	_b(Vector3(0, 0, 0.21), Vector3(1.5, 0.46, 0.4), madeira, 3, madeira.lightened(0.12))
	for i in 3:
		_b(Vector3(-0.49 + i * 0.49, 0.08, 0.415), Vector3(0.44, 0.3, 0.02), madeira.darkened(0.25))
	_b(Vector3(0, 0.46, 0.18), Vector3(0.4, 0.05, 0.2), ESCURO)
	_b(Vector3(0, 0.52, 0.16), Vector3(1.24, 0.72, 0.06), ESCURO)
	_b(Vector3(-0.58, 0.46, 0.25), Vector3(0.14, 0.3, 0.14), TECIDOS[r.randi() % TECIDOS.size()])
	_solido(Vector3(0, 0, 0.21), Vector3(1.5, 1.2, 0.4))
	tv = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.16, 0.64)
	tv.mesh = q
	tv.material_override = Interiores.mat_tela()
	tv.transform = m.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.88, 0.195))
	tv.visible = false
	tv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tv)
	_ponto("Ligar a TV", _tv, Vector3(0, 0, 1.0), 0.9)


func _tv() -> void:
	tv_ligada = not tv_ligada
	tv.visible = tv_ligada
	Som.em("clique", tv.global_position, -4.0)
	for q in pontos:
		if q.txt.ends_with("a TV"):
			q.txt = "Desligar a TV" if tv_ligada else "Ligar a TV"
	if tv_ligada:
		var ns: Array = Jogo.hud.posts
		var t: String = ns[r.randi() % ns.size()].txt if not ns.is_empty() else "Sol forte e mar calmo em toda a Baía do Caju."
		var l := Label3D.new()
		l.text = "JORNAL DA BAÍA\n" + t
		l.font = load("res://fontes/barlow.woff2")
		l.font_size = 40
		l.pixel_size = 0.0021
		l.width = 500.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position = Vector3(0, 0, 0.01)
		l.modulate = Color(1, 0.98, 0.9)
		l.outline_size = 6
		for c in tv.get_children():
			c.queue_free()
		tv.add_child(l)


func mesa(x: float, z: float, yaw: float, larg := 1.4, prof := 0.8, cadeiras := 4) -> void:
	_poe("mesa", x, z, yaw)
	_b(Vector3(0, 0.71, 0), Vector3(larg, 0.05, prof), madeira.lightened(0.1), 7)
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			_b(Vector3(a * (larg * 0.5 - 0.07), 0, b * (prof * 0.5 - 0.07)), Vector3(0.06, 0.71, 0.06), madeira)
	m.cilindro(Vector3(0, 0.76, 0), 0.09, 0.15, 0.1, 10, Color(0.85, 0.5, 0.25))
	for i in 3:
		m.bola(Vector3(cos(i * 2.1) * 0.06, 0.88, sin(i * 2.1) * 0.06), Vector3.ONE * 0.055, 7, 5, [Color(0.95, 0.6, 0.15), Color(0.85, 0.22, 0.15), Color(0.95, 0.85, 0.25)][i])
	_solido(Vector3.ZERO, Vector3(larg, 0.76, prof))
	var base := m.xf
	for i in cadeiras:
		var lado := -1.0 if i % 2 == 0 else 1.0
		var dx := 0.0 if cadeiras <= 2 else (larg * 0.24) * (-1.0 if i < 2 else 1.0)
		var o := base * Transform3D(Basis(Vector3.UP, 0.0 if lado < 0.0 else PI), Vector3(dx, 0, lado * (prof * 0.5 + 0.18)))
		cadeira(o)
	m.xf = base


func cadeira(o: Transform3D, cor := Color(0, 0, 0, 0)) -> void:
	m.xf = o
	var c := cor if cor.a > 0.0 else madeira
	_b(Vector3(0, 0.42, 0), Vector3(0.42, 0.05, 0.42), tecido if cor.a == 0.0 else cor, 7)
	_b(Vector3(0, 0.47, -0.19), Vector3(0.42, 0.45, 0.04), c, 7)
	for a: float in [-0.18, 0.18]:
		for b: float in [-0.18, 0.18]:
			_b(Vector3(a, 0, b), Vector3(0.04, 0.42, 0.04), c)
	moveis["cadeira"] = moveis.get("cadeira", 0) + 1


func geladeira(x: float, z: float, yaw: float) -> void:
	_poe("geladeira", x, z, yaw)
	var c: Color = [BRANCO, ACO, Color(0.75, 0.25, 0.2), Color(0.55, 0.75, 0.72)][r.randi() % 4]
	m.extra = Vector2(0.5, 0)
	_b(Vector3(0, 0.05, 0.3), Vector3(0.64, 1.7, 0.58), c)
	m.extra = Vector2.ZERO
	_b(Vector3(0, 1.2, 0.595), Vector3(0.64, 0.02, 0.01), c.darkened(0.5))
	for y: float in [0.75, 1.3]:
		_b(Vector3(-0.25, y, 0.61), Vector3(0.03, 0.32, 0.04), ACO.darkened(0.3))
	for i in 3:
		_b(Vector3(0.02 + (i % 2) * 0.14, 1.35 + i * 0.09, 0.594), Vector3(0.06, 0.05, 0.01), TECIDOS[(i + int(d.id)) % TECIDOS.size()])
	_solido(Vector3(0, 0, 0.3), Vector3(0.64, 1.75, 0.6))
	_ponto("Abrir a geladeira", _comer, Vector3(0, 0, 0.95), 0.75)


func _comer() -> void:
	var j := Jogo.jogador
	Som.em("porta", j.global_position, -8.0)
	if Jogo.interiores.usou("geladeira", self, 12.0):
		j.falar("Só sobrou gelo.")
		return
	j.vida = minf(100.0, j.vida + 25.0)
	Som.tocar("item", -6.0)
	j.falar(["Pudim! Tava bom.", "Um pedaço de lasanha fria.", "Suco de caju. Perfeito.", "Pastel de ontem ainda vale."][r.randi() % 4])


func fogao(x: float, z: float, yaw: float) -> void:
	_poe("fogao", x, z, yaw)
	_b(Vector3(0, 0, 0.29), Vector3(0.56, 0.88, 0.56), BRANCO, 3, ESCURO)
	_b(Vector3(0, 0.2, 0.575), Vector3(0.44, 0.42, 0.02), ESCURO)
	_b(Vector3(0, 0.66, 0.6), Vector3(0.44, 0.03, 0.03), ACO)
	for i in 4:
		m.cilindro(Vector3(-0.13 + (i % 2) * 0.26, 0.88, 0.18 + (i / 2) * 0.24), 0.08, 0.08, 0.02, 10, Color(0.3, 0.3, 0.32))
		m.bola(Vector3(-0.2 + i * 0.13, 0.78, 0.58), Vector3.ONE * 0.025, 6, 4, ESCURO)
	m.cilindro(Vector3(-0.13, 0.9, 0.18), 0.11, 0.12, 0.13, 12, ACO)
	m.tubo(Vector3(0.0, 1.0, 0.18), Vector3(0.2, 1.0, 0.18), 0.012, 5, ESCURO)
	_solido(Vector3(0, 0, 0.29), Vector3(0.56, 0.92, 0.58))


func pia(x: float, z: float, yaw: float, larg: float) -> void:
	_poe("pia", x, z, yaw)
	_b(Vector3(0, 0.08, 0.28), Vector3(larg, 0.78, 0.52), madeira.lightened(0.15))
	_b(Vector3(0, 0.86, 0.29), Vector3(larg, 0.05, 0.58), Color(0.5, 0.5, 0.52), 7)
	var n := maxi(1, roundi(larg / 0.45))
	for i in n:
		var cx := -larg * 0.5 + larg / n * (i + 0.5)
		_b(Vector3(cx, 0.14, 0.545), Vector3(larg / n - 0.05, 0.66, 0.02), madeira)
		_b(Vector3(cx + larg / n * 0.32, 0.62, 0.57), Vector3(0.02, 0.12, 0.02), ACO)
	_b(Vector3(0, 0.875, 0.28), Vector3(0.44, 0.04, 0.34), Color(0.3, 0.32, 0.34), 2)
	m.tubo(Vector3(0, 0.9, 0.06), Vector3(0, 1.14, 0.06), 0.018, 6, ACO)
	m.tubo(Vector3(0, 1.14, 0.06), Vector3(0, 1.12, 0.22), 0.016, 6, ACO)
	# armario de cima com pratos
	if y1 - y0 > 2.3:
		_b(Vector3(0, 1.5, 0.17), Vector3(larg, 0.62, 0.32), madeira.lightened(0.05), 7)
		for i in n:
			_b(Vector3(-larg * 0.5 + larg / n * (i + 0.5), 1.53, 0.335), Vector3(larg / n - 0.05, 0.56, 0.015), madeira.lightened(0.18))
	if larg > 1.0:
		_b(Vector3(larg * 0.36, 0.91, 0.2), Vector3(0.26, 0.2, 0.2), ESCURO)
		m.cilindro(Vector3(-larg * 0.36, 0.91, 0.2), 0.05, 0.05, 0.2, 8, tecido)
	_solido(Vector3(0, 0, 0.29), Vector3(larg, 0.92, 0.58))


func cama(x: float, z: float, yaw: float, larg := 1.4, livre := -1.0) -> void:
	_poe("cama", x, z, yaw)
	var c: Color = TECIDOS[r.randi() % TECIDOS.size()]
	_b(Vector3(0, 0, 0.05), Vector3(larg + 0.08, 1.0, 0.08), madeira)
	_b(Vector3(0, 0.1, 1.0), Vector3(larg, 0.2, 1.86), madeira)
	_b(Vector3(0, 0.3, 1.0), Vector3(larg - 0.04, 0.18, 1.84), BRANCO)
	_b(Vector3(0, 0.31, 1.32), Vector3(larg + 0.03, 0.19, 1.22), c)
	_b(Vector3(0, 0.5, 0.78), Vector3(larg + 0.03, 0.02, 0.24), c.lightened(0.35))
	for i in (2 if larg > 1.2 else 1):
		_b(Vector3((-0.33 + i * 0.66) if larg > 1.2 else 0.0, 0.48, 0.33), Vector3(0.52, 0.12, 0.34), BRANCO.lightened(0.05), 7)
	_solido(Vector3(0, 0, 1.0), Vector3(larg, 0.5, 1.95))
	_ponto("Descansar um pouco", _descansar, Vector3(livre * (larg * 0.5 + 0.4), 0, 1.3), 1.0)


func _descansar() -> void:
	Jogo.interiores.descansar(self)


func criado(x: float, z: float, yaw: float) -> void:
	_poe("criado", x, z, yaw)
	_b(Vector3(0, 0, 0.2), Vector3(0.42, 0.5, 0.38), madeira, 3, madeira.lightened(0.12))
	_b(Vector3(0, 0.28, 0.395), Vector3(0.36, 0.16, 0.015), madeira.darkened(0.2))
	m.cilindro(Vector3(0, 0.5, 0.2), 0.05, 0.02, 0.22, 8, ACO)
	m.cilindro(Vector3(0, 0.7, 0.2), 0.14, 0.09, 0.17, 10, Color(1.0, 0.86, 0.6, 0.35))
	_solido(Vector3(0, 0, 0.2), Vector3(0.42, 0.55, 0.38))


func armario(x: float, z: float, yaw: float, larg := 1.4) -> void:
	_poe("armario", x, z, yaw)
	var h := minf(2.1, y1 - y0 - 0.15)
	_b(Vector3(0, 0, 0.27), Vector3(larg, h, 0.52), madeira.darkened(0.12))
	var n := maxi(2, roundi(larg / 0.55))
	for i in n:
		var cx := -larg * 0.5 + larg / n * (i + 0.5)
		_b(Vector3(cx, 0.08, 0.54), Vector3(larg / n - 0.03, h - 0.14, 0.02), madeira.lightened(0.06))
		_b(Vector3(cx + (0.18 if i % 2 == 0 else -0.18) * larg / n * 1.6, h * 0.45, 0.56), Vector3(0.02, 0.2, 0.03), ACO)
	_solido(Vector3(0, 0, 0.27), Vector3(larg, h, 0.55))


func comoda(x: float, z: float, yaw: float, espelho := true) -> void:
	_poe("comoda", x, z, yaw)
	_b(Vector3(0, 0, 0.21), Vector3(0.95, 0.82, 0.4), madeira, 3, madeira.lightened(0.14))
	for i in 3:
		_b(Vector3(0, 0.07 + i * 0.25, 0.415), Vector3(0.87, 0.22, 0.02), madeira.lightened(0.1))
		m.bola(Vector3(0, 0.18 + i * 0.25, 0.44), Vector3.ONE * 0.025, 6, 4, Color(0.9, 0.75, 0.35))
	if espelho:
		_b(Vector3(0, 0.95, 0.04), Vector3(0.62, 0.85, 0.05), madeira)
		m.extra = Vector2(1, 0)
		_b(Vector3(0, 1.0, 0.07), Vector3(0.52, 0.75, 0.01), Color(0.62, 0.74, 0.78))
		m.extra = Vector2.ZERO
	m.cilindro(Vector3(0.3, 0.82, 0.2), 0.04, 0.03, 0.14, 8, tecido.lightened(0.3))
	_solido(Vector3(0, 0, 0.21), Vector3(0.95, 0.85, 0.42))
	_ponto("Segure E: revistar as gavetas", _revistar, Vector3(0, 0, 0.8), 0.9, 1.6)


func _revistar() -> void:
	var j := Jogo.jogador
	if Jogo.interiores.usou("gaveta", self, 48.0):
		j.falar("Já levei o que tinha aqui.")
		return
	var rico: float = {"casa": 1.4, "barraco": 0.6, "torre": 2.2, "orla": 2.0}.get(d.tipo, 1.0)
	var q := randf()
	if q < 0.12:
		var v := int(randf_range(120, 260) * rico)
		Jogo.ganhar(v)
		j.falar("Uma joia! Isso vale R$ %d." % v)
	elif q < 0.8:
		var v := int(randf_range(12, 70) * rico)
		Jogo.ganhar(v)
		j.falar("R$ %d embaixo das meias." % v)
	else:
		Som.em("clique", j.global_position)
		j.falar("Só conta de luz atrasada.")
	Jogo.progresso.furtos = Jogo.progresso.get("furtos", 0) + 1
	t_alerta += 2.5
	Jogo.policia.crime(0.35 if not gente.is_empty() else 0.12, j.global_position)


func estante(x: float, z: float, yaw: float, larg := 1.2, h := 1.9, livros := true) -> void:
	_poe("estante", x, z, yaw)
	h = minf(h, y1 - y0 - 0.1)
	_b(Vector3(0, 0, 0.02), Vector3(larg, h, 0.03), madeira.darkened(0.25))
	for k: float in [-1.0, 1.0]:
		_b(Vector3(k * (larg * 0.5 - 0.02), 0, 0.16), Vector3(0.04, h, 0.3), madeira)
	var n := roundi(h / 0.38)
	for i in n + 1:
		var y := (h - 0.04) * i / n
		_b(Vector3(0, y, 0.16), Vector3(larg, 0.04, 0.3), madeira, 7)
		if i == n:
			break
		var cx := -larg * 0.5 + 0.06
		while cx < larg * 0.5 - 0.12:
			var w := r.randf_range(0.03, 0.07) if livros else r.randf_range(0.1, 0.2)
			if r.randf() < 0.85:
				_b(Vector3(cx + w * 0.5, y + 0.04, 0.15), Vector3(w, r.randf_range(0.18, 0.28) if livros else r.randf_range(0.1, 0.24), 0.2), TECIDOS[r.randi() % TECIDOS.size()].darkened(r.randf() * 0.3))
			cx += w + (0.004 if livros else 0.05)
	_solido(Vector3(0, 0, 0.16), Vector3(larg, h, 0.32))


func escrivaninha(x: float, z: float, yaw: float, larg := 1.1) -> void:
	_poe("escrivaninha", x, z, yaw)
	_b(Vector3(0, 0.7, 0.3), Vector3(larg, 0.04, 0.58), madeira.lightened(0.1), 7)
	for k: float in [-1.0, 1.0]:
		_b(Vector3(k * (larg * 0.5 - 0.03), 0, 0.3), Vector3(0.04, 0.7, 0.54), madeira)
	_b(Vector3(0, 0.74, 0.16), Vector3(0.2, 0.08, 0.12), ESCURO)
	_b(Vector3(0, 0.82, 0.16), Vector3(0.56, 0.34, 0.03), ESCURO)
	_b(Vector3(0, 0.84, 0.177), Vector3(0.51, 0.29, 0.005), Color(0.35, 0.7, 0.85, 0.35))
	_b(Vector3(0, 0.74, 0.42), Vector3(0.4, 0.02, 0.13), Color(0.25, 0.25, 0.28))
	_solido(Vector3(0, 0, 0.3), Vector3(larg, 1.1, 0.6))
	cadeira(m.xf * Transform3D(Basis(Vector3.UP, PI + r.randf_range(-0.4, 0.4)), Vector3(0, 0, 0.78)), Color(0.2, 0.2, 0.23))


func vaso(x: float, z: float, yaw: float) -> void:
	_poe("vaso", x, z, yaw)
	m.extra = Vector2(0.7, 0)
	_b(Vector3(0, 0.36, 0.09), Vector3(0.38, 0.4, 0.17), BRANCO)
	m.cilindro(Vector3(0, 0, 0.36), 0.12, 0.17, 0.36, 12, BRANCO)
	m.cilindro(Vector3(0, 0.36, 0.38), 0.21, 0.21, 0.05, 14, BRANCO.darkened(0.06))
	m.extra = Vector2.ZERO
	_solido(Vector3(0, 0, 0.29), Vector3(0.4, 0.45, 0.58))
	_ponto("Dar descarga", func() -> void: Som.em("agua", global_position, -6.0, 0.8), Vector3(0, 0, 0.75), 0.6)


func lavatorio(x: float, z: float, yaw: float) -> void:
	_poe("lavatorio", x, z, yaw)
	m.extra = Vector2(0.7, 0)
	m.cilindro(Vector3(0, 0, 0.2), 0.08, 0.1, 0.72, 10, BRANCO)
	_b(Vector3(0, 0.72, 0.22), Vector3(0.52, 0.14, 0.42), BRANCO, 3, Color(0.78, 0.82, 0.84))
	m.tubo(Vector3(0, 0.86, 0.06), Vector3(0, 1.0, 0.12), 0.016, 6, ACO)
	m.extra = Vector2(1, 0)
	_b(Vector3(0, 1.2, 0.02), Vector3(0.52, 0.7, 0.02), Color(0.62, 0.74, 0.78))
	m.extra = Vector2.ZERO
	m.cilindro(Vector3(0.19, 0.86, 0.12), 0.03, 0.03, 0.1, 7, tecido)
	_solido(Vector3(0, 0, 0.22), Vector3(0.52, 0.88, 0.42))


func chuveiro(ax: float, bx: float, az: float, bz: float) -> void:
	_poe("chuveiro", 0.0, 0.0)
	var c := Vector3((ax + bx) * 0.5, 0, (az + bz) * 0.5)
	_b(c, Vector3(bx - ax, 0.07, bz - az), Color(0.7, 0.74, 0.76), 3, Color(0.6, 0.68, 0.7))
	m.tubo(Vector3(c.x, 0.9, az + 0.03), Vector3(c.x, 2.05, az + 0.03), 0.018, 6, ACO)
	m.tubo(Vector3(c.x, 2.05, az + 0.03), Vector3(c.x, 2.12, az + 0.3), 0.018, 6, ACO)
	m.cilindro(Vector3(c.x, 2.05, az + 0.32), 0.09, 0.03, 0.06, 10, ACO)
	var lg := (bx - ax) * 0.45
	var vx := ax + lg * 0.5 if s > 0.0 else bx - lg * 0.5
	vidro.quad(Vector3(vx - lg * 0.5, y0 + 0.07, bz), Vector3(vx + lg * 0.5, y0 + 0.07, bz), Vector3(vx + lg * 0.5, y0 + 1.95, bz), Vector3(vx - lg * 0.5, y0 + 1.95, bz), Color(0.7, 0.9, 0.92))
	_b(Vector3(vx, 1.95, bz), Vector3(lg, 0.03, 0.03), ACO, 7)
	_solido(Vector3(vx, 0, bz), Vector3(lg, 1.95, 0.04))
	_ponto("Tomar banho", func() -> void: Jogo.jogador.molhar(1.0, "chuveiro"), c + Vector3(0, 0, 0.35), 0.85)


func planta(x: float, z: float, h := 1.1) -> void:
	_poe("planta", x, z)
	m.cilindro(Vector3.ZERO, 0.13, 0.18, 0.32, 10, Color(0.72, 0.38, 0.24))
	for i in 7:
		var a := i * 0.95
		var q := Vector3(cos(a) * 0.3, h * (0.75 + 0.25 * sin(i * 2.3)), sin(a) * 0.3)
		m.tubo(Vector3(0, 0.3, 0), q, 0.012, 4, Color(0.3, 0.45, 0.2))
		m.bola(q, Vector3(0.14, 0.05, 0.14), 6, 4, Color(0.24, 0.5, 0.2).lerp(Color(0.45, 0.62, 0.25), r.randf()))
	_solido(Vector3.ZERO, Vector3(0.34, 0.6, 0.34))


func quadro(x: float, z: float, yaw: float, w := 0.8, h := 0.55) -> void:
	_poe("quadro", x, z, yaw)
	_b(Vector3(0, 1.45, 0.015), Vector3(w, h, 0.03), madeira.darkened(0.2))
	var a: Color = TECIDOS[r.randi() % TECIDOS.size()]
	var b: Color = TECIDOS[r.randi() % TECIDOS.size()].lightened(0.35)
	m.quad(Vector3(-w * 0.45, 1.49, 0.032), Vector3(w * 0.45, 1.49, 0.032), Vector3(w * 0.45, 1.45 + h * 0.5, 0.032), Vector3(-w * 0.45, 1.45 + h * 0.4, 0.032), a)
	m.quad(Vector3(-w * 0.45, 1.45 + h * 0.4, 0.032), Vector3(w * 0.45, 1.45 + h * 0.5, 0.032), Vector3(w * 0.45, 1.41 + h, 0.032), Vector3(-w * 0.45, 1.41 + h, 0.032), b)
	m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(w * 0.2, 1.45 + h * 0.72, 0.034))
	m.disco(Vector3.ZERO, h * 0.12, 10, Color(1, 0.85, 0.4))


func tapete(x: float, z: float, w: float, p: float, cor := Color(0, 0, 0, 0)) -> void:
	_poe("tapete", x, z)
	var c := cor if cor.a > 0.0 else TECIDOS[r.randi() % TECIDOS.size()]
	_b(Vector3.ZERO, Vector3(w, 0.015, p), c.darkened(0.2), 3)
	_b(Vector3(0, 0.002, 0), Vector3(w - 0.24, 0.017, p - 0.24), c.lightened(0.2), 2)
	_b(Vector3(0, 0.004, 0), Vector3(w * 0.4, 0.018, p * 0.4), c, 2)


func balcao(x: float, z: float, yaw: float, larg: float, cor: Color) -> void:
	_poe("balcao", x, z, yaw)
	_b(Vector3(0, 0, 0), Vector3(larg, 1.0, 0.55), cor)
	_b(Vector3(0, 1.0, 0), Vector3(larg + 0.1, 0.06, 0.66), madeira.lightened(0.2), 7)
	_b(Vector3(larg * 0.32, 1.06, -0.05), Vector3(0.36, 0.26, 0.3), ESCURO)
	_b(Vector3(larg * 0.32, 1.2, -0.21), Vector3(0.3, 0.16, 0.02), Color(0.5, 0.85, 0.7, 0.4))
	_solido(Vector3(0, 0, 0), Vector3(larg, 1.08, 0.62))


## Escada encostada numa parede: sobe na direcao -z do movel. comp x larg no chao.
func escada(x: float, z: float, yaw: float, comp := 2.2, larg := 0.72) -> void:
	_poe("escada", x, z, yaw)
	var n := 9
	var h := y1 - y0
	for i in n:
		_b(Vector3(0, 0, -comp * (i + 0.5) / n), Vector3(larg, h * (i + 1) / n - 0.02, comp / n), madeira.lightened(0.08 if i % 2 == 0 else 0.0), 3, madeira.lightened(0.2))
	m.tubo(Vector3(larg * 0.5, 0.9, 0), Vector3(larg * 0.5, h * 0.72 + 0.6, -comp * 0.68), 0.025, 6, madeira.darkened(0.2))
	_solido(Vector3(0, 0, -comp * 0.5), Vector3(larg, h, comp))


func elevador(x: float, z: float, yaw: float) -> void:
	_poe("elevador", x, z, yaw)
	_b(Vector3(0, 0, 0.03), Vector3(1.5, 2.35, 0.06), ACO.darkened(0.35))
	m.extra = Vector2(0.8, 0)
	for k: float in [-1.0, 1.0]:
		_b(Vector3(k * 0.31, 0.02, 0.07), Vector3(0.6, 2.1, 0.03), ACO)
	m.extra = Vector2.ZERO
	_b(Vector3(0.0, 2.16, 0.07), Vector3(0.34, 0.14, 0.03), Color(1.0, 0.5, 0.2, 0.2))
	_b(Vector3(0.92, 1.0, 0.03), Vector3(0.14, 0.24, 0.03), ACO)
	m.bola(Vector3(0.92, 1.12, 0.06), Vector3.ONE * 0.03, 6, 4, Color(1.0, 0.75, 0.3, 0.2))


# ------------------------------------------------------------------ casa e apartamento

## Moradia completa: sala e cozinha na frente, quarto(s) e banheiro atras.
func _lar(cozinha: bool) -> void:
	var rua := andar == 0
	var largura := x1 - x0
	var a := px - x0 if s > 0.0 else x1 - px       # da porta ate a parede perto
	var b := largura - a                           # da porta ate a parede longe
	var prof := z1 - z0
	var df := clampf(prof * 0.52, 4.4, 5.3)
	var zm := z1 - df
	var X := func(u: float) -> float: return px + s * u
	var para_longe := s * PI * 0.5                  # yaw de quem encosta na parede perto e olha para a longe
	var uc := clampf((0.95 + b) * 0.5, 2.05, 2.5)
	if b < 5.2:
		uc = minf((0.95 + b) * 0.5, b - 1.3)
	# janela da sala por cima do sofa; em cima, janelao
	var ja: float = X.call(uc - (0.8 if rua else 1.1))
	var jb: float = X.call(uc + (0.8 if rua else 1.1))
	var js := [[minf(ja, jb), maxf(ja, jb), 1.02, 2.15]]
	if not rua and b > 5.0:
		var c0: float = X.call(b - 1.9)
		var c1: float = X.call(b - 0.5)
		js.append([minf(c0, c1), maxf(c0, c1), 1.02, 2.15])
	var pa: Color = [Color(0.74, 0.54, 0.36), Color(0.82, 0.76, 0.66), Color(0.78, 0.48, 0.36), Color(0.66, 0.5, 0.36)][r.randi() % 4]
	_casca(rua, pa, pa.darkened(0.12), 0.8, js)
	# paredes de dentro
	var dv := parede.darkened(0.04)
	var uq := b
	var dois := b >= 6.2
	if dois:
		uq = clampf(b * 0.5, 3.0, b - 3.0)
	var vaos := [[-1.05, -0.15], [0.15, 1.05]]
	if dois:
		vaos.append([uq + 0.15, uq + 1.05])
	var u := -a
	for v: Array in vaos:
		_divisoria(X.call(u), X.call(v[0]), zm, zm, dv, y0)
		_divisoria(X.call(v[0]), X.call(v[1]), zm, zm, dv, y0 + 2.1)
		var bx: float = (X.call(v[0]) + X.call(v[1])) * 0.5
		m.xf = Transform3D.IDENTITY
		for l: float in [-1.0, 1.0]:
			m.caixa(Vector3(bx + l * 0.47, y0, zm), Vector3(0.05, 2.12, 0.16), madeira)
		m.caixa(Vector3(bx, y0 + 2.08, zm), Vector3(0.96, 0.05, 0.16), madeira, 7)
		u = v[1]
	_divisoria(X.call(u), X.call(b), zm, zm, dv, y0)
	_divisoria(X.call(0.0), X.call(0.0), z0, zm - 0.05, dv, y0)
	if dois:
		_divisoria(X.call(uq), X.call(uq), z0, zm - 0.05, dv, y0)
	# --- sala
	sofa(X.call(uc), z1 - 0.12, PI, 2.0)
	televisao(X.call(uc), zm + 0.07, 0.0)
	tapete(X.call(uc), (zm + z1) * 0.5 - 0.1, 2.1, 1.5)
	if b >= 5.0:
		_poe("mesinha", X.call(uc), (zm + z1) * 0.5 + 0.1)
		_b(Vector3(0, 0.34, 0), Vector3(0.9, 0.05, 0.5), madeira.lightened(0.1), 7)
		for l: float in [-0.38, 0.38]:
			_b(Vector3(l, 0, 0), Vector3(0.05, 0.34, 0.4), madeira)
		_b(Vector3(0.1, 0.39, 0.05), Vector3(0.24, 0.03, 0.18), tecido)
		_solido(Vector3.ZERO, Vector3(0.9, 0.4, 0.5))
		mesa(X.call(b - 1.15), (zm + z1) * 0.5, PI * 0.5, 1.4, 0.8, 4)
		if not (dois and uq + 1.05 > b - 1.0):
			estante(X.call(b - 0.75), zm + 0.07, 0.0, 1.1, 1.9)
	else:
		mesa(X.call(b - 0.42), (zm + z1) * 0.5 - 0.1, PI * 0.5, 0.75, 0.72, 0)
		for l: float in [-1.0, 1.0]:
			cadeira(Transform3D(Basis(Vector3.UP, 0.0 if l < 0.0 else PI), Vector3(X.call(b - 0.42), y0, (zm + z1) * 0.5 - 0.1 + l * 0.56)))
	quadro(X.call(b), (zm + z1) * 0.5, -para_longe, 0.9, 0.6)
	# --- cozinha na parede perto da porta (com escada, se a casa tem mais andares)
	var sobe := _pisos() > 1 or d.has("topo")
	var elev: bool = not rua and not d.tipo in ["casa", "barraco"] and not d.get("escada", false)
	var fim := z1 - 0.15
	if elev:
		elevador(X.call(-a), z1 - 0.95, para_longe)
		_ponto("Elevador", func() -> void: Jogo.interiores.elevador(self), Vector3(0, 0, 0.8), 1.1)
		chegada = Transform3D(Basis(Vector3.UP, para_longe + PI), Vector3(X.call(-a + 0.9), y0, z1 - 0.95))
		fim = z1 - 1.85
	elif sobe:
		escada(X.call(-a + 0.37), z1 - 2.35, PI)
		fim = z1 - 2.42
		var pe := Vector3(X.call(-a + 0.37), 0, z1 - 2.7)
		chegada = Transform3D(Basis(Vector3.UP, 0.0), Vector3(X.call(maxf(-a * 0.5 - 0.1, 1.0 - a)), y0, z1 - 2.8))
		m.xf = Transform3D(Basis.IDENTITY, Vector3(0, y0, 0))
		if _pisos() + (1 if d.has("topo") else 0) > 2:
			_ponto("Escada", func() -> void: Jogo.interiores.elevador(self), pe, 0.95)
		elif andar + 1 < _pisos():
			_ponto("Subir a escada", func() -> void: Jogo.interiores.ir(d, andar + 1), pe, 0.95)
		elif d.has("topo") and andar == 0:
			_ponto("Subir para a laje", func() -> void: Jogo.interiores.ir(d, -1), pe, 0.95)
		else:
			_ponto("Descer a escada", func() -> void: Jogo.interiores.ir(d, andar - 1), pe, 0.95)
	else:
		planta(X.call(-a + 0.3), z1 - 0.35)
	var ini := zm + (0.12 if a < 2.0 else 0.35)
	var perto: float = X.call(-a)
	if cozinha:
		var livre := fim - ini
		var kz := Color(0.9, 0.88, 0.82)
		_piso(minf(perto, X.call(-0.12)), maxf(perto, X.call(-0.12)), zm + 0.05, fim, kz, tecido.lerp(kz, 0.45), 0.45, 0.005)
		geladeira(perto, ini + 0.33, para_longe)
		fogao(perto, ini + 0.97, para_longe)
		pia(perto, ini + 1.28 + minf(livre - 1.3, 1.9) * 0.5, para_longe, minf(livre - 1.3, 1.9))
	else:
		escrivaninha(perto, ini + 0.65, para_longe, 1.1)
		if fim - ini > 2.4:
			estante(perto, ini + 1.9, para_longe, 1.1)
	# --- quartos
	_quarto(X, 0.06, uq - (0.06 if dois else 0.0), z0, zm, true)
	if dois:
		_quarto(X, uq + 0.06, b, z0, zm, false)
	# --- banheiro
	var az := Color(0.8, 0.88, 0.88) if r.randf() < 0.6 else Color(0.88, 0.86, 0.78)
	var bx0: float = minf(X.call(-a), X.call(-0.06))
	var bx1: float = maxf(X.call(-a), X.call(-0.06))
	_piso(bx0, bx1, z0, zm, az, az.darkened(0.14), 0.4, 0.006)
	m.xf = Transform3D.IDENTITY
	var az2 := az.darkened(0.08)
	m.quad(Vector3(bx0, y0, z0 + 0.01), Vector3(bx1, y0, z0 + 0.01), Vector3(bx1, y0 + 2.0, z0 + 0.01), Vector3(bx0, y0 + 2.0, z0 + 0.01), az2)
	chuveiro(bx0, bx1, z0, z0 + 0.95)
	vaso(perto, z0 + 1.55, para_longe)
	lavatorio(perto, z0 + 2.45, para_longe)
	_poe("toalha", X.call(-0.06), z0 + 1.7, -para_longe)
	m.tubo(Vector3(-0.3, 1.3, 0.05), Vector3(0.3, 1.3, 0.05), 0.012, 5, ACO)
	_b(Vector3(0, 0.75, 0.05), Vector3(0.42, 0.56, 0.03), tecido.lightened(0.3), 7)
	_poe("cesto", X.call(-0.3), z0 + 2.6)
	m.cilindro(Vector3.ZERO, 0.16, 0.2, 0.5, 10, Color(0.75, 0.6, 0.4))
	_luz(X.call(uc * 0.6), (zm + z1) * 0.5, 7.5, 1.5)
	_luz(X.call(uq * 0.5), (zm + z0) * 0.5, 6.0, 1.1)
	_luz(X.call(-a * 0.5), (zm + z0) * 0.5, 3.6, 0.9, Color(0.92, 0.96, 1.0))
	_moradores(X, uc, b, uq, zm)


func _divisoria(ax: float, bx: float, az: float, bz: float, cor: Color, ya: float) -> void:
	m.xf = Transform3D.IDENTITY
	var tam := Vector3(maxf(absf(bx - ax), 0.1), y1 - ya, maxf(absf(bz - az), 0.1))
	if tam.x <= 0.1 and tam.z <= 0.1:
		return
	var c := Vector3((ax + bx) * 0.5, ya, (az + bz) * 0.5)
	m.caixa(c, tam, cor, 5)
	_cx(c, tam)


func _quarto(X: Callable, ua: float, ub: float, za: float, zb: float, casal: bool) -> void:
	var para_longe := s * PI * 0.5
	var larg := 1.4 if casal else 0.92
	cama(X.call(ub - 0.12 - larg * 0.5), za + 0.03, 0.0, larg, -s)
	if casal:
		criado(X.call(ub - larg - 0.42), za + 0.03, 0.0)
		comoda(X.call(ua), za + 0.75, para_longe)
	else:
		escrivaninha(X.call(ua), za + 0.75, para_longe, 1.1)
		_poe("brinquedo", X.call(ub - 1.6), zb - 0.6)
		m.bola(Vector3(0, 0.14, 0), Vector3.ONE * 0.14, 10, 7, tecido, 0.0, BRANCO)
		for i in 3:
			_b(Vector3(0.35, i * 0.11, 0.05 * i), Vector3(0.11, 0.11, 0.11), TECIDOS[i])
	armario(X.call(ub), zb - 0.95, -para_longe, 1.5)
	tapete(X.call((ua + ub) * 0.5 - 0.4), za + 2.55, 1.5, 0.8)
	quadro(X.call(ub - 0.12 - larg * 0.5), za + 0.01, 0.0, 0.7, 0.5)
	# janela falsa com luz do dia e cortina
	_poe("janela", X.call(ua + 0.75), za, 0.0)
	_b(Vector3(0, 1.1, 0.02), Vector3(0.9, 0.95, 0.04), BRANCO)
	_b(Vector3(0, 1.15, 0.03), Vector3(0.8, 0.85, 0.035), Color(0.55, 0.78, 0.92, 0.85))
	for l: float in [-0.46, 0.46]:
		_b(Vector3(l, 0.85, 0.08), Vector3(0.26, 1.3, 0.05), tecido.lightened(0.3))


func _pisos() -> int:
	return Interiores.pisos(d)


# ------------------------------------------------------------------ gente

func _pessoa(p: Vector3, yaw: float, modo: String, ap := {}) -> Pedestre:
	var g := Pedestre.new()
	g.aparencia = ap if not ap.is_empty() else Pessoa.sortear(r)
	g.fixo = modo
	g.set_meta("fica", true)
	g.set_meta("dentro", self)
	g.top_level = true
	add_child(g)
	g.global_position = (d.t as Transform3D) * p
	g.rotation = Vector3(0, yaw + (d.t as Transform3D).basis.get_euler().y, 0)
	g.boneco.modo = modo
	if Jogo.mundo.corpo_chao:
		g.add_collision_exception_with(Jogo.mundo.corpo_chao)
	gente.append(g)
	return g


func _moradores(X: Callable, uc: float, b: float, uq: float, zm: float) -> void:
	var h: float = Jogo.clima.hora
	var sorte := absi(hash(int(d.id) * 7 + andar * 31 + int(Loja.agora() / 6.0))) % 100
	var dorme := h >= 23.0 or h < 6.0
	if sorte < (12 if dorme else (52 if h > 8.5 and h < 17.0 else 22)):
		trancada = andar == 0
		return
	trancada = andar == 0 and (dorme or sorte % 5 == 0)
	if dorme:
		var g := _pessoa(Vector3(X.call(uq - 0.12 - 0.45), y0 + 0.36, z0 + 2.0), PI, "deitado")
		g.boneco.rotation.x = PI * 0.5
		g.boneco.position.y = 0.17
		return
	var op := sorte % 4
	if op == 0:
		_pessoa(Vector3(X.call(uc - 0.45), y0, z1 - 0.6), 0.0, "mesa")
	elif op == 1:
		_pessoa(Vector3(X.call(-0.55), y0, zm + 1.1), s * PI * 0.5, "conserta")
	elif op == 2:
		_pessoa(Vector3(X.call(uc + 0.45), y0, z1 - 0.6), 0.0, "mesa")
		_pessoa(Vector3(X.call(minf(uc + 1.0, b - 0.9)), y0, zm + 1.0), PI, "fala")
	else:
		_pessoa(Vector3(X.call(0.6), y0, (z0 + zm) * 0.5 + 0.7), PI, "celular")


func _atendente(p: Vector3, yaw: float, cor: Color) -> Pedestre:
	var ap := Pessoa.sortear(r)
	ap["avental"] = cor.lightened(0.2)
	return _pessoa(p, yaw, "livre", ap)


## Chamado algumas vezes por segundo enquanto o jogador esta aqui dentro.
func vigiar(dt: float) -> void:
	var j := Jogo.jogador
	if not lar or gente.is_empty():
		return
	var g: Pedestre = null
	for x: Variant in gente:
		if is_instance_valid(x) and not x.morto and x.estado == Humano.DE_PE:
			g = x
			break
	if g == null or g.bravo:
		return
	var na_mira: bool = j.mirando and j.arma != "punho"
	if g.boneco.modo == "deitado" and susto == 0.0:
		# dormindo: acorda com barulho, nao com passo leve
		t_alerta += dt * (0.7 if j.velocity.length() > 5.0 else (0.12 if j.velocity.length() > 2.5 else 0.02))
		if t_alerta < 1.4 and not na_mira:
			return
		g.boneco.rotation.x = 0.0
		g.boneco.position.y = 0.0
		var l: Vector3 = (d.t as Transform3D).affine_inverse() * g.global_position
		g.global_position = (d.t as Transform3D) * Vector3(l.x - s * 1.2, y0, l.z + 0.6)
	susto += dt
	g.virar_para(j.global_position, 0.35)
	if na_mira:
		if aviso != 3:
			aviso = 3
			g.falar(["Calma! Pode levar!", "Não atira, pelo amor!"][r.randi() % 2])
		g.fixo = "rende"
		g.boneco.modo = "rende"
		susto = minf(susto, 5.0)
		return
	if aviso == 3:
		aviso = 1
	if aviso == 0:
		aviso = 1
		g.fixo = "fala"
		g.boneco.modo = "fala"
		g.falar(["Ei! Quem é você?!", "Moça, essa casa tem dono!", "Como você entrou aqui?", "Sai daqui agora!"][r.randi() % 4])
	elif aviso == 1 and susto > 6.0:
		aviso = 2
		if r.randf() < 0.3:
			g.falar("Então vai sair na marra!")
			g.fixo = ""
			g.bravo = j
			return
		g.falar("Alô, polícia? Tem gente na minha casa!", 4.0)
		g.fixo = "celular"
		g.boneco.modo = "celular"
	elif aviso == 2 and susto > 11.0:
		aviso = 4
		Jogo.policia.crime(0.7, j.global_position, true)


func dentro(p: Vector3, folga := 0.0) -> bool:
	var l: Vector3 = (d.t as Transform3D).affine_inverse() * p
	return l.x > x0 - folga and l.x < x1 + folga and l.z > z0 - folga and l.z < z1 + 0.2 + folga and l.y > y0 - 0.6 and l.y < y1 + 0.3


# ------------------------------------------------------------------ predios

func _aberto() -> bool:
	return Jogo.clima.hora >= 7.0 and Jogo.clima.hora < 22.0


func _portaria() -> void:
	parede = Color(0.9, 0.87, 0.8) if d.tipo == "torre" else Color(0.88, 0.92, 0.9)
	var js := []
	for k: Array in [[x0 + 0.4, px - d.pl * 0.5 - 0.5], [px + d.pl * 0.5 + 0.5, x1 - 0.4]]:
		if k[1] - k[0] > 1.0:
			js.append([k[0], k[1], 0.5, 2.7])
	_casca(true, Color(0.8, 0.77, 0.7), Color(0.55, 0.52, 0.48), 1.2, js)
	var cx := (x0 + x1) * 0.5
	tapete(px, z1 - 2.6, 2.2, 4.0, Color(0.55, 0.16, 0.16))
	for k: float in [-1.4, 1.4]:
		elevador(cx + k, z0 + 0.01, 0.0)
	m.xf = Transform3D(Basis.IDENTITY, Vector3(cx, y0, z0))
	_ponto("Elevador", func() -> void: Jogo.interiores.elevador(self), Vector3(0, 0, 0.9), 2.2)
	chegada = Transform3D(Basis(Vector3.UP, PI), Vector3(cx, y0, z0 + 1.2))
	var lado := x1 - 1.4 if s > 0.0 else x0 + 1.4
	balcao(lado, z0 + 4.2, -s * PI * 0.5, 2.6, Color(0.35, 0.25, 0.2))
	if _aberto():
		_atendente(Vector3(lado + s * 0.75, y0, z0 + 4.2), s * PI * 0.5, Color(0.2, 0.3, 0.45))
	var ol := x0 + 0.02 if s > 0.0 else x1 - 0.02
	sofa(ol, z0 + 4.6, s * PI * 0.5, 2.2)
	planta(ol + s * 0.4, z0 + 2.9, 1.5)
	planta(ol + s * 0.4, z0 + 6.2, 1.5)
	quadro(ol, z0 + 4.6, s * PI * 0.5, 1.6, 0.9)
	# caixas de correio
	_poe("correio", lado + s * 1.38, z0 + 7.0, -s * PI * 0.5)
	for i in 12:
		_b(Vector3(-0.75 + (i % 6) * 0.3, 1.0 + (i / 6) * 0.3, 0.08), Vector3(0.27, 0.26, 0.15), ACO.darkened(0.1 * (i % 2)))
	if r.randf() < 0.6 and _aberto():
		_pessoa(Vector3(ol + s * 0.55, y0, z0 + 4.2), -s * PI * 0.5, "mesa")
	_luz(cx, z0 + 3.0, 9.0, 1.6)
	_luz(px, z1 - 2.4, 8.0, 1.3)


func _escritorio() -> void:
	parede = Color(0.9, 0.91, 0.9)
	_casca(false, Color(0.36, 0.4, 0.44), Color(0.33, 0.37, 0.41), 1.0, [[x0 + 0.5, (x0 + x1) * 0.5 - 0.2, 0.7, 2.5], [(x0 + x1) * 0.5 + 0.2, x1 - 0.5, 0.7, 2.5]])
	elevador(x0, z0 + 1.6, PI * 0.5)
	_ponto("Elevador", func() -> void: Jogo.interiores.elevador(self), Vector3(0, 0, 0.8), 1.2)
	chegada = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x0 + 1.0, y0, z0 + 1.6))
	madeira = Color(0.8, 0.76, 0.7)
	var nx := maxi(1, int((x1 - x0 - 3.2) / 2.3))
	for i in nx:
		for k in 2:
			var x := x0 + 2.9 + i * 2.3
			var z := z0 + 4.6 + k * 3.2
			if z > z1 - 1.6:
				continue
			escrivaninha(x, z, 0.0, 1.5)
			_poe("biombo", x, z)
			_b(Vector3(0, 0, -0.03), Vector3(1.7, 1.25, 0.05), tecido.lightened(0.2))
			if _aberto() and r.randf() < 0.45:
				_pessoa(Vector3(x, y0, z + 0.86), 0.0, "mesa")
	# sala de reuniao, cafe e arquivo
	mesa(x1 - 2.6, z0 + 1.7, 0.0, 2.4, 1.0, 4)
	estante(x0 + 3.6, z0 + 0.01, 0.0, 1.4, 1.9)
	comoda(x0 + 5.0, z0 + 0.01, 0.0, false)
	planta(x1 - 0.4, z1 - 0.5, 1.4)
	planta(x0 + 0.5, z1 - 0.5, 1.4)
	_poe("bebedouro", x0 + 2.4, z0 + 0.2)
	_b(Vector3.ZERO, Vector3(0.32, 1.0, 0.32), BRANCO)
	m.cilindro(Vector3(0, 1.0, 0), 0.13, 0.13, 0.36, 10, Color(0.45, 0.75, 0.9))
	quadro(x1, (z0 + z1) * 0.5, -PI * 0.5, 1.4, 0.8)
	for i in 3:
		_luz(lerpf(x0, x1, (i + 0.5) / 3.0), (z0 + z1) * 0.5, 7.5, 1.1, Color(0.95, 0.97, 1.0))


func _servico(txt: String, preco: int, faz: Callable, local: Vector3, fala: String) -> void:
	_ponto("%s (R$ %d)" % [txt, preco], func() -> void:
		if gente.is_empty() or not is_instance_valid(gente[0]) or gente[0].morto or gente[0].bravo:
			return
		if Jogo.dinheiro < preco:
			gente[0].falar("Faltou dinheiro, freguesa.")
			Som.tocar("vazio")
			return
		Jogo.ganhar(-preco)
		gente[0].falar(fala)
		faz.call(), local, 1.5)


func _comercio() -> void:
	var ramo: String = d.get("ramo", "lanchonete")
	parede = {"boteco": Color(0.95, 0.85, 0.6), "lanchonete": Color(0.95, 0.88, 0.75), "barbearia": Color(0.8, 0.88, 0.9), "academia": Color(0.55, 0.58, 0.62), "lanhouse": Color(0.42, 0.38, 0.62), "sebo": Color(0.88, 0.8, 0.66), "lavanderia": Color(0.86, 0.93, 0.96)}.get(ramo, parede)
	var js := []
	for k: Array in [[x0 + 0.5, px - d.pl * 0.5 - 0.5], [px + d.pl * 0.5 + 0.5, x1 - 0.5]]:
		if k[1] - k[0] > 1.0:
			js.append([k[0], k[1], 0.7, 2.6])
	_casca(true, Color(0.82, 0.76, 0.66), Color(0.6, 0.28, 0.2) if ramo in ["boteco", "lanchonete"] else Color(0.68, 0.64, 0.58), 0.6, js)
	var cx := (x0 + x1) * 0.5
	var ab := _aberto() or ramo == "boteco"
	trancada = not ab
	var j_vida := func(q: float) -> Callable: return func() -> void:
		Jogo.jogador.vida = minf(100.0, Jogo.jogador.vida + q)
		Som.tocar("item", -4.0)
	# balcao de atendimento no fundo
	balcao(cx, z0 + 2.0, PI, minf(5.0, x1 - x0 - 3.5), tecido)
	if ab:
		_atendente(Vector3(cx, y0, z0 + 1.2), PI, tecido)
	m.xf = Transform3D(Basis.IDENTITY, Vector3(cx, y0, z0 + 2.0))
	var bal := Vector3(0, 0, 0.9)
	match ramo:
		"boteco", "lanchonete":
			if ab: _servico("Comer um prato feito" if ramo == "boteco" else "Comer um pastel", 15 if ramo == "boteco" else 9, j_vida.call(100.0 if ramo == "boteco" else 40.0), bal, "Saindo quentinho!")
			for i in 4:
				var x := x0 + 1.7 + (i % 2) * (x1 - x0 - 3.4)
				var z := z0 + 4.6 + (i / 2) * 2.9
				if absf(x - px) < 1.4 and z > z1 - 2.6:
					continue
				mesa(x, z, 0.0, 0.8, 0.8, 2)
				if ab and r.randf() < 0.55:
					_pessoa(Vector3(x, y0, z + 0.6), 0.0, "mesa")
			estante(cx - 1.4, z0 + 0.01, 0.0, 1.6, 2.0, false)
			geladeira(cx + 1.6, z0 + 0.01, 0.0)
			fogao(cx + 0.7, z0 + 0.01, 0.0)
		"barbearia":
			if ab: _servico("Cortar e trocar a cor do cabelo", 35, Jogo.interiores.cabelo, bal, "Ficou um arraso!")
			for i in 3:
				var z := z0 + 3.9 + i * 1.7
				_poe("cadeira_barbeiro", x0 + 1.7, z, -PI * 0.5)
				m.cilindro(Vector3(0, 0, 0), 0.28, 0.1, 0.4, 12, ACO)
				_b(Vector3(0, 0.4, 0), Vector3(0.58, 0.14, 0.58), Color(0.65, 0.14, 0.12))
				_b(Vector3(0, 0.5, -0.27), Vector3(0.52, 0.72, 0.12), Color(0.65, 0.14, 0.12))
				_solido(Vector3.ZERO, Vector3(0.6, 1.0, 0.6))
				_poe("espelho", x0, z, PI * 0.5)
				_b(Vector3(0, 0.8, 0.18), Vector3(1.2, 0.06, 0.34), madeira, 7)
				m.extra = Vector2(1, 0)
				_b(Vector3(0, 1.0, 0.02), Vector3(1.0, 1.1, 0.03), Color(0.62, 0.74, 0.78))
				m.extra = Vector2.ZERO
				if ab and i == 1 and r.randf() < 0.7:
					_pessoa(Vector3(x0 + 1.7, y0 + 0.08, z), PI * 0.5, "mesa")
			sofa(x1, z0 + 5.2, -PI * 0.5, 2.0)
		"academia":
			if ab: _servico("Treinar: fôlego sem fim por 3 min", 15, func() -> void: Jogo.jogador.set_meta("turbo", 180.0), bal, "Bora! Mais uma série!")
			for i in 3:
				var z := z0 + 4.0 + i * 1.6
				_poe("esteira", x0 + 1.1, z, PI * 0.5)
				_b(Vector3(0, 0, 0), Vector3(0.75, 0.18, 1.7), ESCURO)
				for l: float in [-0.34, 0.34]:
					m.tubo(Vector3(l, 0.18, 0.75), Vector3(l, 1.2, 0.85), 0.03, 6, ACO)
				_b(Vector3(0, 1.15, 0.85), Vector3(0.75, 0.24, 0.08), Color(0.3, 0.8, 0.9, 0.5), 7)
				_solido(Vector3(0, 0, 0.8), Vector3(0.75, 1.3, 0.2))
				if ab and r.randf() < 0.5:
					var g := _pessoa(Vector3(x0 + 1.0, y0 + 0.18, z), -PI * 0.5, "livre")
					g.boneco.vel = 3.2
			for i in 2:
				_poe("supino", x1 - 1.5, z0 + 4.4 + i * 2.4, 0.0)
				_b(Vector3(0, 0.3, 0), Vector3(0.34, 0.12, 1.3), Color(0.7, 0.15, 0.12), 7)
				m.tubo(Vector3(-0.8, 1.0, -0.5), Vector3(0.8, 1.0, -0.5), 0.02, 6, ACO)
				for l: float in [-0.7, 0.7]:
					_b(Vector3(l * 0.6, 0, -0.5), Vector3(0.06, 1.0, 0.06), ACO)
					_b(Vector3(l, 0.8, -0.5), Vector3(0.1, 0.4, 0.4), ESCURO)
				_solido(Vector3(0, 0, -0.1), Vector3(1.0, 0.6, 1.4))
			_poe("halteres", x1, z1 - 1.6, -PI * 0.5)
			for i in 8:
				_b(Vector3(-0.9 + i * 0.25, 0.5 + (i % 2) * 0.35, 0.2), Vector3(0.12, 0.12, 0.3), ESCURO)
		"lanhouse":
			if ab: _servico("Jogar uma hora", 6, func() -> void: Jogo.clima.pular(1.0); Som.tocar("caju"), bal, "Máquina 4, vai lá!")
			for i in 8:
				var esq := i % 2 == 0
				var z := z0 + 3.8 + (i / 2) * 1.5
				if z > z1 - 1.0:
					continue
				escrivaninha(x0 if esq else x1, z, PI * 0.5 if esq else -PI * 0.5, 1.2)
				if ab and r.randf() < 0.5:
					_pessoa(Vector3(x0 + 0.85 if esq else x1 - 0.85, y0, z), PI * 0.5 if esq else -PI * 0.5, "mesa")
		"sebo":
			if ab: _servico("Comprar um livro usado", 8, func() -> void: Jogo.jogador.falar("\"O mar não tem pressa.\" Bonito."), bal, "Esse é raro!")
			for i in 3:
				for k in 2:
					estante(x0 + 2.0 + k * maxf(2.6, x1 - x0 - 4.0), z0 + 4.2 + i * 1.7, PI * float(k), 1.6, 1.9)
			for i in 2:
				estante(x0, z0 + 4.0 + i * 2.2, PI * 0.5, 1.8, 2.3)
		"lavanderia":
			if ab: _servico("Lavar a roupa", 10, func() -> void: Jogo.jogador.molhar(0.0, "seca"), bal, "Limpinha e seca!")
			for i in 6:
				_poe("maquina", x0, z0 + 3.4 + i * 0.75, PI * 0.5)
				_b(Vector3(0, 0, 0.32), Vector3(0.68, 0.95, 0.62), BRANCO)
				m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.48, 0.63))
				m.cilindro(Vector3.ZERO, 0.22, 0.2, 0.03, 14, Color(0.3, 0.45, 0.55))
				_solido(Vector3(0, 0.3, 0), Vector3(0.68, 0.62, 0.9))
			sofa(x1, z0 + 5.0, -PI * 0.5, 2.0)
			if ab: _pessoa(Vector3(x1 - 0.6, y0, z0 + 5.2), PI * 0.5, "mesa")
		_:
			if ab: _servico("Pagar uma conta atrasada", 20, func() -> void: Som.tocar("item"), bal, "Próximo!")
			for i in 3:
				escrivaninha(x0 + 0.02, z0 + 3.9 + i * 1.7, PI * 0.5, 1.3)
			for i in 4:
				cadeira(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x1 - 0.4, y0, z0 + 4.2 + i * 0.6)), Color(0.2, 0.4, 0.6))
	quadro(x1, z0 + 2.6, -PI * 0.5, 1.0, 0.7)
	planta(x1 - 0.4, z1 - 0.4, 1.3)
	if _pisos() > 1:
		elevador(x0, z0 + 1.1, PI * 0.5)
		_ponto("Subir", func() -> void: Jogo.interiores.elevador(self), Vector3(0, 0, 0.8), 1.1)
		chegada = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x0 + 1.0, y0, z0 + 1.1))
	_luz(cx, z0 + 2.6, 7.5, 1.5)
	_luz(cx, z1 - 2.6, 7.5, 1.4)


func _galpao() -> void:
	parede = Color(0.8, 0.8, 0.76)
	_casca(true, Color(0.62, 0.6, 0.57), Color(0.59, 0.57, 0.54), 3.0, [], Color(0.66, 0.67, 0.68))
	trancada = Jogo.clima.hora < 6.0 or Jogo.clima.hora > 20.0
	var h := minf(4.2, y1 - y0 - 0.6)
	var x := x0 + 0.8
	while x < x1 - 0.5:
		if absf(x - px) > 3.2:
			for k in 3:
				var z := z0 + 2.2 + k * 5.0
				if z + 2.0 > z1 - 2.5:
					continue
				_poe("prateleira", x, z)
				for l: float in [-2.0, 2.0]:
					for o: float in [-0.45, 0.45]:
						_b(Vector3(o, 0, l), Vector3(0.08, h, 0.08), Color(0.15, 0.35, 0.6))
				for y in 3:
					_b(Vector3(0, 0.15 + y * 1.35, 0), Vector3(1.0, 0.08, 4.1), Color(0.9, 0.5, 0.12), 7)
					for c in 3:
						if r.randf() < 0.75 and 0.23 + y * 1.35 + 0.9 < h:
							_b(Vector3(r.randf_range(-0.05, 0.05), 0.23 + y * 1.35, -1.35 + c * 1.35), Vector3(0.8, r.randf_range(0.5, 0.95), 1.0), Color(0.68, 0.5, 0.32).darkened(r.randf() * 0.25))
				_solido(Vector3.ZERO, Vector3(1.0, h, 4.1))
		x += 3.4
	# empilhadeira e mesa do encarregado
	_poe("empilhadeira", px + s * 1.4, z0 + 3.0, 0.5)
	_b(Vector3(0, 0.25, 0), Vector3(1.0, 0.7, 1.7), Color(0.95, 0.68, 0.12))
	_b(Vector3(0, 0.95, -0.5), Vector3(0.9, 0.2, 0.6), ESCURO)
	for l: float in [-0.42, 0.42]:
		_b(Vector3(l, 0.95, 0.0), Vector3(0.06, 1.1, 0.06), ESCURO)
		_b(Vector3(l * 0.7, 0, 0.95), Vector3(0.08, 2.1, 0.08), ESCURO)
		_b(Vector3(l * 0.7, 0.12, 1.45), Vector3(0.12, 0.05, 1.0), ACO, 7)
		for o: float in [-0.55, 0.55]:
			_b(Vector3(l * 1.15, 0, o), Vector3(0.18, 0.45, 0.45), Color(0.08, 0.08, 0.09))
	_b(Vector3(0, 2.05, 0.0), Vector3(1.0, 0.06, 1.1), ESCURO, 7)
	_solido(Vector3.ZERO, Vector3(1.1, 2.0, 1.9))
	var ex := x1 - 1.6 if s > 0.0 else x0 + 1.6
	escrivaninha(ex, z0 + 0.02, 0.0, 1.5)
	estante(ex - s * 1.8, z0 + 0.02, 0.0, 1.4, 2.0, false)
	m.xf = Transform3D(Basis.IDENTITY, Vector3(ex, y0, z0))
	_ponto("Segure E: revistar a mesa", _revistar, Vector3(0, 0, 1.0), 1.3, 1.6)
	if not trancada:
		for i in 2:
			_pessoa(Vector3(px + s * (2.6 + i), y0, z0 + 5.0 + i * 2.0), r.randf() * TAU, ["fala", "celular"][i], Pessoa.FIXOS.capanga)
	for i in 2:
		_luz((x0 + x1) * 0.5, lerpf(z0, z1, 0.28 + i * 0.45), 17.0, 4.0)


func _igreja() -> void:
	parede = Color(0.95, 0.92, 0.84)
	_casca(true, Color(0.75, 0.55, 0.4), Color(0.85, 0.78, 0.66), 1.0, [], Color(0.7, 0.54, 0.38))
	tapete(px, (z0 + z1) * 0.5, 1.6, z1 - z0 - 5.0, Color(0.6, 0.14, 0.16))
	madeira = Color(0.42, 0.26, 0.15)
	for i in 8:
		for l: float in [-1.0, 1.0]:
			var z := z1 - 4.0 - i * 1.7
			_poe("banco", px + l * 2.9, z, PI)
			_b(Vector3(0, 0.42, 0), Vector3(3.6, 0.06, 0.42), madeira.lightened(0.1), 7)
			_b(Vector3(0, 0.0, -0.2), Vector3(3.6, 0.95, 0.06), madeira)
			_solido(Vector3(0, 0, -0.05), Vector3(3.6, 0.95, 0.46))
			if r.randf() < 0.22 and _aberto():
				_pessoa(Vector3(px + l * r.randf_range(1.6, 4.0), y0, z), 0.0, "mesa")
	_poe("altar", px, z0 + 2.2)
	_b(Vector3(0, 0, -0.6), Vector3(9.0, 0.3, 3.4), Color(0.8, 0.74, 0.66))
	_solido(Vector3(0, 0, -0.6), Vector3(9.0, 0.3, 3.4))
	_b(Vector3(0, 0.3, 0), Vector3(2.4, 0.95, 0.8), BRANCO, 3, Color(0.95, 0.8, 0.4))
	_solido(Vector3(0, 0.3, 0), Vector3(2.4, 0.95, 0.8))
	for l: float in [-0.95, 0.95]:
		m.cilindro(Vector3(l, 1.25, 0), 0.04, 0.04, 0.35, 7, BRANCO)
		m.bola(Vector3(l, 1.66, 0), Vector3(0.03, 0.06, 0.03), 6, 5, Color(1.0, 0.7, 0.2, 0.0))
	_b(Vector3(0, 2.6, -2.1), Vector3(0.2, 2.6, 0.12), madeira, 7)
	_b(Vector3(0, 4.2, -2.1), Vector3(1.5, 0.2, 0.12), madeira, 7)
	# vitrais
	for i in 5:
		for l: float in [-1.0, 1.0]:
			_poe("vitral", x0 if l < 0.0 else x1, z1 - 4.0 - i * 3.6, -l * PI * 0.5)
			for k in 6:
				_b(Vector3(-0.35 + (k % 2) * 0.7, 2.4 + (k / 2) * 0.8, 0.02), Vector3(0.64, 0.74, 0.04), Color(TECIDOS[(k + i) % TECIDOS.size()].lightened(0.25), 0.55))
	m.xf = Transform3D(Basis.IDENTITY, Vector3(px, y0, z0 + 2.2))
	_ponto("Acender uma vela", func() -> void:
		Som.tocar("item", -8.0)
		Jogo.jogador.falar("Pra vó, onde ela estiver."), Vector3(0, 0, 1.6), 1.6)
	for i in 3:
		_luz(px, lerpf(z0, z1, 0.15 + i * 0.35), 11.0, 1.5)


## Casa da Faisca: oficina embaixo do proprio quarto.
func _garagem() -> void:
	parede = Color(0.82, 0.88, 0.84)
	tecido = Color(0.93, 0.42, 0.14)
	madeira = Color(0.55, 0.36, 0.22)
	_casca(true, Color(0.68, 0.65, 0.6), Color(0.64, 0.61, 0.56), 1.2, [])
	var l := x0
	_poe("bancada", l, z0 + 4.5, PI * 0.5)
	_b(Vector3(0, 0, 0.4), Vector3(4.2, 0.9, 0.75), madeira)
	_b(Vector3(0, 0.9, 0.4), Vector3(4.3, 0.07, 0.82), madeira.lightened(0.15), 7)
	_b(Vector3(0, 1.3, 0.03), Vector3(4.0, 1.0, 0.04), Color(0.2, 0.4, 0.42))
	for i in 9:
		_b(Vector3(-1.8 + i * 0.45, 1.5 + (i % 3) * 0.12, 0.07), Vector3(0.06, 0.4, 0.03), ACO if i % 2 == 0 else Color(0.85, 0.3, 0.15))
	_b(Vector3(1.3, 0.97, 0.35), Vector3(0.5, 0.34, 0.4), Color(0.3, 0.32, 0.35))
	_solido(Vector3(0, 0, 0.4), Vector3(4.2, 1.0, 0.8))
	for i in 4:
		_poe("pneu", l + 0.7, z1 - 0.8)
		m.cilindro(Vector3(0, i * 0.24, 0), 0.38, 0.38, 0.22, 14, Color(0.09, 0.09, 0.1))
	_solido(Vector3.ZERO, Vector3(0.76, 1.0, 0.76))
	cama(x1 - 0.95, z0 + 0.02, 0.0, 1.4)
	criado(x1 - 2.0, z0 + 0.02, 0.0)
	armario(x1, z0 + 3.4, -PI * 0.5, 1.8)
	_ponto("Trocar de roupa", Jogo.interiores.guarda_roupa, Vector3(0, 0, 1.0), 1.1)
	comoda(x1 - 3.0, z0 + 0.02, 0.0)
	pontos.pop_back()
	_ponto("Revistar minhas gavetas", func() -> void: Jogo.jogador.falar("Boleto, boleto, foto da vó, boleto."), Vector3(0, 0, 0.8), 0.9)
	sofa(x0 + 4.2, z0 + 0.02, 0.0)
	televisao(x0 + 4.2, z0 + 3.4, PI)
	tapete(x0 + 4.2, z0 + 1.8, 2.2, 1.5)
	geladeira(x0 + 6.4, z0 + 0.02, 0.0)
	fogao(x0 + 7.05, z0 + 0.02, 0.0)
	pia(x0 + 8.0, z0 + 0.02, 0.0, 1.2)
	mesa(x0 + 7.4, z0 + 2.8, 0.0, 0.9, 0.8, 2)
	quadro(x1, z0 + 5.6, -PI * 0.5, 1.0, 0.7)
	planta(x1 - 0.4, z1 - 0.5)
	# banheirinho
	var bx := x1 - 2.4
	_divisoria(bx, bx, z1 - 5.6, z1 - 2.6, parede, y0)
	_divisoria(bx, x1, z1 - 5.6, z1 - 5.6, parede, y0)
	vaso(x1, z1 - 4.4, -PI * 0.5)
	lavatorio(x1, z1 - 3.4, -PI * 0.5)
	chuveiro(bx + 0.06, x1, z1 - 5.54, z1 - 4.8)
	_luz(x0 + 4.0, z0 + 4.0, 9.0, 1.5)
	_luz(x1 - 3.0, z0 + 5.5, 9.0, 1.4)


func _obra() -> void:
	parede = Color(0.9, 0.88, 0.8)
	_casca(true, Color(0.55, 0.45, 0.35), Color(0.52, 0.42, 0.33), 0.8, [])
	escrivaninha(x0 + 1.2, z0 + 0.02, 0.0, 1.4)
	estante(x0 + 2.7, z0 + 0.02, 0.0, 1.0, 1.9)
	comoda(x0 + 4.0, z0 + 0.02, 0.0, false)
	quadro(x0, (z0 + z1) * 0.5, PI * 0.5, 1.2, 0.8)
	planta(x0 + 0.4, z1 - 0.4)
	_luz((x0 + x1) * 0.5, (z0 + z1) * 0.5, 6.0, 1.4)


func _farol() -> void:
	x0 = -2.9; x1 = 2.9; z0 = -2.9; z1 = 2.95
	y0 = 0.24
	y1 = 3.3
	var n := 20
	for k in n:
		var a0 := TAU * (k - 0.5) / n
		var a1 := TAU * (k + 0.5) / n
		var a := Vector2(sin(a0), cos(a0)) * 2.95
		var b := Vector2(sin(a1), cos(a1)) * 2.95
		if k == 0:
			_pano(b, a, y0 + 2.1, y1, Color(0.9, 0.87, 0.8))
			continue
		_pano(b, a, y0, y1, Color(0.9, 0.87, 0.8) if k % 2 == 0 else Color(0.86, 0.83, 0.76))
		_cx(Vector3(0, 0, 3.05), Vector3(1.0, 3.3, 0.25), Transform3D(Basis(Vector3.UP, TAU * k / n), Vector3.ZERO))
	_cx(Vector3(0, -3.0, 0), Vector3(6.4, 3.0 + y0, 6.6))
	_cx(Vector3(0, y1, 0), Vector3(6.0, 0.4, 6.0))
	m.disco(Vector3(0, y0, 0), 3.0, 20, Color(0.62, 0.5, 0.38))
	m.disco_baixo(Vector3(0, y1, 0), 3.0, 20, Color(0.7, 0.66, 0.6))
	# escada em caracol
	_poe("escada", 0, 0)
	m.cilindro(Vector3.ZERO, 0.14, 0.14, y1 - y0, 10, Color(0.3, 0.32, 0.34))
	for i in 14:
		m.xf = Transform3D(Basis(Vector3.UP, PI * 0.75 + i * 0.36), Vector3(0, y0 + 0.1 + i * 0.21, 0))
		_b(Vector3(0, 0, 0.75), Vector3(0.5, 0.05, 1.3), Color(0.5, 0.36, 0.22), 7)
	_cx(Vector3(0, y0, 0), Vector3(0.7, 2.6, 0.7))
	m.xf = Transform3D(Basis.IDENTITY, Vector3(0, y0, 0))
	_ponto("Subir até a lanterna", func() -> void: Jogo.interiores.ir(d, -1), Vector3(0, 0, 1.0), 1.3)
	chegada = Transform3D(Basis(Vector3.UP, PI), Vector3(0, y0, 1.6))
	escrivaninha(-2.6, 0.0, PI * 0.5, 1.1)
	estante(2.6, 0.0, -PI * 0.5, 1.0, 1.7)
	_luz(0.6, 1.0, 6.0, 1.4)
