class_name Transito
extends Node
## Enche a cidade perto do jogador: carros andando, carros estacionados e pedestres.

const TIPOS := {
	"C": ["vereda", "vereda", "pitanga", "taxi", "taxi", "carcara", "jangada", "mutuca"],
	"O": ["vereda", "carcara", "pitanga", "taxi", "mandacaru", "mutuca"],
	"R": ["pitanga", "pitanga", "vereda", "mandacaru", "mutuca", "jangada"],
	"M": ["pitanga", "pitanga", "mutuca", "mutuca", "jangada"],
	"P": ["jangada", "mandacaru", "caminhao", "vereda"],
	"I": ["jangada", "mandacaru", "pitanga", "vereda", "caminhao"],
}

var max_carros := 13
var max_gente := 22
var rng := RandomNumberGenerator.new()
var t := 0.0
var vagas_uso := {}
var ligado := true
var t_arruma := 0.0


func _ready() -> void:
	rng.randomize()


func centro() -> Vector3:
	if Jogo.jogador:
		return Jogo.jogador.global_position
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else Vector3.ZERO


func _visivel(p: Vector3, d: float) -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null:
		return false
	return p.distance_to(c.global_position) < d and c.is_position_in_frustum(p + Vector3(0, 1, 0))


func _physics_process(dt: float) -> void:
	if not ligado or Jogo.cidade == null:
		return
	t -= dt
	_atropelar()
	if t > 0.0:
		return
	t = 0.22
	var c := centro()
	_carros(c)
	_vagas(c)
	_gente(c)
	t_arruma -= 0.22
	if t_arruma <= 0.0:
		t_arruma = 6.0
		Jogo.efeitos.arrumar(c)


func _bairro_tipo(p: Vector3) -> String:
	var q := Jogo.cidade.quarteirao_em(Vector2(p.x, p.z))
	return q.get("tipo", "C")


func _carros(c: Vector3) -> void:
	var n := 0
	for v: Veiculo in Jogo.veiculos.duplicate():
		if v.missao or v.motorista is Jogador:
			continue
		var d := v.global_position.distance_to(c)
		if v.motorista is Piloto and v.motorista.modo == "transito":
			n += 1
			var preso: bool = v.motorista.paciencia > 25.0
			if d > 215.0 or (d > 95.0 and not _visivel(v.global_position, 140.0)) or ((preso or v.global_position.y < -3.0) and not _visivel(v.global_position, 60.0)):
				v.queue_free()
		elif v.motorista == null and not v.estacionado and d > 130.0 and not _visivel(v.global_position, 200.0) and v.de_quem != "faisca":
			v.queue_free()
	var quer := int(max_carros * Jogo.conf.densidade * lerpf(1.0, 0.6, Jogo.clima.noite))
	if n >= quer:
		return
	for _k in 2:
		var info := Jogo.cidade.faixa_sorteada(c, 45.0, 175.0, rng)
		if info.is_empty():
			return
		var p: Vector3 = info.pts[info.i]
		if _visivel(p, 105.0):
			continue
		var livre := true
		for v in Jogo.veiculos:
			if v.global_position.distance_to(p) < 13.0:
				livre = false
				break
		if not livre:
			continue
		var l: Array = TIPOS.get(_bairro_tipo(p), TIPOS.C)
		var tipo: String = l[rng.randi() % l.size()]
		var v := nascer(tipo, p, info.pts[info.i + 1])
		var pi := Piloto.assumir(v)
		pi.cruzeiro = rng.randf_range(8.5, 12.5) * (1.25 if Jogo.cidade.arestas[info.ei].larg > 14.0 else 1.0)
		pi.seguir_faixa(info)
		v.linear_velocity = v.frente() * 7.0
		v.v_ant = v.linear_velocity
		return


func nascer(tipo: String, p: Vector3, olha: Vector3, cor := Color(0, 0, 0, 0)) -> Veiculo:
	if tipo == "taxi": cor = Color(0.96, 0.72, 0.1)
	elif tipo == "viatura": cor = Color(0.13, 0.2, 0.33)
	elif tipo == "caminhao" and cor.a == 0.0: cor = Color(0.13, 0.22, 0.38)
	var v := Veiculo.criar(tipo, cor)
	Jogo.principal.add_child(v)
	var d := olha - p
	if Vector2(d.x, d.z).length() < 0.01:
		d = Vector3.FORWARD
	v.global_transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), p + Vector3(0, 0.25, 0))
	return v


