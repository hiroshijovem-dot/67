class_name Policia
extends Node
## Nivel de "calor": crimes vistos esquentam, sumir da vista esfria.

signal mudou(nivel: int)

const LIMITES := [0.0, 0.5, 1.6, 3.4, 6.0, 9.5]

var pontos := 0.0
var nivel := 0
var visto := 99.0            # segundos desde que alguem da policia viu o jogador
var ultimo := Vector3.ZERO
var t := 0.0
var t_nasce := 0.0
var bloqueado := false       # missoes podem travar
var minimo := 0


func crime(peso: float, p: Vector3, certo := false) -> void:
	if bloqueado or not Jogo.jogando:
		return
	if peso >= 0.3 and Jogo.vida and Jogo.vida.filmar(p):
		Jogo.postar_evento("video", {})
		peso *= 1.25
	var viu := certo or nivel > 0
	if not viu:
		for h in Jogo.pessoas:
			if h is Combatente and h.lado == "policia" and h.global_position.distance_to(p) < 60.0:
				viu = true
		for v in Jogo.veiculos:
			if v.de_quem == "policia" and v.ocupado() and v.global_position.distance_to(p) < 70.0:
				viu = true
		if not viu:
			# testemunhas ligam para a policia
			var tst := 0
			for h in Jogo.pessoas:
				if h is Pedestre and not h.morto and h.global_position.distance_to(p) < 35.0:
					tst += 1
			viu = randf() < 0.12 + tst * 0.09
	if not viu:
		return
	pontos += peso
	if nivel > 0 and peso > 0.2:
		visto = 0.0
		ultimo = p
	_nivel()


func definir(n: int) -> void:
	pontos = maxf(pontos, LIMITES[n] + 0.05)
	visto = 0.0
	ultimo = Jogo.jogador.global_position
	_nivel()


func _nivel() -> void:
	var n := 0
	for k in range(1, 6):
		if pontos >= LIMITES[k]:
			n = k
	n = maxi(n, minimo)
	if n != nivel:
		if n > nivel:
			visto = 0.0
			ultimo = Jogo.jogador.global_position
			Som.tocar("alerta", -5.0)
		nivel = n
		mudou.emit(n)


func limpar(apaga := true) -> void:
	pontos = 0.0
	minimo = 0
	nivel = 0
	mudou.emit(0)
	if apaga:
		for v: Veiculo in Jogo.veiculos.duplicate():
			if v.de_quem == "policia" and not v.motorista is Jogador:
				v.queue_free()
		for h: Humano in Jogo.pessoas.duplicate():
			if h is Combatente and h.lado == "policia":
				h.queue_free()


func perdeu_viatura(_v: Veiculo) -> void:
	crime(0.9, _v.global_position, true)


func tempo_esfriar() -> float:
	return 9.0 + nivel * 4.5


func _physics_process(dt: float) -> void:
	if Jogo.jogador == null or not Jogo.jogando:
		return
	t -= dt
	visto += dt
	if t > 0.0:
		return
	t = 0.25
	var pj := Jogo.jogador.global_position
	if nivel == 0:
		pontos = maxf(0.0, pontos - 0.25 * 0.02)
		_patrulha(pj)
		_dispensar(pj)
		return
	var esp := Jogo.jogador.get_world_3d().direct_space_state
	var unidades := 0
	var a_pe := 0
	for v: Veiculo in Jogo.veiculos.duplicate():
		if v.de_quem != "policia" or v.motorista is Jogador:
			continue
		var d := v.global_position.distance_to(pj)
		if v.motorista is Piloto:
			unidades += 1
			if v.motorista.modo == "transito":
				if d < 90.0:
					_perseguir(v)
			if d < 75.0 and _ve(esp, v.global_position + Vector3(0, 1.4, 0), pj):
				_viu(pj)
			if v.motorista.modo == "perseguir":
				v.motorista.vel_max = 24.0 + nivel * 3.2
				if d < 15.0 and v.linear_velocity.length() < 5.0 and Jogo.jogador.vel_mundo().length() < 5.0:
					_desembarcar(v)
				elif nivel >= 3 and d < 26.0 and randf() < 0.3 and visto < 1.0:
					_tiro_da_viatura(v, pj)
		if d > 260.0 or (v.motorista == null and d > 90.0):
			v.queue_free()
	for h: Humano in Jogo.pessoas.duplicate():
		if h is Combatente and h.lado == "policia" and not h.morto:
			a_pe += 1
			h.atira = nivel >= 2
			var d := h.global_position.distance_to(pj)
			if d < 55.0 and h.ve:
				_viu(pj)
			if d > 85.0:
				h.queue_free()
		elif h is Combatente and h.morto and h.tempo_morto > 12.0:
			h.queue_free()
	t_nasce -= 0.25
	var quer: int = [0, 1, 2, 3, 4, 6][nivel]
	if unidades + ceili(a_pe * 0.5) < quer and t_nasce <= 0.0:
		t_nasce = 4.5 - nivel * 0.5
		_nascer(pj)
	if visto > tempo_esfriar() and minimo == 0:
		Jogo.avisar("ESFRIOU", "A polícia perdeu seu rastro")
		limpar(false)
		for v in Jogo.veiculos:
			if v.de_quem == "policia" and v.motorista is Piloto:
				_voltar_transito(v)


