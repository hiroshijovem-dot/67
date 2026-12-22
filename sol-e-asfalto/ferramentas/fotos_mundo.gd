extends Node3D
## Ferramenta de desenvolvimento: constroi a cidade e tira fotos de angulos fixos.
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var c := Cidade.new()
	c.montar()
	var k := Construtor.new()
	add_child(k)
	await k.construir(c)
	print("construcao ms: ", Time.get_ticks_msec() - t0, " colisores: ", k.corpo.get_child_count(), " vagas ", k.vagas.size())
	var dn := DiaNoite.new()
	dn.velocidade = 0.0
	add_child(dn)
	dn.criar_farol(k.locais.farol)
	var cam := Camera3D.new()
	cam.far = 1800.0
	cam.fov = 65
	add_child(cam)
	cam.make_current()
	var L := k.locais
	var fotos := [
		["aereo", Vector3(-150, 330, 620), Vector3(0, 0, 0), 9.5],
		["rua_centro", Cidade.p3(Vector2(-50, 70), 2.6), Cidade.p3(Vector2(-50, -120), 12), 10.0],
		["orla", Cidade.p3(Vector2(-200, 224), 6.0), Cidade.p3(Vector2(100, 230), 4), 16.8],
		["morro", Cidade.p3(Vector2(-150, -140), 14.0), Cidade.p3(Vector2(-330, -240), 8), 15.0],
		["casas", Cidade.p3(Vector2(-330, 100), 4.0), Cidade.p3(Vector2(-330, 0), 3), 9.0],
		["porto", Cidade.p3(Vector2(300, -60), 26.0), Cidade.p3(Vector2(440, -180), 5), 11.0],
		["largo", L.boteco + Vector3(24, 9, 24), L.boteco + Vector3(4, 3, -10), 8.0],
		["noite", Cidade.p3(Vector2(50, 60), 5.0), Cidade.p3(Vector2(50, -120), 14), 21.0],
		["obra", L.obra + L.obra_centro * 0.0 + Vector3(20, 16, 50), L.obra_centro + Vector3(0, 10, 0), 17.6],
	]
	var so := OS.get_cmdline_user_args()
	for f in fotos:
		if so.size() > 0 and not f[0] in so:
			continue
		dn.hora = f[3]
		dn.aplicar()
		cam.look_at_from_position(f[1], f[2], Vector3.UP)
		for _i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://foto_%s.png" % f[0])
		print(f[0], " chamadas ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prim ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
