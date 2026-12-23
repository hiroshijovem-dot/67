class_name Objetos
extends RefCounted
## Moldes dos objetos de rua (um ArrayMesh por tipo, repetidos via MultiMesh).
## A cor da instancia multiplica as partes brancas.

const QUEBRAVEIS: Array[String] = ["poste", "lixeira", "hidrante", "telefone", "banca", "saco", "banco", "mesa", "guardasol", "cadeira", "cone", "barril", "semaforo", "arbusto"]
const ALCANCE := {"lixeira": 110.0, "hidrante": 110.0, "saco": 90.0, "cone": 110.0, "cadeira": 120.0, "mesa": 130.0, "banco": 130.0, "telefone": 140.0, "banca": 160.0, "barril": 130.0, "lente": 180.0, "arvore": 330.0, "ipe": 330.0, "coqueiro": 420.0, "arbusto": 160.0, "guardasol": 260.0, "poste": 300.0, "semaforo": 260.0, "poste_fio": 330.0, "mancha": 420.0, "porta": 260.0, "porta_vidro": 300.0, "portao": 340.0, "fundo": 260.0}

const B := Color.WHITE


static func criar_todos() -> Dictionary:
	var r := {}
	for t: String in ["coqueiro", "arvore", "ipe", "arbusto", "poste", "poste_fio", "semaforo", "banco", "lixeira", "hidrante",
			"telefone", "banca", "saco", "mesa", "guardasol", "cadeira", "cone", "barril", "refletor", "caju", "porta", "porta_vidro", "portao", "fundo"]:
		var m := Malha.new()
		Objetos.new().call("_" + t, m)
		r[t] = m.malha()
	var q := Malha.new()
	q.quad_uv(Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5), B,
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2.ZERO)
	r["mancha"] = q.malha()
	var l := Malha.new()
	l.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	l.disco(Vector3.ZERO, 0.15, 12, B)
	r["lente"] = l.malha()
	return r


## Folhas de porta: 1 x 1 m, esticadas ate o tamanho do vao. Frente = +Z.
func _porta(m: Malha) -> void:
	m.caixa(Vector3.ZERO, Vector3(1, 1, 0.07), B, 7)
	for x: float in [-0.22, 0.22]:
		for y: float in [0.1, 0.55]:
			m.caixa(Vector3(x, y, 0.03), Vector3(0.32, 0.34, 0.03), Color(0.82, 0.82, 0.82), 7)
	m.bola(Vector3(0.4, 0.46, 0.07), Vector3(0.035, 0.02, 0.035), 6, 4, Color(0.95, 0.8, 0.35))


func _porta_vidro(m: Malha) -> void:
	var al := Color(0.5, 0.52, 0.54)
	m.extra = Vector2(1, 0)
	m.caixa(Vector3.ZERO, Vector3(0.96, 0.98, 0.03), Color(0.16, 0.26, 0.3), 7)
	m.extra = Vector2.ZERO
	for x: float in [-0.485, -0.01, 0.01, 0.485]:
		m.caixa(Vector3(x, 0, 0), Vector3(0.028, 1, 0.08), al, 7)
	m.caixa(Vector3.ZERO, Vector3(1, 0.06, 0.08), al, 7)
	m.caixa(Vector3(0, 0.96, 0), Vector3(1, 0.04, 0.08), al, 7)
	for x: float in [-0.06, 0.06]:
		m.caixa(Vector3(x, 0.36, 0.07), Vector3(0.018, 0.24, 0.05), Color(0.92, 0.9, 0.84), 7)


func _portao(m: Malha) -> void:
	for k in 12:
		m.caixa(Vector3(0, k / 12.0, 0), Vector3(1, 0.076, 0.12), Color(0.5, 0.54, 0.56) if k % 2 == 0 else Color(0.42, 0.46, 0.48), 7)
	m.caixa(Vector3(0, 0.05, 0.08), Vector3(0.12, 0.03, 0.05), Color(0.95, 0.75, 0.2), 7)


func _fundo(m: Malha) -> void:
	m.quad(Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0), Color(0.12, 0.1, 0.09))


