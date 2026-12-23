class_name Camera
extends Camera3D
## Camera em terceira pessoa: orbita, ombro ao mirar, segue veiculo e evita paredes.

var yaw := 0.0
var pitch := -0.18
var dist := 4.0
var ocioso := 99.0
var tremor := 0.0
var perto := 0
var livre := false          # controlada por cena/menu
var _q := PhysicsRayQueryParameters3D.new()
var _pivo := Vector3.ZERO
var _dist := 4.0


func _ready() -> void:
	far = 1700.0
	near = 0.12
	fov = 68.0
	_q.collision_mask = 1


func tremer(f: float) -> void:
	tremor = minf(1.0, tremor + f)


func girar(dx: float, dy: float) -> void:
	var s: float = 0.0026 * Jogo.conf.sens
	if Jogo.jogador and Jogo.jogador.mirando:
		s *= 0.6
	yaw -= dx * s
	pitch = clampf(pitch - dy * s * (-1.0 if Jogo.conf.inverter else 1.0), -1.25, 0.75)
	ocioso = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if livre or get_tree().paused:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		girar(e.relative.x, e.relative.y)
	elif e.is_action_pressed("camera"):
		perto = (perto + 1) % 3


func atras_de(y: float) -> void:
	yaw = y
	pitch = -0.16
	ocioso = 99.0


func _process(dt: float) -> void:
	var j := Jogo.jogador
	if livre or j == null:
		return
	var jx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var jy := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(jx) > 0.15 or absf(jy) > 0.15:
		girar(jx * 1150.0 * dt, jy * 800.0 * dt)
	ocioso += dt
	var alvo: Vector3
	var dd: float
	var fv := 68.0
	var ombro := 0.0
	if j.carro:
		var c := j.carro
		var L: float = c.d.l
		alvo = c.global_position + Vector3(0, (0.95 if not c.moto else 1.15) + c.d.teto * 0.45, 0)
		dd = [L * 0.95 + 3.0, L * 1.3 + 5.0, L * 0.6 + 2.0][perto]
		var vel := c.linear_velocity
		vel.y = 0.0
		var sp := vel.length()
		fv = 68.0 + clampf(sp / 50.0, 0.0, 1.0) * 17.0
		if ocioso > 1.1 and sp > 2.5 and not j.mirando:
			var fr := vel.normalized() if c.vf > 0.0 else -vel.normalized()
			var des := atan2(-fr.x, -fr.z)
			yaw = lerp_angle(yaw, des, 1.0 - exp(-dt * clampf(sp * 0.22, 0.6, 4.2)))
			pitch = lerpf(pitch, -0.17, 1.0 - exp(-dt * 1.5))
		if j.mirando:
			ombro = 0.9
			fv -= 10.0
	else:
		alvo = j.global_position + Vector3(0, 1.52, 0)
		dd = [3.7, 5.4, 2.6][perto]
		if Jogo.interiores and Jogo.interiores.dentro:
			dd = 2.5
		if j.mirando:
			dd = 1.9
			ombro = 0.55
			fv = 54.0
		elif j.vel_mundo().length() > 6.0:
			fv = 73.0
	var y := yaw
	if Input.is_action_pressed("olhar_tras") and j.carro:
		y += PI
	if _pivo.distance_to(alvo) > 12.0:
		_pivo = alvo
	_pivo = _pivo.lerp(alvo, 1.0 - exp(-dt * (26.0 if j.carro else 16.0)))
	var b := Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, pitch)
	var piv := _pivo + b.x * ombro
	var quer := piv + b.z * dd
	_q.from = _pivo
	_q.to = quer + b.z * 0.25
	_q.exclude = [j.get_rid()]
	if Jogo.interiores and Jogo.interiores.dentro:
		_q.exclude = [j.get_rid(), Jogo.mundo.corpo_chao.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(_q)
	var max_d := dd
	if not h.is_empty():
		max_d = maxf(0.5, _pivo.distance_to(h.position) - 0.28)
	_dist = minf(max_d, lerpf(_dist, dd, 1.0 - exp(-dt * 7.0)))
	var pos := _pivo + (quer - _pivo).normalized() * _dist
	pos.y = maxf(pos.y, Cidade.MAR + 0.3)
	tremor = maxf(0.0, tremor - dt * 1.7)
	if tremor > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		pos += Vector3(sin(t * 61.0), sin(t * 53.0 + 1.0), sin(t * 47.0 + 2.0)) * tremor * tremor * 0.35
	global_transform = Transform3D(b, pos)
	fov = lerpf(fov, fv, 1.0 - exp(-dt * 6.0))


## Para onde a mira aponta no mundo.
func ponto_mira(alcance := 160.0, exclui: Array[RID] = []) -> Dictionary:
	var o := global_position
	var f := -global_basis.z
	var q := PhysicsRayQueryParameters3D.create(o + f * (_dist * 0.7), o + f * alcance, 1 | 2 | 4)
	q.exclude = exclui
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return {"position": o + f * alcance}
	return h
