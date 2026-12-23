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


## Compara o que se ve com o que se bate: malha visual numa camada propria contra a colisao do jogo.
func t_colisao() -> void:
	Jogo.transito.ligado = false
	await seg(0.3)
	var V := 1 << 20
	for f in Jogo.mundo.get_children():
		var lista := []
		if f is MeshInstance3D and f.name != "mar" and f.name != "fios":
			lista.append([f.mesh, Transform3D.IDENTITY])
		elif f is MultiMeshInstance3D and not (f.name.begins_with("mancha") or f.name.begins_with("lente")):
			for i in f.multimesh.instance_count:
				lista.append([f.multimesh.mesh, f.multimesh.get_instance_transform(i)])
		if lista.is_empty(): continue
		var b := StaticBody3D.new()
		b.collision_layer = V
		b.collision_mask = 0
		b.set_meta("nome", String(f.name))
		var formas := {}
		for it: Array in lista:
			if not formas.has(it[0]):
				formas[it[0]] = (it[0] as Mesh).create_trimesh_shape()
				(formas[it[0]] as ConcavePolygonShape3D).backface_collision = true
			var cs := CollisionShape3D.new()
			cs.shape = formas[it[0]]
			cs.transform = it[1]
			b.add_child(cs)
		add_child(b)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var esp: PhysicsDirectSpaceState3D = P.get_world_3d().direct_space_state
	var fura := {}
	var invis := {}
	var l := Cidade.limite().grow(28.0)
	var y := l.position.y
	while y < l.end.y + 30.0:
		var x := l.position.x
		while x < l.end.x:
			var w := Cidade.warp(Vector2(x, y))
			var ch := esp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(w.x, 120, w.y), Vector3(w.x, -20, w.y), 1))
			var base: float = Jogo.cidade.piso(w)
			if not ch.is_empty() and absf(ch.position.y - base) < 0.5:
				var o := Vector3(w.x, ch.position.y + 0.75, w.y)
				for k in 8:
					var d := Vector3(cos(k * TAU / 8.0 + 0.1), 0, sin(k * TAU / 8.0 + 0.1)) * 3.2
					var a := esp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d, 1))
					var b := esp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d, V))
					var da: float = 9.0 if a.is_empty() else o.distance_to(a.position)
					var db: float = 9.0 if b.is_empty() else o.distance_to(b.position)
					if absf(da - db) < 0.45: continue
					var h: Dictionary = b if db < da else a
					var q := Jogo.cidade.quarteirao_em(Vector2(h.position.x, h.position.z))
					var nome: String = (b.collider.get_meta("nome") as String).get_slice("_", 0) if db < da else String(a.collider.name)
					if nome.begins_with("q"): nome = "predio"
					var ch2: String = nome + "/" + q.get("tipo", "fora")
					if da <= db:
						var cf := (a.collider as CollisionObject3D).shape_owner_get_owner((a.collider as CollisionObject3D).shape_find_owner(a.shape)) as CollisionShape3D
						ch2 += " " + (cf.shape.get_class().left(8) + " " + str((cf.shape as BoxShape3D).size.snappedf(0.1)) if cf.shape is BoxShape3D else cf.shape.get_class())
						if cf.shape is BoxShape3D: ch2 = nome + "/" + q.get("tipo", "fora") + " caixa"
					var alvo := fura if db < da else invis
					if not alvo.has(ch2): alvo[ch2] = {}
					alvo[ch2][Vector3i((h.position / 1.5).round() * 1.5)] = snappedf(minf(da, db), 0.1)
			x += 2.7
		y += 2.7
	for r: Array in [["ATRAVESSA", fura], ["INVISIVEL", invis]]:
		var ks: Array = r[1].keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return r[1][a].size() > r[1][b].size())
		for k: String in ks:
			print("  %s %s = %d %s" % [r[0], k, r[1][k].size(), r[1][k].keys().slice(0, 4)])


