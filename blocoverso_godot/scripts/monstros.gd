class_name Monstros
extends Node3D
## Monstros da noite, estilo Minecraft: zumbis, esqueletos e aranhas.
## Nascem no escuro, a uns 18-30 blocos do jogador, e andam ate ele. O zumbi bate de perto, o esqueleto
## atira flechas e mantem distancia, a aranha e rapida e morde de perto. Quando o dia chega, os que estao
## longe somem. Quem causa o dano ao jogador e o update() (devolve o total); quem bate neles e o acerta().

const MAX := 7
const NASCE_MIN := 18.0
const NASCE_MAX := 30.0
const NASCE_CADA := 1.6
const SUMIU := 46.0
## abaixo desta luz (Dia.luz) os monstros nascem; acima de 0.8 os que estao longe somem
const LUZ_NOITE := 0.35
const LUZ_DIA := 0.8
const TS := 128
const MORTE_T := 0.9
const ZUMBI := 0
const ESQUELETO := 1
const ARANHA := 2
## por tipo (indice ZUMBI, ESQUELETO, ARANHA)
const VIDA: Array = [10.0, 8.0, 8.0]
const VEL: Array = [2.2, 1.8, 3.2]
const VISAO: Array = [16.0, 15.0, 16.0]
## dano ao jogador, na mesma escala da vida (10 = 10 coracoes, 1 por coracao)
const DANO: Array = [1.0, 1.0, 0.5]
const COOL: Array = [1.0, 2.2, 0.8]
## alcance do golpe de perto (o esqueleto nao usa: atira)
const ALCANCE: Array = [1.6, 0.0, 1.4]
## altura do centro do corpo, onde o golpe do jogador tem que acertar
const CORPO_Y: Array = [1.0, 1.0, 0.4]
const FLECHA_VEL := 14.0
const FLECHA_VIDA := 3.0
const FLECHA_DANO := 1.0

var world
var lista: Array = []
var flechas: Array = []
var _flecha_malha: BoxMesh = null          # malha e material da flecha: criados no primeiro tiro e reusados
var _flecha_mat: StandardMaterial3D = null
var _modelos: Dictionary = {}
var _nasce_t: float = 0.0


func _init(w) -> void:
	world = w


## Um monstro: no (raiz), tipo, pos (pes), yaw, vida, cool (tempo ate o proximo golpe), hit (piscando),
## morto (-1 vivo; senao tempo caindo), passo, ataque (braco levantado), persegue, anda, pe/bracos (articulacoes),
## malhas (para piscar), modelo (texturas).
func update(dt: float, px: float, py: float, pz: float, luz: float) -> float:
	var p := Vector3(px, py, pz)
	var dano := 0.0
	_nasce_t -= dt
	if luz < LUZ_NOITE and _nasce_t <= 0.0 and lista.size() < MAX:
		_nasce_t = NASCE_CADA
		_tenta_nascer(p)
	for i in range(lista.size() - 1, -1, -1):
		var m: Dictionary = lista[i]
		if m.morto >= 0.0:
			m.morto += dt
			m.no.rotation.z = minf(PI * 0.5, m.morto * 3.0)
			if m.morto > MORTE_T:
				m.no.queue_free()
				lista.remove_at(i)
			continue
		var d: float = Vector2(m.pos.x - px, m.pos.z - pz).length()
		if d > SUMIU or (luz > LUZ_DIA and d > 22.0):
			m.no.queue_free()
			lista.remove_at(i)
			continue
		dano += _age(m, dt, p)
		_anima(m, dt)
	dano += _flechas(dt, p)
	return dano


## Indice do monstro vivo mais perto na frente do olhar, a ate alcance blocos; -1 se nenhum. Nao causa dano.
func mira(olho: Vector3, dir: Vector3, alcance: float = 3.6) -> int:
	var melhor := -1
	var md := alcance
	for i in range(lista.size()):
		var m: Dictionary = lista[i]
		if m.morto >= 0.0:
			continue
		var c: Vector3 = m.pos + Vector3(0.0, CORPO_Y[m.tipo], 0.0)
		var v: Vector3 = c - olho
		var d: float = v.length()
		if d > 0.01 and d < md and v.normalized().dot(dir) > 0.93:
			md = d
			melhor = i
	return melhor


