class_name Player
extends RefCounted
## Jogador: fisica e colisao de voxel, a mesma logica do physics() do game.js.
## Na agua ele flutua na superficie que as ondas mexem (a mesma conta do shader water.gdshader)
## e as ondas empurram o corpo.

const PW := 0.3
const PH := 1.8
const EYE := 1.62
const EV_NONE := 0
const EV_BURN := 1
const EV_FALL := 2
const EV_QUEDA := 3      # pousou de altura: dano_queda diz quanto (so a sobrevivencia aplica)

var world
var x: float = 8.5
var y: float = 40.0
var z: float = 8.5
var vx: float = 0.0
var vy: float = 0.0
var vz: float = 0.0
var yaw: float = 0.0
var pitch: float = -0.12
var on_ground: bool = false
var fly: bool = false
var in_water: bool = false
var clock: float = 0.0     # tempo das ondas: o mesmo water_time do quadro principal
var roll: float = 0.0      # inclinacao da camera na agua, acompanhando a onda
var wall_hit: bool = false  # o ultimo passo bateu numa parede (usado para pular para fora da agua)
var leap: float = 0.0       # tempo restante do impulso para fora da agua
var pico_y: float = 0.0     # ponto mais alto desde que saiu do chao: a queda e medida dali
var dano_queda: float = 0.0 # dano da ultima queda (em coracoes), zerado a cada passo


func _init(w) -> void:
	world = w


func collides(px: float, py: float, pz: float) -> bool:
	var e: float = 1e-4
	for yy in range(floori(py + e), floori(py + PH - e) + 1):
		for zz in range(floori(pz - PW + e), floori(pz + PW - e) + 1):
			for xx in range(floori(px - PW + e), floori(px + PW - e) + 1):
				if world.solid_at(xx, yy, zz):
					return true
	return false


# ---------------------------------------------------------------- ondas (espelho do shader)

static func _hash21(p: Vector2) -> float:
	var s: float = sin(p.dot(Vector2(127.1, 311.7))) * 43758.5453
	return s - floorf(s)


