extends Node3D
## Steve, o personagem de blocos do Minecraft: cabeca, corpo, bracos e pernas em caixas quadradas.
## So aparece na terceira pessoa (a main liga com F5). Feito em codigo: a pele 64x64 e gerada aqui,
## sem arquivo de imagem. Sem class_name: a main carrega com preload, para nao precisar reimportar.

## Um pixel da pele = 1/32 da altura do personagem. Ele tem 1.8 bloco de altura, como o jogador.
const ESC := 1.8 / 32.0
const COR_PELE := Color8(190, 124, 92)
## Rosto (frente da cabeca): 64 cores (8x8), amostradas da foto de referencia, linha a linha.
const ROSTO := [
	"25190b", "9a7a68", "a27b6f", "aa8276", "a37b70", "a27b6d", "8c6352", "2c1e10",
	"634b3e", "9c7668", "9b7466", "9d756a", "926e5f", "a2786b", "8a5d4c", "5c412e",
	"926d60", "9b756b", "936d64", "946c62", "8a6456", "9f776b", "865d4c", "865d4d",
	"9a7165", "dae0ef", "46327b", "9c6c63", "a07968", "47337f", "dae1f0", "936e64",
	"825844", "956e60", "9f746c", "5b3a2f", "5c3a2c", "a1786b", "845b4a", "6d4937",
	"7e523f", "885c4c", "7d5048", "613a31", "623a31", "7d5244", "7e5341", "6f4936",
	"7b4f3c", "7e5240", "663e30", "653d31", "663c31", "643e30", "765039", "704b38",
	"593c2b", "613c2a", "6a4834", "6d4935", "6c4934", "6e4935", "6f4938", "6b4a34"
]
const COR_CABELO := Color8(58, 36, 22)
const COR_CAMISA := Color8(44, 170, 176)
const COR_CALCA := Color8(64, 54, 160)
const COR_BOTA := Color8(92, 96, 104)

var cabeca: Node3D
var braco_d: Node3D
var braco_e: Node3D
var perna_d: Node3D
var perna_e: Node3D
var fase: float = 0.0
var andando: float = 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = _pele()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.roughness = 1.0
	# o corpo fica parado; cabeca, bracos e pernas giram em pivos na articulacao
	_parte(self, Vector3(0.0, 18.0, 0.0), Vector3(8.0, 12.0, 4.0), 16, 16)
	cabeca = _pivo(Vector3(0.0, 24.0, 0.0))
	_parte(cabeca, Vector3(0.0, 4.0, 0.0), Vector3(8.0, 8.0, 8.0), 0, 0)
	braco_d = _pivo(Vector3(6.0, 24.0, 0.0))
	_parte(braco_d, Vector3(0.0, -6.0, 0.0), Vector3(4.0, 12.0, 4.0), 40, 16)
	braco_e = _pivo(Vector3(-6.0, 24.0, 0.0))
	_parte(braco_e, Vector3(0.0, -6.0, 0.0), Vector3(4.0, 12.0, 4.0), 32, 48)
	perna_d = _pivo(Vector3(2.0, 12.0, 0.0))
	_parte(perna_d, Vector3(0.0, -6.0, 0.0), Vector3(4.0, 12.0, 4.0), 0, 16)
	perna_e = _pivo(Vector3(-2.0, 12.0, 0.0))
	_parte(perna_e, Vector3(0.0, -6.0, 0.0), Vector3(4.0, 12.0, 4.0), 16, 48)


## Pose do quadro: pes do jogador (x, y, z), direcao (yaw), inclinacao da cabeca (pitch),
## velocidade horizontal e se esta no chao. Os bracos e as pernas balancam enquanto ele anda.
func atualizar(dt: float, px: float, py: float, pz: float, yaw: float, pitch: float, vel: float, no_chao: bool) -> void:
	position = Vector3(px, py, pz)
	rotation = Vector3(0.0, yaw, 0.0)
	var alvo: float = 1.0 if (no_chao and vel > 0.4) else 0.0
	andando = move_toward(andando, alvo, dt * 5.0)
	fase += dt * minf(vel, 6.0) * 2.2
	var balanco: float = sin(fase) * 0.9 * andando
	perna_d.rotation.x = balanco
	perna_e.rotation.x = -balanco
	braco_d.rotation.x = -balanco * 0.9
	braco_e.rotation.x = balanco * 0.9
	cabeca.rotation.x = clampf(pitch, -1.1, 1.1)


