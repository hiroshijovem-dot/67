extends Node
## Testes de jogo automaticos: sobe a cena principal e roda roteiros.
## Uso: godot res://ferramentas/teste.tscn -- <roteiro> [foto]

var P: Node
var fotos := false
var falhas := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var a := OS.get_cmdline_user_args()
	fotos = "foto" in a
	# so desenha na hora da foto: sem placa de video, cada quadro custa caro
	RenderingServer.render_loop_enabled = false
	P = load("res://cenas/principal.tscn").instantiate()
	add_child(P)
	while not P.pronto:
		await get_tree().process_frame
	print("cidade pronta em ", Time.get_ticks_msec(), " ms, lojas ", Jogo.lojas.todas.size())
	for r in a:
		if has_method("t_" + r):
			print("== ", r)
			await call("t_" + r)
	print("RESULTADO: ", falhas, " falhas")
	get_tree().quit(1 if falhas else 0)


func confere(c: bool, t: String) -> void:
	print("  ok   " if c else "  FALHA ", t)
	if not c:
		falhas += 1


func seg(s: float) -> void:
	for _i in int(s * 60):
		await get_tree().physics_frame


func foto(n: String) -> void:
	if not fotos:
		return
	RenderingServer.render_loop_enabled = true
	for _i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	get_viewport().get_texture().get_image().save_png("user://foto_%s.png" % n)


func iniciar() -> void:
	if Jogo.jogando:
		return
	P.comecar(false)
	await seg(1.5)


func t_menu() -> void:
	await seg(1.0)
	await foto("menu")


func t_ape() -> void:
	await iniciar()
	var j := Jogo.jogador
	await seg(1.0)
	confere(j.is_on_floor(), "jogador no chao, y=%.2f" % j.global_position.y)
	var p := j.global_position
	Input.action_press("frente")
	Input.action_press("correr")
	await seg(1.2)
	await foto("ape")
	Input.action_release("frente")
	Input.action_release("correr")
	confere(j.global_position.distance_to(p) > 4.0, "andou %.1f m" % j.global_position.distance_to(p))
	await seg(3.0)
	print("  gente ", Jogo.pessoas.size(), " carros ", Jogo.veiculos.size())
	await foto("ape2")


func t_dirigir() -> void:
	await iniciar()
	var j := Jogo.jogador
	for tipo: String in ["vereda", "carcara", "mutuca", "caminhao", "pitanga"]:
		var o := Cidade.p3(Vector2(-400, 223), 0.4)
		Jogo.transito.limpar(o, 60)
		var v := Jogo.transito.nascer(tipo, o, Cidade.p3(Vector2(-380, 223), 0.4))
		v.missao = true
		await seg(0.6)
		j._entrar(v)
		confere(v.no_chao == v.rodas.size(), "%s: rodas no chao %d, alt %.2f" % [tipo, v.no_chao, v.global_position.y - o.y])
		var t0 := v.global_position
		Input.action_press("frente")
		var s100 := -1.0
		for k in 40:
			await seg(0.1)
			if s100 < 0.0 and v.vf > 27.7: s100 = k * 0.1
		var vm := v.vf
		if tipo == "carcara": await foto("dirigir")
		if tipo == "mutuca": await foto("moto")
		Input.action_press("dir")
		await seg(0.7)
		if tipo == "carcara": await foto("curva")
		var yaw := v.global_rotation.y
		confere(v.global_basis.y.y > 0.6, "%s: 4s -> %.0f km/h, 0-100 %.1fs, dist %.0f, em pe %.2f, vida %.0f, moto? %s" % [tipo, vm * 3.6, s100, v.global_position.distance_to(t0), v.global_basis.y.y, v.vida, j.carro == v])
		Input.action_release("frente")
		Input.action_release("dir")
		Input.action_press("tras")
		await seg(1.6)
		Input.action_release("tras")
		print("    freou para ", snappedf(v.vf * 3.6, 0.1), " giro ", snappedf(yaw, 0.01))
		if j.carro: j.sair_do_carro()
		await seg(0.3)
		v.queue_free()
		j.renascer(Jogo.mundo.locais.casa + Vector3(0, 0.3, 0))
		await seg(0.2)