## Tenta o golpe do jogador: o monstro mais perto que esta na frente do olhar, a ate alcance blocos.
## Devolve true se acertou (para o jogador nao quebrar bloco no mesmo clique).
func acerta(olho: Vector3, dir: Vector3, dano: float, alcance: float = 3.6) -> bool:
	var melhor := mira(olho, dir, alcance)
	if melhor < 0:
		return false
	var m: Dictionary = lista[melhor]
	m.vida -= dano
	m.hit = 0.22
	# empurrao para longe de quem bateu, sem entrar em parede
	var fora := Vector3(m.pos.x - olho.x, 0.0, m.pos.z - olho.z)
	if fora.length() > 0.01:
		var n: Vector2 = Vector2(fora.x, fora.z).normalized() * 0.6
		var g: float = _pe(m.pos.x + n.x, m.pos.z + n.y, m.pos.y)
		if g > -90.0:
			m.pos = Vector3(m.pos.x + n.x, g, m.pos.z + n.y)
	if m.vida <= 0.0:
		m.morto = 0.0
	return true


## Quantos monstros estao vivos (para depurar e testar).
func vivos() -> int:
	var n := 0
	for m in lista:
		if m.morto < 0.0:
			n += 1
	return n


# ---------------------------------------------------------------- nascer e apagar

func _tenta_nascer(p: Vector3) -> void:
	for k in range(12):
		var a: float = randf() * TAU
		var r: float = randf_range(NASCE_MIN, NASCE_MAX)
		var x: int = floori(p.x + cos(a) * r)
		var z: int = floori(p.z + sin(a) * r)
		var g: float = _pe(x + 0.5, z + 0.5, p.y)
		if g < -90.0 or absf(g - p.y) > 6.0:
			continue
		_cria(_escolhe(), Vector3(x + 0.5, g, z + 0.5))
		return


func _escolhe() -> int:
	var s: float = randf()
	if s < 0.5:
		return ZUMBI
	if s < 0.75:
		return ESQUELETO
	return ARANHA


func _cria(tipo: int, pe: Vector3) -> void:
	var sp: Dictionary = _modelo(tipo)
	var no := Node3D.new()
	add_child(no)
	var m: Dictionary = Modelo.monta(no, sp)
	if tipo == ARANHA:
		# aranha um pouco maior, como no Minecraft
		no.scale = Vector3.ONE * 1.3
		# cada pata tem duas partes com joelho: a de cima sai para o lado, a de baixo desce quase na vertical
		for pe_no in m["perna"]:
			var lado: float = signf(pe_no.position.x)
			var coxa: MeshInstance3D = pe_no.get_child(0)
			coxa.scale = Vector3(1.0, 0.6, 1.0)
			coxa.position = Vector3(0.0, -3.0 * Modelo.PX, 0.0)
			pe_no.rotation.z = lado * 0.6
			var joelho := Node3D.new()
			joelho.position = Vector3(0.0, -6.0 * Modelo.PX, 0.0)
			joelho.rotation.z = -lado * 0.9
			pe_no.add_child(joelho)
			var canela := MeshInstance3D.new()
			canela.mesh = coxa.mesh
			canela.material_override = coxa.material_override
			canela.scale = Vector3(1.0, 0.6, 1.0)
			canela.position = Vector3(0.0, -3.0 * Modelo.PX, 0.0)
			joelho.add_child(canela)
			m["malhas"].append(canela)
	var mon: Dictionary = {
		"no": no, "tipo": tipo, "pos": pe, "yaw": randf() * TAU,
		"vida": VIDA[tipo], "cool": randf_range(0.3, 1.2), "hit": 0.0, "morto": -1.0,
		"passo": randf() * TAU, "ataque": 0.0, "persegue": false, "anda": false,
		"vagueia": randf_range(1.0, 3.0), "pisca": false,
		"pe": m["perna"], "bracos": m["braco"], "malhas": m["malhas"], "modelo": sp,
	}
	no.position = pe
	no.rotation.y = mon.yaw
	lista.append(mon)


func _modelo(tipo: int) -> Dictionary:
	if _modelos.has(tipo):
		return _modelos[tipo]
	var defs: Array = []
	var semente: int = 0
	match tipo:
		ZUMBI:
			defs = _def_zumbi()
			semente = 4101
		ESQUELETO:
			defs = _def_esqueleto()
			semente = 4202
		ARANHA:
			defs = _def_aranha()
			semente = 4303
	var sp: Dictionary = Modelo.constroi(defs, semente, TS)
	_modelos[tipo] = sp
	return sp


# ---------------------------------------------------------------- IA