func t_agua() -> void:
	P.menu.visible = false
	Jogo.hud.visible = false
	P.set_process(false)
	Jogo.clima.hora = 11.0
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.far = 1700.0
	add_child(cam)
	var l := Cidade.limite()
	var vs := [[Vector2(-60, l.end.y + 30), 6.0, Vector2(-20, l.end.y + 70), -1.0], [Vector2(100, l.end.y + 44), 1.6, Vector2(140, l.end.y + 60), 0.0],
		[Vector2(l.position.x - 20, 100), 8.0, Vector2(l.position.x - 60, 130), 0.0], [Vector2(l.end.x + 15, -40), 6.0, Vector2(l.end.x + 50, -10), -1.0],
		[Vector2(l.end.x + 10, l.end.y + 10), 12.0, Vector2(l.end.x + 50, l.end.y + 60), -1.0], [Vector2(l.position.x - 10, l.end.y + 10), 14.0, Vector2(l.position.x - 60, l.end.y + 60), -1.0],
		[Vector2(l.end.x + 20, l.position.y - 5), 14.0, Vector2(l.end.x + 60, l.position.y - 60), -1.0], [Vector2(l.position.x - 15, l.position.y - 5), 20.0, Vector2(l.position.x - 70, l.position.y - 70), 0.0],
		[Vector2(100, 60), 120.0, Vector2(100, 420), 0.0]]
	for k in vs.size():
		var a := Cidade.warp(vs[k][0])
		var b := Cidade.warp(vs[k][2])
		cam.look_at_from_position(Vector3(a.x, vs[k][1], a.y), Vector3(b.x, vs[k][3], b.y), Vector3.UP)
		cam.current = true
		await seg(0.15)
		cam.current = true
		await foto("agua%d" % k)
	print("  ok fotos")


## Carros dirigidos feito doidos: acusa quem e arremessado e no que encostou.
func t_voador() -> void:
	await iniciar()
	Jogo.transito.ligado = false
	Jogo.vida.set_physics_process(false)
	await seg(0.3)
	var rg := RandomNumberGenerator.new()
	rg.seed = 5
	var l := Cidade.limite()
	var cs := []
	for k in 24:
		var uv: Vector2
		if k < 12:
			uv = Vector2(-380.0 + k * 66.0, l.end.y + rg.randf_range(12.0, 40.0))
		else:
			uv = Vector2(rg.randf_range(l.position.x + 20, l.end.x - 20), rg.randf_range(l.position.y + 20, l.end.y - 20))
			var q := Jogo.cidade.faixa_sorteada(Cidade.p3(uv), 0.0, 120.0, rg)
			if not q.is_empty(): uv = Cidade.unwarp(Vector2(q.pts[q.i].x, q.pts[q.i].z))
		var w := Cidade.warp(uv)
		var p := Vector3(w.x, Jogo.cidade.piso(w) + 0.5, w.y)
		var v := Jogo.transito.nascer(["taxi", "vereda", "mandacaru", "mutuca", "jangada", "caminhao"][k % 6], p, p + Vector3(rg.randf_range(-1, 1), 0, rg.randf_range(-1, 1)))
		v.missao = true
		v.contact_monitor = true
		v.max_contacts_reported = 6
		var pi := Piloto.assumir(v, "manual")
		cs.append({"v": v, "pi": pi, "vy": 0.0, "t": 0.0, "a": 1.0, "s": 0.0, "max": 0.0, "voou": 0})
	var ev := []
	for f in 60 * (30 if not OS.has_environment("CURTO") else 4):
		await get_tree().physics_frame
		for c: Dictionary in cs:
			var v: Veiculo = c.v
			if not is_instance_valid(v): continue
			v.vida = 1000.0
			v.destruido = false
			c.t -= 1.0 / 60.0
			if c.t <= 0.0:
				c.t = rg.randf_range(0.6, 3.0)
				c.a = 1.0 if rg.randf() < 0.8 else -1.0
				c.s = rg.randf_range(-1.0, 1.0) * float(rg.randf() < 0.6)
			v.acel = c.a
			v.vira = c.s
			v.freio_mao = false
			var g := v.global_position
			var piso: float = Jogo.cidade.piso(Vector2(g.x, g.z))
			var dv: float = v.linear_velocity.y - c.vy
			c.vy = v.linear_velocity.y
			c.max = maxf(c.max, g.y - piso)
			if (dv > 3.5 or (g.y - piso > 5.0 and c.voou == 0)) and ev.size() < 60:
				c.voou = 1
				var em := []
				for o in v.get_colliding_bodies(): em.append(o.name if not o is Veiculo else "carro " + o.tipo)
				var x := []
				for r in v.rodas: x.append(snappedf(r.x, 0.01) if r.chao else -1)
				ev.append([v.tipo, "dv", snappedf(dv, 0.1), "alt", snappedf(g.y - piso, 0.1), Vector3i(g), "bate", em, "rodas", x, "vel", int(v.linear_velocity.length())])
			if g.y - piso < 1.0: c.voou = 0
			if g.y < -8.0 or v.na_agua > 1.0:
				var w := Cidade.warp(Vector2(rg.randf_range(-380, 380), l.end.y + 14.0))
				v.global_position = Vector3(w.x, Jogo.cidade.piso(w) + 0.6, w.y)
				v.linear_velocity = Vector3.ZERO
				v.na_agua = 0.0
				c.vy = 0.0
	for e: Array in ev: print("  ", e)
	for c: Dictionary in cs.slice(0, 6): print('  diag ', is_instance_valid(c.v), ' ', c.v.global_position if is_instance_valid(c.v) else 0, ' ', c.v.freeze, ' acel ', c.v.acel, ' vel ', c.v.linear_velocity, ' chao ', c.v.no_chao, ' agua ', c.v.na_agua, ' pausa ', get_tree().paused)
	print("  altura maxima: ", cs.map(func(c: Dictionary) -> float: return snappedf(c.max, 0.1)))