func t_transito() -> void:
	await iniciar()
	Jogo.jogador.global_position = Cidade.p3(Vector2(-140, -52), 0.4)
	Jogo.jogador.alt_max = Jogo.jogador.global_position.y
	await seg(20.0)
	var parados := 0
	var n := 0
	var virados := 0
	for v in Jogo.veiculos:
		if v.motorista is Piloto:
			n += 1
			if v.linear_velocity.length() < 0.5: parados += 1
			if v.global_basis.y.y < 0.5: virados += 1
	print("  transito: ", n, " parados ", parados, " virados ", virados, " estacionados ", Jogo.veiculos.size() - n, " gente ", Jogo.pessoas.size())
	confere(n >= 6 and virados == 0, "transito circulando")
	await foto("transito")
	Jogo.camera.yaw += PI * 0.6
	await seg(6.0)
	await foto("transito2")


func t_loja() -> void:
	await iniciar()
	var j := Jogo.jogador
	Jogo.clima.hora = 12.0
	var l: Loja = Jogo.lojas.todas[0]
	for x in Jogo.lojas.todas:
		print("   ", x.d.nome, " ", x.d.tipo, " ", x.d.bairro, " | ", x.situacao(), " | ", x.estimativa(), " | cofre ", x.estimativa_cofre())
		if x.d.tipo == "conveniencia": l = x
	j.global_position = l.d.entrada + l.d.t.basis.z * 6.0 + Vector3(0, 0.5, 0)
	j.alt_max = j.global_position.y
	Jogo.camera.atras_de(l.d.t.basis.get_euler().y)
	await seg(1.5)
	await foto("loja_fora")
	confere(is_instance_valid(l.atendente), "atendente no balcao")
	j.global_position = l.d.balcao + Vector3(0, 0.2, 0)
	j.alt_max = j.global_position.y
	await seg(0.4)
	j.virar_para(l.d.atende)
	Jogo.camera.atras_de(j.rotation.y)
	await seg(0.6)
	confere(l.dentro(j.global_position), "dentro da loja")
	confere(P.ctx_e == "Comprar", "contexto: " + P.ctx_e)
	await foto("loja_dentro")
	await seg(16.0)
	print("  clientes agora ", l.clientes.size(), " caixa ", int(l.caixa))
	await foto("loja_cliente")
	Jogo.dinheiro = 500
	l.usar(j.global_position)
	await get_tree().process_frame
	await get_tree().process_frame
	confere(Jogo.hud.tela is TelaLoja, "tela de compra abriu")
	await foto("loja_tela")
	var antes := Jogo.dinheiro
	j.vida = 40.0
	confere(l.comprar(0) and Jogo.dinheiro < antes and j.vida > 40.0, "comprou agua de coco, vida %d" % j.vida)
	Jogo.hud.fechar()
	# assalto
	j.dar_arma("pistola", 24)
	Input.action_press("mirar")
	var cx := l.caixa
	antes = Jogo.dinheiro
	for _k in 30:
		if is_instance_valid(l.atendente):
			var d := l.atendente.global_position + Vector3(0, 1.1, 0) - Jogo.camera.global_position
			Jogo.camera.yaw = atan2(-d.x, -d.z)
			Jogo.camera.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await seg(0.2)
	await foto("assalto")
	Input.action_release("mirar")
	confere(l.rendido and Jogo.dinheiro > antes, "assalto: caixa %d -> %d, levou %d, alarme %s, calor %d" % [cx, l.caixa, Jogo.dinheiro - antes, l.alarme, Jogo.policia.nivel])
	await seg(4.0)
	confere(l.alarme and Jogo.policia.nivel >= 1, "alarme tocou, calor %d" % Jogo.policia.nivel)
	j.global_position = l.d.cofre + Vector3(0, 0.1, 0)
	await seg(0.4)
	print("  contexto cofre: ", P.ctx_e)
	Input.action_press("falar")
	await seg(7.6)
	Input.action_release("falar")
	confere(l.cofre < 1.0, "cofre arrombado, dinheiro %d" % Jogo.dinheiro)
	confere(not l.aberta(), "loja fechou depois do crime: " + l.situacao() + " / " + l.risco())
	j.vida = 100.0
	await seg(6.0)
	print("  calor ", Jogo.policia.nivel, " policiais ", Jogo.pessoas.filter(func(h: Humano) -> bool: return h is Combatente).size(), " vida ", int(j.vida))
	await foto("policia")