func _pivo(pos_px: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos_px * ESC
	add_child(p)
	return p


func _parte(pai: Node3D, centro: Vector3, tam: Vector3, u0: int, v0: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _malha_caixa(centro, tam, u0, v0)
	mi.material_override = _mat
	pai.add_child(mi)


## Malha de uma caixa de tam pixels (largura, altura, profundidade), centrada em c (pixels do pivo),
## com a textura no layout do Minecraft a partir de (u0, v0). A frente do personagem e o lado -Z.
static func _malha_caixa(c: Vector3, tam: Vector3, u0: int, v0: int) -> ArrayMesh:
	var w: float = tam.x
	var h: float = tam.y
	var d: float = tam.z
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var hd: float = d * 0.5
	var ud: float = float(u0)
	var vd: float = float(v0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cima := Vector3.UP
	var baixo := Vector3.DOWN
	_face(st, c + Vector3(hw, 0.0, 0.0), Vector3(1, 0, 0), cima, hd, hh, ud, vd + d, d, h)
	_face(st, c - Vector3(hw, 0.0, 0.0), Vector3(-1, 0, 0), cima, hd, hh, ud + d + w, vd + d, d, h)
	_face(st, c + Vector3(0.0, hh, 0.0), cima, Vector3(0, 0, -1), hw, hd, ud + d, vd, w, d)
	_face(st, c - Vector3(0.0, hh, 0.0), baixo, Vector3(0, 0, 1), hw, hd, ud + d + w, vd, w, d)
	_face(st, c + Vector3(0.0, 0.0, hd), Vector3(0, 0, 1), cima, hw, hh, ud + 2.0 * d + w, vd + d, w, h)
	_face(st, c - Vector3(0.0, 0.0, hd), Vector3(0, 0, -1), cima, hw, hh, ud + d, vd + d, w, h)
	return st.commit()


## Uma face: centro, normal para fora, "para cima" da textura, meias larguras (mw, mh) e o retangulo
## (ux, uy, uw, uh) na pele em pixels. A textura sai do lado de fora sem espelhar.
static func _face(st: SurfaceTool, centro: Vector3, n: Vector3, up: Vector3, mw: float, mh: float, ux: float, uy: float, uw: float, uh: float) -> void:
	var dh: Vector3 = up.cross(n)
	var tl: Vector3 = (centro + up * mh - dh * mw) * ESC
	var tr: Vector3 = (centro + up * mh + dh * mw) * ESC
	var br: Vector3 = (centro - up * mh + dh * mw) * ESC
	var bl: Vector3 = (centro - up * mh - dh * mw) * ESC
	var a := Vector2(ux, uy) / 64.0
	var b := Vector2(ux + uw, uy) / 64.0
	var cc := Vector2(ux + uw, uy + uh) / 64.0
	var e := Vector2(ux, uy + uh) / 64.0
	_vert(st, tl, n, a)
	_vert(st, tr, n, b)
	_vert(st, br, n, cc)
	_vert(st, tl, n, a)
	_vert(st, br, n, cc)
	_vert(st, bl, n, e)


static func _vert(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)


## Pele 64x64 do layout clássico do Minecraft: cabeca (0,0), corpo (16,16), bracos e pernas nos cantos.
func _pele() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(COR_PELE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	# cabeca: cabelo no topo, nas costas e numa franja de 2 pixels nos lados e na frente
	img.fill_rect(Rect2i(8, 0, 8, 8), COR_CABELO)
	img.fill_rect(Rect2i(24, 8, 8, 8), COR_CABELO)
	img.fill_rect(Rect2i(0, 8, 24, 2), COR_CABELO)
	# rosto (frente): cada pixel recebe a cor da grade amostrada da foto, um pouco mais clara
	# (a foto tem sombra e a nossa luz deixa a cena ~20% mais escura)
	for r in range(8):
		for c in range(8):
			var k: Color = Color.html("#" + ROSTO[r * 8 + c])
			img.set_pixel(8 + c, 8 + r, Color(minf(k.r * 1.2, 1.0), minf(k.g * 1.2, 1.0), minf(k.b * 1.2, 1.0)))
	# a primeira linha da frente e cabelo (a franja), senao o Steve parece careca
	img.fill_rect(Rect2i(8, 8, 8, 1), COR_CABELO)
	# corpo: camisa
	img.fill_rect(Rect2i(16, 16, 24, 16), COR_CAMISA)
	# bracos: manga curta de camisa (as 8 linhas do topo); o resto do braco e pele
	img.fill_rect(Rect2i(40, 16, 16, 8), COR_CAMISA)
	img.fill_rect(Rect2i(32, 48, 16, 8), COR_CAMISA)
	# pernas: calca, com bota nas 2 linhas de baixo
	img.fill_rect(Rect2i(0, 16, 16, 16), COR_CALCA)
	img.fill_rect(Rect2i(0, 30, 16, 2), COR_BOTA)
	img.fill_rect(Rect2i(16, 48, 16, 16), COR_CALCA)
	img.fill_rect(Rect2i(16, 62, 16, 2), COR_BOTA)
	# variacao leve de cor e manchas escuras na pele dos bracos, como na referencia
	for y in range(64):
		for x in range(64):
			var c: Color = img.get_pixel(x, y)
			var k: float = 1.0 + rng.randf_range(-0.05, 0.05)
			var na_pele_do_braco: bool = (x >= 40 and x < 56 and y >= 24 and y < 32) or (x >= 32 and x < 48 and y >= 56 and y < 64)
			if na_pele_do_braco and rng.randf() < 0.12:
				k *= 0.8
			img.set_pixel(x, y, Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), 1.0))
	return ImageTexture.create_from_image(img)
