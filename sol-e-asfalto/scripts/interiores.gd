class_name Interiores
extends Node3D
## Abre os predios por dentro: monta o interior de quem esta perto, cuida das portas, dos elevadores
## e do que da para fazer la dentro. Todo predio do mapa passa por aqui.

const CELULA := 24.0
const CABELOS: Array = [["cachos", Color(0.13, 0.07, 0.05)], ["cachos", Color(0.75, 0.3, 0.12)], ["rabo", Color(0.13, 0.07, 0.05)], ["longo", Color(0.42, 0.26, 0.13)], ["coque", Color(0.1, 0.55, 0.6)], ["curto", Color(0.85, 0.3, 0.5)], ["cachos", Color(0.92, 0.78, 0.45)]]

static var _vidro: StandardMaterial3D
static var _tela: StandardMaterial3D
static var _dentro: ShaderMaterial

var ativos := {}               # id do predio -> Interior
var dentro: Interior           # onde o jogador esta
var grade := {}
var t := 0.0
var trocando := false
var _forca := 0.0
var _seg := {}                 # ponto que esta sendo segurado


static func mat_vidro() -> StandardMaterial3D:
	if _vidro == null:
		_vidro = StandardMaterial3D.new()
		_vidro.vertex_color_use_as_albedo = true
		_vidro.albedo_color = Color(1, 1, 1, 0.16)
		_vidro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vidro.roughness = 0.08
		_vidro.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _vidro


## Material dos moveis: igual ao da cidade, com um pouco de luz rebatida.
static func mat_dentro() -> ShaderMaterial:
	if _dentro == null:
		_dentro = Jogo.mundo.mat_solido.duplicate()
		_dentro.set_shader_parameter("interno", 0.2)
	return _dentro


static func mat_tela() -> StandardMaterial3D:
	if _tela == null:
		_tela = StandardMaterial3D.new()
		_tela.albedo_color = Color(0.1, 0.3, 0.42)
		_tela.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _tela


## Quantos andares dao para visitar.
static func pisos(d: Dictionary) -> int:
	var n := 0
	for v: Dictionary in d.vols:
		n += maxi(1, roundi(v.tam.y / v.pe))
	return n


func montar() -> void:
	for d in Jogo.mundo.predios:
		var c := _cel(d.frente)
		if not grade.has(c):
			grade[c] = []
		grade[c].append(d)


func _cel(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELULA), floori(p.z / CELULA))


func perto(p: Vector3) -> Array:
	var r := []
	var c := _cel(p)
	for x in range(-1, 2):
		for z in range(-1, 2):
			r.append_array(grade.get(c + Vector2i(x, z), []))
	return r


func _physics_process(dt: float) -> void:
	var j := Jogo.jogador
	if j == null:
		return
	var p := j.global_position
	for id: int in ativos:
		_porta(ativos[id], p, dt)
	t -= dt
	if t > 0.0:
		return
	t = 0.12
	var antes := dentro
	dentro = null
	for id: int in ativos.keys():
		var i: Interior = ativos[id]
		if i.dentro(p):
			dentro = i
		elif not trocando:
			var dd: float = Vector2(p.x - i.d.frente.x, p.z - i.d.frente.z).length()
			if dd > (34.0 if i.d.tipo == "galpao" else 21.0) or (i.andar > 0 and p.y < i.d.frente.y + 1.5):
				fechar(id)
	if dentro:
		dentro.vigiar(0.12)
	if dentro != antes:
		_mudou(j)
	_recorte(p)
	if not trocando:
		_abrir_perto(j, p)


## O chao da rua e do morro nao pode aparecer dentro da sala: recorta no shader e tira a colisao.
func _mudou(j: Jogador) -> void:
	var chao := Jogo.mundo.corpo_chao
	for c: PhysicsBody3D in ([j, j.carro] if j.carro else [j]):
		if dentro:
			c.add_collision_exception_with(chao)
		else:
			c.remove_collision_exception_with(chao)


