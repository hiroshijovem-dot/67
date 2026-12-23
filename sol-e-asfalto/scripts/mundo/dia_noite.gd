class_name DiaNoite
extends Node3D
## Relogio da cidade: sol, lua, ceu, neblina, luzes e chuva.

const CORES := [
	# hora, topo, horizonte, luz, energia, ambiente
	[0.0, Color(0.03, 0.055, 0.15), Color(0.13, 0.17, 0.3), Color(0.5, 0.64, 1.0), 0.5, 1.5],
	[4.8, Color(0.04, 0.065, 0.17), Color(0.2, 0.17, 0.3), Color(0.5, 0.6, 1.0), 0.45, 1.5],
	[6.0, Color(0.14, 0.26, 0.5), Color(0.98, 0.58, 0.38), Color(1.0, 0.6, 0.36), 0.9, 1.1],
	[8.0, Color(0.12, 0.38, 0.72), Color(0.76, 0.85, 0.86), Color(1.0, 0.89, 0.73), 1.5, 1.25],
	[12.5, Color(0.08, 0.34, 0.74), Color(0.62, 0.82, 0.9), Color(1.0, 0.96, 0.87), 1.7, 1.25],
	[16.0, Color(0.1, 0.33, 0.66), Color(0.86, 0.8, 0.68), Color(1.0, 0.86, 0.64), 1.6, 1.2],
	[17.7, Color(0.16, 0.24, 0.5), Color(1.0, 0.55, 0.3), Color(1.0, 0.55, 0.28), 1.3, 1.15],
	[18.7, Color(0.09, 0.1, 0.27), Color(0.72, 0.3, 0.32), Color(0.95, 0.45, 0.4), 0.3, 1.2],
	[19.6, Color(0.035, 0.06, 0.16), Color(0.17, 0.17, 0.31), Color(0.5, 0.64, 1.0), 0.45, 1.5],
	[24.0, Color(0.03, 0.055, 0.15), Color(0.13, 0.17, 0.3), Color(0.5, 0.64, 1.0), 0.5, 1.5],
]

var hora := 8.5
var velocidade := 24.0 / (18.0 * 60.0)   # um dia dura 18 minutos
var sol := DirectionalLight3D.new()
var amb := Environment.new()
var ceu := ShaderMaterial.new()
var noite := 0.0
var chuva := 0.0
var chuva_alvo := 0.0
var t_clima := 160.0
var pingos: GPUParticles3D
var feixe: MeshInstance3D
var relogio := 0.0


func _ready() -> void:
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 130.0
	sol.directional_shadow_split_1 = 0.2
	sol.shadow_bias = 0.04
	sol.shadow_normal_bias = 1.6
	sol.light_specular = 0.6
	add_child(sol)
	ceu.shader = load("res://shaders/ceu.gdshader")
	var s := Sky.new()
	s.sky_material = ceu
	s.radiance_size = Sky.RADIANCE_SIZE_64
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	amb.background_mode = Environment.BG_SKY
	amb.sky = s
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.ambient_light_sky_contribution = 0.55
	amb.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	amb.tonemap_exposure = 1.0
	amb.tonemap_white = 3.2
	amb.fog_enabled = true
	amb.fog_mode = Environment.FOG_MODE_DEPTH
	amb.fog_depth_begin = 120.0
	amb.fog_depth_end = 2100.0
	amb.fog_depth_curve = 1.1
	amb.fog_sky_affect = 0.0
	amb.glow_enabled = true
	amb.glow_intensity = 0.55
	amb.glow_bloom = 0.04
	amb.glow_hdr_threshold = 1.0
	amb.adjustment_enabled = true
	amb.adjustment_saturation = 1.1
	amb.adjustment_contrast = 1.0
	var we := WorldEnvironment.new()
	we.environment = amb
	add_child(we)
	_criar_chuva()
	aplicar()


func _criar_chuva() -> void:
	pingos = GPUParticles3D.new()
	pingos.amount = 900
	pingos.lifetime = 0.7
	pingos.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	pingos.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.08, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3.ZERO
	pingos.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.8)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.75, 0.85, 0.95, 0.3)
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = mt
	pingos.draw_pass_1 = q
	add_child(pingos)


func criar_farol(p: Vector3) -> void:
	var m := Malha.new()
	m.tubo(Vector3.ZERO, Vector3(0, 0, -160), 0.8, 10, Color(1, 0.9, 0.6), 9.0)
	feixe = MeshInstance3D.new()
	feixe.mesh = m.malha()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.albedo_color = Color(1.0, 0.85, 0.55, 0.06)
	feixe.material_override = mt
	feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	feixe.position = p
	add_child(feixe)


