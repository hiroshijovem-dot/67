extends Node3D
## Vitrine: fotografa carros e personagens lado a lado.
func _ready() -> void:
	var dn := DiaNoite.new()
	dn.velocidade = 0.0
	dn.hora = 9.0
	add_child(dn)
	var p := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	p.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.4, 0.38, 0.35)
	p.material_override = sm
	add_child(p)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.make_current()
	var cores := [Color(0.85, 0.2, 0.12), Color(0.1, 0.4, 0.5), Color(0.95, 0.6, 0.05), Color(0.2, 0.35, 0.18), Color(0.85, 0.84, 0.8), Color(0.12, 0.17, 0.28), Color(0.95, 0.7, 0.1), Color(0.12, 0.2, 0.34), Color(0.9, 0.3, 0.1)]
	var i := 0
	for t: String in Carroceria.MODELOS:
		var n := Node3D.new()
		var mt := ShaderMaterial.new()
		mt.shader = load("res://shaders/carro.gdshader")
		mt.set_shader_parameter("pintura", cores[i])
		mt.set_shader_parameter("pintura2", Color(0.95, 0.94, 0.9) if t != "taxi" else Color(0.05, 0.3, 0.3))
		mt.set_shader_parameter("sirene", 1.0)
		var b := MeshInstance3D.new()
		b.mesh = Carroceria.malha(t)
		b.material_override = mt
		n.add_child(b)
		var d: Dictionary = Carroceria.MODELOS[t]
		var xs := [0.0] if d.get("moto", false) else [-d.w * 0.5 + 0.12, d.w * 0.5 - 0.12]
		for x: float in xs:
			for z: float in [-d.ent * 0.5, d.ent * 0.5]:
				var r := MeshInstance3D.new()
				r.mesh = Carroceria.roda(t)
				r.material_override = mt
				r.position = Vector3(x, d.r, z)
				n.add_child(r)
		n.position = Vector3(-6.0 + (i % 5) * 3.3, 0, -5.0 if i >= 5 else 0.0)
		n.rotation.y = PI + 0.55
		add_child(n)
		i += 1
	var gente := []
	for nome: String in Pessoa.FIXOS:
		var g := Pessoa.fixo(nome)
		g.position = Vector3(-3.2 + gente.size() * 0.95, 0, 20)
		g.rotation.y = PI + 0.25
		add_child(g)
		gente.append(g)
	gente[1].modo = "fala"; gente[2].modo = "danca"; gente[3].modo = "acena"
	gente[5].armado = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 7:
		var g := Pessoa.new()
		g.montar(Pessoa.sortear(rng, k > 4))
		g.position = Vector3(-3.2 + k * 0.95, 0, 18.4)
		g.rotation.y = PI * 0.5 + 0.4
		g.vel = [1.4, 1.5, 6.0, 6.0, 0.0, 1.4, 3.0][k]
		add_child(g)
		gente.append(g)
	for k in 40:
		for g: Pessoa in gente:
			g.animar(0.03)
	for f: Array in [["carros", Vector3(1, 3.6, 11.5), Vector3(0.6, 0.4, -1.6)], ["traseira", Vector3(-9, 3.4, -11), Vector3(0, 0.6, -1)], ["gente", Vector3(-0.3, 1.5, 25.6), Vector3(-0.3, 0.95, 20)], ["passos", Vector3(-0.3, 1.5, 13.2), Vector3(-0.3, 0.95, 18.4)], ["rosto", Vector3(-3.0, 1.62, 21.3), Vector3(-2.8, 1.5, 20)]]:
		cam.look_at_from_position(f[1], f[2], Vector3.UP)
		for _k in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://foto_%s.png" % f[0])
	get_tree().quit()
