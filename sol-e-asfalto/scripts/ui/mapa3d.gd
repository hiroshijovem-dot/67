class_name Mapa3D
extends Node
## Minimapa em 3D: uma maquete da cidade num mundo separado, filmada por uma camera inclinada
## que acompanha a jogadora. Duas malhas so (chao e predios), entao quase nao pesa.

const PASSO := 12.0
const INCLINA := 0.74          # radianos para baixo
const CAMPO := 50.0

var vp := SubViewport.new()
var cam := Camera3D.new()
var amb := Environment.new()
var mat_chao := ShaderMaterial.new()
var mat_bloco := ShaderMaterial.new()
var raio := 88.0
var alc := 80.0
var pos := Vector3.ZERO
var _quadro := 0


func _ready() -> void:
	vp.own_world_3d = true
	vp.size = Vector2i(264, 264)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	amb.background_mode = Environment.BG_COLOR
	amb.background_color = Color("1d6f7c")
	var we := WorldEnvironment.new()
	we.environment = amb
	vp.add_child(we)
	cam.fov = CAMPO
	cam.near = 4.0
	cam.far = 1400.0
	vp.add_child(cam)
	cam.current = true


func montar(tex: Texture2D) -> void:
	mat_chao.shader = load("res://shaders/maquete.gdshader")
	mat_chao.set_shader_parameter("mapa", tex)
	mat_chao.set_shader_parameter("chao", true)
	mat_bloco.shader = mat_chao.shader
	mat_bloco.set_shader_parameter("mapa", tex)
	mat_bloco.set_shader_parameter("chao", false)
	_por(_chao(), mat_chao)
	_por(_predios(), mat_bloco)