func t_policia() -> void:
	await iniciar()
	var j := Jogo.jogador
	j.vida = 1e6
	j.global_position = Cidade.p3(Vector2(-140, -52), 0.4)
	Jogo.policia.definir(4)
	j.dar_arma("rajada", 300)
	for k in 5:
		await seg(5.0)
		var u := 0
		for v in Jogo.veiculos:
			if v.de_quem == "policia": u += 1
		var pe := Jogo.pessoas.filter(func(h: Humano) -> bool: return h is Combatente).size()
		print("  t=", (k + 1) * 5, " calor ", Jogo.policia.nivel, " viaturas ", u, " a pe ", pe, " visto ", snappedf(Jogo.policia.visto, 0.1), " dano ", int(1e6 - j.vida))
		if k == 2: await foto("cerco")
	confere(Jogo.policia.nivel >= 4, "policia presente")
	Jogo.policia.limpar()
	j.vida = 100.0


func t_telas() -> void:
	await iniciar()
	await seg(3.0)
	Jogo.hud.postar("@vo_jurema", "Teste do Buxixo: o caramelo da praça arrumou dona. Chorei.")
	Jogo.policia.pontos = 3.5
	Jogo.policia._nivel()
	Jogo.jogador.colete = 70.0
	Jogo.hud.dizer("zuleide", "Três entregas e nenhuma reclamação? Milagre, minha filha!")
	await seg(1.6)
	await foto("hud")
	Jogo.policia.limpar()
	Jogo.hud.ir_para(Jogo.lojas.todas[5].d.entrada, true)
	await seg(1.0)
	Jogo.hud.abrir(TelaMapa.new())
	await seg(0.3)
	(Jogo.hud.tela as TelaMapa).perto = Jogo.lojas.todas[4]
	Jogo.hud.tela.queue_redraw()
	await foto("mapa")
	Jogo.hud.abrir(TelaCelular.new())
	await seg(0.3)
	await foto("celular")
	(Jogo.hud.tela as TelaCelular)._abrir(1)
	await seg(0.3)
	await foto("celular2")
	Jogo.hud.fechar()
	P.menu.pausar()
	await seg(0.3)
	await foto("pausa")
	P.menu._controles(P.menu.pausar)
	await seg(0.3)
	await foto("controles")
	P.menu.continuar()


func t_vida() -> void:
	await iniciar()
	var j := Jogo.jogador
	var L := Jogo.mundo.locais
	for x: Array in [["campinho", L.campinho + Vector3(0, 0.5, 22), 15.0], ["boteco", L.boteco + Jogo.mundo.frentes.boteco * 9.0, 20.0], ["praia", Cidade.p3(Vector2(60, 236), 0.6), 11.0], ["obra", L.obra, 10.0]]:
		Jogo.clima.hora = x[2]
		j.renascer(x[1])
		await seg(0.3)
		j.global_position = x[1] + Vector3(0, 0, 40)
		await seg(1.5)
		j.renascer(x[1])
		var alvo: Vector3 = {"campinho": L.campinho, "boteco": L.boteco, "praia": Cidade.p3(Vector2(60, 256)), "obra": L.obra_centro}[x[0]]
		Jogo.camera.atras_de(atan2(-(alvo.x - x[1].x), -(alvo.z - x[1].z)))
		await seg(4.0)
		print("  ", x[0], " gente ", Jogo.pessoas.size(), " fixos ", Jogo.pessoas.filter(func(h: Humano) -> bool: return h is Pedestre and h.fixo != "").size())
		await foto("vida_" + x[0])
	for k in 3:
		Jogo.vida.evento = {}
		[Jogo.vida._ladrao, Jogo.vida._enguicado, Jogo.vida._briga][k].call(j.global_position)
		await seg(3.0)
		print("  evento ", k, " ativo ", not Jogo.vida.evento.is_empty())