func _recorte(p: Vector3) -> void:
	var i := dentro
	if i == null:
		var m := 12.0
		for id: int in ativos:
			var dd: float = p.distance_to(ativos[id].d.frente)
			if dd < m:
				m = dd
				i = ativos[id]
	var mat := Jogo.mundo.mat_chao
	if i == null:
		mat.set_shader_parameter("sala_meia", Vector3.ZERO)
		return
	mat.set_shader_parameter("sala_inv", Projection((i.d.t as Transform3D).affine_inverse()))
	mat.set_shader_parameter("sala_c", Vector3((i.x0 + i.x1) * 0.5, (i.y0 + i.y1) * 0.5, (i.z0 + i.z1) * 0.5))
	mat.set_shader_parameter("sala_meia", Vector3((i.x1 - i.x0) * 0.5 + 0.1, (i.y1 - i.y0) * 0.5 + 0.4, (i.z1 - i.z0) * 0.5 + 0.12))


func _abrir_perto(j: Jogador, p: Vector3) -> void:
	var melhor: Dictionary = {}
	var m := 1e9
	for d: Dictionary in perto(p):
		if ativos.has(d.id):
			continue
		var q: Vector3 = d.frente
		if absf(q.y - p.y) > 2.2:
			continue
		var alc := 13.0
		if d.tipo == "galpao":
			alc = 24.0
		elif j.carro and j.carro.linear_velocity.length() > 5.0:
			continue
		var dd := q.distance_to(p)
		if dd < alc and dd < m:
			m = dd
			melhor = d
	if not melhor.is_empty() and ativos.size() < 4:
		abrir(melhor, 0)


func abrir(d: Dictionary, andar: int) -> Interior:
	if ativos.has(d.id):
		fechar(d.id)
	var i := Interior.new()
	add_child(i)
	i.montar(d, andar)
	ativos[d.id] = i
	(i.vol.corpo as StaticBody3D).collision_layer = 0
	if andar == 0:
		for f: Dictionary in d.folhas:
			(f.mm as MultiMesh).set_instance_transform(f.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -60, 0)))
		_folha(i)
	return i


func fechar(id: int) -> void:
	var i: Interior = ativos.get(id)
	if i == null:
		return
	ativos.erase(id)
	(i.vol.corpo as StaticBody3D).collision_layer = 1
	for f: Dictionary in i.d.folhas:
		(f.mm as MultiMesh).set_instance_transform(f.i, f.t)
	if dentro == i:
		dentro = null
		if Jogo.jogador:
			_mudou(Jogo.jogador)
	i.queue_free()


## Porta de verdade no lugar da folha pintada.
func _folha(i: Interior) -> void:
	var d := i.d
	var f: Dictionary = d.folhas[0]
	var n := Node3D.new()
	var corre: bool = f.tipo != "porta"
	n.position = Vector3(d.px if corre else d.px - d.pl * 0.5, d.p.y, d.zf - (0.13 if corre else 0.07))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Jogo.mundo.moldes[f.tipo]
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(d.pl, d.ph, 1.0)), Vector3(0.0 if corre else d.pl * 0.5, 0, 0)))
	mm.set_instance_color(0, (f.mm as MultiMesh).get_instance_color(f.i))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Jogo.mundo.mat_solido
	n.add_child(mi)
	var c := StaticBody3D.new()
	c.collision_mask = 0
	var b := BoxShape3D.new()
	b.size = Vector3(d.pl, d.ph, 0.16)
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position = Vector3(0.0 if corre else d.pl * 0.5, d.ph * 0.5, 0)
	c.add_child(cs)
	n.add_child(c)
	i.add_child(n)
	i.porta = n
	i.porta_forma = cs
	i.set_meta("modo_porta", f.tipo)


