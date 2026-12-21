class_name Atlas
extends RefCounted
## Atlas de texturas em pixel art: porta fiel do buildAtlas() do game.js.
## 8 colunas x 4 linhas de tiles de 16 px, numerados como no site (0 a 30).
## Usa o mesmo gerador mulberry32 e a mesma ordem de chamadas, entao cada pixel sai igual.
## Tambem gera os icones isometricos da barra de itens e do inventario (iconFor do site).

const TILE := 16
const COLS := 8
const ROWS := 6

static var _img: Image = null
static var _tex: ImageTexture = null
static var _icons: Dictionary = {}
static var _medias: Dictionary = {}


## Gerador mulberry32 igual ao do site (inteiros de 32 bits emulados em 64).
class Mulb:
	var a: int = 0

	func _init(seed_v: int) -> void:
		a = seed_v

	func next() -> float:
		a = Atlas._i32(a + 0x6D2B79F5)
		var t: int = Atlas._imul(a ^ Atlas._ushr(a, 15), 1 | a)
		t = Atlas._i32(t + Atlas._imul(t ^ Atlas._ushr(t, 7), 61 | t)) ^ t
		return float(Atlas._ushr(t ^ Atlas._ushr(t, 14), 0)) / 4294967296.0


static func get_texture() -> ImageTexture:
	if _tex == null:
		_build()
	return _tex


## Converte (tile, u, v) do site para UV da Godot: v de cima para baixo, com a mesma margem de 0.0008.
static func tile_uv(tile: int, u: float, v: float) -> Vector2:
	var e: float = 0.0008
	var uu: float = u * (1.0 - 2.0 * e) + e
	var vv: float = v * (1.0 - 2.0 * e) + e
	return Vector2((float(tile % COLS) + uu) / float(COLS), (float(tile / COLS) + 1.0 - vv) / float(ROWS))


static func _i32(v: int) -> int:
	v = v & 0xFFFFFFFF
	if v >= 0x80000000:
		v -= 0x100000000
	return v


static func _ushr(v: int, n: int) -> int:
	return (v & 0xFFFFFFFF) >> n


## Math.imul: multiplica e devolve os 32 bits baixos com sinal, sem estourar 64 bits.
static func _imul(a: int, b: int) -> int:
	var al: int = a & 0xFFFFFFFF
	var bl: int = b & 0xFFFFFFFF
	var r: int = (al * (bl & 0xFFFF) + ((((al * (bl >> 16)) & 0xFFFF) << 16))) & 0xFFFFFFFF
	return _i32(r)