func t_desempenho() -> void:
	await iniciar()
	Jogo.jogador.global_position = Cidade.p3(Vector2(-55, -60), 0.4)
	await seg(6.0)
	var t := Time.get_ticks_usec()
	var pf := 0.0
	var pp := 0.0
	for _i in 120:
		await get_tree().process_frame
		pf += Performance.get_monitor(Performance.TIME_PROCESS)
		pp += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("  quadro medio ", (Time.get_ticks_usec() - t) / 120000.0, " ms; script ", pf / 120.0 * 1000.0, " fisica ", pp / 120.0 * 1000.0, " draw ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prim ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


# ---------------------------------------------------------------- missoes: um robo que joga trapaceando

func _missao(i: int, lim: float, faz: Callable) -> void:
	await iniciar()
	Jogo.progresso.missao = i
	var j := Jogo.jogador
	var l: Array = Jogo.missoes._lugar(Missoes.HISTORIA[i].quem)
	j.renascer(l[0] + l[1] * 1.6 + Vector3(0, 0.3, 0))
	await seg(1.6)
	confere(Jogo.missoes.acao(j.global_position).begins_with("Falar"), "contato perto: " + Jogo.missoes.acao(j.global_position))
	await foto("m%d_antes" % (i + 1))
	Jogo.missoes.usar(j.global_position)
	await seg(0.8)
	await foto("m%d_cena" % (i + 1))
	var t := 0.0
	var obj := ""
	while Jogo.missoes.ativa and t < lim:
		if Jogo.hud.objetivo != obj:
			obj = Jogo.hud.objetivo
			if obj != "": print("    [%.0fs] %s" % [t, obj])
		if Jogo.hud.cine_alvo > 0.5:
			Input.action_press("falar")
			await get_tree().physics_frame
			Input.action_release("falar")
		else:
			j.vida = 100.0
			faz.call(t)
		await seg(0.1)
		t += 0.1
	confere(int(Jogo.progresso.missao) == i + 1, "missao %d concluida em %.0fs (ultimo objetivo: %s, cartao %s)" % [i + 1, t, obj, Jogo.hud.cartao.get("sub", "")])


func _marco() -> Vector3:
	for m: Variant in Jogo.missoes.marcos:
		if is_instance_valid(m):
			return m.global_position - Vector3(0, m.scale.y * 0.5, 0)
	return Vector3.INF


func _teleporta(p: Vector3) -> void:
	var j := Jogo.jogador
	if j.carro:
		j.carro.acordar()
		j.carro.global_position = p + Vector3(0, 0.5, 0)
		j.carro.linear_velocity = Vector3.ZERO
		j.carro.v_ant = Vector3.ZERO
	else:
		j.global_position = p + Vector3(0, 0.3, 0)
		j.velocity = Vector3.ZERO
		j.alt_max = p.y


func _carro_de(tipo: String) -> Veiculo:
	for v: Variant in Jogo.missoes.lixo:
		if is_instance_valid(v) and v is Veiculo and v.tipo == tipo:
			return v
	return null


func t_m1() -> void:
	await _missao(0, 70.0, func(t: float) -> void:
		if Jogo.jogador.carro == null and _carro_de("mutuca"):
			Jogo.jogador._entrar(_carro_de("mutuca"))
		elif _marco() != Vector3.INF and int(t * 10) % 20 == 0:
			_teleporta(_marco()))


func t_m2() -> void:
	await _missao(1, 70.0, func(t: float) -> void:
		var c := _carro_de("carcara")
		if c and Jogo.jogador.carro == null and t > 3.0:
			if int(t * 10) % 40 == 0: _teleporta(c.global_position + Vector3(3, 0, 0))
			elif int(t * 10) % 40 == 20: Jogo.jogador._entrar(c)
		elif Jogo.jogador.carro and _marco() != Vector3.INF and t > 14.0 and int(t * 10) % 20 == 0:
			_teleporta(_marco()))


func t_m3() -> void:
	await _missao(2, 70.0, func(t: float) -> void:
		for o in get_tree().get_nodes_in_group("alvos"):
			if int(t * 10) % 30 == 0:
				_teleporta(o.global_position + Vector3(2.2, 0.4, 0))
			elif int(t * 10) % 30 > 12:
				(o.get_meta("alvo") as Callable).call(12.0)
			break)


func t_m4() -> void:
	await _missao(3, 110.0, func(t: float) -> void:
		var j := Jogo.jogador
		if not j.controle: return
		if j.carro == null:
			var v := Jogo.transito.nascer("carcara", j.global_position + Vector3(3, 0.5, 0), j.global_position + Vector3(9, 0.5, 0))
			v.missao = true
			j._entrar(v)
		elif _marco() != Vector3.INF and int(t * 10) % 25 == 0:
			_teleporta(_marco()))
	for v: Variant in Jogo.veiculos:
		if v.motorista is Piloto: pass


func t_m5() -> void:
	await _missao(4, 90.0, func(t: float) -> void:
		var c := _carro_de("caminhao")
		if c and c.vida > 380.0:
			if int(t * 10) % 20 == 0: c.ferir(130.0, Jogo.jogador)
		elif Jogo.policia.nivel > 0 and t > 20.0:
			Jogo.policia.limpar()
		elif _marco() != Vector3.INF and int(t * 10) % 20 == 0:
			_teleporta(_marco()))


func t_m6() -> void:
	await _missao(5, 100.0, func(t: float) -> void:
		var v := _carro_de("mandacaru")
		if v and Jogo.jogador.carro:
			if int(t * 10) % 20 == 0: v.ferir(180.0, Jogo.jogador)
		elif Jogo.hud.icones.has("m_val"):
			if int(t * 10) % 30 == 0: _teleporta(Jogo.mundo.locais.obra_topo)
		elif _marco() != Vector3.INF and int(t * 10) % 20 == 0:
			_teleporta(_marco()))


func t_taxi() -> void:
	await iniciar()
	var j := Jogo.jogador
	var v := Jogo.transito.nascer("taxi", Cidade.p3(Vector2(-100, 223), 0.4), Cidade.p3(Vector2(-80, 223), 0.4))
	j._entrar(v)
	await seg(0.5)
	confere(P.ctx_e.contains("táxi"), "contexto taxi: " + P.ctx_e)
	Jogo.missoes.taxi()
	var antes := Jogo.dinheiro
	for k in 30:
		await seg(0.5)
		if _marco() != Vector3.INF: _teleporta(_marco())
	confere(int(Jogo.progresso.entregas) > 0 and Jogo.dinheiro > antes, "corridas %d, ganhou %d" % [Jogo.progresso.entregas, Jogo.dinheiro - antes])
	j.usar()
	await seg(0.5)
	confere(not Jogo.missoes.ativa, "taxi encerra ao sair")


func t_salvar() -> void:
	await iniciar()
	var j := Jogo.jogador
	Jogo.dinheiro = 1234
	j.dar_arma("pistola", 30)
	Jogo.progresso.missao = 3
	Jogo.vestir("Verão na orla")
	Jogo.lojas.todas[2].roubos = 2
	Jogo.salvar()
	Jogo.zerar()
	confere(Jogo.carregar() and Jogo.dinheiro == 1234 and Jogo.progresso.missao == 3 and int(Jogo.progresso.armas.pistola) == 30, "salvou e carregou")
	Jogo.lojas.todas[2].roubos = 0
	Jogo.lojas.restaurar(Jogo.progresso.lojas)
	confere(Jogo.lojas.todas[2].roubos == 2 and Jogo.progresso.look == "Verão na orla", "memoria das lojas e roupa voltam")
	DirAccess.remove_absolute(Jogo.SALVO)
	# morrer e ser presa
	j.ferir(500.0, null)
	await seg(9.0)
	confere(not j.morto and j.vida == 100.0 and j.controle, "renasceu, dinheiro %d" % Jogo.dinheiro)
	j.preso()
	await seg(9.0)
	confere(j.controle and not j.morto, "solta da cadeia, dinheiro %d" % Jogo.dinheiro)
	# farra: nado, queda, explosao, atropelar
	j.renascer(Cidade.p3(Vector2(0, 340)) + Vector3(0, 8, 0))
	await seg(3.0)
	confere(j.nadando, "nadando, y=%.2f" % j.global_position.y)
	await foto("nado")
	Jogo.efeitos.explosao(Jogo.mundo.locais.boteco, 7.0, 300.0, null)
	await seg(1.0)


## Os rivais, o caminhao e o Valdir conseguem dirigir o percurso sozinhos?
func t_ia_racha() -> void:
	await iniciar()
	Jogo.jogador.global_position = Jogo.missoes.largada() + Vector3(0, 0.3, -12)
	var nos := Missoes.PISTA
	var pts := PackedVector3Array()
	for k in range(1, nos.size()):
		var a := Cidade.p3_uv(nos[k - 1])
		var b := Cidade.p3_uv(nos[k])
		var qt := int(a.distance_to(b) / 22.0)
		for q in range(1, qt + 1):
			pts.append(Cidade.p3(a.lerp(b, float(q) / qt), 0.1))
	await _percurso(pts, ["carcara", "vereda", "carcara"], 25.0, 110.0)


func t_ia_fuga() -> void:
	await iniciar()
	var nos := [Vector2i(5, 3), Vector2i(7, 3), Vector2i(7, 6), Vector2i(1, 6), Vector2i(1, 4), Vector2i(3, 4), Vector2i(3, 2), Vector2i(6, 2), Vector2i(6, 5), Vector2i(9, 5), Vector2i(9, 0)]
	var pts := PackedVector3Array()
	for k in range(1, nos.size()):
		var a := Cidade.p3_uv(nos[k - 1])
		var b := Cidade.p3_uv(nos[k])
		var d := (b - a).normalized()
		for q in 7:
			pts.append(Cidade.p3(a.lerp(b, (q + 0.5) / 7.0) + Vector2(-d.y, d.x) * 2.5, 0.1))
	await _percurso(pts, ["mandacaru"], 22.0, 170.0, [0.0, 2.5, 5.0])


func t_ia_caminhao() -> void:
	await iniciar()
	var nos := [Vector2i(9, 1), Vector2i(9, 3), Vector2i(7, 3), Vector2i(7, 5), Vector2i(4, 5), Vector2i(4, 4), Vector2i(2, 4), Vector2i(2, 2), Vector2i(4, 2)]
	var pts := PackedVector3Array()
	for k in range(1, nos.size()):
		var a := Cidade.p3_uv(nos[k - 1])
		var b := Cidade.p3_uv(nos[k])
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x) * 2.6
		for q in 8:
			pts.append(Cidade.p3(a.lerp(b, (q + 0.5) / 8.0) + n, 0.1))
	await _percurso(pts, ["caminhao"], 11.5, 230.0, [0.0, 4.4])