## Batidas de verdade: carros a toda contra outros carros, coqueiros, guarda-sois e explosoes na orla.
func t_batidas() -> void:
	await iniciar()
	Jogo.transito.ligado = false
	await seg(0.2)
	var rg := RandomNumberGenerator.new()
	rg.seed = 9
	var l := Cidade.limite()
	var res := []
	for rod in 5:
		var cs := []
		for k in 16:
			var u := -360.0 + (k / 2) * 95.0
			var zz: float = l.end.y + (5.0 if rod % 2 == 0 else 22.0)
			var a := Cidade.warp(Vector2(u + (0.0 if k % 2 == 0 else 38.0), zz))
			var b := Cidade.warp(Vector2(u + 19.0, zz + rg.randf_range(-0.8, 0.8)))
			var p := Vector3(a.x, Jogo.cidade.piso(a) + 0.3, a.y)
			var v := Jogo.transito.nascer(["taxi", "caminhao", "vereda", "mutuca", "mandacaru", "carcara"][(k + rod) % 6], p, Vector3(b.x, p.y, b.y))
			v.missao = true
			v.contact_monitor = true
			v.max_contacts_reported = 6
			Piloto.assumir(v, "manual")
			v.linear_velocity = v.frente() * 26.0
			if rod >= 3: v.vida = 30.0
			cs.append({"v": v, "vy": 0.0, "max": 0.0, "ev": []})
		for f in 60 * 6:
			await get_tree().physics_frame
			for c: Dictionary in cs:
				var v: Veiculo = c.v
				if not is_instance_valid(v): continue
				v.acel = 1.0
				var g := v.global_position
				c.max = maxf(c.max, g.y - Jogo.cidade.piso(Vector2(g.x, g.z)))
				var dv: Vector3 = v.linear_velocity - c.get("ant", v.linear_velocity)
				c.ant = v.linear_velocity
				if dv.y > 4.0 or v.linear_velocity.length() > 45.0:
					var em := []
					for o in v.get_colliding_bodies(): em.append(str(o.name).left(16) if not o is Veiculo else "carro " + o.tipo)
					if c.ev.size() < 3: c.ev.append([snappedf(dv.y, 0.1), int(v.linear_velocity.length()), em, v.destruido])
		for c: Dictionary in cs:
			if c.max > 3.0: res.append([rod, c.v.tipo if is_instance_valid(c.v) else "?", "alt %.1f" % c.max, c.ev])
			if is_instance_valid(c.v): c.v.queue_free()
		await seg(0.2)
	for r: Array in res: print("  ", r)
	confere(res.is_empty(), "%d carros arremessados acima de 3 m" % res.size())


