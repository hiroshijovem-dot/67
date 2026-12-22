class_name Cidade
extends RefCounted
## Planta de Baia do Caju: malha de ruas, bairros, relevo, grafo de transito e calcadas.
## A cidade e desenhada numa grade reta (u, v) e depois "entortada" por warp(),
## o que da ruas curvas sem complicar as contas.

const XL: Array[float] = [-420.0, -330.0, -240.0, -150.0, -50.0, 50.0, 150.0, 240.0, 330.0, 420.0]
const ZL: Array[float] = [-330.0, -240.0, -150.0, -60.0, 40.0, 130.0, 220.0]
const XW: Array[float] = [11.0, 11.0, 11.0, 17.0, 11.0, 17.0, 11.0, 11.0, 17.0, 11.0]
const ZW: Array[float] = [11.0, 11.0, 17.0, 11.0, 17.0, 11.0, 17.0]
const CALCADA := 4.0
const MEIO_FIO := 0.16
const MAR := -1.1

## Uma letra por quarteirao (linhas de norte a sul).
const MAPA: Array[String] = [
	"MMRRRRIIP",
	"MMRCCCIPp",
	"RMCCXCCPp",
	"RRCKkCRIP",
	"RFRBCRRRI",
	"OOOOOOOOO",
]
const NOMES := {
	"M": "Morro do Caju", "R": "Jardim Goiaba", "C": "Centro Velho", "O": "Orla do Sal",
	"P": "Porto Ferrugem", "I": "Vila Torneira", "K": "Parque das Garças", "F": "Campinho da Vila",
	"X": "Obra da Colosso", "B": "Largo da Matriz",
}

var nos: Array[Vector2] = []            # posicao uv de cada cruzamento
var arestas: Array[Dictionary] = []     # {a, b, larg, faixas, horiz}
var vizinhos: Array = []                # por no: Array de indices de aresta
var quarteiroes: Array[Dictionary] = [] # {tipo, r:Rect2 (uv), i, j}
var cantos: Array[Dictionary] = []      # grafo de pedestres {uv, viz:[..], cruza:[..]}
var astar := AStar3D.new()


static func f_x(vv: float) -> float:
	return 20.0 * sin(vv * TAU / 620.0 + 0.6) + 3.5 * sin(vv * TAU / 230.0)


static func f_z(uu: float) -> float:
	return 16.0 * sin(uu * TAU / 700.0 + 1.0)


static func warp(p: Vector2) -> Vector2:
	return Vector2(p.x + f_x(p.y), p.y + f_z(p.x))


static func unwarp(q: Vector2) -> Vector2:
	var p := q
	for _i in 6:
		p = Vector2(q.x - f_x(p.y), q.y - f_z(p.x))
	return p


static func _morrinho(d: float, r: float, h: float) -> float:
	var t := clampf(1.0 - d / r, 0.0, 1.0)
	return h * t * t * (3.0 - 2.0 * t)


## Altura do asfalto num ponto do mundo.
static func altura(p: Vector2) -> float:
	var h := _morrinho(p.distance_to(Vector2(-322.0, -240.0)), 195.0, 31.0)
	h += _morrinho(p.distance_to(Vector2(250.0, -360.0)), 170.0, 9.0)
	return h


static func p3(p: Vector2, dy := 0.0) -> Vector3:
	var w := warp(p)
	return Vector3(w.x, altura(w) + dy, w.y)


## Cruzamento (coluna, linha) em uv.
static func p3_uv(n: Vector2i) -> Vector2:
	return Vector2(XL[n.x], ZL[n.y])


## Limite da malha urbana (com a calcada externa), em uv.
static func limite() -> Rect2:
	var a := Vector2(XL[0] - XW[0] * 0.5 - 4.0, ZL[0] - ZW[0] * 0.5 - 4.0)
	var b := Vector2(XL[-1] + XW[-1] * 0.5 + 4.0, ZL[-1] + ZW[-1] * 0.5 + 9.0)
	return Rect2(a, b - a)