func _percurso(pts: PackedVector3Array, tipos: Array, vel: float, lim: float, lados := [0.0, 3.2, -3.2]) -> void:
	var fr := (pts[1] - pts[0]).normalized()
	var ps: Array[Piloto] = []
	for k in tipos.size():
		var v := Jogo.transito.nascer(tipos[k], pts[0] - fr * k * 7.0 + Vector3(0, 0.3, 0), pts[1] - fr * k * 7.0 + Vector3(0, 0.3, 0))
		v.missao = true
		var p := Piloto.assumir(v)
		p.definir_rota(pts, vel)
		p.lados = lados
		ps.append(p)
	var t := 0.0
	var fim := {}
	while t < lim and fim.size() < ps.size():
		await seg(1.0)
		t += 1.0
		Jogo.jogador.vida = 1e6
		Jogo.jogador.global_position = ps[0].v.global_position + Vector3(0, 30, 0) if is_instance_valid(ps[0]) else Jogo.jogador.global_position
		for k in ps.size():
			if is_instance_valid(ps[k]) and ps[k].terminou and not fim.has(k):
				fim[k] = t
		if int(t) % 30 == 0:
			var l := []
			for p in ps:
				l.append("%d/%d v%.0f vida%.0f" % [p.i, pts.size(), p.v.vf, p.v.vida] if is_instance_valid(p) else "fora")
			print("    ", int(t), "s ", l)
	confere(fim.size() == ps.size(), "terminaram %s" % [fim])