## Anda, mira e ataca. Devolve o dano que este monstro causou ao jogador neste quadro.
func _age(m: Dictionary, dt: float, p: Vector3) -> float:
	var tipo: int = m.tipo
	var mx: float = p.x - m.pos.x
	var mz: float = p.z - m.pos.z
	var d: float = sqrt(mx * mx + mz * mz)
	var dy: float = absf(p.y - m.pos.y)
	m.cool = maxf(0.0, m.cool - dt)
	m.hit = maxf(0.0, m.hit - dt)
	m.ataque = maxf(0.0, m.ataque - dt)
	var dano := 0.0
	var dir2 := Vector2.ZERO
	var velo := 0.0
	m.persegue = d < VISAO[tipo]
	if m.persegue:
		m.yaw = lerp_angle(m.yaw, atan2(-mx, -mz), minf(1.0, dt * 6.0))
		if tipo == ESQUELETO:
			if d > 9.0:
				dir2 = Vector2(mx, mz).normalized()
				velo = VEL[tipo]
			elif d < 6.0:
				dir2 = -Vector2(mx, mz).normalized()
				velo = VEL[tipo] * 0.8
			if m.cool <= 0.0 and dy < 3.0:
				_atira(m, p)
				m.cool = COOL[tipo]
				m.ataque = 0.6
		else:
			dir2 = Vector2(mx, mz).normalized()
			velo = VEL[tipo]
			if d < ALCANCE[tipo] and dy < 2.2 and m.cool <= 0.0:
				dano = DANO[tipo]
				m.cool = COOL[tipo]
				m.ataque = 0.4
	else:
		# sem jogador por perto: vagueia devagar
		m.vagueia -= dt
		if m.vagueia <= 0.0:
			m.vagueia = randf_range(2.0, 5.0)
			m.yaw = randf() * TAU
		dir2 = Vector2(-sin(m.yaw), -cos(m.yaw))
		velo = VEL[tipo] * 0.35 if randf() < 0.7 else 0.0
	m.anda = velo > 0.0
	if m.anda:
		_move(m, dir2, velo, dt)
	return dano


## Anda na direcao pedida; se a frente esta bloqueada, desliza pela parede (so um eixo).
func _move(m: Dictionary, dir2: Vector2, velo: float, dt: float) -> void:
	var mv: Vector2 = dir2 * velo * dt
	for tent in [mv, Vector2(mv.x, 0.0), Vector2(0.0, mv.y)]:
		if tent.x == 0.0 and tent.y == 0.0:
			continue
		var nx: float = m.pos.x + tent.x
		var nz: float = m.pos.z + tent.y
		var g: float = _pe(nx, nz, m.pos.y)
		if g > -90.0:
			m.pos = Vector3(nx, g, nz)
			m.passo += dt * velo * 3.0
			return


## Altura do chao em (x, z) a partir dos pes em yf: o bloco solido mais alto com ar em cima.
## Devolve -99 se nao da para pisar (parede alta, buraco, agua).
func _pe(x: float, z: float, yf: float) -> float:
	var ix: int = floori(x)
	var iz: int = floori(z)
	var base: int = floori(yf)
	for gb in range(base + 2, base - 5, -1):
		if not Blk.is_solid(world.get_block(ix, gb, iz)):
			continue
		var acima: int = world.get_block(ix, gb + 1, iz)
		var acima2: int = world.get_block(ix, gb + 2, iz)
		if acima != Blk.AIR or Blk.is_solid(acima2):
			return -99.0
		var st: float = float(gb + 1)
		if st - yf > 1.1 or yf - st > 3.0:
			return -99.0
		return st
	return -99.0


## Solta uma flecha do esqueleto na direcao do jogador.
func _atira(m: Dictionary, p: Vector3) -> void:
	var origem: Vector3 = m.pos + Vector3(0.0, 1.6, 0.0)
	var v: Vector3 = (p + Vector3(0.0, 0.9, 0.0) - origem).normalized() * FLECHA_VEL
	# a malha e o material sao os mesmos para todas as flechas: nao cria objeto novo a cada tiro
	if _flecha_malha == null:
		_flecha_malha = BoxMesh.new()
		_flecha_malha.size = Vector3(0.06, 0.06, 0.5)
		_flecha_mat = StandardMaterial3D.new()
		_flecha_mat.albedo_color = Color8(120, 84, 50)
	var no := MeshInstance3D.new()
	no.mesh = _flecha_malha
	no.material_override = _flecha_mat
	add_child(no)
	no.position = origem
	flechas.append({"no": no, "pos": origem, "vel": v, "vida": FLECHA_VIDA})