func _coqueiro(m: Malha) -> void:
	var p := Vector3.ZERO
	var r := 0.24
	var tr := Color(0.5, 0.4, 0.29)
	for i in 9:
		var k := (i + 1) / 9.0
		var q := Vector3(sin(k * 1.3) * 1.1, 7.6 * k, 0)
		m.tubo(p, q, r, 7, tr.darkened(0.12 if i % 2 == 0 else 0.0), r * 0.93)
		p = q
		r *= 0.93
	for k in 4:
		var a := k * 1.6
		m.bola(p + Vector3(cos(a) * 0.28, -0.22, sin(a) * 0.28), Vector3(0.17, 0.2, 0.17), 6, 5, Color(0.42, 0.5, 0.16))
	for k in 11:
		var a := TAU * k / 11.0 + (k % 2) * 0.2
		var sobe := 0.75 if k % 2 == 0 else 0.25
		var ant := p
		var d := Vector3(cos(a), 0, sin(a))
		var lat := Vector3(-d.z, 0, d.x)
		var lw := 0.12
		for s in 6:
			var f := (s + 1) / 6.0
			var q := p + d * (3.3 * f) + Vector3(0, sobe * 2.2 * f - (2.4 + sobe) * f * f, 0)
			var w := 0.62 * sin(minf(1.0, f * 1.15) * PI * 0.86 + 0.25) + 0.03
			var c := Color(0.2, 0.42, 0.13).lerp(Color(0.42, 0.58, 0.18), f)
			var c2 := c.darkened(0.25)
			var q0 := Vector3(0, -0.32, 0)
			m.extra = Vector2(0.35, f * 0.55)
			for lado: float in [-1.0, 1.0]:
				var a0 := ant + lat * lw * lado + q0 * lw
				var a1 := q + lat * w * lado + q0 * w
				if lado > 0:
					m.quad(ant, a0, a1, q, c)
					m.quad(a0, ant, q, a1, c2)
				else:
					m.quad(a0, ant, q, a1, c)
					m.quad(ant, a0, a1, q, c2)
			ant = q
			lw = w
	m.extra = Vector2.ZERO