## Perseguicao: o jogador foge no piloto automatico e a policia tem que acompanhar.
func t_ia_policia() -> void:
	await iniciar()
	var j := Jogo.jogador
	var o := Cidade.p3(Vector2(-140, 223), 0.4)
	Jogo.transito.limpar(o, 40)
	var v := Jogo.transito.nascer("vereda", o, Cidade.p3(Vector2(-120, 223), 0.4))
	v.missao = true
	j._entrar(v)
	Jogo.policia.definir(3)
	Jogo.policia.minimo = 1
	var nos := [Vector2i(3, 6), Vector2i(7, 6), Vector2i(7, 4), Vector2i(3, 4), Vector2i(3, 6), Vector2i(7, 6), Vector2i(7, 4)]
	var alvo := 1
	var perto := 0
	var n := 0
	for k in 600:
		var q := Cidade.p3(Cidade.p3_uv(nos[alvo]))
		var dd := q - v.global_position
		var l := v.global_transform.affine_inverse() * q
		if Vector2(dd.x, dd.z).length() < 14.0: alvo = mini(alvo + 1, nos.size() - 1)
		var a := atan2(l.x, -l.z)
		j.movimento = Vector2(clampf(a * 2.0, -1, 1), -1.0 if v.vf < (19.0 if absf(a) < 0.35 and dd.length() > 30.0 else 9.0) else (0.0 if v.vf < 24 else 1.0))
		j.vida = 100.0
		v.vida = 1000.0
		for x: Veiculo in Jogo.veiculos.duplicate():   # o robo nao sabe desviar do transito
			if x != v and x.de_quem != "policia" and x.global_position.distance_to(v.global_position) < 45.0: x.queue_free()
		await seg(0.1)
		if k % 10 == 0:
			n += 1
			var m := 999.0
			for x in Jogo.veiculos:
				if x.de_quem == "policia" and x.motorista: m = minf(m, x.global_position.distance_to(v.global_position))
			if m < 45.0: perto += 1
			if k % 50 == 0: print("    t", k / 10, " em ", Vector3i(v.global_position), " mov ", j.movimento.snapped(Vector2.ONE * 0.1), " v ", int(v.vf * 3.6), " viatura mais perto ", int(m), " alvo ", alvo, " calor ", Jogo.policia.nivel)
		if k % 50 == 0 and k > 60:
			for x in Jogo.veiculos:
				if x.de_quem == "policia" or x.global_position.distance_to(v.global_position) < 9.0:
					print("        ", x.tipo, " ", x.de_quem, " em ", Vector3i(x.global_position), " v ", snappedf(x.vf, 0.1), " acel ", snappedf(x.acel, 0.1), " chao ", x.no_chao, " freeze ", x.freeze, " mao ", x.freio_mao, " vida ", int(x.vida), " trav ", x.trancado, " modo ", x.motorista.modo if x.motorista is Piloto else "-", " ", ("i %d/%d vdes %.0f ap %.1f re %.1f lat %.1f" % [x.motorista.i, x.motorista.pts.size(), x.motorista._vdes, x.motorista.aperto, x.motorista.re, x.motorista.lat]) if x.motorista is Piloto else "")
			var sq := PhysicsShapeQueryParameters3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(v.d.w + 0.8, 1.0, v.d.l + 1.0)
			sq.shape = bx
			sq.transform = v.global_transform.translated_local(Vector3(0, 0.9, 0))
			sq.exclude = [v.get_rid()]
			for b in v.get_world_3d().direct_space_state.intersect_shape(sq):
				var cs: Variant = b.collider.shape_owner_get_owner(b.collider.shape_find_owner(b.shape))
				print("        toca ", b.collider, " ", b.collider.get_class(), " forma ", cs.shape if cs else null, " em ", cs.global_position if cs else null, " ", cs.shape.size if cs and cs.shape is BoxShape3D else "")
		if j.carro == null: break
	confere(perto > n * 0.4, "viatura por perto em %d de %d s" % [perto, n])
	j.movimento = Vector2.ZERO