func _viu(p: Vector3) -> void:
	visto = 0.0
	ultimo = p


func _ve(esp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	return esp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b + Vector3(0, 1.0, 0), 1)).is_empty()


func _perseguir(v: Veiculo) -> void:
	v.motorista.modo = "perseguir"
	v.motorista.alvo = Jogo.jogador
	v.sirene = true


func _voltar_transito(v: Veiculo) -> void:
	v.sirene = false
	var m := 1e9
	var melhor := {}
	for _k in 30:
		var i := Jogo.cidade.faixa_sorteada(v.global_position, 0.0, 70.0, Jogo.transito.rng)
		if i.is_empty():
			break
		var d: float = (i.pts[i.i] as Vector3).distance_to(v.global_position)
		if d < m:
			m = d
			melhor = i
	if not melhor.is_empty():
		v.motorista.modo = "transito"
		v.motorista.seguir_faixa(melhor)


func _nascer(pj: Vector3) -> void:
	var tr := Jogo.transito
	for _k in 12:
		var i := Jogo.cidade.faixa_sorteada(pj, 70.0, 170.0, tr.rng)
		if i.is_empty():
			return
		var p: Vector3 = i.pts[i.i]
		if tr._visivel(p, 120.0):
			continue
		var livre := true
		for v in Jogo.veiculos:
			if v.global_position.distance_to(p) < 9.0:
				livre = false
		if not livre:
			continue
		# aponta para o lado do jogador
		var q: Vector3 = i.pts[i.i + 1]
		if (q - p).dot(pj - p) < 0.0:
			q = p - (q - p)
		var v := tr.nascer("viatura", p, q)
		v.de_quem = "policia"
		Piloto.assumir(v, "perseguir", Pessoa.FIXOS.policial, "policial")
		_perseguir(v)
		return


func _patrulha(pj: Vector3) -> void:
	# de vez em quando passa uma viatura na boa
	if randf() > 0.006:
		return
	for v in Jogo.veiculos:
		if v.de_quem == "policia":
			return
	var i := Jogo.cidade.faixa_sorteada(pj, 80.0, 160.0, Jogo.transito.rng)
	if i.is_empty() or Jogo.transito._visivel(i.pts[i.i], 110.0):
		return
	var v := Jogo.transito.nascer("viatura", i.pts[i.i], i.pts[i.i + 1])
	v.de_quem = "policia"
	var p := Piloto.assumir(v, "transito", Pessoa.FIXOS.policial, "policial")
	p.seguir_faixa(i)


func _dispensar(pj: Vector3) -> void:
	for v: Veiculo in Jogo.veiculos.duplicate():
		if v.de_quem == "policia" and not v.motorista is Jogador and v.global_position.distance_to(pj) > 120.0:
			v.queue_free()
	for h: Humano in Jogo.pessoas.duplicate():
		if h is Combatente and h.lado == "policia" and (h.global_position.distance_to(pj) > 45.0 or h.morto and h.tempo_morto > 10.0):
			h.queue_free()
		elif h is Combatente and h.lado == "policia":
			h.alerta = false


func _desembarcar(v: Veiculo) -> void:
	v.motorista.soltar()
	for s: float in ([-1.0, 1.0] if nivel >= 2 else [-1.0]):
		var c := Combatente.new()
		c.lado = "policia"
		c.arma = "rajada" if nivel >= 4 else "pistola"
		c.atira = nivel >= 2
		Jogo.principal.add_child(c)
		c.global_position = v.porta(s) - Vector3(0, 0.7, 0)
		if s < 0.0:
			c.falar(["Parada aí!", "Mão na cabeça!", "Polícia!"][randi() % 3])


func _tiro_da_viatura(v: Veiculo, pj: Vector3) -> void:
	var de := v.global_position + Vector3(0, 1.2, 0) - v.global_basis.x * 1.1
	var q := pj + Vector3(randf_range(-1.6, 1.6), 0.8 + randf_range(-0.6, 0.6), randf_range(-1.6, 1.6))
	for h in Jogo.pessoas:
		if h is Combatente:
			pass
	var dir := (q - de).normalized()
	Som.em("tiro", de, -2.0)
	Jogo.efeitos.clarao_tiro(de, dir)
	var r := PhysicsRayQueryParameters3D.create(de, de + dir * 60.0, 1 | 2 | 8)
	r.exclude = [v.get_rid()]
	var hh := v.get_world_3d().direct_space_state.intersect_ray(r)
	var fim: Vector3 = hh.position if not hh.is_empty() else de + dir * 60.0
	Jogo.efeitos.traco(de, fim)
	if hh.is_empty():
		return
	Jogo.efeitos.impacto(fim, hh.normal)
	if hh.collider is Veiculo:
		hh.collider.ferir(22.0, null)
	elif hh.collider is Jogador:
		hh.collider.ferir(6.0, v, Vector3.ZERO)