func _copa(m: Malha, a: Color, b: Color, seed_: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = seed_
	m.tubo(Vector3.ZERO, Vector3(0.1, 2.4, 0), 0.26, 8, Color(0.36, 0.26, 0.18), 0.18)
	for k in 4:
		var an := k * 1.7
		m.tubo(Vector3(0.1, 2.2, 0), Vector3(cos(an) * 1.2, 3.8, sin(an) * 1.2), 0.13, 5, Color(0.36, 0.26, 0.18), 0.06)
	m.extra = Vector2(0, 0.12)
	for k in 8:
		var an := TAU * k / 7.0
		var r := 1.25 if k < 7 else 0.0
		var p := Vector3(cos(an) * r, 4.1 + g.randf_range(-0.3, 0.5) + (0.9 if k == 7 else 0.0), sin(an) * r)
		var t := g.randf_range(1.15, 1.55)
		m.bola(p, Vector3(t, t * 0.82, t), 8, 6, a, 0.1, b)
	m.extra = Vector2.ZERO


func _arvore(m: Malha) -> void:
	_copa(m, Color(0.36, 0.55, 0.19), Color(0.1, 0.24, 0.09), 3)


func _ipe(m: Malha) -> void:
	_copa(m, Color(1.0, 0.8, 0.16), Color(0.72, 0.44, 0.07), 9)


func _arbusto(m: Malha) -> void:
	m.extra = Vector2(0, 0.08)
	for k in 4:
		m.bola(Vector3(cos(k * 1.7) * 0.4, 0.4, sin(k * 1.7) * 0.4), Vector3(0.55, 0.5, 0.55), 7, 5, Color(0.34, 0.54, 0.2), 0.12, Color(0.1, 0.23, 0.08))
	for k in 6:
		m.bola(Vector3(cos(k * 1.05) * 0.62, 0.6 + (k % 3) * 0.12, sin(k * 1.05) * 0.62), Vector3.ONE * 0.09, 5, 4, [Color(0.95, 0.25, 0.4), Color(1, 0.75, 0.2)][k % 2])
	m.extra = Vector2.ZERO


func _poste(m: Malha) -> void:
	var c := Color(0.24, 0.3, 0.31)
	m.cilindro(Vector3.ZERO, 0.17, 0.13, 0.7, 8, c)
	m.tubo(Vector3(0, 0.6, 0), Vector3(0, 6.6, 0), 0.075, 7, c, 0.06)
	m.tubo(Vector3(0, 6.5, 0), Vector3(0, 7.2, 1.1), 0.055, 6, c)
	m.tubo(Vector3(0, 7.2, 1.1), Vector3(0, 7.2, 2.0), 0.055, 6, c)
	m.caixa(Vector3(0, 7.08, 2.1), Vector3(0.34, 0.16, 0.85), c)
	m.caixa(Vector3(0, 7.03, 2.12), Vector3(0.26, 0.06, 0.7), Color(1.0, 0.86, 0.6, 0.0), 5)


func _poste_fio(m: Malha) -> void:
	var c := Color(0.58, 0.55, 0.5)
	m.cilindro(Vector3.ZERO, 0.19, 0.13, 8.4, 8, c)
	m.caixa(Vector3(0, 7.85, 0), Vector3(2.0, 0.14, 0.14), Color(0.42, 0.32, 0.23), 7)
	for x: float in [-0.8, 0.0, 0.8]:
		m.cilindro(Vector3(x, 7.98, 0), 0.05, 0.05, 0.14, 6, Color(0.5, 0.26, 0.18))
	m.cilindro(Vector3(0.35, 6.2, 0), 0.24, 0.24, 0.8, 9, Color(0.5, 0.52, 0.52))


func _semaforo(m: Malha) -> void:
	var c := Color(0.92, 0.72, 0.14)
	m.tubo(Vector3.ZERO, Vector3(0, 6.2, 0), 0.1, 7, Color(0.25, 0.27, 0.28))
	m.tubo(Vector3(0, 6.0, 0), Vector3(-3.5, 6.2, 0), 0.07, 6, Color(0.25, 0.27, 0.28))
	m.caixa(Vector3(-3.3, 4.85, 0), Vector3(0.46, 1.4, 0.36), Color(0.1, 0.1, 0.11), 7)
	m.caixa(Vector3(-3.3, 4.78, -0.12), Vector3(0.66, 1.54, 0.05), c, 7)
	for k in 3:
		m.caixa(Vector3(-3.3, 5.28 + k * 0.42 - 0.17, 0.28), Vector3(0.4, 0.04, 0.24), Color(0.1, 0.1, 0.11), 7)


func _banco(m: Malha) -> void:
	for k in 3:
		m.caixa(Vector3(0, 0.44, -0.18 + k * 0.18), Vector3(1.8, 0.05, 0.14), Color(0.55, 0.35, 0.2), 7)
		m.caixa(Vector3(0, 0.6 + k * 0.17, -0.32), Vector3(1.8, 0.13, 0.05), Color(0.55, 0.35, 0.2), 7)
	for s: float in [-0.75, 0.75]:
		m.caixa(Vector3(s, 0, -0.05), Vector3(0.09, 0.45, 0.5), Color(0.18, 0.2, 0.2))
		m.caixa(Vector3(s, 0.45, -0.3), Vector3(0.07, 0.6, 0.06), Color(0.18, 0.2, 0.2))


func _lixeira(m: Malha) -> void:
	m.tubo(Vector3.ZERO, Vector3(0, 1.0, 0), 0.05, 6, Color(0.25, 0.25, 0.26))
	m.cilindro(Vector3(0, 0.45, 0.12), 0.2, 0.26, 0.6, 9, B)
	m.cilindro(Vector3(0, 1.05, 0.12), 0.28, 0.22, 0.09, 9, Color(0.2, 0.2, 0.2))


func _hidrante(m: Malha) -> void:
	m.cilindro(Vector3.ZERO, 0.2, 0.17, 0.12, 8, B)
	m.cilindro(Vector3(0, 0.12, 0), 0.13, 0.13, 0.5, 8, B)
	m.bola(Vector3(0, 0.64, 0), Vector3(0.16, 0.14, 0.16), 8, 5, B)
	m.tubo(Vector3(-0.24, 0.45, 0), Vector3(0.24, 0.45, 0), 0.075, 7, Color(0.9, 0.85, 0.6))


## Telefone publico dentro de um casco de caranguejo (o simbolo da cidade).
func _telefone(m: Malha) -> void:
	m.tubo(Vector3.ZERO, Vector3(0, 1.3, 0.1), 0.06, 7, Color(0.3, 0.3, 0.32))
	m.bola(Vector3(0, 1.65, 0), Vector3(0.52, 0.42, 0.34), 12, 8, B)
	for s: float in [-1.0, 1.0]:
		m.tubo(Vector3(s * 0.22, 1.98, 0.02), Vector3(s * 0.26, 2.24, 0.02), 0.03, 5, B)
		m.bola(Vector3(s * 0.26, 2.28, 0.02), Vector3.ONE * 0.075, 7, 5, Color(0.08, 0.08, 0.09))
		m.tubo(Vector3(s * 0.45, 1.5, 0), Vector3(s * 0.74, 1.75, 0.1), 0.06, 5, B)
		m.bola(Vector3(s * 0.76, 1.86, 0.1), Vector3(0.1, 0.15, 0.08), 7, 5, B)
	m.caixa(Vector3(0, 1.42, -0.3), Vector3(0.36, 0.45, 0.14), Color(0.16, 0.16, 0.18), 7)


func _banca(m: Malha) -> void:
	m.caixa(Vector3(0, 0, 0), Vector3(2.4, 0.9, 1.1), B)
	for k in 9:
		m.caixa(Vector3(-0.96 + k * 0.24, 0.9, 0.2), Vector3(0.18, 0.2, 0.5), Color.from_hsv(k * 0.13, 0.65, 0.9))
	for s: float in [-1.12, 1.12]:
		m.tubo(Vector3(s, 0.9, -0.4), Vector3(s, 2.4, -0.4), 0.035, 5, Color(0.85, 0.85, 0.82))
	for k in 6:
		var x0 := -1.35 + k * 0.45
		var c := B if k % 2 == 0 else Color(0.95, 0.93, 0.88)
		m.quad(Vector3(x0, 2.1, 1.1), Vector3(x0 + 0.45, 2.1, 1.1), Vector3(x0 + 0.45, 2.5, -0.6), Vector3(x0, 2.5, -0.6), c)
		m.quad(Vector3(x0 + 0.45, 2.09, 1.1), Vector3(x0, 2.09, 1.1), Vector3(x0, 2.49, -0.6), Vector3(x0 + 0.45, 2.49, -0.6), c.darkened(0.35))


func _saco(m: Malha) -> void:
	m.bola(Vector3(0, 0.26, 0), Vector3(0.36, 0.3, 0.32), 8, 6, Color(0.1, 0.1, 0.12), 0.08)
	m.bola(Vector3(0.45, 0.2, 0.2), Vector3(0.28, 0.24, 0.28), 8, 6, Color(0.12, 0.25, 0.5), 0.08)
	m.cilindro(Vector3(0, 0.52, 0), 0.05, 0.1, 0.14, 6, Color(0.1, 0.1, 0.12))


func _mesa(m: Malha) -> void:
	m.cilindro(Vector3(0, 0.7, 0), 0.5, 0.5, 0.04, 14, B)
	m.tubo(Vector3.ZERO, Vector3(0, 0.7, 0), 0.04, 6, Color(0.8, 0.8, 0.8))
	m.cilindro(Vector3.ZERO, 0.3, 0.1, 0.05, 10, Color(0.8, 0.8, 0.8))
	m.cilindro(Vector3(0.15, 0.74, 0.1), 0.04, 0.035, 0.22, 7, Color(0.35, 0.2, 0.08))
	for k in 4:
		var a := k * PI * 0.5
		var v := m.xf
		m.xf = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.85, 0, cos(a) * 0.85))
		m.caixa(Vector3(0, 0.4, 0), Vector3(0.42, 0.05, 0.42), B, 7)
		m.caixa(Vector3(0, 0.45, 0.2), Vector3(0.42, 0.45, 0.04), B, 7)
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			m.tubo(Vector3(s.x * 0.18, 0.4, s.y * 0.18), Vector3(s.x * 0.21, 0, s.y * 0.21), 0.02, 4, B)
		m.xf = v