# ---------------------------------------------------------------- varredura da cidade atras de defeito

func _bate(a: Vector3, b: Vector3, m := 1) -> Dictionary:
	return P.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, m))


func t_varrer() -> void:
	await seg(0.3)
	var cd := Jogo.cidade
	# 1. chao: toda a cidade em passos de 3 m
	var sem := []
	var l := Cidade.limite().grow(30.0)
	var y := l.position.y
	while y < l.end.y:
		var x := l.position.x
		while x < l.end.x:
			var w := Cidade.warp(Vector2(x, y))
			if _bate(Vector3(w.x, 200, w.y), Vector3(w.x, -20, w.y)).is_empty():
				sem.append(Vector2i(int(x), int(y)))
			x += 3.0
		y += 3.0
	print("  sem chao: ", sem.size(), " ", sem.slice(0, 12))
	# 2. rua: degraus e obstaculos ao longo das faixas
	var deg := []
	var obs := {}
	for ei in cd.arestas.size():
		for de: int in [cd.arestas[ei].a, cd.arestas[ei].b]:
			for k in int(cd.arestas[ei].faixas):
				var f := cd.faixa(ei, de, k)
				var ant := INF
				for i in f.size() - 1:
					var n := int(f[i].distance_to(f[i + 1]) / 1.5) + 1
					for q in n:
						var p := f[i].lerp(f[i + 1], float(q) / n)
						var h := _bate(p + Vector3(0, 3.5, 0), p - Vector3(0, 4, 0))
						if h.is_empty():
							deg.append([Vector3i(p), "buraco"])
							ant = INF
							continue
						if absf(h.position.y - ant) > 0.35 and ant != INF:
							deg.append([Vector3i(p), snappedf(h.position.y - ant, 0.01)])
						ant = h.position.y
					var dir := (f[i + 1] - f[i]).normalized()
					var la := dir.cross(Vector3.UP) * 1.1
					for s: float in [-1.0, 0.0, 1.0]:
						var h := _bate(f[i] + la * s + Vector3(0, 1.0, 0), f[i + 1] + la * s + Vector3(0, 1.0, 0))
						if not h.is_empty():
							obs[Vector3i((h.position / 2.0).round() * 2.0)] = [ei, snappedf(h.normal.y, 0.1)]
	print("  degraus na rua: ", deg.size(), " ", deg.slice(0, 14))
	print("  obstaculos na pista: ", obs.size(), " ", obs.keys().slice(0, 14))
	# 3. predios encavalados ou em cima da rua
	var pg: Array = Jogo.mundo.pegadas
	var enc := []
	var rua := []
	for i in pg.size():
		var a := Rect2(pg[i][0][0], Vector2.ZERO)
		for q: Vector2 in pg[i][0]:
			a = a.expand(q)
			if cd.na_rua(Cidade.unwarp(q)) and Cidade.limite().has_point(Cidade.unwarp(q)):
				rua.append([i, Vector2i(q), pg[i][3]])
		for j in range(i + 1, pg.size()):
			if (pg[j][0][0] as Vector2).distance_to(pg[i][0][0]) > 60.0:
				continue
			for r: PackedVector2Array in Geometry2D.intersect_polygons(pg[i][0], pg[j][0]):
				var ar := 0.0
				for k in r.size():
					ar += r[k].cross(r[(k + 1) % r.size()]) * 0.5
				if absf(ar) > 1.0:
					enc.append([Vector2i(r[0]), snappedf(absf(ar), 0.1)])
	print("  predios: ", pg.size(), " encavalados: ", enc.size(), " ", enc.slice(0, 14))
	print("  predio na rua/calcada: ", rua.size(), " ", rua.slice(0, 14))
	# 4. objetos soltos enterrados, voando ou dentro de predio
	var ruins := {}
	for tipo: String in Jogo.mundo.instancias:
		for it: Dictionary in Jogo.mundo.instancias[tipo]:
			var p: Vector3 = it.t.origin
			var h := _bate(p + Vector3(0, 0.6, 0), p - Vector3(0, 6, 0))
			var ruim := ""
			if h.is_empty(): ruim = "sem chao"
			elif p.y - h.position.y > 0.4: ruim = "voando"
			for g: Array in pg:
				if (g[0][0] as Vector2).distance_to(Vector2(p.x, p.z)) < 60.0 and p.y < g[2] + g[3] - 1.0 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), g[0]): ruim = "dentro de predio"
			if cd.na_rua(Cidade.unwarp(Vector2(p.x, p.z))) and Cidade.limite().has_point(Cidade.unwarp(Vector2(p.x, p.z))): ruim += " na rua"
			if ruim != "":
				var kk := tipo + ": " + ruim
				if not ruins.has(kk): ruins[kk] = []
				ruins[kk].append(Vector3i(p))
	for k: String in ruins:
		print("  ", k, " = ", ruins[k].size(), " ", ruins[k].slice(0, 5))


## Fotos na altura da rua, uma por quarteirao e as bordas. t_giro0..3 dividem a cidade em quatro.
func _giro(parte: int) -> void:
	P.menu.visible = false
	Jogo.hud.visible = false
	Jogo.clima.hora = 13.0
	P.set_process(false)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	add_child(cam)
	var n := 0
	for i in Cidade.XL.size():
		for j in Cidade.ZL.size():
			n += 1
			if n % 4 != parte:
				continue
			var a := Cidade.p3(Vector2(Cidade.XL[i], Cidade.ZL[j]), 9.0)
			var al := Cidade.p3(Vector2(Cidade.XL[i] + (45.0 if i < 9 else -45.0), Cidade.ZL[j] + (40.0 if j < 6 else -40.0)), 2.0)
			cam.look_at_from_position(a, al, Vector3.UP)
			cam.current = true
			await seg(0.1)
			cam.current = true
			await foto("g%d_%d" % [i, j])
	print("  ok fotos")


func t_giro0() -> void: await _giro(0)
func t_giro1() -> void: await _giro(1)
func t_giro2() -> void: await _giro(2)
func t_giro3() -> void: await _giro(3)