func _porta(i: Interior, p: Vector3, dt: float) -> void:
	if i.porta == null:
		return
	var d := i.d
	var boca: Vector3 = (d.t as Transform3D) * Vector3(d.px, d.p.y, d.zf)
	var dd := boca.distance_to(p)
	var larga: bool = d.tipo == "galpao"
	if i.trancada:
		i.porta_alvo = 0.0
	elif not i.lar and dd < (9.0 if larga else 2.6):
		i.porta_alvo = 1.0
	elif dd > (14.0 if larga else 5.0) and i.porta_alvo > 0.0 and not (i == dentro):
		i.porta_alvo = 0.0
	# a policia nao bate antes de entrar
	if i == dentro and Jogo.policia.nivel > 0 and i.porta_alvo == 0.0:
		for h in Jogo.pessoas:
			if h is Combatente and h.global_position.distance_to(boca) < 1.8:
				i.trancada = false
				i.porta_alvo = 1.0
				Som.em("batida", boca, -4.0)
	if i.porta_k == i.porta_alvo:
		return
	if i.porta_k == 0.0 or (i.porta_k == 1.0 and i.porta_alvo == 0.0):
		Som.em("porta", boca, -6.0, 0.8 if larga else 1.0)
	i.porta_k = move_toward(i.porta_k, i.porta_alvo, dt * (0.8 if larga else 2.8))
	var k := smoothstep(0.0, 1.0, i.porta_k)
	match i.get_meta("modo_porta"):
		"porta": i.porta.rotation.y = k * 1.75
		"porta_vidro": i.porta.position.x = d.px + d.pl * 0.96 * k
		"portao": i.porta.position.y = d.p.y + d.ph * 0.93 * k
	i.porta_forma.disabled = i.porta_k > 0.35


# ------------------------------------------------------------------ o que o botao E faz

func _alvo(p: Vector3) -> Dictionary:
	if trocando:
		return {}
	if dentro:
		var melhor := {}
		var m := 1e9
		for q in dentro.pontos:
			var dd := (q.p as Vector3).distance_to(p)
			if dd < q.raio and dd < m:
				m = dd
				melhor = q
		if not melhor.is_empty():
			return melhor
	for id: int in ativos:
		var i: Interior = ativos[id]
		if i.andar > 0 or i.porta == null or (not i.lar and not i.trancada):
			continue
		var boca: Vector3 = (i.d.t as Transform3D) * Vector3(i.d.px, i.d.p.y, i.d.zf)
		if boca.distance_to(p) < (3.4 if i.d.tipo == "galpao" else 1.7):
			if i.trancada and i != dentro:
				return {"txt": "Segure E: forçar a porta", "t": 1.3, "faz": _arrombar.bind(i)}
			return {"txt": "Fechar a porta" if i.porta_alvo > 0.0 else "Abrir a porta", "t": 0.0, "faz": func() -> void:
				i.trancada = false
				i.porta_alvo = 0.0 if i.porta_alvo > 0.0 else 1.0}
	if dentro == null:
		for d: Dictionary in perto(p):
			if d.has("topo") and (d.topo as Vector3).distance_to(p) < 1.7:
				return {"txt": "Descer", "t": 0.0, "faz": func() -> void:
					if pisos(d) > 2:
						_menu(d, -1)
					else:
						ir(d, pisos(d) - 1)}
	return {}


func acao(p: Vector3) -> String:
	return _alvo(p).get("txt", "")


func usar(p: Vector3) -> void:
	var a := _alvo(p)
	if not a.is_empty():
		(a.faz as Callable).call()


func segurar(dt: float) -> float:
	var a := _alvo(Jogo.jogador.global_position)
	if a.is_empty() or a.get("t", 0.0) <= 0.0:
		_forca = 0.0
		return 0.0
	if a.txt != _seg.get("txt", ""):
		_forca = 0.0
		_seg = a
	_forca += dt / float(a.t)
	Jogo.jogador.boneco.modo = "conserta"
	if fmod(_forca * float(a.t), 0.45) < dt:
		Som.em("madeira", Jogo.jogador.global_position, -12.0, randf_range(0.8, 1.2))
	if _forca >= 1.0:
		_forca = 0.0
		_seg = {}
		(a.faz as Callable).call()
		return 0.0
	return _forca