## Relevo fora da malha urbana. Recebe uv.
static func terreno(p: Vector2) -> float:
	var l := limite()
	var base := altura(warp(p)) + MEIO_FIO
	var s := p.y - l.end.y          # praia ao sul
	var no := l.position.y - p.y    # serra ao norte
	var o := l.position.x - p.x     # costao a oeste
	var le := p.x - l.end.x         # cais a leste
	var d := maxf(maxf(s, no), maxf(o, le))
	if d <= 0.0:
		return base - (0.03 if d > -1.5 else 0.7)
	var h := base
	if s > 0.0:
		h = minf(h, base * maxf(0.0, 1.0 - s / 60.0) - 0.022 * s - smoothstep(48.0, 140.0, s) * 9.0)
	if o > 0.0:
		var q := base * smoothstep(75.0, 25.0, o) + 2.4 * smoothstep(0.0, 20.0, o) * smoothstep(60.0, 40.0, o)
		q += sin(p.y * 0.11) * 1.1 * smoothstep(5.0, 25.0, o) * smoothstep(60.0, 45.0, o)
		h = minf(h, q - smoothstep(42.0, 62.0, o) * 9.0)
	if le > 0.0:
		h = minf(h, base if le < 34.0 else -8.0)
	if no > 0.0:
		var m := smoothstep(6.0, 78.0, no) * (30.0 + 17.0 * sin(p.x * 0.017 + 1.0) + 9.0 * sin(p.x * 0.043))
		m += (sin(p.x * 0.13) + cos(p.y * 0.17 + p.x * 0.05)) * 1.4 * smoothstep(10.0, 40.0, no)
		var fim := smoothstep(100.0, 155.0, no)
		var borda := smoothstep(35.0, 0.0, maxf(o, le))
		h = lerpf(base + m * borda, -9.0, fim) if maxf(o, le) <= 0.0 else minf(h, lerpf(base + m * borda, -9.0, fim))
	return h


## Altura aproximada do piso (rua, calcada ou terreno) num ponto do mundo.
func piso(w: Vector2) -> float:
	var p := unwarp(w)
	if not limite().has_point(p):
		return terreno(p)
	return altura(w) + (0.0 if na_rua(p) else MEIO_FIO)


func na_rua(p: Vector2) -> bool:
	for q in quarteiroes:
		if (q.r as Rect2).has_point(p):
			return false
	return limite().grow(-4.0).has_point(p)


func quarteirao_em(w: Vector2) -> Dictionary:
	var p := unwarp(w)
	for q in quarteiroes:
		if (q.r as Rect2).grow(9.0).has_point(p):
			return q
	return {}


func bairro(w: Vector2) -> String:
	var p := unwarp(w)
	var l := limite()
	if p.y > l.end.y - 8.0:
		return "Praia do Sal" if p.y < l.end.y + 60.0 else "Mar aberto"
	if p.y < l.position.y:
		return "Serra do Caju"
	if p.x > l.end.x:
		return "Cais Ferrugem"
	if p.x < l.position.x:
		return "Costão do Farol"
	var q := quarteirao_em(w)
	return NOMES.get(q.get("tipo", "C"), "Baía do Caju")


func no_id(i: int, j: int) -> int:
	return j * XL.size() + i


func montar() -> void:
	for j in ZL.size():
		for i in XL.size():
			nos.append(Vector2(XL[i], ZL[j]))
			vizinhos.append([])
	var fora := {}  # arestas engolidas por quarteiroes fundidos
	for j in MAPA.size():
		for i in MAPA[j].length():
			var t := MAPA[j][i]
			if t == t.to_lower():
				continue
			var i1 := i + 1
			if i + 1 < MAPA[j].length() and MAPA[j][i + 1] == t.to_lower():
				i1 = i + 2
				fora["v%d_%d" % [i + 1, j]] = true
			var a := Vector2(XL[i] + XW[i] * 0.5, ZL[j] + ZW[j] * 0.5)
			var b := Vector2(XL[i1] - XW[i1] * 0.5, ZL[j + 1] - ZW[j + 1] * 0.5)
			quarteiroes.append({"tipo": t, "r": Rect2(a, b - a), "i": i, "j": j})
	for j in ZL.size():
		for i in XL.size():
			if i + 1 < XL.size():
				_aresta(no_id(i, j), no_id(i + 1, j), ZW[j], true)
			if j + 1 < ZL.size() and not fora.has("v%d_%d" % [i, j]):
				_aresta(no_id(i, j), no_id(i, j + 1), XW[i], false)
	for k in nos.size():
		astar.add_point(k, p3(nos[k]))
	for e in arestas:
		astar.connect_points(e.a, e.b)
	_calcadas()


func _aresta(a: int, b: int, larg: float, horiz: bool) -> void:
	vizinhos[a].append(arestas.size())
	vizinhos[b].append(arestas.size())
	arestas.append({"a": a, "b": b, "larg": larg, "faixas": 2 if larg > 14.0 else 1, "horiz": horiz})