## Batidas em alta velocidade contra coqueiro, quiosque, meio-fio e caminhao. SEM=semente.
func t_pancada() -> void:
	await iniciar()
	Jogo.transito.ligado = false
	await seg(0.2)
	var rg := RandomNumberGenerator.new()
	rg.seed = int(OS.get_environment("SEM")) if OS.has_environment("SEM") else 1
	var l := Cidade.limite()
	var piores := []
	for rod in 6:
		var cs := []
		for k in 20:
			var u := rg.randf_range(-380.0, 380.0)
			var z: float = [l.end.y - 14.0, l.end.y - 5.0, l.end.y + 5.0, l.end.y + 12.0][rg.randi() % 4]
			var a := Cidade.warp(Vector2(u, z))
			var b := Cidade.warp(Vector2(u + (30.0 if rg.randf() < 0.5 else -30.0), z + rg.randf_range(-12.0, 12.0)))
			var p := Vector3(a.x, Jogo.cidade.piso(a) + 0.3, a.y)
			var livre := true
			for o in Jogo.veiculos:
				if o.global_position.distance_to(p) < 6.0: livre = false
			if not livre or not _bate(p + Vector3(0, 1.4, 0), p + Vector3(0, 1.4, 0) + (Vector3(b.x, p.y, b.y) - p).normalized() * 5.0).is_empty(): continue
			var v := Jogo.transito.nascer(["taxi", "caminhao", "vereda", "taxi", "mandacaru", "carcara"][k % 6], p, Vector3(b.x, p.y, b.y))
			v.missao = true
			v.contact_monitor = true
			v.max_contacts_reported = 6
			Piloto.assumir(v, "manual")
			v.linear_velocity = v.frente() * rg.randf_range(30.0, 46.0)
			cs.append({"v": v, "max": 0.0, "ev": [], "tipo": v.tipo, "ini": p, "s": rg.randf_range(-0.3, 0.3)})
		for f in 60 * 5:
			await get_tree().physics_frame
			for c: Dictionary in cs:
				var v: Veiculo = c.v
				if not is_instance_valid(v): continue
				v.acel = 1.0
				v.vira = c.s
				var g := v.global_position
				c.max = maxf(c.max, g.y - maxf(Cidade.MAR, Jogo.cidade.piso(Vector2(g.x, g.z))))
				var dv: Vector3 = v.linear_velocity - c.get("ant", v.linear_velocity)
				c.ant = v.linear_velocity
				if dv.y > 3.0 and c.ev.size() < 4:
					var em := []
					for o in v.get_colliding_bodies(): em.append(str(o.name).left(16) if not o is Veiculo else "carro " + o.tipo)
					c.ev.append(["dvy %.1f v %d chao %d" % [dv.y, int(v.linear_velocity.length()), v.no_chao], em, Vector3i(g)])
		for c: Dictionary in cs:
			piores.append([snappedf(c.max, 0.1), c.tipo, c.ev])
			if is_instance_valid(c.v): c.v.queue_free()
		await seg(0.2)
	piores.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in piores.slice(0, 5): print("  ", r)
	confere(piores[0][0] < 3.5, "carro mais alto: %.1f m de %d carros" % [piores[0][0], piores.size()])


func t_rampa() -> void:
	await iniciar()
	Jogo.transito.ligado = false
	var rs: Array = Jogo.mundo.rampas
	for q in 2:
		var t: Transform3D = rs[q % rs.size()]
		var p: Vector3 = t * Vector3(0, 0, 22)
		p.y = Jogo.cidade.piso(Vector2(p.x, p.z)) + 0.3
		var v := Jogo.transito.nascer(["vereda", "carcara"][q], p, p - t.basis.z)
		v.missao = true
		Piloto.assumir(v, "manual")
		v.linear_velocity = v.frente() * 24.0
		var alto := 0.0
		var ar := 0.0
		var ini := v.global_position
		for f in 60 * 4:
			await get_tree().physics_frame
			v.acel = 1.0 if v.no_chao > 0 else 0.0
			alto = maxf(alto, v.global_position.y - t.origin.y)
			ar = maxf(ar, v.tempo_ar)
		confere(alto > 3.0 and ar > 0.5, "rampa %d: subiu %.1f m, %.1f s no ar, andou %.0f m" % [q, alto, ar, ini.distance_to(v.global_position)])
		v.queue_free()
		await seg(0.1)


## Fotos de frente de um predio de cada tipo.
func t_portas() -> void:
	P.menu.visible = false
	Jogo.hud.visible = false
	P.set_process(false)
	Jogo.clima.hora = 10.0
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 900.0
	add_child(cam)
	var vistos := {}
	var k := 0
	for d in Jogo.mundo.predios:
		var n: int = vistos.get(d.tipo, 0)
		if n >= (2 if d.tipo in ["casa", "barraco", "sobrado"] else 1) or (n == 0 and d.id % 3 == 1 and d.tipo in ["casa", "barraco"]):
			continue
		vistos[d.tipo] = n + 1
		var f: Vector3 = (d.t as Transform3D).basis.z
		var o: Vector3 = d.frente
		cam.look_at_from_position(o + f * 9.0 + f.cross(Vector3.UP) * 5.0 + Vector3(0, 2.6, 0), o + Vector3(0, 1.8, 0), Vector3.UP)
		cam.current = true
		await seg(0.1)
		cam.current = true
		await foto("porta_%d_%s" % [k, d.tipo])
		k += 1