static func _build() -> void:
	_img = Image.create(TILE * COLS, TILE * ROWS, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	for t in [0, 2, 1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15, 14, 16, 17, 18, 13, 19, 20, 21, 22, 23, 25, 26, 27, 28, 29, 30, 24, 31, 32, 33, 34, 35, 36, 40, 41, 42, 43, 44, 45]:
		_paint(t)
	_tex = ImageTexture.create_from_image(_img)


static func _paint(tile: int) -> void:
	var r := Mulb.new(tile * 977 + 5)
	var ox: int = (tile % COLS) * TILE
	var oy: int = (tile / COLS) * TILE
	for y in range(TILE):
		for x in range(TILE):
			var c: Array = _pixel(tile, x, y, r)
			var a: float = c[3] if c.size() > 3 else 255.0
			_img.set_pixel(ox + x, oy + y, Color(
				clampf(c[0] / 255.0, 0.0, 1.0), clampf(c[1] / 255.0, 0.0, 1.0), clampf(c[2] / 255.0, 0.0, 1.0), clampf(a / 255.0, 0.0, 1.0)))


## cor com variacao aleatoria (jit do site): uma chamada de r por pixel
static func _jit(c: Array, r: Mulb, k: float) -> Array:
	var d: float = (r.next() - 0.5) * 2.0 * k
	return [c[0] + d, c[1] + d, c[2] + d, 255.0]


static func _sh(c: Array, k: float) -> Array:
	return [c[0] * k, c[1] * k, c[2] * k, c[3] if c.size() > 3 else 255.0]


## Furo da folhagem (pixel transparente). Usa ruido e nao o gerador r, para o mesmo pixel dar sempre o mesmo resultado.
static func _leaf_hole(x: int, y: int) -> bool:
	var clump: float = JsNoise.vnoise(x * 0.55 + 3.0, y * 0.55 + 11.0)
	var speck: float = JsNoise.hash2(x * 7 + 1, y * 5 + 3)
	return clump < 0.31 + 0.14 * (speck - 0.5)


static func _grass_top(r: Mulb) -> Array:
	var c: Array = _jit([88, 160, 58], r, 18)
	return _sh(c, 0.78) if r.next() < 0.08 else c


static func _dirt(r: Mulb) -> Array:
	var c: Array = _jit([134, 96, 67], r, 14)
	if r.next() < 0.06:
		return _sh(c, 0.7)
	if r.next() < 0.04:
		return _sh(c, 1.2)
	return c


static func _plaster(c: Array, x: int, y: int, r: Mulb) -> Array:
	var v: Array = _jit(c, r, 7)
	return _sh(v, 0.9) if y % 8 == 7 else v


static func _ore(dot_c: Array, x: int, y: int, r: Mulb) -> Array:
	var c: Array = _jit([126, 126, 132], r, 12)
	var cluster: bool = JsNoise.hash2((x >> 1) * 7 + 11, (y >> 1) * 5 + 3) > 0.7 and r.next() < 0.8
	return _jit(dot_c, r, 14) if cluster else c


static func _pixel(t: int, x: int, y: int, r: Mulb) -> Array:
	match t:
		0:
			return _grass_top(r)
		1:
			var edge: int = 3 + (1 if JsNoise.hash2(x * 3 + 1, 77) < 0.5 else 0) + (1 if JsNoise.hash2(x * 5 + 9, 31) < 0.25 else 0)
			return _grass_top(r) if y < edge else _dirt(r)
		2:
			return _dirt(r)
		3:
			var c: Array = _jit([126, 126, 132], r, 12)
			var blob: float = sin(x * 1.7 + y * 0.9) + cos(y * 1.9 - x * 0.6)
			if blob > 1.1:
				return _sh(c, 0.82)
			if blob < -1.2:
				return _sh(c, 1.12)
			return c
		4:
			return _jit([220, 205, 148], r, 9)
		5:
			var col: float = 0.82 + JsNoise.hash2(x, 5) * 0.3
			return _sh(_jit([104, 78, 48], r, 8), col)
		6:
			var d: float = maxf(absf(x - 7.5), absf(y - 7.5))
			if d > 6.5:
				return _jit([88, 64, 38], r, 8)
			return _jit([168, 132, 82] if int(floorf(d)) % 2 != 0 else [140, 106, 62], r, 8)
		7:
			# folhagem recortada: furos transparentes, folhas com luz na borda de cima e sombra na de baixo
			if _leaf_hole(x, y):
				return [0.0, 0.0, 0.0, 0.0]
			var tone: float = JsNoise.vnoise(x * 0.5 + 40.0, y * 0.5 + 7.0)
			var lr: float = 0.92 + 0.16 * r.next()
			var lc: Array = [(38.0 + 46.0 * tone) * lr, (92.0 + 56.0 * tone) * lr, (36.0 + 20.0 * tone) * lr, 255.0]
			if r.next() < 0.03:
				lc = [136.0, 150.0, 60.0, 255.0]
			if _leaf_hole(x, y - 1):
				return _sh(lc, 1.22)
			if _leaf_hole(x, y + 1):
				return _sh(lc, 0.72)
			return lc
		8:
			var row: int = y >> 2
			if y % 4 == 3:
				return [112.0, 80.0, 44.0, 255.0]
			var pc: Array = _jit([182, 142, 86] if row % 2 != 0 else [170, 130, 78], r, 7)
			return _sh(pc, 0.7) if (x + row * 5) % 16 == 0 else pc
		9:
			var big_t: float = TAU / 16.0
			var s: float = sin((2 * x + y) * big_t) * 0.5 + cos((3 * y - x) * big_t) * 0.5
			if r.next() < 0.035:
				return [175.0, 228.0, 255.0, 205.0]
			return [38.0 + s * 14.0, 122.0 + s * 18.0, 202.0 + s * 16.0, 188.0]
		10:
			var brow: int = y >> 2
			var off: int = (brow % 2) * 4
			if y % 4 == 3 or (x + off) % 8 == 7:
				return _jit([196, 192, 184], r, 6)
			return _jit([158, 66, 52], r, 14)
		11:
			return _jit([241, 246, 251], r, 6)
		12:
			var sedge: int = 4 + (1 if JsNoise.hash2(x * 3 + 4, 12) < 0.5 else 0)
			return _jit([241, 246, 251], r, 6) if y < sedge else _dirt(r)
		13:
			var e: bool = x == 0 or y == 0 or x == 15 or y == 15
			if e:
				return [200.0, 230.0, 245.0, 230.0]
			if (x == y and x > 2 and x < 7) or (x == y + 1 and x > 3 and x < 7):
				return [255.0, 255.0, 255.0, 170.0]
			return [190.0, 225.0, 245.0, 38.0]
		14:
			var b: float = sin(x * 1.3 + y * 0.7) + cos(y * 1.5 - x * 0.9) + sin((x + y) * 0.8)
			if b > 1.5:
				return _jit([120, 32, 10], r, 10)
			if b < -1.2:
				return _jit([255, 214, 70], r, 14)
			return _jit([238, 108, 22], r, 22)
		15:
			var c15: Array = _jit([178, 160, 112], r, 8)
			return _sh(c15, 0.8) if r.next() < 0.07 else c15
		16:
			var lamp_edge: bool = x == 0 or y == 0 or x == 15 or y == 15
			if lamp_edge:
				return [120.0, 92.0, 40.0, 255.0]
			if absf(x - 7.5) < 3 and absf(y - 7.5) < 3:
				return _jit([255, 250, 214], r, 6)
			return _jit([255, 200, 100], r, 12)
		17:
			var c17: Array = _jit([156, 156, 162], r, 10)
			return [215.0, 215.0, 222.0, 255.0] if r.next() < 0.05 else c17
		18:
			var blob2: float = sin(x * 1.3 + y * 0.8) + cos(y * 1.7 - x * 0.5)
			var c18: Array = _jit([112, 112, 120], r, 12)
			if blob2 > 1.2:
				return _sh(c18, 0.78)
			if blob2 < -1.1:
				return _sh(c18, 1.18)
			return c18
		19:
			return _plaster([64, 128, 196], x, y, r)
		20:
			return _plaster([232, 120, 164], x, y, r)
		21:
			return _plaster([242, 204, 74], x, y, r)
		22:
			return _plaster([96, 178, 102], x, y, r)
		23:
			return _ore([34, 34, 40], x, y, r)
		32:
			# cascalho: pedrinhas cinza de tons variados
			var g32: Array = _jit([132, 128, 122], r, 26)
			var peb32: float = JsNoise.hash2((x >> 2) * 5 + 3, (y >> 2) * 7 + 1)
			if peb32 > 0.6:
				g32 = _jit([164, 160, 152], r, 14)
			elif peb32 < 0.3:
				g32 = _jit([96, 92, 88], r, 14)
			return [g32[0], g32[1], g32[2], 255.0]
		33:
			# obsidiana: preto roxo, com brilhos
			var o33: Array = _jit([26, 20, 38], r, 10)
			if JsNoise.hash2(x * 2 + 5, y * 3 + 9) > 0.85:
				o33 = _jit([84, 60, 118], r, 16)
			return [o33[0], o33[1], o33[2], 255.0]
		34:
			return _ore([46, 214, 94], x, y, r)
		25:
			return _ore([206, 160, 120], x, y, r)
		26:
			return _ore([250, 206, 60], x, y, r)
		27:
			return _ore([110, 232, 236], x, y, r)
		28:
			if (x == 0 or x == 15 or y % 5 == 2) and r.next() < 0.2:
				return [235.0, 235.0, 215.0, 255.0]
			var rib: float = 1.12 if x % 4 == 1 else (1.0 if x % 4 == 2 else 0.86)
			return _sh(_jit([62, 134, 60], r, 10), rib)
		29:
			var dc: float = Vector2(x - 7.5, y - 7.5).length()
			if dc > 6.0:
				return _sh(_jit([48, 110, 48], r, 8), 0.8)
			return _jit([84, 160, 70], r, 10)
		30:
			# folhagem de pinheiro: mesmos furos das folhas, com neve em alguns pontos
			if _leaf_hole(x, y):
				return [0.0, 0.0, 0.0, 0.0]
			if r.next() < 0.12:
				return _jit([226, 236, 242], r, 6)
			var pc30: Array = _jit([30, 78, 66], r, 14)
			return _sh(pc30, 0.85 if r.next() < 0.5 else 1.05)
		24:
			var on_stalk: bool = x == 3 or x == 8 or x == 12
			var leaf: bool = (x == 5 or x == 10) and y > 6 and y < 13
			if not (on_stalk or leaf) or r.next() < 0.1:
				return [0.0, 0.0, 0.0, 0.0]
			var c24: Array = _jit([54, 150, 66], r, 22)
			return [c24[0], c24[1], c24[2], 255.0]
		31:
			# alga em tons de cinza: a cor vem do tom do bloco (mesma forma da alga 24)
			var on_stalk31: bool = x == 3 or x == 8 or x == 12
			var leaf31: bool = (x == 5 or x == 10) and y > 6 and y < 13
			if not (on_stalk31 or leaf31) or r.next() < 0.1:
				return [0.0, 0.0, 0.0, 0.0]
			var g31: Array = _jit([205, 205, 205], r, 22)
			return [g31[0], g31[1], g31[2], 255.0]
		35:
			return _grade(CARNE_GRADE, CARNE_PAL, x, y)
		36:
			return _grade(MACA_GRADE, MACA_PAL, x, y)
		40:
			return _la(x, y, r)
		41:
			return _couro(x, y, r)
		42:
			return _pena(x, y, r)
		43:
			return _ovo(x, y, r)
		44:
			return _pele(x, y, r)
		45:
			return _pelo_camelo(x, y, r)
	return [0.0, 0.0, 0.0, 0.0]


## Itens de comida em pixel art: cada letra da grade e uma cor da paleta; '.' e transparente.
static func _grade(g: Array, pal: Dictionary, x: int, y: int) -> Array:
	var ch: String = String(g[y]).substr(x, 1)
	if ch == "." or not pal.has(ch):
		return [0.0, 0.0, 0.0, 0.0]
	var c: Array = pal[ch]
	return [float(c[0]), float(c[1]), float(c[2]), 255.0]


## Itens de animais (tiles 40 a 45): formas procedurais em 16x16; fora da forma o pixel e transparente.
static func _forma(c: Array, dentro: bool) -> Array:
	if not dentro:
		return [0.0, 0.0, 0.0, 0.0]
	return [clampf(c[0], 0.0, 255.0), clampf(c[1], 0.0, 255.0), clampf(c[2], 0.0, 255.0), 255.0]


## Distancia "superelipse" do centro: 1.0 na borda; quadrado arredondado quando o expoente e 4.
static func _superelipse(x: int, y: int, rx: float, ry: float) -> float:
	var dx: float = absf(x - 7.5) / rx
	var dy: float = absf(y - 7.5) / ry
	return pow(dx, 4.0) + pow(dy, 4.0)


## La: bola de tufos claros, mais sombra embaixo e borda que sai um pouco do circulo.
static func _la(x: int, y: int, r: Mulb) -> Array:
	var dx: float = (x - 7.5) / 7.0
	var dy: float = (y - 7.5) / 7.0
	var d: float = dx * dx + dy * dy
	var borda: float = 1.0 + (JsNoise.hash2(x, y + 40) - 0.5) * 0.4
	var c: Array = _jit([238, 234, 224], r, 12)
	var sombra: float = 1.0 - 0.14 * clampf((y - 5.0) / 10.0, 0.0, 1.0)
	if d > 0.55:
		sombra *= 0.84
	return _forma(_sh(c, sombra), d < borda)


## Couro: retangulo de pele curtida, contorno escuro e pontos de costura.
static func _couro(x: int, y: int, r: Mulb) -> Array:
	var e: float = _superelipse(x, y, 7.2, 7.0)
	var c: Array = _jit([140, 90, 52], r, 14)
	if e > 1.0:
		return _forma(c, false)
	if e > 0.62:
		return _forma(_sh(c, 0.6), true)
	if e > 0.5 and (x + y) % 2 == 0:
		return _forma([218, 184, 124], true)
	return _forma(_sh(c, 1.0 + 0.08 * (JsNoise.hash2(x / 2, y / 2) - 0.5)), true)


## Pena: vexilo branco-azulado em diagonal, com haste escura no meio e fios em listras.
static func _pena(x: int, y: int, r: Mulb) -> Array:
	var t: float = (float(x - y) + 10.0) / 20.0
	if t < 0.0 or t > 1.0:
		return _forma([0.0, 0.0, 0.0], false)
	var lateral: float = absf(float(x + y) - 16.0) / sqrt(2.0)
	if lateral < 0.65:
		return _forma([120, 104, 92], true)
	var largura: float = 5.2 * sin(PI * t)
	if lateral > largura:
		return _forma([0.0, 0.0, 0.0], false)
	var listra: float = 0.9 if int(lateral * 2.0) % 3 == 0 else 1.0
	return _forma(_sh(_jit([236, 236, 244], r, 8), listra * (0.86 + 0.14 * t)), true)


## Ovo: oval creme com pintinhas marrons e sombra no lado de baixo.
static func _ovo(x: int, y: int, r: Mulb) -> Array:
	var dx: float = (x - 7.5) / 5.8
	var dy: float = (y - 8.0) / 6.8
	var d: float = dx * dx + dy * dy
	var c: Array = _jit([242, 232, 206], r, 8)
	if JsNoise.hash2(x * 3, y * 3 + 7) > 0.9:
		c = [186.0, 140.0, 104.0, 255.0]
	var sombra: float = 1.08 - 0.3 * clampf(float(y) / 16.0, 0.0, 1.0)
	if d > 0.7:
		sombra *= 0.84
	return _forma(_sh(c, sombra), d <= 1.0)


## Pele de coelho: placa arredondada de pelo cinza-marrom, com manchas claras e escuras.
static func _pele(x: int, y: int, r: Mulb) -> Array:
	var e: float = _superelipse(x, y, 7.4, 6.4)
	var c: Array = _jit([176, 154, 128], r, 16)
	if e > 1.0:
		return _forma(c, false)
	if e > 0.7:
		return _forma(_sh(c, 0.6), true)
	var m: float = JsNoise.hash2(x / 3, y / 3)
	if m > 0.7:
		return _forma(_sh(c, 1.22), true)
	if m < 0.2:
		return _forma(_sh(c, 0.8), true)
	return _forma(c, true)


## Pelo de camelo: tufo arredondado de pelo bege, com fios verticais e borda irregular.
static func _pelo_camelo(x: int, y: int, r: Mulb) -> Array:
	var e: float = _superelipse(x, y, 7.6, 7.6)
	var borda: float = 1.0 + (JsNoise.hash2(x + 9, y) - 0.5) * 0.3
	var c: Array = _jit([196, 160, 104], r, 14)
	if e > borda:
		return _forma(c, false)
	return _forma(_sh(c, 0.8 + 0.32 * JsNoise.hash2(x, y / 4)), true)


const CARNE_PAL := {"X": [120, 30, 40], "R": [196, 56, 66], "P": [236, 130, 128], "F": [244, 214, 190], "r": [150, 36, 48]}
const MACA_PAL := {"R": [206, 36, 44], "H": [255, 150, 150], "r": [150, 24, 32], "S": [96, 62, 34], "G": [76, 156, 64]}
const CARNE_GRADE := [
	"................",
	"................",
	".....XXXXX......",
	"....XPPRRRX.....",
	"...XPRRRRRRX....",
	"..XPRRRRRRRRX...",
	"..XRRRRRRRRRX...",
	".XRRRRFFRRRRX...",
	".XRRRFFFRRRRRX..",
	".XRRRRFFFRRrRX..",
	"..XRRRRRRRrRRX..",
	"..XRRRRRRRRRRX..",
	"...XRRRRRRRRX...",
	"....XXXXXXXX....",
	"................",
	"................",
]
const MACA_GRADE := [
	".......S........",
	"......SS.GG.....",
	".....SS.GGG.....",
	".....RRRRRRR....",
	"....RRRRRRRRR...",
	"...RHHRRRRRRRR..",
	"...RHRRRRRRRRR..",
	"..RRRRRRRRRRRRR.",
	"..RRRRRRRRRRRRR.",
	"..RRRRRRRRRRRRr.",
	"..RRRRRRRRRRRRr.",
	"...RRRRRRRRRRR..",
	"...RRRRRRRRRRr..",
	"....RRRRRRRRr...",
	".....RRRRRRr....",
	"......RRRR......",
]


## Cor media da face de cima do bloco: usada nas particulas de quebra e no efeito de colocar.
static func cor_medio(id: int) -> Color:
	if _medias.has(id):
		return _medias[id]
	get_texture()
	var t: int = Blk.tiles_of(id)[0]
	var reg: Image = _img.get_region(Rect2i((t % COLS) * TILE, (t / COLS) * TILE, TILE, TILE))
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var n := 0
	for y in range(TILE):
		for x in range(TILE):
			var c: Color = reg.get_pixel(x, y)
			if c.a < 0.5:
				continue
			r += c.r
			g += c.g
			b += c.b
			n += 1
	var cor := Color(0.5, 0.5, 0.5)
	if n > 0:
		cor = Color(r / n, g / n, b / n)
	_medias[id] = cor
	return cor


## Icone plano de um item (comida): o pixel art 16x16 ampliado 2x, no meio do quadro de 40x40.
static func item_icon(id: int) -> ImageTexture:
	if _icons.has(id):
		return _icons[id]
	get_texture()
	var t: int = Blk.tiles_of(id)[0]
	var reg: Image = _img.get_region(Rect2i((t % COLS) * TILE, (t / COLS) * TILE, TILE, TILE))
	reg.resize(32, 32, Image.INTERPOLATE_NEAREST)
	var img := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.blit_rect(reg, Rect2i(0, 0, 32, 32), Vector2i(4, 4))
	var tex := ImageTexture.create_from_image(img)
	_icons[id] = tex
	return tex


## Icone isometrico de um bloco (40x40): mesma composicao do iconFor() do site.
static func icon(id: int) -> ImageTexture:
	if Blk.is_item(id):
		return item_icon(id)
	if _icons.has(id):
		return _icons[id]
	get_texture()
	var img := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tl: Array = Blk.tiles_of(id)
	var k: float = 18.0 / 16.0
	_draw_face(img, tl[0], k, 0.5 * k, -k, 0.5 * k, 20.0, 2.0, 0.0)
	_draw_face(img, tl[2], k, 0.5 * k, 0.0, k, 2.0, 11.0, 0.18)
	_draw_face(img, tl[2], k, -0.5 * k, 0.0, k, 20.0, 20.0, 0.34)
	var tex := ImageTexture.create_from_image(img)
	_icons[id] = tex
	return tex


## Desenha um tile do atlas pelo transform (a,b,c,d,e,f) do canvas, com vizinho mais proximo.
## Depois aplica a sombra preta (shade) sobre todo o paralelogramo, como o fillRect do site.
static func _draw_face(img: Image, tile: int, a: float, b: float, c: float, d: float, e: float, f: float, shade: float) -> void:
	var ox: int = (tile % COLS) * TILE
	var oy: int = (tile / COLS) * TILE
	var det: float = a * d - c * b
	if absf(det) < 0.0001:
		return
	for Y in range(40):
		for X in range(40):
			var px: float = X + 0.5 - e
			var py: float = Y + 0.5 - f
			var sx: float = (d * px - c * py) / det
			var sy: float = (-b * px + a * py) / det
			if sx < 0.0 or sx >= float(TILE) or sy < 0.0 or sy >= float(TILE):
				continue
			var src: Color = _img.get_pixel(ox + int(sx), oy + int(sy))
			var dst: Color = img.get_pixel(X, Y)
			dst = _over(dst, src)
			if shade > 0.0:
				dst = _over(dst, Color(0, 0, 0, shade))
			img.set_pixel(X, Y, dst)


## Composicao source-over (cor sem pre-multiplicar).
static func _over(dst: Color, src: Color) -> Color:
	var sa: float = src.a
	var da: float = dst.a
	var oa: float = sa + da * (1.0 - sa)
	if oa <= 0.0:
		return Color(0, 0, 0, 0)
	var r: float = (src.r * sa + dst.r * da * (1.0 - sa)) / oa
	var g: float = (src.g * sa + dst.g * da * (1.0 - sa)) / oa
	var bl: float = (src.b * sa + dst.b * da * (1.0 - sa)) / oa
	return Color(r, g, bl, oa)