func _guardasol(m: Malha) -> void:
	m.tubo(Vector3.ZERO, Vector3(0.12, 2.2, 0), 0.03, 5, Color(0.9, 0.9, 0.86))
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		var c := B if k % 2 == 0 else Color(0.97, 0.95, 0.9)
		var t := Vector3(0.12, 2.35, 0)
		var pa := Vector3(cos(a) * 1.35 + 0.12, 1.85, -sin(a) * 1.35)
		var pb := Vector3(cos(b) * 1.35 + 0.12, 1.85, -sin(b) * 1.35)
		m.tri(pa, pb, t, c)
		m.tri(pb, pa, t - Vector3(0, 0.02, 0), c.darkened(0.4))
		var q := Vector3(0, -0.16, 0)
		m.quad(pa + q, pb + q, pb, pa, c.darkened(0.08))


func _cadeira(m: Malha) -> void:
	m.quad(Vector3(-0.3, 0.26, 0.5), Vector3(0.3, 0.26, 0.5), Vector3(0.3, 0.2, -0.2), Vector3(-0.3, 0.2, -0.2), B)
	m.quad(Vector3(-0.3, 0.2, -0.2), Vector3(0.3, 0.2, -0.2), Vector3(0.3, 0.85, -0.62), Vector3(-0.3, 0.85, -0.62), B)
	m.quad(Vector3(0.3, 0.2, -0.22), Vector3(-0.3, 0.2, -0.22), Vector3(-0.3, 0.85, -0.64), Vector3(0.3, 0.85, -0.64), B)
	for s: float in [-0.32, 0.32]:
		m.tubo(Vector3(s, 0, 0.45), Vector3(s, 0.45, -0.3), 0.02, 4, Color(0.85, 0.85, 0.85))
		m.tubo(Vector3(s, 0, -0.5), Vector3(s, 0.45, 0.3), 0.02, 4, Color(0.85, 0.85, 0.85))