func t_medidas() -> void:
	var r := {}
	for d in Jogo.mundo.predios:
		if not r.has(d.tipo):
			r[d.tipo] = {"n": 0, "wmin": 99.0, "wmax": 0.0, "dmin": 99.0, "dmax": 0.0, "hmin": 99.0, "hmax": 0.0, "amin": 99.0}
		var q: Dictionary = r[d.tipo]
		q.n += 1
		q.wmin = minf(q.wmin, d.tam.x); q.wmax = maxf(q.wmax, d.tam.x)
		q.dmin = minf(q.dmin, d.tam.z); q.dmax = maxf(q.dmax, d.tam.z)
		q.hmin = minf(q.hmin, d.tam.y); q.hmax = maxf(q.hmax, d.tam.y)
		q.amin = minf(q.amin, d.tam.x * 0.5 - absf(d.px - d.p.x))
	for k: String in r: print("  ", k, " ", r[k])


# ------------------------------------------------------------------ interiores

const MOBILIA := ["sofa", "tv", "mesa", "cadeira", "cama", "armario", "comoda", "criado", "vaso", "chuveiro", "lavatorio", "tapete", "quadro"]
const COZINHA := ["geladeira", "fogao", "pia"]


## Anda por dentro numa grade com a capsula do jogador; devolve os pontos do chao alcancados.
func _alcance(i: Interior, ini: Vector3, fora := 1.6) -> Dictionary:
	var esp := i.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.29
	cap.height = 1.55
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.exclude = [Jogo.mundo.corpo_chao.get_rid()]
	var passo := 0.13
	var t: Transform3D = i.d.t
	var cel := func(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / passo), roundi(p.z / passo))
	var vistos := {}
	var fila: Array[Vector2i] = [cel.call(ini)]
	vistos[fila[0]] = true
	var ok := {}
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		var p := Vector3(c.x * passo, i.y0 + 0.24 + 0.775, c.y * passo)
		if p.z > i.z1 + 0.3 + fora or p.z > i.z1 + 0.05 and absf(p.x - i.d.px) > 1.6 or p.x < i.x0 - 1.0 or p.x > i.x1 + 1.0 or p.z < i.z0 - 1.0:
			continue
		q.transform = t * Transform3D(Basis.IDENTITY, p)
		if not esp.intersect_shape(q, 1).is_empty():
			continue
		ok[c] = Vector3(p.x, i.y0, p.z)
		for v: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not vistos.has(c + v):
				vistos[c + v] = true
				fila.append(c + v)
	return ok


## Todas as casas, todos os andares: mobilia completa e da para andar da porta ate cada comodo.
func t_casas() -> void: await _varre_interiores(["casa", "barraco"], 0, 4)
func t_casas2() -> void: await _varre_interiores(["casa", "barraco"], 1, 4)
func t_casas3() -> void: await _varre_interiores(["casa", "barraco"], 2, 4)
func t_casas4() -> void: await _varre_interiores(["casa", "barraco"], 3, 4)
func t_predios() -> void: await _varre_interiores(["torre", "orla", "sobrado", "boteco", "galpao", "igreja", "garagem", "obra", "farol"], 0, 1)