## Move as flechas; devolve o dano que acertaram no jogador. Some ao bater num bloco ou na vida acabar.
func _flechas(dt: float, p: Vector3) -> float:
	var dano := 0.0
	var alvo: Vector3 = p + Vector3(0.0, 0.9, 0.0)
	for i in range(flechas.size() - 1, -1, -1):
		var f: Dictionary = flechas[i]
		f.vida -= dt
		f.pos = f.pos + f.vel * dt
		var bateu: bool = Blk.is_solid(world.get_block(floori(f.pos.x), floori(f.pos.y), floori(f.pos.z)))
		var acertou: bool = f.pos.distance_to(alvo) < 0.6
		if acertou:
			dano += FLECHA_DANO
		if f.vida <= 0.0 or bateu or acertou:
			f.no.queue_free()
			flechas.remove_at(i)
			continue
		f.no.position = f.pos
		f.no.look_at(f.pos + f.vel, Vector3.UP)
	return dano


# ---------------------------------------------------------------- animacao

func _anima(m: Dictionary, dt: float) -> void:
	var tipo: int = m.tipo
	var no: Node3D = m.no
	no.position = m.pos
	no.rotation.y = m.yaw
	var balanco: float = sin(m.passo) * 0.7 if m.anda else 0.0
	var pe: Array = m.pe
	if tipo == ARANHA:
		# oito patas em dois grupos alternados: 0, 2, 5, 7 de um lado do passo; o resto do outro
		for k in range(pe.size()):
			var grupo: float = 1.0 if (k == 0 or k == 2 or k == 5 or k == 7) else -1.0
			pe[k].rotation.x = balanco * grupo
	else:
		for k in range(pe.size()):
			pe[k].rotation.x = balanco * (1.0 if k == 0 else -1.0)
	var bracos: Array = m.bracos
	var levanta: bool = (tipo == ZUMBI and m.persegue) or (tipo == ESQUELETO and m.ataque > 0.0)
	for k in range(bracos.size()):
		if levanta:
			bracos[k].rotation.x = -1.45 + sin(m.passo * 0.5) * 0.06
		else:
			bracos[k].rotation.x = balanco * 0.5 * (1.0 if k == 0 else -1.0)
	# pisca de vermelho quando leva um golpe
	var pisca: bool = m.hit > 0.0
	if pisca != m.pisca:
		m.pisca = pisca
		for mi in m.malhas:
			mi.material_override = m.modelo.mat_hit if pisca else m.modelo.mat


# ---------------------------------------------------------------- modelos (px, 16 = 1 bloco; cabeca para -Z)

func _def_zumbi() -> Array:
	# pele verde com manchas escuras, camisa ciano, calca roxa e pe cinza, como no Minecraft
	var pele := Color8(88, 140, 78)
	var mancha := Color8(58, 96, 52)
	var camisa := Color8(40, 168, 168)
	var camisa_escura := Color8(30, 124, 128)
	var calca := Color8(50, 46, 124)
	var pe := Color8(70, 70, 74)
	var olho := Color8(20, 18, 18)
	var boca := Color8(40, 16, 16)
	return [
		{"nome": "perna", "tam": Vector3(4, 12, 4), "centro": Vector3(0, -6, 0), "papel": "perna", "cor": calca, "ruido": 0.13,
			"ops": [["frente", 0, 10, 4, 2, pe], ["tras", 0, 10, 4, 2, pe]],
			"pivs": [Vector3(-2, 12, 0), Vector3(2, 12, 0)]},
		{"nome": "corpo", "tam": Vector3(8, 12, 4), "centro": Vector3(0, 18, 0), "cor": camisa, "papel": "corpo", "ruido": 0.13,
			"ops": [["frente", 2, 3, 4, 3, camisa_escura], ["frente", 0, 9, 2, 2, camisa_escura]]},
		{"nome": "braco", "tam": Vector3(4, 12, 4), "centro": Vector3(0, -6, 0), "papel": "braco", "cor": pele, "ruido": 0.13,
			"ops": [["frente", 0, 3, 2, 3, mancha], ["frente", 2, 8, 2, 2, mancha]],
			"pivs": [Vector3(-6, 22, 0), Vector3(6, 22, 0)]},
		{"nome": "cabeca", "tam": Vector3(8, 8, 8), "centro": Vector3(0, 4, 0), "piv": Vector3(0, 24, 0), "cor": pele, "papel": "cabeca", "ruido": 0.13,
			"ops": [["cima", 0, 0, 8, 8, mancha], ["frente", 0, 0, 3, 2, mancha], ["frente", 6, 5, 2, 2, mancha],
				["frente", 1, 3, 2, 2, olho], ["frente", 5, 3, 2, 2, olho], ["frente", 2, 6, 4, 1, boca]]},
	]