func _cone(m: Malha) -> void:
	m.caixa(Vector3.ZERO, Vector3(0.45, 0.05, 0.45), Color(0.95, 0.35, 0.08))
	m.cilindro(Vector3(0, 0.05, 0), 0.17, 0.11, 0.25, 9, Color(0.95, 0.35, 0.08), false)
	m.cilindro(Vector3(0, 0.3, 0), 0.11, 0.07, 0.2, 9, Color(0.95, 0.95, 0.92), false)
	m.cilindro(Vector3(0, 0.5, 0), 0.07, 0.03, 0.2, 9, Color(0.95, 0.35, 0.08))


func _barril(m: Malha) -> void:
	m.cilindro(Vector3.ZERO, 0.31, 0.31, 0.92, 12, B)
	for y: float in [0.0, 0.3, 0.6, 0.87]:
		m.cilindro(Vector3(0, y, 0), 0.335, 0.335, 0.05, 12, B.darkened(0.15))


func _refletor(m: Malha) -> void:
	m.cilindro(Vector3.ZERO, 0.2, 0.12, 11.0, 8, Color(0.6, 0.6, 0.58))
	m.caixa(Vector3(0, 11, 0), Vector3(2.4, 1.3, 0.2), Color(0.25, 0.26, 0.27), 7)
	for i in 4:
		for j in 2:
			m.caixa(Vector3(-0.85 + i * 0.57, 11.15 + j * 0.55, 0.12), Vector3(0.42, 0.42, 0.06), Color(1, 0.96, 0.85, 0.0), 7)


## Caju dourado (colecionavel).
func _caju(m: Malha) -> void:
	m.extra = Vector2(0.9, 0)
	m.bola(Vector3(0, 0.5, 0), Vector3(0.24, 0.32, 0.24), 12, 9, Color(1.0, 0.72, 0.12, 0.55), 0.0, Color(1.0, 0.38, 0.08, 0.55))
	m.bola(Vector3(0.05, 0.14, 0), Vector3(0.17, 0.1, 0.1), 10, 7, Color(0.42, 0.36, 0.22))
	m.tubo(Vector3(0, 0.8, 0), Vector3(0.03, 0.95, 0), 0.02, 5, Color(0.3, 0.4, 0.12))
	m.extra = Vector2.ZERO