func _varre_interiores(tipos: Array, parte: int, partes: int) -> void:
	P.set_process(false)
	Jogo.interiores.set_physics_process(false)
	var casas := 0
	var andares := 0
	var ruins := {}
	var pior := 0.0
	var soma := 0.0
	var nota := func(k: String, d: Dictionary, n: int) -> void:
		if not ruins.has(k):
			ruins[k] = []
		ruins[k].append("%d.%d %s w%.1f d%.1f" % [d.id, n, d.tipo, d.tam.x, d.tam.z])
	var vez := 0
	for d: Dictionary in Jogo.mundo.predios:
		if not d.tipo in tipos:
			continue
		vez += 1
		if vez % partes != parte:
			continue
		casas += 1
		var np := Interiores.pisos(d)
		for n in np:
			if n > 2 and n < np - 1 and not d.tipo in ["casa", "barraco"]:
				continue       # andares iguais do mesmo predio: mesma planta
			andares += 1
			var t0 := Time.get_ticks_usec()
			var i: Interior = Jogo.interiores.abrir(d, n)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			pior = maxf(pior, ms)
			soma += ms
			if i.lar:
				for m: String in MOBILIA + (COZINHA if d.tipo != "casa" or n == 0 else ["escrivaninha"]):
					if not i.moveis.has(m):
						nota.call("sem " + m, d, n)
			if i.porta_forma:
				i.porta_forma.disabled = true
			await get_tree().physics_frame
			var ini: Vector3 = Vector3(d.px, 0, d.zf + 0.75) if n == 0 else i.chegada.origin
			if n > 0 and i.chegada == Transform3D.IDENTITY:
				nota.call("sem chegada", d, n)
			var ok := _alcance(i, ini)
			if OS.get_environment("MAPA") == "%d.%d" % [d.id, n]:
				for zz in range(int(i.z0 / 0.13) - 1, int(i.z1 / 0.13) + 6):
					var ln := ""
					for xx in range(int(i.x0 / 0.13) - 1, int(i.x1 / 0.13) + 2):
						ln += "." if ok.has(Vector2i(xx, zz)) else "#"
					print("  ", char(97 + (zz + 200) % 26), ln)
				print("  px ", d.px, " s ", i.s, " x ", i.x0, "..", i.x1, " z ", i.z0, "..", i.z1, " chegada ", i.chegada.origin)
			var la := false
			for c: Vector2i in ok:
				if ok[c].z < i.z1 - 0.3:
					la = true
					break
			if not la:
				nota.call("nao entra", d, n)
			else:
				for q in i.pontos:
					var pl: Vector3 = (d.t as Transform3D).affine_inverse() * (q.p as Vector3)
					var da := false
					for c: Vector2i in ok:
						if Vector2(ok[c].x - pl.x, ok[c].z - pl.z).length() < q.raio - 0.1:
							da = true
							break
					if not da:
						nota.call("nao alcanca: " + q.txt, d, n)
				for c: Vector2i in ok:
					var v: Vector3 = ok[c]
					if v.x < i.x0 - 0.1 or v.x > i.x1 + 0.1 or v.z < i.z0 - 0.1:
						if v.z < i.z1 - 0.1:
							nota.call("vaza da parede", d, n)
							break
				if n > 0 or i.lar:
					var cg := i.chegada
					if cg != Transform3D.IDENTITY:
						var cc := Vector2i(roundi(cg.origin.x / 0.13), roundi(cg.origin.z / 0.13))
						if not ok.has(cc):
							nota.call("chegada presa", d, n)
			for g in i.gente:
				if is_instance_valid(g) and g.boneco.modo != "deitado":
					var gl: Vector3 = (d.t as Transform3D).affine_inverse() * g.global_position
					if gl.x < i.x0 or gl.x > i.x1 or gl.z < i.z0 or gl.z > i.z1:
						nota.call("morador fora", d, n)
			Jogo.interiores.fechar(d.id)
	print("  %d predios, %d andares; montar: media %.1f ms, pior %.1f ms" % [casas, andares, soma / maxi(1, andares), pior])
	for k: String in ruins:
		print("  ", k, ": ", ruins[k].size(), "  ", ", ".join((ruins[k] as Array).slice(0, 5)))
	confere(ruins.is_empty(), "%d andares de %s completos e com caminho livre" % [andares, tipos])


## Fotos por dentro: um de cada tipo, com a camera em dois cantos.
func t_dentro() -> void: await _fotos_dentro(["casa", "barraco"])
func t_dentro2() -> void: await _fotos_dentro(["torre", "orla", "sobrado"])
func t_dentro3() -> void: await _fotos_dentro(["boteco", "galpao", "igreja", "garagem", "farol", "obra"])


func _fotos_dentro(tipos: Array) -> void:
	await iniciar()
	P.set_process(false)
	Jogo.interiores.set_physics_process(false)
	Jogo.jogador.set_physics_process(false)
	Jogo.jogador.visible = false
	Jogo.camera.set_process(false)
	Jogo.camera.set_physics_process(false)
	Jogo.hud.visible = false
	Jogo.clima.hora = 10.0
	var cam := Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 500.0
	add_child(cam)
	var vistos := {}
	for d: Dictionary in Jogo.mundo.predios:
		var ch: String = d.tipo + d.get("ramo", "")
		var n: int = vistos.get(ch, 0)
		if not d.tipo in tipos or n >= 1:
			continue
		if d.tipo in ["casa"] and d.tam.y < 4.0 or d.id % 3 == 1 and d.tipo in ["casa", "barraco", "orla"]:
			continue
		vistos[ch] = n + 1
		Jogo.jogador.global_position = d.frente
		for a in ([0, 1] if d.tipo in ["casa", "orla", "torre", "sobrado"] and Interiores.pisos(d) > 1 and d.get("ramo", "") in ["", "lanchonete"] else [0]):
			var i: Interior = Jogo.interiores.abrir(d, a)
			Jogo.interiores.dentro = i
			Jogo.interiores._recorte(d.frente)
			var t: Transform3D = d.t
			var zm := (i.z0 + i.z1) * 0.5
			var cs: Array = [[Vector3(i.x0 + 0.35, i.y0 + 2.1, i.z1 - 0.35), Vector3(i.x1 - 0.6, i.y0 + 0.4, zm - 0.6)], [Vector3(i.x1 - 0.35, i.y0 + 2.1, zm + 0.5), Vector3(i.x0 + 0.6, i.y0 + 0.6, i.z1 - 1.0)]]
			if i.lar:
				var longe := i.x1 if i.s > 0.0 else i.x0
				cs.append([Vector3(i.px + i.s * 0.3, i.y0 + 2.1, zm - 0.45), Vector3(longe - i.s * 1.0, i.y0 + 0.3, i.z0 + 0.7)])
				cs.append([Vector3(i.px - i.s * 0.25, i.y0 + 2.1, zm - 0.45), Vector3((i.x0 if i.s > 0.0 else i.x1) + i.s * 0.5, i.y0 + 0.3, i.z0 + 0.8)])
			if d.tipo == "farol":
				cs = [[Vector3(-1.2, 1.9, 2.3), Vector3(0.6, 1.2, -1.5)]]
			if d.tipo == "casa":
				cs[0][0].x = i.px
			await seg(0.3)
			for k in cs.size():
				cam.look_at_from_position(t * cs[k][0], t * cs[k][1], Vector3.UP)
				cam.current = true
				await foto("dentro_%s_%d_%d" % [ch, a, k])
			Jogo.interiores.fechar(d.id)