func _def_esqueleto() -> Array:
	# caveira cinza-clara com manchas, costelas escuras e juntas marcadas
	var osso := Color8(206, 206, 200)
	var mancha := Color8(158, 158, 152)
	var junta := Color8(150, 150, 144)
	var vinco := Color8(72, 72, 70)
	var buraco := Color8(18, 16, 14)
	var juntas := [["frente", 0, 6, 2, 1, junta], ["direita", 0, 6, 2, 1, junta], ["esquerda", 0, 6, 2, 1, junta]]
	return [
		{"nome": "perna", "tam": Vector3(2, 12, 2), "centro": Vector3(0, -6, 0), "papel": "perna", "cor": osso, "ruido": 0.13,
			"ops": juntas, "pivs": [Vector3(-2, 12, 0), Vector3(2, 12, 0)]},
		{"nome": "corpo", "tam": Vector3(8, 12, 4), "centro": Vector3(0, 18, 0), "cor": osso, "papel": "corpo", "ruido": 0.13,
			"ops": [["frente", 1, 3, 6, 1, vinco], ["frente", 1, 6, 6, 1, vinco], ["frente", 1, 9, 6, 1, vinco],
				["frente", 0, 4, 1, 1, mancha], ["frente", 7, 7, 1, 1, mancha]]},
		{"nome": "braco", "tam": Vector3(2, 12, 2), "centro": Vector3(0, -6, 0), "papel": "braco", "cor": osso, "ruido": 0.13,
			"ops": juntas, "pivs": [Vector3(-5, 22, 0), Vector3(5, 22, 0)]},
		{"nome": "cabeca", "tam": Vector3(8, 8, 8), "centro": Vector3(0, 4, 0), "piv": Vector3(0, 24, 0), "cor": osso, "papel": "cabeca", "ruido": 0.13,
			"ops": [["cima", 1, 1, 6, 4, mancha], ["cima", 3, 0, 2, 1, mancha],
				["frente", 1, 3, 2, 2, buraco], ["frente", 5, 3, 2, 2, buraco], ["frente", 3, 5, 2, 1, buraco],
				["frente", 1, 6, 6, 1, buraco], ["frente", 2, 6, 1, 1, osso], ["frente", 4, 6, 1, 1, osso]]},
	]


func _def_aranha() -> Array:
	# corpo marrom-acinzentado com manchas, cabeca pequena na frente com olhos vermelhos e presas
	var corpo := Color8(56, 46, 42)
	var mancha := Color8(74, 64, 58)
	var perna := Color8(40, 32, 30)
	var vermelho := Color8(214, 26, 26)
	var dente := Color8(150, 150, 146)
	return [
		{"nome": "abdomen", "tam": Vector3(10, 8, 10), "centro": Vector3(0, 10, 5), "cor": corpo, "papel": "corpo", "ruido": 0.13,
			"ops": [["cima", 1, 1, 8, 4, mancha], ["cima", 2, 6, 4, 3, mancha]]},
		{"nome": "cabeca", "tam": Vector3(8, 8, 8), "centro": Vector3(0, 0, -4), "piv": Vector3(0, 10, 0), "cor": corpo, "papel": "cabeca", "ruido": 0.13,
			"ops": [["frente", 1, 2, 2, 2, vermelho], ["frente", 5, 2, 2, 2, vermelho], ["frente", 3, 1, 2, 1, vermelho],
				["frente", 2, 6, 1, 2, dente], ["frente", 5, 6, 1, 2, dente]]},
		{"nome": "perna", "tam": Vector3(2, 10, 2), "centro": Vector3(0, -5, 0), "papel": "perna", "cor": perna, "ruido": 0.13,
			"pivs": [Vector3(-5, 10, -3), Vector3(-5, 10, -1), Vector3(-5, 10, 2), Vector3(-5, 10, 5),
				Vector3(5, 10, -3), Vector3(5, 10, -1), Vector3(5, 10, 2), Vector3(5, 10, 5)]},
	]