func _process(dt: float) -> void:
	relogio += dt
	pular(dt * velocidade)
	t_clima -= dt
	if t_clima <= 0.0:
		var vai := chuva_alvo < 0.5 and randf() < 0.4
		chuva_alvo = 1.0 if vai else 0.0
		t_clima = randf_range(60.0, 110.0) if vai else randf_range(170.0, 320.0)
	chuva = move_toward(chuva, chuva_alvo, dt * 0.08)
	aplicar()
	var cam := get_viewport().get_camera_3d()
	if cam:
		pingos.global_position = cam.global_position + Vector3(0, 12, 0) - cam.global_basis.z * 8.0
	pingos.emitting = chuva > 0.25
	pingos.visible = Jogo.interiores == null or Jogo.interiores.dentro == null
	if feixe:
		feixe.rotation.y = relogio * 0.7
		feixe.visible = noite > 0.15


## Avanca o relogio (horas) e conta os dias.
func pular(h: float) -> void:
	hora += h
	if hora >= 24.0:
		hora -= 24.0
		if Jogo.jogando:
			Jogo.progresso.dias = int(Jogo.progresso.get("dias", 0)) + 1


func aplicar() -> void:
	var i := 0
	while i < CORES.size() - 2 and hora >= CORES[i + 1][0]:
		i += 1
	var a: Array = CORES[i]
	var b: Array = CORES[i + 1]
	var k: float = clampf((hora - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	noite = smoothstep(17.9, 19.2, hora) if hora > 12.0 else 1.0 - smoothstep(5.2, 6.4, hora)
	var cz := chuva * 0.75
	var topo: Color = (a[1] as Color).lerp(b[1], k)
	var hz: Color = (a[2] as Color).lerp(b[2], k)
	var cinza := Color(0.36, 0.42, 0.46) * lerpf(1.0, 0.14, noite)
	topo = topo.lerp(cinza * 0.8, cz)
	hz = hz.lerp(cinza, cz)
	ceu.set_shader_parameter("topo", topo)
	ceu.set_shader_parameter("horizonte", hz)
	var luz: Color = (a[3] as Color).lerp(b[3], k)
	ceu.set_shader_parameter("brilho_sol", Vector3(luz.r, luz.g * 0.85, luz.b * 0.65) * (1.0 - cz))
	ceu.set_shader_parameter("nuvens", lerpf(0.42, 0.95, chuva))
	sol.light_color = luz
	sol.light_energy = lerpf(a[4], b[4], k) * (1.0 - cz * 0.72)
	# o sol nasce no mar a leste e se poe atras do morro; a noite vira lua
	var ang: float
	if hora > 5.4 and hora < 18.9:
		ang = lerpf(0.09, PI - 0.09, (hora - 5.4) / 13.5)
	else:
		ang = lerpf(0.5, PI - 0.5, fmod(hora - 18.9 + 24.0, 24.0) / 10.5)
	var d := Vector3(cos(ang), sin(ang) * 0.92, 0.42)
	sol.look_at_from_position(Vector3.ZERO, -d.normalized(), Vector3.UP)
	amb.ambient_light_energy = lerpf(a[5], b[5], k)
	# metade do ceu, metade de uma luz rebatida pelo chao claro: sombra menos azul
	amb.ambient_light_color = luz.lerp(Color(0.86, 0.8, 0.74), 0.6) * lerpf(0.62, 0.3, maxf(noite, cz * 0.6))
	amb.fog_light_color = hz.lerp(Color(1, 1, 1), 0.05)
	amb.fog_sun_scatter = 0.12 * (1.0 - noite)
	amb.fog_depth_end = lerpf(2100.0, 520.0, chuva)
	amb.fog_density = 1.0
	RenderingServer.global_shader_parameter_set("noite", noite)
	RenderingServer.global_shader_parameter_set("relogio", relogio)
	RenderingServer.global_shader_parameter_set("molhado", chuva)
	RenderingServer.global_shader_parameter_set("cor_ceu", Vector3(hz.r, hz.g, hz.b).lerp(Vector3(topo.r, topo.g, topo.b), 0.35))


func texto() -> String:
	return "%02d:%02d" % [int(hora), int(fmod(hora, 1.0) * 60.0)]