func t_rasos() -> void:
	var h := {}
	for d: Dictionary in Jogo.mundo.predios:
		if d.tipo in ["casa", "barraco"]:
			for v: Dictionary in d.vols:
				var k := "%s prof %.0f" % [d.tipo, v.tam.z]
				h[k] = h.get(k, 0) + 1
				var l := "%s larg %.0f" % [d.tipo, v.tam.x]
				h[l] = h.get(l, 0) + 1
	print("  ", h)


func _aperta(a: String, dur := 0.05) -> void:
	for ap: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = a
		ev.pressed = ap
		Input.parse_input_event(ev)
		await seg(dur if ap else 0.05)


func _anda_ate(alvo: Vector3, folga := 0.35, t := 6.0) -> bool:
	var j := Jogo.jogador
	Input.action_press("frente")
	for _i in int(t * 60):
		var v := alvo - j.global_position
		v.y = 0.0
		if v.length() < folga:
			break
		Jogo.camera.yaw = atan2(-v.x, -v.z)
		await get_tree().physics_frame
	Input.action_release("frente")
	return Vector2(alvo.x - j.global_position.x, alvo.z - j.global_position.z).length() < folga + 0.25


## Joga de verdade: vem da rua, abre a porta com E, anda pela casa, mexe em tudo, sobe para a laje.
func t_visita() -> void:
	await iniciar()
	var j := Jogo.jogador
	Jogo.clima.hora = 15.0
	var feitas := 0
	for d: Dictionary in Jogo.mundo.predios:
		if not d.tipo in ["casa", "barraco"] or d.id % 41 != 3:
			continue
		if feitas >= int(OS.get_environment("NV") if OS.has_environment("NV") else "3"):
			break
		feitas += 1
		var t: Transform3D = d.t
		var fz := t.basis.z
		j.global_position = d.frente + fz * 1.2 + Vector3(0, 0.4, 0)
		j.velocity = Vector3.ZERO
		await seg(1.0)
		confere(Jogo.interiores.ativos.has(d.id), "%s %d montou ao chegar" % [d.tipo, d.id])
		if not Jogo.interiores.ativos.has(d.id):
			continue
		var i: Interior = Jogo.interiores.ativos[d.id]
		await _anda_ate(d.frente, 0.3)
		await seg(0.2)
		var txt: String = Jogo.interiores.acao(j.global_position)
		print("  na porta: ", txt, " ctx=", P.ctx_e, " gente=", i.gente.size())
		await _aperta("falar", 1.7 if i.trancada else 0.05)
		await seg(0.8)
		confere(i.porta_k > 0.9, "porta abriu k=%.2f" % i.porta_k)
		var ce := func(x: float, z: float) -> Vector3: return t * Vector3(x, d.p.y, z)
		confere(await _anda_ate(ce.call(d.px, i.z1 - 1.0)), "entrou")
		confere(Jogo.interiores.dentro == i, "sabe que esta dentro; y=%.2f piso=%.2f" % [j.global_position.y - t.origin.y, i.y0])
		if feitas == 1: await foto("visita_sala")
		var zm: float = i.z1 - clampf((i.z1 - i.z0) * 0.52, 4.4, 5.3)
		await _anda_ate(ce.call(d.px + i.s * 0.6, zm + 0.8))
		confere(await _anda_ate(ce.call(d.px + i.s * 0.6, zm - 0.9)), "chegou no quarto")
		if feitas == 1: await foto("visita_quarto")
		var din := Jogo.dinheiro
		for q in i.pontos:
			if q.txt.contains("gavetas"):
				j.global_position = q.p + Vector3(0, 0.1, 0)
				await seg(0.2)
				await _aperta("falar", 2.0)
				print("  gavetas: ", Jogo.dinheiro - din, " nivel ", Jogo.policia.nivel)
				break
		for nome: String in ["Tomar banho", "Ligar a TV", "Abrir a geladeira"]:
			for q in i.pontos.duplicate():
				if q.txt == nome:
					j.global_position = q.p + Vector3(0, 0.1, 0)
					await seg(0.2)
					await _aperta("falar")
					await seg(0.2)
					if nome == "Tomar banho":
						confere(j.agua > 0.9, "saiu molhada do banho %.2f" % j.agua)
						if feitas == 1: await foto("visita_banho")
					elif nome == "Ligar a TV":
						confere(i.tv_ligada, "TV ligou")
						if feitas == 1: await foto("visita_tv")
		if Interiores.pisos(d) > 1:
			await Jogo.interiores.ir(d, 1)
			await seg(0.4)
			confere(Jogo.interiores.dentro != null and Jogo.interiores.dentro.andar == 1 and j.is_on_floor(), "subiu para o andar 1, y=%.2f" % (j.global_position.y - t.origin.y))
		if d.has("topo"):
			await Jogo.interiores.ir(d, -1)
			await seg(0.6)
			confere(j.is_on_floor() and Jogo.interiores.acao(j.global_position) == "Descer", "na laje: %s y=%.2f topo=%.2f" % [Jogo.interiores.acao(j.global_position), j.global_position.y, d.topo.y])
			if feitas == 2: await foto("visita_laje")
		Jogo.policia.limpar() if Jogo.policia.has_method("limpar") else null
		await Jogo.interiores.ir(d, 0)
		await seg(0.3)
		i = Jogo.interiores.ativos[d.id]
		i.trancada = false
		i.porta_alvo = 1.0
		await seg(0.6)
		await _anda_ate(ce.call(d.px, i.z1 - 0.9))
		confere(await _anda_ate(d.frente + fz * 1.5), "saiu de casa")
		confere(Jogo.interiores.dentro == null, "sabe que saiu")
		j.global_position = d.frente + fz * 40.0 + Vector3(0, 3, 0)
		await seg(0.6)
		confere(not Jogo.interiores.ativos.has(d.id), "interior foi embora")