func _vagas(c: Vector3) -> void:
	var fez := 0
	for i in Jogo.mundo.vagas.size():
		var tr: Transform3D = Jogo.mundo.vagas[i].t
		var d := tr.origin.distance_to(c)
		if vagas_uso.has(i):
			var v: Variant = vagas_uso[i]
			if not is_instance_valid(v):
				if d > 160.0:
					vagas_uso.erase(i)
			elif not v.estacionado:
				if d > 160.0:
					vagas_uso.erase(i)
			elif d > 150.0:
				v.queue_free()
				vagas_uso.erase(i)
		elif d < 120.0 and d > 34.0 and fez < 1 and not _visivel(tr.origin, 55.0):
			fez += 1
			if absi(hash(i * 7919)) % 100 > int(80 * Jogo.conf.densidade):
				vagas_uso[i] = null
				continue
			var livre := true
			for o in Jogo.veiculos:
				if o.global_position.distance_to(tr.origin) < 6.0:
					livre = false
			if not livre:
				continue
			var l: Array = TIPOS.get(_bairro_tipo(tr.origin), TIPOS.C)
			var tipo: String = l[absi(hash(i)) % l.size()]
			if tipo in ["caminhao", "taxi"]:
				tipo = "pitanga"
			var v := nascer(tipo, tr.origin, tr.origin - tr.basis.z)
			v.estacionado = true
			vagas_uso[i] = v


func _gente(c: Vector3) -> void:
	var n := 0
	for h: Humano in Jogo.pessoas.duplicate():
		if h is Pedestre:
			if h.fixo != "" and h.has_meta("fica"):
				continue
			n += 1
			var d := h.global_position.distance_to(c)
			if d > 125.0 or (d > 60.0 and not _visivel(h.global_position, 110.0)):
				h.queue_free()
	if n >= int(max_gente * Jogo.conf.densidade * lerpf(1.0, 0.55, Jogo.clima.noite) * (0.6 if Jogo.clima.chuva > 0.5 else 1.0)):
		return
	var ct := Jogo.cidade.cantos
	for _k in 10:
		var i := rng.randi() % ct.size()
		var a: Dictionary = ct[i]
		var j: int = a.viz[rng.randi() % 2]
		var f := rng.randf()
		var w := Cidade.warp((a.uv as Vector2).lerp(ct[j].uv, f))
		var p := Vector3(w.x, Cidade.altura(w), w.y)
		var d := p.distance_to(c)
		if d > 105.0 or d < 24.0 or _visivel(p, 72.0):
			continue
		var h := Pedestre.new()
		h.aparencia = Pessoa.sortear(rng, _bairro_tipo(p) == "O" and rng.randf() < 0.5)
		Jogo.principal.add_child(h)
		h.na_calcada(i, f)
		return


## Carro em movimento contra gente.
func _atropelar() -> void:
	for v in Jogo.veiculos:
		if v.freeze:
			continue
		var sp := v.linear_velocity.length()
		if sp < 1.6:
			continue
		var inv := v.global_transform.affine_inverse()
		for h in Jogo.pessoas:
			if h.dirigindo or h.imune > 0.0 or h.morto and h.estado != Humano.DE_PE:
				continue
			if h.global_position.distance_squared_to(v.global_position) > 36.0:
				continue
			var l := inv * (h.global_position + Vector3(0, 0.6, 0))
			if absf(l.x) < v.d.w * 0.5 + 0.22 and absf(l.z) < v.d.l * 0.5 + 0.25 and l.y > -0.8 and l.y < v.d.teto + 0.3:
				var rel := (v.linear_velocity - h.vel_mundo()).dot((h.global_position - v.global_position).normalized())
				if rel > 1.0:
					h.atropelado(v, sp)
					if v.motorista is Jogador:
						if h is Combatente and h.lado == "policia":
							Jogo.policia.crime(0.9, h.global_position, true)
						elif not (h is Combatente):
							Jogo.policia.crime(0.4, h.global_position)
						Jogo.camera.tremer(0.15)


func limpar(perto: Vector3, raio: float) -> void:
	for v: Veiculo in Jogo.veiculos.duplicate():
		if not v.missao and not v.motorista is Jogador and v.global_position.distance_to(perto) < raio and v.de_quem != "faisca":
			v.queue_free()
