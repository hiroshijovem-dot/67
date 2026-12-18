class_name Tela
## Textura de um modelo de bloco (estilo Minecraft): reserva a area de cada caixa, pinta as faces
## e os detalhes (olhos, boca, manchas). Usada pelos bichos e pelos monstros.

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


## Faces de uma caixa no layout do Minecraft, a partir da origem (u, v) da textura.
static func faces(o: Vector2i, w: int, h: int, d: int) -> Dictionary:
	return {
		"cima": Rect2i(o.x + d, o.y, w, d),
		"baixo": Rect2i(o.x + d + w, o.y, w, d),
		"direita": Rect2i(o.x, o.y + d, d, h),
		"frente": Rect2i(o.x + d, o.y + d, w, h),
		"esquerda": Rect2i(o.x + d + w, o.y + d, d, h),
		"tras": Rect2i(o.x + 2 * d + w, o.y + d, w, h),
	}


## Malha de uma caixa centrada na origem (tam em pixels de modelo, 16 = 1 bloco), com as faces
## mapeadas nas areas da textura. A frente (-Z, lado da cabeca) fica com a textura de frente para fora.
static func malha(tam_px: Vector3, fac: Dictionary, ts: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var meio := tam_px * (1.0 / 32.0)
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