## Entra no mar, sai pingando, deixa pegadas e seca.
func t_molhado() -> void:
	await iniciar()
	var j := Jogo.jogador
	Jogo.clima.hora = 16.0
	var lim := Cidade.limite()
	var praia := Vector2(-40, lim.end.y + 30.0)
	var mar := praia
	while Jogo.mundo.altura_malha(mar) > Cidade.MAR - 1.0 and mar.y < lim.end.y + 200.0:
		mar.y += 1.0
	var seco := praia
	while Jogo.mundo.altura_malha(seco) > Cidade.MAR + 0.5 and seco.y < mar.y:
		seco.y += 1.0
	var w := func(u: Vector2) -> Vector3:
		var p := Cidade.warp(u)
		return Vector3(p.x, Jogo.mundo.altura_malha(u) + 0.3, p.y)
	j.global_position = w.call(seco - Vector2(0, 8))
	await seg(0.6)
	await _anda_ate(w.call(seco), 0.5, 6.0)
	confere(j.agua == 0.0, "seca na areia")
	confere(Jogo.efeitos._pg_i > 6, "deixou %d pegadas na areia" % Jogo.efeitos._pg_i)
	Jogo.camera.yaw += PI
	Jogo.camera.pitch = -0.5
	await seg(0.4)
	await foto("pegadas")
	Jogo.camera.pitch = -0.12
	await _anda_ate(w.call(mar), 0.8, 14.0)
	await seg(0.5)
	confere(j.agua > 0.9, "molhou no mar: %.2f ate %.1f m" % [j.agua, j.agua_h])
	await _anda_ate(w.call(seco - Vector2(0, 3)), 0.6, 14.0)
	Jogo.camera.yaw += PI * 0.8
	await seg(0.4)
	confere(j.agua > 0.5 and j._gotas != null, "saiu pingando: %.2f" % j.agua)
	await foto("molhada")
	var t0 := j.agua
	await seg(8.0)
	confere(j.agua < t0 - 0.1, "vai secando: %.2f" % j.agua)