func _por(m: Malha, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m.malha(mat)
	vp.add_child(mi)


static func alt(w: Vector2) -> float:
	var p := Cidade.unwarp(w)
	return Cidade.altura(w) if Cidade.limite().has_point(p) else maxf(Cidade.terreno(p), Cidade.MAR)


func _chao() -> Malha:
	var m := Malha.new()
	var nx := int(Mapa.TAM.x / PASSO)
	var ny := int(Mapa.TAM.y / PASSO)
	for j in ny + 1:
		for i in nx + 1:
			var w := Mapa.ORIGEM + Vector2(i, j) * PASSO
			var e := 6.0
			var h := alt(w)
			m.v.append(Vector3(w.x, h, w.y))
			m.n.append(Vector3(h - alt(w + Vector2(e, 0)), e, h - alt(w + Vector2(0, e))).normalized())
			m.c.append(Color.WHITE)
			m.uv.append((w - Mapa.ORIGEM) / Mapa.TAM)
			m.uv2.append(Vector2.ZERO)
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + nx + 1
			for k: int in [a, a + 1, b + 1, a, b + 1, b]:
				m.ix.append(k)
	return m


func _predios() -> Malha:
	var m := Malha.new()
	for p: Array in Jogo.mundo.pegadas:
		var pol: PackedVector2Array = p[0]
		var cor: Color = p[5]
		var y: float = p[2]
		var topo: float = y + maxf(p[3], 1.0)
		var bico: float = p[4]
		var meio := Vector2.ZERO
		for q in pol:
			meio += q / pol.size()
		var claro := cor.lerp(Color(1.0, 0.94, 0.84), 0.22)
		var telha := Color(0.72, 0.36, 0.24).lerp(cor, 0.35)
		var per := 0.0
		for k in pol.size():
			var a := pol[k]
			var b := pol[(k + 1) % pol.size()]
			var l := a.distance_to(b)
			var nn := Vector2(b.y - a.y, a.x - b.x).normalized()
			if nn.dot(a - meio) < 0.0:
				nn = -nn
			_face(m, [Vector3(a.x, y - 5.0, a.y), Vector3(a.x, topo, a.y), Vector3(b.x, topo, b.y), Vector3(b.x, y - 5.0, b.y)],
				Vector3(nn.x, 0, nn.y), claro, [Vector2(per, -5.0), Vector2(per, topo - y), Vector2(per + l, topo - y), Vector2(per + l, -5.0)], 1.0)
			per += l
			if bico > 0.0:
				var t := Vector3(meio.x, topo + bico, meio.y)
				_face(m, [Vector3(a.x, topo, a.y), t, Vector3(b.x, topo, b.y)], Vector3(nn.x, 1.1, nn.y).normalized(), telha, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.0)
		if bico <= 0.0:
			var ps := []
			for q in pol:
				ps.append(Vector3(q.x, topo, q.y))
			_face(m, ps, Vector3.UP, claro.lerp(Color(0.93, 0.89, 0.82), 0.45), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.0)
	# copas das arvores: duas piramides coladas
	for tipo: String in ["arvore", "ipe", "coqueiro"]:
		var cor: Color = {"arvore": Color(0.24, 0.5, 0.2), "ipe": Color(0.95, 0.65, 0.12), "coqueiro": Color(0.3, 0.56, 0.24)}[tipo]
		for it: Dictionary in Jogo.mundo.instancias.get(tipo, []):
			var o: Vector3 = it.t.origin
			var e: float = it.t.basis.get_scale().y
			var c := o + Vector3(0, (7.5 if tipo == "coqueiro" else 4.6) * e, 0)
			var r: float = (2.4 if tipo == "coqueiro" else 3.2) * e
			for k in 5:
				var a := c + Vector3(cos(k * TAU / 5.0), 0, sin(k * TAU / 5.0)) * r
				var b := c + Vector3(cos((k + 1) * TAU / 5.0), 0, sin((k + 1) * TAU / 5.0)) * r
				var f := ((a + b) * 0.5 - c).normalized()
				_face(m, [a, c + Vector3(0, r * 0.8, 0), b], (f + Vector3.UP).normalized(), cor, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.0)
				_face(m, [a, b, o], (f + Vector3.DOWN * 0.4).normalized(), cor.darkened(0.35), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.0)
	return m


func _face(m: Malha, ps: Array, nor: Vector3, cor: Color, uvs: Array, parede: float) -> void:
	var b := m.v.size()
	for k in ps.size():
		m.v.append(ps[k])
		m.n.append(nor)
		m.c.append(cor)
		m.uv.append(uvs[k])
		m.uv2.append(Vector2(parede, 0.0))
	for k in range(1, ps.size() - 1):
		m.ix.append(b)
		m.ix.append(b + k)
		m.ix.append(b + k + 1)


## Chamado a cada quadro pelo HUD. Em celular a maquete roda na metade da taxa.
func seguir(p: Vector3, yaw: float, alcance: float, r: float, ligado: bool) -> void:
	if not ligado:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_quadro += 1
	if Jogo.toque and _quadro % 2 == 1 and raio == r:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE if Jogo.toque else SubViewport.UPDATE_ALWAYS
	raio = r
	alc = alcance
	pos = p
	var esc := clampf(vp.get_parent().get_viewport().get_screen_transform().get_scale().x, 1.0, 2.0 if not Jogo.toque else 1.5)
	var t := int(r * 2.0 * esc)
	if vp.size.x != t:
		vp.size = Vector2i(t, t)
	var fr := Vector3(-sin(yaw), 0, -cos(yaw))
	var foco := p + fr * alcance * 0.2
	var dist := alcance / tan(deg_to_rad(CAMPO * 0.5))
	cam.global_position = foco - fr * cos(INCLINA) * dist + Vector3.UP * sin(INCLINA) * dist
	cam.look_at(foco, Vector3.UP)
	mat_bloco.set_shader_parameter("jogadora", p + Vector3(0, 1, 0))
	mat_bloco.set_shader_parameter("furo", alcance * 0.2)
	amb.background_color = Color("1d6f7c").lerp(Color("0d2f45"), Jogo.clima.noite)


## Ponto do mundo -> deslocamento em pixels a partir do centro do minimapa. INF se ficar atras da camera.
func proj(w: Vector3) -> Vector2:
	if cam.is_position_behind(w):
		return Vector2.INF
	return (cam.unproject_position(w) / Vector2(vp.size) - Vector2(0.5, 0.5)) * raio * 2.0