static func _vnoise2(p: Vector2) -> float:
	var i: Vector2 = p.floor()
	var f: Vector2 = p - i
	var ux: float = f.x * f.x * (3.0 - 2.0 * f.x)
	var uy: float = f.y * f.y * (3.0 - 2.0 * f.y)
	var a: float = _hash21(i)
	var b: float = _hash21(i + Vector2(1.0, 0.0))
	var c: float = _hash21(i + Vector2(0.0, 1.0))
	var d: float = _hash21(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


## Altura do trem de ondas em (px, pz) no tempo t: a mesma conta de swell_h do shader.
static func swell(px: float, pz: float, t: float, amp: float) -> float:
	var p := Vector2(px, pz)
	var d1 := Vector2(0.94, 0.34)
	var d2 := Vector2(0.45, -0.89)
	var wob: float = (_vnoise2(p * 0.12 + Vector2(t * 0.02, -t * 0.015)) - 0.5) * 2.6 + (_vnoise2(p * 0.33 + Vector2(-t * 0.03, 1.7)) - 0.5) * 0.7
	var ph1: float = p.dot(d1) * 0.55 + wob - t * 0.9
	var ph2: float = p.dot(d2) * 0.75 - t * 1.25
	var u1: float = 0.5 + 0.5 * sin(ph1)
	var u2: float = 0.5 + 0.5 * sin(ph2)
	var along: float = p.dot(Vector2(-0.34, 0.94))
	var seg: float = 0.45 + 0.9 * _vnoise2(Vector2(along * 0.16, t * 0.03 + 9.0))
	return amp * (seg * (u1 * u1 * u1 - 0.25) + 0.4 * (u2 * u2 * u2 - 0.25))


## Amplitude da onda no ponto: igual ao shader, que interpola entre os cantos do bloco. Cada canto usa
## a media das 4 colunas em volta dele (profundidade e rugosidade), como a malha faz com os vertices.
func wave_amp(px: float, pz: float) -> float:
	var bx: int = floori(px)
	var bz: int = floori(pz)
	# igual ao shader: perto da terra a agua fica parada
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if Blk.is_opaque(world.get_block(bx + dx, Gen.SEA, bz + dz)):
				return 0.0
	var fx: float = px - float(bx)
	var fz: float = pz - float(bz)
	var a00: float = _amp_canto(bx, bz)
	var a10: float = _amp_canto(bx + 1, bz)
	var a01: float = _amp_canto(bx, bz + 1)
	var a11: float = _amp_canto(bx + 1, bz + 1)
	return lerpf(lerpf(a00, a10, fx), lerpf(a01, a11, fx), fz)


## Amplitude num canto (cx, cz) do bloco: media das 4 colunas de (cx - 1 .. cx, cz - 1 .. cz).
func _amp_canto(cx: int, cz: int) -> float:
	var rough: float = 0.0
	var prof: float = 0.0
	for ox in range(-1, 1):
		for oz in range(-1, 1):
			rough += Mesher.SEA_ROUGH[Gen.sea_bio_at(cx + ox, cz + oz)]
			prof += float(_profundidade_col(cx + ox, cz + oz))
	rough *= 0.25
	var dd: float = minf(1.0, prof * 0.25 / 6.0)
	var deep: float = 0.25 + 0.75 * dd
	return (0.45 + 0.55 * deep) * rough


## Blocos de agua de uma coluna, a partir do nivel do mar (ate 10), como a malha conta.
func _profundidade_col(cx: int, cz: int) -> int:
	if world.get_block(cx, Gen.SEA, cz) != Blk.WATER:
		return 0
	var n: int = 0
	var yy: int = Gen.SEA
	while yy >= 0 and n < 10 and world.get_block(cx, yy, cz) == Blk.WATER:
		n += 1
		yy -= 1
	return n


## Topo da coluna de agua em volta do jogador, sem onda. A malha abaixa a crista em 0.12,
## entao com ar em cima o topo fica em k - 0.12 (k = primeiro bloco sem agua acima).
func water_base(px: float, pz: float) -> float:
	var bx: int = floori(px)
	var bz: int = floori(pz)
	var y0: int = floori(y + 0.5)
	var k: int = y0
	while k < y0 + 16 and world.get_block(bx, k, bz) == Blk.WATER:
		k += 1
	if k >= y0 + 16:
		return float(k)
	return float(k) - 0.12


## Altura da superficie da agua em (px, pz): topo da coluna mais a onda (igual ao shader).
func surface_y(px: float, pz: float, amp: float) -> float:
	return water_base(px, pz) + swell(px, pz, clock, amp)


## Inclinacao da superficie: a agua desce para o lado de menor altura.
func _slope(px: float, pz: float, amp: float) -> Vector2:
	var e: float = 0.25
	var h0: float = swell(px, pz, clock, amp)
	return Vector2((swell(px + e, pz, clock, amp) - h0) / e, (swell(px, pz + e, clock, amp) - h0) / e)


## Entrada dos controles de toque, lida pela cena principal a cada quadro (zero sem toque).
## toque_dir: joystick (x direita, y para baixo); toque_pulo e toque_correr: botoes segurados.
var toque_dir: Vector2 = Vector2.ZERO
var toque_pulo: bool = false
var toque_correr: bool = false


## Um passo de fisica, lendo o teclado e o toque. Devolve um evento (EV_*) para o jogo reagir.
func physics(dt: float) -> int:
	var fxi: float = toque_dir.x
	var fzi: float = toque_dir.y
	if Input.is_physical_key_pressed(KEY_W):
		fzi -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		fzi += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		fxi -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		fxi += 1.0
	var ln: float = sqrt(fxi * fxi + fzi * fzi)
	if ln == 0.0:
		ln = 1.0
	fxi /= ln
	fzi /= ln
	var sy: float = sin(yaw)
	var cy: float = cos(yaw)
	var wx: float = fxi * cy + fzi * sy
	var wz: float = -fxi * sy + fzi * cy
	return _move(dt, wx, wz, Input.is_physical_key_pressed(KEY_SPACE) or toque_pulo, Input.is_physical_key_pressed(KEY_SHIFT) or toque_correr)


## Passo de fisica com a entrada ja lida: (wx, wz) = direcao andada no mundo, space e sprint = teclas.
## Separado do teclado para poder testar sem o Input.
func _move(dt: float, wx: float, wz: float, space: bool, sprint: bool) -> int:
	var wb: int = world.get_block(floori(x), floori(y + 0.5), floori(z))
	in_water = wb == Blk.WATER or wb == Blk.ALGA
	dano_queda = 0.0
	if on_ground or in_water or fly:
		pico_y = y
	else:
		pico_y = maxf(pico_y, y)
	var speed: float
	if fly:
		speed = 20.0 if sprint else 11.0
	else:
		speed = 6.4 if sprint else 4.3
	var swim: bool = in_water and not fly
	var amp: float = 0.0
	var sl := Vector2.ZERO
	if swim:
		speed *= 0.6
		amp = wave_amp(x, z)
		sl = _slope(x, z, amp)
	var tgx: float = wx * speed
	var tgz: float = wz * speed
	if swim:
		# as ondas empurram o corpo: descem a inclinacao da agua e levam na direcao em que andam
		tgx += -sl.x * 0.5 + 0.15 * amp * 0.94
		tgz += -sl.y * 0.5 + 0.15 * amp * 0.34
	var roll_t: float = clampf(-sl.x * 0.05, -0.1, 0.1) if swim else 0.0
	roll = lerpf(roll, roll_t, minf(1.0, dt * 3.0))
	var k: float = minf(1.0, dt * (14.0 if (on_ground or fly or in_water) else 3.5))
	vx += (tgx - vx) * k
	vz += (tgz - vz) * k
	if fly:
		var ty: float = (1.0 if space else 0.0) - (1.0 if sprint else 0.0)
		vy += (ty * 9.0 - vy) * minf(1.0, dt * 10.0)
	elif swim:
		# borda de terreno na frente e espaco apertado: pula para fora da agua, como no chao
		# so perto da superficie (pes a ate 0.4 bloco abaixo): dali o impulso passa de 1 bloco
		if space and wall_hit and leap <= 0.0 and y >= surface_y(x, z, amp) - 0.4:
			leap = 0.5
			vy = 10.5
		if leap > 0.0:
			leap -= dt
			vy -= 28.0 * dt
		else:
			# flutua: os olhos ficam logo acima da superficie; espaco sobe, shift mergulha
			var aim: float = surface_y(x, z, amp) - 1.52
			if space:
				aim += 1.2
			if sprint:
				aim -= 1.8
			vy += ((aim - y) * 7.0 - vy * 2.5) * dt
			vy = clampf(vy, -4.0, 4.0)
	else:
		vy -= 28.0 * dt
		if vy < -40.0:
			vy = -40.0
		if space and on_ground:
			vy = 8.6
			on_ground = false
	var bateu: bool = false
	var nx: float = x + vx * dt
	if collides(nx, y, z):
		vx = 0.0
		bateu = true
	else:
		x = nx
	var nz2: float = z + vz * dt
	if collides(x, y, nz2):
		vz = 0.0
		bateu = true
	else:
		z = nz2
	var ny: float = y + vy * dt
	if collides(x, ny, z):
		if vy < 0.0:
			if not on_ground and not fly and not in_water:
				_pousa(pico_y - y)
			on_ground = true
		vy = 0.0
	else:
		y = ny
		on_ground = false
	wall_hit = bateu
	if fly and on_ground:
		fly = false
	var bx: int = floori(x)
	var bz: int = floori(z)
	if world.get_block(bx, floori(y + 0.2), bz) == Blk.LAVA or world.get_block(bx, floori(y + 1.0), bz) == Blk.LAVA:
		return EV_BURN
	if y < -20.0:
		return EV_FALL
	if dano_queda > 0.0:
		return EV_QUEDA
	return EV_NONE


## Pousou depois de cair `altura` blocos. Acima de 3 blocos machuca (meio coracao por bloco extra);
## agua e folhas amortecem a queda.
func _pousa(altura: float) -> void:
	if altura <= 3.0:
		return
	var pe: int = world.get_block(floori(x), floori(y) - 1, floori(z))
	if pe == Blk.WATER or pe == Blk.ALGA or Blk.is_foliage(pe):
		return
	dano_queda = (altura - 3.0) * 0.5
