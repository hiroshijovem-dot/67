class_name Cachorro
extends Node3D
## Vira-lata caramelo: passeia, cheira, late e adota quem der carinho ou racao.

var amigo := false
var casa := Vector3.ZERO
var alvo := Vector3.ZERO
var t := 0.0
var fase := 0.0
var vel := 0.0
var patas: Array[MeshInstance3D] = []
var rabo := MeshInstance3D.new()
var corpo := MeshInstance3D.new()
static var _m := {}


func _ready() -> void:
	if _m.is_empty():
		var c := Color(0.85, 0.6, 0.34)
		var m := Malha.new()
		m.bola(Vector3(0, 0.45, 0.02), Vector3(0.13, 0.14, 0.3), 10, 8, c, 0.0, c.lightened(0.25))
		m.bola(Vector3(0, 0.62, -0.3), Vector3(0.1, 0.1, 0.12), 9, 7, c)
		m.tubo(Vector3(0, 0.48, -0.2), Vector3(0, 0.6, -0.28), 0.08, 7, c)
		m.bola(Vector3(0, 0.585, -0.42), Vector3(0.05, 0.045, 0.09), 8, 6, c.lightened(0.2))
		m.bola(Vector3(0, 0.6, -0.51), Vector3(0.022, 0.018, 0.015), 6, 5, Color(0.1, 0.07, 0.06))
		for s: float in [-1.0, 1.0]:
			m.bola(Vector3(s * 0.045, 0.655, -0.39), Vector3(0.015, 0.017, 0.012), 6, 5, Color(0.08, 0.05, 0.04))
			m.bola(Vector3(s * 0.095, 0.67, -0.27), Vector3(0.03, 0.075, 0.045), 6, 5, c.darkened(0.25))
		_m.corpo = m.malha()
		var p := Malha.new()
		p.tubo(Vector3(0, -0.36, 0), Vector3(0, 0, 0), 0.026, 6, c, 0.045)
		p.bola(Vector3(0, -0.35, -0.02), Vector3(0.035, 0.025, 0.05), 6, 5, c.lightened(0.3))
		_m.pata = p.malha()
		var r := Malha.new()
		r.tubo(Vector3.ZERO, Vector3(0, 0.17, 0.14), 0.03, 6, c, 0.02)
		r.tubo(Vector3(0, 0.17, 0.14), Vector3(0, 0.28, 0.08), 0.02, 6, c.lightened(0.3), 0.012)
		_m.rabo = r.malha()
	corpo.mesh = _m.corpo
	add_child(corpo)
	rabo.mesh = _m.rabo
	rabo.position = Vector3(0, 0.5, 0.28)
	add_child(rabo)
	for q: Vector2 in [Vector2(-0.08, -0.18), Vector2(0.08, -0.18), Vector2(-0.08, 0.2), Vector2(0.08, 0.2)]:
		var n := MeshInstance3D.new()
		n.mesh = _m.pata
		n.position = Vector3(q.x, 0.37, q.y)
		add_child(n)
		patas.append(n)
	for n: Node in get_children():
		(n as MeshInstance3D).material_override = Jogo.mundo.mat_solido
	alvo = global_position


func carinho() -> void:
	Som.em("ai", global_position, -8.0, 2.2)
	if Jogo.progresso.get("racao", 0) > 0:
		Jogo.progresso.racao -= 1
		amigo = true
		Jogo.hud.recado("O caramelo comeu a ração e agora é seu amigo!")
		Jogo.postar_evento("caramelo", {})
	elif randf() < 0.45:
		amigo = true
		Jogo.hud.recado("O caramelo resolveu te seguir!")
		Jogo.postar_evento("caramelo", {})
	else:
		Jogo.hud.recado("Ele gostou! Com ração no bolso, viraria amigo na hora.")


func _physics_process(dt: float) -> void:
	t -= dt
	var j := Jogo.jogador
	var v := 1.3
	if amigo and j:
		alvo = j.global_position + (global_position - j.global_position).normalized() * 1.7
		v = clampf(global_position.distance_to(j.global_position) * 1.3, 0.0, 7.2)
		if j.carro:
			v = minf(v, 7.0)
		if global_position.distance_to(j.global_position) > 70.0 and not Jogo.transito._visivel(j.global_position + Vector3(4, 0, 4), 3.0):
			global_position = j.global_position + Vector3(2.5, 0, 2.5)
		for h in Jogo.pessoas:
			if h is Combatente and not h.morto and h.alerta and h.global_position.distance_to(global_position) < 6.0:
				alvo = h.global_position
				if h.global_position.distance_to(global_position) < 1.1 and t <= 0.0:
					t = 1.2
					h.ferir(9.0, j)
					Som.em("ai", global_position, -4.0, 1.6)
	elif t <= 0.0:
		t = randf_range(2.0, 7.0)
		alvo = casa + Vector3(randf_range(-9, 9), 0, randf_range(-1.5, 1.5)).rotated(Vector3.UP, randf() * TAU) * 0.7
		if randf() < 0.2:
			Som.em("ai", global_position, -12.0, 1.9)
	var d := alvo - global_position
	d.y = 0.0
	if d.length() > 0.3:
		vel = lerpf(vel, v, 0.15)
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 0.15)
		global_position += d.normalized() * minf(vel * dt, d.length())
	else:
		vel = lerpf(vel, 0.0, 0.2)
	global_position.y = lerpf(global_position.y, _chao(), 0.3)
	fase += dt * (4.0 + vel * 5.0)
	for i in 4:
		var s := 1.0 if i in [0, 3] else -1.0
		patas[i].rotation.x = sin(fase) * s * clampf(vel * 0.28, 0.0, 0.85)
	rabo.rotation.z = sin(fase * 1.7) * (0.7 if amigo else 0.35)
	corpo.position.y = absf(sin(fase)) * 0.03 * clampf(vel, 0.0, 1.0)


func _chao() -> float:
	return Jogo.cidade.piso(Vector2(global_position.x, global_position.z))