func largura_no(k: int) -> Vector2:
	return Vector2(XW[k % XL.size()], ZW[k / XL.size()])


## Metade do cruzamento na direcao da aresta (quanto recuar do centro do no).
func recuo(e: Dictionary, no: int) -> float:
	var l := largura_no(no)
	return (l.x if e.horiz else l.y) * 0.5


func outro(e: Dictionary, no: int) -> int:
	return e.b if e.a == no else e.a


## Pontos do mundo ao longo de uma faixa, saindo do no "de".
func faixa(ei: int, de: int, k: int) -> PackedVector3Array:
	var e := arestas[ei]
	var ate := outro(e, de)
	var a := nos[de]
	var b := nos[ate]
	var d := (b - a).normalized()
	var dir := Vector2(-d.y, d.x)
	var larg: float = e.larg
	var desl := larg * 0.25 if e.faixas == 1 else larg * (0.13 + 0.235 * k)
	a += d * (recuo(e, de) + 1.0) + dir * desl
	b += -d * (recuo(e, ate) + 6.2) + dir * desl
	var qt := maxi(2, int(a.distance_to(b) / 9.0))
	var pts := PackedVector3Array()
	for i in qt + 1:
		pts.append(p3(a.lerp(b, float(i) / qt)))
	return pts


## 0 verde, 1 amarelo, 2 vermelho. A mesma conta esta no shader do semaforo.
func semaforo(no: int, horiz: bool, t: float) -> int:
	if not tem_semaforo(no):
		return 0
	var f := fmod(t + defasagem(no) * 18.0 + (9.0 if horiz else 0.0), 18.0)
	return 0 if f < 6.5 else (1 if f < 8.5 else 2)


func defasagem(no: int) -> float:
	return fmod(no * 0.37, 1.0)


func tem_semaforo(no: int) -> bool:
	return vizinhos[no].size() >= 3 and altura(warp(nos[no])) < 4.0


func no_perto(p: Vector3) -> int:
	return astar.get_closest_point(p)


## Rota pelas ruas entre dois pontos do mundo.
func rota(de: Vector3, para: Vector3) -> PackedVector3Array:
	var a := no_perto(de)
	var b := no_perto(para)
	var pts := astar.get_point_path(a, b)
	# corta o primeiro/ultimo no quando ele fica "para tras"
	if pts.size() >= 2 and _entre(pts[0], pts[1], de):
		pts.remove_at(0)
	if pts.size() >= 2 and _entre(pts[-1], pts[-2], para):
		pts.remove_at(pts.size() - 1)
	pts.insert(0, de)
	pts.append(para)
	return pts


func _entre(a: Vector3, b: Vector3, p: Vector3) -> bool:
	var ab := b - a
	var t := (p - a).dot(ab) / maxf(ab.length_squared(), 0.01)
	if t < 0.02 or t > 1.0:
		return false
	return (a + ab * t).distance_to(p) < 22.0


func _calcadas() -> void:
	var idx := {}
	for q in quarteiroes:
		var r: Rect2 = (q.r as Rect2).grow(-CALCADA * 0.5)
		var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		var b := cantos.size()
		for k in 4:
			cantos.append({"uv": cs[k], "viz": [b + (k + 1) % 4, b + (k + 3) % 4], "cruza": []})
	# travessias: canto de um quarteirao para o canto alinhado do vizinho
	for a in cantos.size():
		for b in range(a + 1, cantos.size()):
			if a / 4 == b / 4:
				continue
			var d: Vector2 = cantos[b].uv - cantos[a].uv
			if (absf(d.x) < 4.5 and absf(d.y) < 23.0) or (absf(d.y) < 4.5 and absf(d.x) < 23.0):
				cantos[a].cruza.append(b)
				cantos[b].cruza.append(a)
	idx.clear()


## Trecho aleatorio de faixa a uma certa distancia de um ponto (para nascer carro).
func faixa_sorteada(perto: Vector3, dmin: float, dmax: float, rng: RandomNumberGenerator) -> Dictionary:
	for _t in 24:
		var ei := rng.randi() % arestas.size()
		var e := arestas[ei]
		var de: int = e.a if rng.randf() < 0.5 else e.b
		var pts := faixa(ei, de, rng.randi() % int(e.faixas))
		var i := rng.randi() % maxi(1, pts.size() - 2)
		var d := pts[i].distance_to(perto)
		if d > dmin and d < dmax:
			return {"ei": ei, "de": de, "pts": pts, "i": i}
	return {}