func _arrombar(i: Interior) -> void:
	i.trancada = false
	i.porta_alvo = 1.0
	i.t_alerta += 0.6
	Som.em("batida", i.d.frente, -2.0, 1.2)
	Jogo.policia.crime(0.3, Jogo.jogador.global_position)


## Ja mexeu nisso ha pouco tempo? (horas do jogo)
func usou(que: String, i: Interior, horas: float) -> bool:
	if not Jogo.progresso.has("mexidos"):
		Jogo.progresso.mexidos = {}
	var k := "%s_%d_%d" % [que, int(i.d.id), i.andar]
	var agora := Loja.agora()
	if float(Jogo.progresso.mexidos.get(k, -999.0)) + horas > agora:
		return true
	Jogo.progresso.mexidos[k] = agora
	return false


func descansar(i: Interior) -> void:
	var j := Jogo.jogador
	if Jogo.policia.nivel > 0:
		j.falar("Com sirene lá fora? Nem pensar.")
		return
	if i.lar:
		for g: Variant in i.gente:
			if is_instance_valid(g) and not g.morto and g.boneco.modo != "deitado":
				j.falar("Com gente olhando não dá.")
				return
			elif is_instance_valid(g) and not g.morto:
				j.falar("Essa cama já tem dono.")
				return
	if trocando:
		return
	trocando = true
	j.controle = false
	Jogo.hud.escurecer(1.0, 2.0)
	await get_tree().create_timer(0.9).timeout
	Jogo.clima.pular(2.0)
	j.vida = minf(100.0, j.vida + 50.0)
	Som.tocar("item")
	Jogo.hud.escurecer(0.0, 1.4)
	j.controle = true
	trocando = false


# ------------------------------------------------------------------ andares

func elevador(i: Interior) -> void:
	_menu(i.d, i.andar)


func _menu(d: Dictionary, atual: int) -> void:
	var tl := TelaAndares.new()
	tl.d = d
	tl.atual = atual
	Jogo.hud.abrir(tl)


## Vai para um andar do predio. -1 = laje.
func ir(d: Dictionary, n: int) -> void:
	if trocando:
		return
	trocando = true
	var j := Jogo.jogador
	j.controle = false
	Jogo.hud.escurecer(1.0, 4.5)
	Som.em("porta", j.global_position, -6.0)
	await get_tree().create_timer(0.3).timeout
	fechar(d.id)
	var yaw := (d.t as Transform3D).basis.get_euler().y + PI
	if n < 0:
		j.global_position = d.topo + Vector3(0, 0.15, 0)
		yaw += PI * 0.5          # a casinha da escada fica de lado, sem tapar a camera
	else:
		var i := abrir(d, n)
		var c: Transform3D = (d.t as Transform3D) * i.chegada
		j.global_position = c.origin + Vector3(0, 0.05, 0)
		yaw = c.basis.get_euler().y
		dentro = i
		_mudou(j)
		_recorte(j.global_position)
	j.velocity = Vector3.ZERO
	j.alt_max = j.global_position.y
	j.rotation.y = yaw
	Jogo.camera.atras_de(yaw)
	await get_tree().physics_frame
	Jogo.hud.escurecer(0.0, 3.5)
	j.controle = true
	trocando = false


# ------------------------------------------------------------------ servicos

func cabelo() -> void:
	Jogo.progresso.cabelo = (int(Jogo.progresso.get("cabelo", 0)) + 1) % CABELOS.size()
	Jogo.vestir(Jogo.progresso.get("look", "Macacão da oficina"))
	Som.tocar("item")


func guarda_roupa() -> void:
	var l: Array = Jogo.progresso.get("roupas", ["Macacão da oficina"])
	if l.size() < 2:
		Jogo.jogador.falar("Só tem macacão. Preciso ir às compras.")
		return
	Jogo.vestir(l[(l.find(Jogo.progresso.get("look", "Macacão da oficina")) + 1) % l.size()])
	Som.tocar("clique")
