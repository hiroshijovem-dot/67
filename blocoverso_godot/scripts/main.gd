extends Node3D
## Blocoverso (Godot): cena principal. Liga mundo, jogador, camera, luz, ceu com nevoa,
## interface (no mesmo visual do style.css do site), controles e salvamento.

const LOOK := 0.0022
const LOOK_TOQUE := 0.0026   # arrastar na tela gira mais que o mouse por pixel
const HOT_DEFAULT := [1, 2, 3, 4, 5, 7, 9, 11, 6, 14]
const SEA_NAMES := ["Mar tropical", "Mar temperado", "Mar frio"]
## Teste: so uma ilha de areia no mar (para ajustar a agua). false = mundo normal (uma ilha grande).
const ISLAND_TEST := false
## Etiqueta do layout do mundo. Edicoes de saves com outra etiqueta (ex.: do continente) sao guardadas em backup.
const WORLD_TAG := "ilha"
const SAVE_VERSAO := 2          # 2: edicoes em um arquivo por chunk (1: tudo dentro do save principal)
var depuracao: bool = false     # F3: mostra ms por quadro e o tamanho das filas do mundo

var world: World
var player: Player
var camera: Camera3D
var hl: MeshInstance3D
## nuvens em blocos, acima do mundo (criadas em _start_world, liberadas em _leave_world)
var clouds: MeshInstance3D = null
## Steve (terceira pessoa): criado em _start_world e liberado em _leave_world. F5 alterna a visao.
const SteveScript = preload("res://scripts/steve.gd")
const DIST_3P := 4.0            # distancia da camera atras do olho, na terceira pessoa
var steve = null
var terceira: bool = false
var cam_d: float = DIST_3P      # distancia atual da camera atras do olho: encolhe na hora numa parede, volta devagar
var inv: Dictionary = {}
var hot: Array = []
var selected: int = 0
var target: Dictionary = {}
var seed_val: int = 0
var water_time: float = 0.0
var dia_t: float = 0.05        # hora do dia: 0 = nascer do sol, 0.5 = por do sol; anda sozinha (Dia.DIA_SEG)
var sun_ref: DirectionalLight3D = null
var msg_t: float = 0.0
## tempo minimo entre uma quebra/colocacao e a proxima (segurando o botao, repete nesse ritmo)
const ACAO_ATRASO := 0.3
const VIDA_MAX := 10.0          # 10 de vida = 10 coracoes (1 por coracao)
const DANO_JOGADOR := 4.0       # dano de cada golpe do jogador num monstro
var cool: float = 0.0
var mouse_l: bool = false
var mina_t: float = 0.0                          # segundos segurando o botao no mesmo bloco
var mina_key: Vector3i = Vector3i(-99999, 0, 0)  # bloco que esta sendo quebrado agora
var crack_no: MeshInstance3D = null              # rachadura desenhada sobre esse bloco
var crack_mat: StandardMaterial3D = null
var crack_tex: Array = []                        # os 10 estagios da rachadura
var crack_stage: int = -1
const RACHA_ESTAGIOS := 10
var mouse_r: bool = false
var last_space_ms: int = -1000
var save_t: float = 0.0
var info_t: float = 0.0
var bio_name: String = ""
var sea_name: String = ""
var info_label: Label
var msg_label: Label
var hot_slots: Array = []       # dicionario por slot da barra: panel, icon, count, num
var inv_root: Control
var inv_grid: GridContainer
var inv_modo: Label
var inv_hot_slots: Array = []
var inv_hint: Label
var inv_open: bool = false
var mono_reg: SystemFont
var mono_bold: SystemFont
var env_ref: Environment
var under_rect: ColorRect
var under: bool = false
var was_in_water: bool = false
var sea_sound: SeaSound
var sons: Sons                   # efeitos sonoros (quebrar, colocar, comer, apanhar, passos)
var passo_t: float = 0.0         # segundos ate o proximo passo
var fish: Fishes
var bichos: Bichos = null
var monstros: Monstros = null   # zumbis, esqueletos e aranhas da noite
var pipas: Pipas = null         # pipas no ceu das favelas (so de dia)
var vida: float = VIDA_MAX      # vida do jogador (coracoes)
const FOME_MAX := 10.0          # fome cheia: 10 coxas
var fome: float = FOME_MAX      # fome atual (so cai no modo sobrevivencia)
var sobrevivencia: bool = false # modo do mundo em jogo: sem voar, com fome, inventario que se ganha quebrando
var sem_dano_t: float = 0.0     # segundos desde o ultimo golpe: depois de 5 s a vida volta
var regen_t: float = 0.0
var dor_t: float = 0.0          # tempo do pisca vermelho ao levar dano
var dor_rect: ColorRect
var coracoes: Coracoes
var fomes: Fome = null           # barra de fome (so na sobrevivencia)
var last_splash_ms: int = -10000
var menu: Menu
var party: Party                 # multijogador: a sala e a lista de jogadores (etapa 1)
var remotos: Remotos             # os outros jogadores do mundo da party (so existe com o mundo aberto)
var _posicao_t: float = 0.0      # tempo ate mandar a posicao de novo (10 vezes por segundo)
var _estado_t: float = 0.0       # cliente: tempo ate ver se o proprio estado mudou (2 vezes por segundo)
var _estado_enviado: String = "" # cliente: ultimo estado mandado ao host, em texto, para so mandar quando muda
var _chuva_do_host: float = 0.0  # cliente: chuva que o host manda (0 a 1); quem entra segue o host
var _hora_t: float = 0.0         # tempo ate mandar a hora de novo, se for o host (1 vez por segundo)
var _criat_t: float = 0.0        # host: tempo ate mandar bichos e monstros aos clientes de novo (10 vezes por segundo)
var servidor: bool = false       # servidor dedicado (--servidor): sem jogador humano, nao leva dano
const GOLPE_MAX := 6.0           # maior dano que um golpe de cliente pode trazer (validacao no host)
var hud_layer: CanvasLayer
var toque: Toque
var _toque_avisado: bool = false
var clima: Clima                 # chuva e tempo limpo, em turnos sorteados
var chuva_p: CPUParticles3D      # gotas de chuva, em volta do jogador
var neve_p: CPUParticles3D       # flocos de neve, no bioma de neve
var lua: MeshInstance3D          # a lua, do lado oposto ao sol, so de noite
var lua_fase: int = -1           # fase da lua que esta desenhada (-1 = nenhuma ainda)
var dias: int = 0                # dias que ja passaram neste mundo (a fase da lua segue isso)
const NEVE_INTERVALO := 0.2      # segundos entre duas tentativas de deixar neve no chao
const NEVE_RAIO := 12            # a neve so se acumula nesta distancia (em blocos) do jogador
const NEVE_CAMADAS := 4          # blocos de neve empilhados no maximo numa coluna
var _neve_t: float = 0.0         # tempo ate a proxima tentativa de neve no chao
var cur: Dictionary = {}        # entrada do mundo em jogo (id, nome, seed, arquivo)
var in_world: bool = false
var paused: bool = false
var pano: World                 # cenario girando atras do titulo (so no menu)
var pano_c: Vector3 = Vector3.ZERO
var pano_t: float = 0.0


func _ready() -> void:
	# o que e fixo: ambiente, HUD, efeitos; o mundo e por entrada no menu
	Ajustes.carregar()
	_setup_environment()
	hl = _make_highlight()
	add_child(hl)
	hl.visible = false
	_setup_hud()
	_setup_fx()
	_setup_toque()
	_setup_clima()
	sea_sound = SeaSound.new()
	add_child(sea_sound)
	sons = Sons.new()
	add_child(sons)
	var ml := CanvasLayer.new()
	ml.layer = 10
	add_child(ml)
	menu = Menu.new()
	ml.add_child(menu)
	menu.setup()
	menu.play_requested.connect(_start_world)
	menu.resume_requested.connect(_resume)
	menu.exit_requested.connect(_leave_world)
	menu.quit_requested.connect(_quit_game)
	menu.ajuste_agua.connect(_on_ajuste_agua)
	party = Party.new()
	party.name = "Party"
	add_child(party)
	menu.ligar_party(party)
	party.fonte_mundo = _info_mundo
	party.mundo_chegou.connect(_entra_mundo_remoto)
	party.mundo_fechou.connect(_mundo_fechou_remoto)
	party.bloco_chegou.connect(_bloco_chegou)
	party.bloco_pedido.connect(_bloco_pedido)
	party.posicoes_chegaram.connect(_posicoes_chegaram)
	party.criaturas_chegaram.connect(_criaturas_chegaram)
	party.dano_chegou.connect(_dano_chegou)
	party.recebeu_itens.connect(_recebeu_itens)
	party.golpe_monstro_pedido.connect(_golpe_remoto_monstro)
	party.golpe_bicho_pedido.connect(_golpe_remoto_bicho)
	party.hora_chegou.connect(_hora_chegou)
	party.saiu.connect(_party_saiu)
	_set_hud(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_main()
	_start_panorama()
	if "--servidor" in OS.get_cmdline_args():
		call_deferred("_inicia_servidor")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and in_world:
		_save()


## Cenario atras do titulo: um mundo de demonstracao com a camera girando em volta, como o panorama do Minecraft.
const PANO_SEED := 31337

func _start_panorama() -> void:
	_stop_panorama()
	JsNoise.seed = PANO_SEED
	Gen.island = false
	Gen.reset_caches()
	var s: Array = Gen.find_spawn()
	pano_c = Vector3(float(s[0]) + 0.5, float(s[1]) + 2.0, float(s[2]) + 0.5)
	pano = World.new()
	add_child(pano)
	pano.mat_water.set_shader_parameter("sky_color", Dia.ceu(dia_t))
	pano_t = 0.0
	_aplicar_agua()


## Leva a qualidade da agua (Ajustes.agua) para os materiais do mundo e do cenario do titulo.
func _aplicar_agua() -> void:
	var p: Dictionary = Ajustes.agua_params()
	var mats: Array = []
	if world != null:
		mats.append(world.mat_water)
	if pano != null:
		mats.append(pano.mat_water)
	for m in mats:
		m.set_shader_parameter("lod_near", p["lod_near"])
		m.set_shader_parameter("lod_chop", p["lod_chop"])
		m.set_shader_parameter("bubbles", p["bubbles"])


func _on_ajuste_agua(nivel: int) -> void:
	Ajustes.agua = nivel
	Ajustes.salvar()
	_aplicar_agua()


func _stop_panorama() -> void:
	if pano != null:
		remove_child(pano)
		pano.free()
		pano = null


func _panorama_frame(dt: float) -> void:
	if pano == null:
		return
	pano_t += dt
	water_time += dt
	pano.mat_water.set_shader_parameter("time", water_time)
	pano.mat_leaves.set_shader_parameter("time", water_time)
	pano.update(pano_c.x, pano_c.z, 3, 4, 4)
	var a: float = pano_t * 0.05
	camera.position = pano_c + Vector3(cos(a) * 24.0, 10.0, sin(a) * 24.0)
	camera.look_at(pano_c + Vector3(0.0, -1.0, 0.0), Vector3.UP)


## O que o host manda a quem entra na party: o mundo como esta agora.
func _info_mundo() -> Dictionary:
	return {"nome": String(cur.get("nome", "Mundo")), "seed": seed_val, "sobrevivencia": sobrevivencia, "dia_t": dia_t, "dias": dias, "edits": world.edits}


## Entrou na party com o mundo aberto pelo host: abre o mundo dele (nada e gravado aqui).
func _entra_mundo_remoto(info: Dictionary) -> void:
	if in_world:
		return
	var entry: Dictionary = {"id": "", "nome": info["nome"], "seed": info["seed"], "sobrevivencia": info["sobrevivencia"], "remoto": true}
	_start_world(entry, info)
	_say("Você entrou no mundo da party. O mundo fica no PC do host; seu inventário e sua vida também são guardados lá.", 4.0)


## O host fechou o mundo: quem estava nele volta ao titulo.
func _mundo_fechou_remoto() -> void:
	if in_world and cur.get("remoto", false):
		_leave_world()


## Posicoes dos outros jogadores (o host manda a lista toda).
func _posicoes_chegaram(dados: Dictionary) -> void:
	if remotos != null and in_world:
		remotos.atualizar(dados, party.jogadores, multiplayer.get_unique_id())


## Hora do dia que veio do host: quem e cliente segue o host.
func _hora_chegou(dia: float, dias_v: int, chuva: float) -> void:
	if in_world and cur.get("remoto", false):
		dia_t = fposmod(dia, 1.0)
		dias = dias_v
		_chuva_do_host = clampf(chuva, 0.0, 1.0)


## Bloco mudado por outro jogador (o host mandou): aplica sem avisar de volta.
func _bloco_chegou(x: int, y: int, z: int, id: int) -> void:
	if world != null and in_world:
		world.aplica_remoto(x, y, z, id)


## Um cliente pediu um bloco: o host aplica (e a mudanca vai para todos pela party).
func _bloco_pedido(x: int, y: int, z: int, id: int) -> void:
	if world != null and in_world:
		world.set_block(x, y, z, id)


## A party acabou (o host fechou ou a conexao caiu): quem estava num mundo remoto volta ao titulo.
func _party_saiu() -> void:
	if in_world and cur.get("remoto", false):
		_leave_world()


## Manda a posicao (10 vezes por segundo) e, se for o host, a hora (1 vez por segundo) para a party.
func _envia_mundo(dt: float) -> void:
	if not in_world or player == null or party.codigo == "":
		return
	_posicao_t += dt
	if _posicao_t >= 0.1:
		_posicao_t = 0.0
		party.envia_posicao(Vector3(player.x, player.y, player.z), player.yaw)
	if party.e_host:
		_hora_t += dt
		if _hora_t >= 1.0:
			_hora_t = 0.0
			party.envia_hora(dia_t, dias, clima.forca)
	else:
		_estado_t += dt
		if _estado_t >= 0.5:
			_estado_t = 0.0
			_manda_estado_se_mudou()


## Estado do jogador deste PC no formato do save: inventario, barra, vida e fome.
func _estado_jogador() -> Dictionary:
	var iv: Dictionary = {}
	for k in inv:
		iv[str(k)] = inv[k]
	return {"inv": iv, "hot": hot, "vida": snappedf(vida, 0.01), "fome": snappedf(fome, 0.01)}


## Cliente: manda o estado ao host so quando ele mudou desde o ultimo envio.
func _manda_estado_se_mudou() -> void:
	var d: Dictionary = _estado_jogador()
	var assinatura: String = JSON.stringify(d)
	if assinatura != _estado_enviado:
		_estado_enviado = assinatura
		party.envia_estado(d)


## Cliente: a chuva vem do host; aqui so suaviza a transicao, do mesmo jeito que o clima faz no host.
func _clima_do_host(dt: float) -> void:
	clima.chovendo = _chuva_do_host > 0.5
	clima.forca = move_toward(clima.forca, _chuva_do_host, dt / Clima.TRANSICAO)


## Servidor dedicado (sem tela, numa VM): abre a party no IP publico dado e carrega o mundo do servidor.
## Sem jogador humano: o host fica parado no spawn e nao leva dano. Uso:
## ./Blocoverso.x86_64 --headless --servidor --ip=1.2.3.4 [--porta=7777] [--mundo=Servidor]
## O codigo da party sai no terminal e no arquivo codigo_party.txt, dentro da pasta de mundos.
func _inicia_servidor() -> void:
	var ip: String = _arg_cmd("--ip=", "")
	var porta: int = int(_arg_cmd("--porta=", str(Party.PORTA)))
	var nome: String = _arg_cmd("--mundo=", "Servidor")
	if ip == "":
		push_error("Servidor: faltou --ip=<IP publico da VM>")
		get_tree().quit(1)
		return
	var entrada: Dictionary = {}
	for e in Saves.list():
		if str(e.get("nome", "")) == nome:
			entrada = e
			break
	if entrada.is_empty():
		entrada = Saves.create(nome, randi() % 100000, false)
	if not party.criar(ip, porta):
		push_error("Servidor: não consegui abrir a party em %s:%d" % [ip, porta])
		get_tree().quit(1)
		return
	servidor = true
	Engine.max_fps = 30
	_start_world(entrada)
	print("SERVIDOR pronto. Codigo da party: %s" % party.codigo)
	var f: FileAccess = FileAccess.open(Saves.pasta() + "/codigo_party.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(party.codigo + "\n")
		f.close()


## Valor de um argumento --chave=valor da linha de comando, ou o padrao.
func _arg_cmd(prefixo: String, padrao: String) -> String:
	for a in OS.get_cmdline_args():
		if a.begins_with(prefixo):
			return a.trim_prefix(prefixo)
	return padrao


## Entra num mundo: carrega o save (ou comeca um novo), gera em volta do jogador e tira o menu.
## Com remoto (dados do host), o mundo vem da party: nada e lido nem gravado neste PC.
func _start_world(entry: Dictionary, remoto: Dictionary = {}) -> void:
	_stop_panorama()
	cur = entry
	# remoto: o estado deste jogador vem do host (o que ele guardou); nada e lido do disco
	var sd: Dictionary = remoto.get("estado", {}) if not remoto.is_empty() else Saves.data(entry)
	dia_t = fposmod(float(sd.get("tempo", 0.05)), 1.0)
	dias = int(sd.get("dias", 0))
	sobrevivencia = bool(entry.get("sobrevivencia", false))
	if not remoto.is_empty():
		dia_t = fposmod(float(remoto["dia_t"]), 1.0)
		dias = int(remoto["dias"])
		sobrevivencia = bool(remoto["sobrevivencia"])
	clima.reiniciar()
	_chuva_do_host = 0.0
	_estado_enviado = ""
	seed_val = int(entry["seed"])
	JsNoise.seed = seed_val
	Gen.island = ISLAND_TEST
	Gen.reset_caches()
	_load_inventory(sd)
	# o host guarda o estado de cada cliente (pelo uuid) dentro do proprio save
	if remoto.is_empty():
		var j: Variant = sd.get("jogadores", {})
		party.estados = j.duplicate(true) if j is Dictionary else {}
	fome = clampf(float(sd.get("fome", FOME_MAX)), 0.0, FOME_MAX)
	world = World.new()
	world.cliente = not remoto.is_empty()
	add_child(world)
	var edicoes: Dictionary = {}
	if world.cliente:
		edicoes = remoto["edits"].duplicate(true)
	else:
		# edicoes: save antigo (versao 1) tem tudo dentro do arquivo principal; o novo tem um arquivo por chunk
		edicoes = _load_edits(sd)
		var fichas: Dictionary = Saves.load_chunks(entry)
		for ck in fichas:
			edicoes[ck] = fichas[ck]
		# outro layout de mundo: as edicoes cairiam no lugar errado. Guarda um backup e zera
		if sd.get("world", "") != WORLD_TAG and not edicoes.is_empty():
			var bak: Dictionary = sd.duplicate()
			bak["edits"] = _edits_json(edicoes)
			_backup_save(bak, str(entry["id"]))
			edicoes = {}
			Saves.limpa_chunks(entry)
	world.edits = edicoes
	# save antigo: as edicoes ainda nao viraram arquivo; a proxima gravacao escreve todas
	if not world.cliente and int(sd.get("versao", 1)) < SAVE_VERSAO:
		for ck in edicoes:
			world.edits_sujas[ck] = true
	clouds = _make_clouds()
	add_child(clouds)
	_aplica_dia()
	_aplicar_agua()
	player = Player.new(world)
	_spawn_player(3.0)
	# gera os chunks e as malhas em volta do jogador antes do primeiro quadro (senao ele cai no vazio)
	# sem threads (navegador): entrar no mundo gera e malha so o vizinho; o resto entra um chunk por quadro
	var sem_threads: bool = not world._threads
	world.load_now(player.x, player.z, 1 if sem_threads else 3)
	world.build_now(player.x, player.z, 1 if sem_threads else 2)
	fish = Fishes.new(world)
	add_child(fish)
	bichos = Bichos.new(world)
	bichos.cliente = not remoto.is_empty()   # no mundo de outro, bichos e monstros vem do host
	add_child(bichos)
	monstros = Monstros.new(world)
	monstros.cliente = not remoto.is_empty()
	add_child(monstros)
	pipas = Pipas.new()
	add_child(pipas)
	# quem entra num mundo remoto volta com a vida que tinha (no minimo 1 coracao)
	vida = clampf(float(sd.get("vida", VIDA_MAX)), 1.0, VIDA_MAX) if not remoto.is_empty() else VIDA_MAX
	sem_dano_t = 0.0
	regen_t = 0.0
	dor_t = 0.0
	steve = SteveScript.new()
	add_child(steve)
	steve.visible = terceira
	_refresh_hotbar()
	_layout_vida_fome()
	in_world = true
	paused = false
	_set_hud(true)
	menu.hide_menu()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	remotos = Remotos.new()
	add_child(remotos)
	world.bloco_mudou.connect(party.avisa_bloco)
	_save()
	if party.e_host:
		party.abrir_mundo()


## Salva e volta ao menu inicial, liberando o mundo da memoria.
func _leave_world() -> void:
	_save()
	if in_world and party.e_host:
		party.fechar_mundo()
	if world != null:
		remove_child(world)
		world.free()
		world = null
	if clouds != null:
		clouds.queue_free()
		clouds = null
	if fish != null:
		fish.queue_free()
		fish = null
	if bichos != null:
		bichos.queue_free()
		bichos = null
	if monstros != null:
		monstros.queue_free()
		monstros = null
	if pipas != null:
		pipas.queue_free()
		pipas = null
	if steve != null:
		steve.queue_free()
		steve = null
	if remotos != null:
		remotos.queue_free()
		remotos = null
	player = null
	if inv_open:
		_close_inv(false)
	var era_remoto: bool = bool(cur.get("remoto", false))
	in_world = false
	# quem estava no mundo do host sai da party junto com o mundo
	if era_remoto and party.codigo != "":
		party.envia_estado(_estado_jogador())
		party.sair(true)
	paused = false
	hl.visible = false
	_solta_mina()
	under = false
	under_rect.visible = false
	_para_clima()
	was_in_water = false
	sea_sound.set_under(false)
	env_ref.fog_depth_begin = 40.0
	env_ref.fog_depth_end = 90.0
	_aplica_dia()
	_set_hud(false)
	menu.show_main()
	_start_panorama()


func _pause() -> void:
	paused = true
	mouse_l = false
	mouse_r = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_pause()


func _resume() -> void:
	paused = false
	menu.hide_menu()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _quit_game() -> void:
	_save()
	get_tree().quit()


func _set_hud(on: bool) -> void:
	hud_layer.visible = on


# ---------------------------------------------------------------- ambiente
## Altura das nuvens: acima do topo do relevo (CH = 64), para o jogador ver o ceu por baixo delas.
const CLOUD_Y := 72.0


## Nuvens em blocos: um plano grande com o shader de shaders/clouds.gdshader. Segue o jogador.
func _make_clouds() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(420.0, 420.0)
	m.mesh = plano
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/clouds.gdshader")
	m.material_override = mat
	m.position = Vector3(0.0, CLOUD_Y, 0.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _setup_environment() -> void:
	var env := Environment.new()
	env_ref = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.53, 0.77, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.78)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.53, 0.77, 1.0)
	env.fog_depth_begin = 40.0
	env.fog_depth_end = 90.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.light_energy = 0.95
	sun.shadow_enabled = false
	add_child(sun)
	sun_ref = sun
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 400.0
	add_child(camera)
	camera.current = true


## Aplica a hora do dia ao sol, a luz do ambiente, ao ceu (ou a cor da agua, se o olho esta nela), a agua da superficie e as nuvens.
func _aplica_dia() -> void:
	var chuva_k: float = clima.forca if clima != null else 0.0
	if sun_ref != null:
		sun_ref.rotation_degrees = Dia.rot_sol(dia_t)
		sun_ref.light_energy = Dia.energia_sol(dia_t) * (1.0 - 0.45 * chuva_k)
	var ceu: Color = Dia.ceu(dia_t)
	if env_ref != null:
		env_ref.ambient_light_color = Dia.cor_ambiente(dia_t)
		env_ref.ambient_light_energy = Dia.energia_ambiente(dia_t) * (1.0 - 0.2 * chuva_k)
		var fundo: Color = Dia.cor_agua(dia_t) if under else ceu
		env_ref.background_color = fundo
		env_ref.fog_light_color = fundo
	if world != null:
		world.mat_water.set_shader_parameter("sky_color", ceu)
	if pano != null:
		pano.mat_water.set_shader_parameter("sky_color", ceu)
	if clouds != null:
		var nuv := clouds.material_override as ShaderMaterial
		nuv.set_shader_parameter("cloud_color", Dia.nuvem(dia_t))
		nuv.set_shader_parameter("shade_color", Dia.nuvem_sombra(dia_t))


func _make_highlight() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.02, 1.02, 1.02)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.18)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.visible = false
	return m


func _spawn_player(dy: float) -> void:
	var s: Array = Gen.find_spawn()
	player.x = s[0] + 0.5
	player.z = s[2] + 0.5
	player.y = s[1] + dy
	player.yaw = s[3]
	player.pitch = -0.12
	player.vx = 0.0
	player.vy = 0.0
	player.vz = 0.0
	player.fly = false


func _respawn() -> void:
	_spawn_player(3.0)
	# o ponto novo pode estar longe: carrega ja o que esta em volta, senao o jogador cai no vazio
	world.load_now(player.x, player.z, 1)


# ---------------------------------------------------------------- interface (estilo style.css)
func _fonts() -> void:
	if mono_reg != null:
		return
	# "Courier New", monospace, como no site
	mono_reg = SystemFont.new()
	mono_reg.font_names = PackedStringArray(["Courier New", "Liberation Mono", "DejaVu Sans Mono", "monospace"])
	mono_bold = SystemFont.new()
	mono_bold.font_names = mono_reg.font_names
	mono_bold.font_weight = 700


func _label(size: int, bold: bool, shadow: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", mono_bold if bold else mono_reg)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0))
	l.add_theme_constant_override("shadow_offset_x", shadow)
	l.add_theme_constant_override("shadow_offset_y", shadow)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _slot_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.set_corner_radius_all(3)
	return st


## Um slot de 52x52 (box-sizing border-box, como no CSS): icone 40x40 centralizado,
## contagem no canto inferior direito e, na barra, o numero no canto superior esquerdo.
func _make_slot(bw: int, with_num: bool) -> Dictionary:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(52, 52)
	p.size = Vector2(52, 52)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var icon := TextureRect.new()
	icon.position = Vector2(6, 6)
	icon.size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(icon)
	var count := _label(11, true, 1)
	count.set_anchors_preset(Control.PRESET_FULL_RECT)
	var inset_r: int = 5 if bw == 3 else 4
	var inset_b: int = 4 if bw == 3 else 3
	count.offset_right = -inset_r
	count.offset_bottom = -inset_b
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	p.add_child(count)
	var num: Label = null
	if with_num:
		num = _label(11, true, 1)
		num.position = Vector2(6, 4)
		p.add_child(num)
	return {"panel": p, "icon": icon, "count": count, "num": num}


func _setup_hud() -> void:
	_fonts()
	var cl := CanvasLayer.new()
	add_child(cl)
	hud_layer = cl
	# coordenadas no canto superior esquerdo (#hud)
	info_label = _label(13, false, 1)
	info_label.position = Vector2(10, 8)
	cl.add_child(info_label)
	# mira: duas barras brancas com contorno escuro por tras (aparece em qualquer fundo).
	# Antes usava mistura "difference", que copiava a tela inteira a cada quadro: pesado no celular e na web.
	var cross := Control.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -11
	cross.offset_top = -11
	cross.offset_right = 11
	cross.offset_bottom = 11
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(cross)
	var contorno := Color(0, 0, 0, 0.55)
	# [posicao e tamanho, cor]: primeiro o contorno (fica atras), depois as barras brancas
	var marcas := [
		[Rect2(9, 1, 4, 20), contorno],
		[Rect2(1, 9, 20, 4), contorno],
		[Rect2(10, 2, 2, 18), Color(1, 1, 1)],
		[Rect2(2, 10, 18, 2), Color(1, 1, 1)],
	]
	for m in marcas:
		var barra := ColorRect.new()
		barra.position = m[0].position
		barra.size = m[0].size
		barra.color = m[1]
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.add_child(barra)
	# nome do bloco / avisos (#blockname): centralizado, 84 px acima da base
	msg_label = _label(16, true, 2)
	msg_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	msg_label.offset_top = -140
	msg_label.offset_bottom = -114
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cl.add_child(msg_label)
	# barra de itens (#hotbar): painel escuro, borda #222, 10 slots de 52 px com 4 px de espaco
	var hb := PanelContainer.new()
	hb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hb.offset_bottom = -14
	var hb_style := _slot_style(Color(0, 0, 0, 0.45), Color(0.133, 0.133, 0.133), 3)
	hb_style.set_corner_radius_all(4)
	hb_style.set_content_margin_all(4)
	hb.add_theme_stylebox_override("panel", hb_style)
	cl.add_child(hb)
	# coracoes da vida, logo acima da barra de itens
	coracoes = Coracoes.new()
	coracoes.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	coracoes.grow_horizontal = Control.GROW_DIRECTION_BOTH
	coracoes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	coracoes.offset_left = -99.0
	coracoes.offset_right = 99.0
	coracoes.offset_bottom = -88.0
	coracoes.offset_top = -104.0
	cl.add_child(coracoes)
	# fome, do lado direito da barra (so aparece na sobrevivencia)
	fomes = Fome.new()
	fomes.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	fomes.grow_horizontal = Control.GROW_DIRECTION_BOTH
	fomes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fomes.offset_left = 82.0
	fomes.offset_right = 282.0
	fomes.offset_bottom = -88.0
	fomes.offset_top = -104.0
	fomes.visible = false
	cl.add_child(fomes)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	hb.add_child(row)
	hot_slots = []
	for i in range(10):
		var sl: Dictionary = _make_slot(3, true)
		row.add_child(sl["panel"])
		(sl["num"] as Label).text = str(i + 1)
		hot_slots.append(sl)
	_setup_inventory(cl)


## Inventario (tecla E): fundo escuro, caixa #1c2236; layout da referencia: armadura, crafting, grade de 10 colunas e barra.
func _setup_inventory(cl: CanvasLayer) -> void:
	inv_root = Control.new()
	inv_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	inv_root.mouse_filter = Control.MOUSE_FILTER_STOP
	inv_root.visible = false
	cl.add_child(inv_root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(8.0 / 255.0, 12.0 / 255.0, 28.0 / 255.0, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	inv_root.add_child(shade)
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box_style := _slot_style(Color(0x1c / 255.0, 0x22 / 255.0, 0x36 / 255.0), Color(0x3a / 255.0, 0x42 / 255.0, 0x62 / 255.0), 3)
	box_style.set_corner_radius_all(6)
	box_style.content_margin_left = 18
	box_style.content_margin_right = 18
	box_style.content_margin_top = 16
	box_style.content_margin_bottom = 16
	box.add_theme_stylebox_override("panel", box_style)
	inv_root.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	var title := _label(16, true, 0)
	title.text = "Inventário"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	# topo como na referencia: armadura a esquerda, painel do meio (modo e dica), crafting a direita
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 14)
	v.add_child(topo)
	var armadura := VBoxContainer.new()
	armadura.add_theme_constant_override("separation", 4)
	topo.add_child(armadura)
	for tip in ["Capacete: armadura em breve", "Peitoral: armadura em breve", "Calças: armadura em breve", "Botas: armadura em breve"]:
		armadura.add_child(_slot_vazio(tip))
	var meio := PanelContainer.new()
	meio.custom_minimum_size = Vector2(230, 0)
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var meio_style := _slot_style(Color(0, 0, 0, 0.45), Color(0.133, 0.133, 0.133), 3)
	meio_style.set_content_margin_all(10)
	meio.add_theme_stylebox_override("panel", meio_style)
	topo.add_child(meio)
	var meio_v := VBoxContainer.new()
	meio_v.add_theme_constant_override("separation", 8)
	meio.add_child(meio_v)
	inv_modo = _label(14, true, 0)
	inv_modo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meio_v.add_child(inv_modo)
	inv_hint = _label(12, false, 0)
	inv_hint.modulate = Color(1, 1, 1, 0.85)
	inv_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_hint.custom_minimum_size = Vector2(210, 0)
	inv_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meio_v.add_child(inv_hint)
	# crafting: grade 2x2, seta e resultado (ainda nao existe no jogo, por isso fica apagado)
	var cr := VBoxContainer.new()
	cr.add_theme_constant_override("separation", 4)
	cr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topo.add_child(cr)
	var rot := _label(12, true, 0)
	rot.text = "Crafting"
	cr.add_child(rot)
	var linha_cr := HBoxContainer.new()
	linha_cr.add_theme_constant_override("separation", 8)
	cr.add_child(linha_cr)
	var grade_cr := GridContainer.new()
	grade_cr.columns = 2
	grade_cr.add_theme_constant_override("h_separation", 4)
	grade_cr.add_theme_constant_override("v_separation", 4)
	linha_cr.add_child(grade_cr)
	for k in range(4):
		grade_cr.add_child(_slot_vazio("Crafting em breve"))
	var seta := _label(24, true, 0)
	seta.text = ">"
	seta.modulate = Color(1, 1, 1, 0.5)
	seta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha_cr.add_child(seta)
	linha_cr.add_child(_slot_vazio("Resultado em breve"))
	# guarda: os itens que voce tem, 10 colunas; rola quando passa de 3 linhas
	var guarda := ScrollContainer.new()
	guarda.custom_minimum_size = Vector2(0, 3 * 52 + 2 * 4)
	guarda.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(guarda)
	inv_grid = GridContainer.new()
	inv_grid.columns = 10
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guarda.add_child(inv_grid)
	# barra de itens do jogo: clicar num slot seleciona ele
	var barra_inv := HBoxContainer.new()
	barra_inv.add_theme_constant_override("separation", 4)
	barra_inv.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(barra_inv)
	inv_hot_slots = []
	for i in range(10):
		var sl: Dictionary = _make_slot(3, true)
		var p: Panel = sl["panel"]
		(sl["num"] as Label).text = str(i + 1)
		p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_select(i)
				_refresh_inv_grid())
		barra_inv.add_child(p)
		inv_hot_slots.append(sl)
	var close := Button.new()
	close.text = "Fechar (E)"
	close.add_theme_font_override("font", mono_bold)
	close.add_theme_font_size_override("font_size", 15)
	close.add_theme_color_override("font_color", Color(1, 1, 1))
	close.add_theme_stylebox_override("normal", _btn_style(Color(0x4a / 255.0, 0x53 / 255.0, 0x70 / 255.0)))
	close.add_theme_stylebox_override("hover", _btn_style(Color(0x65 / 255.0, 0x73 / 255.0, 0xa0 / 255.0)))
	close.add_theme_stylebox_override("pressed", _btn_style(Color(0x4a / 255.0, 0x53 / 255.0, 0x70 / 255.0)))
	close.pressed.connect(func() -> void: _close_inv(true))
	v.add_child(close)


## Slot apagado: marca espaco que a referencia mostra mas o jogo ainda nao tem (armadura, crafting).
## PASS deixa a roda do mouse passar para a rolagem da guarda.
func _slot_vazio(tip: String) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(52, 52)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.tooltip_text = tip
	p.add_theme_stylebox_override("panel", _slot_style(Color(1, 1, 1, 0.05), Color(0.25, 0.25, 0.25), 2))
	return p


func _btn_style(bg: Color) -> StyleBoxFlat:
	var st := _slot_style(bg, Color(0, 0, 0), 3)
	st.border_width_bottom = 5
	st.set_content_margin_all(9)
	st.content_margin_left = 16
	st.content_margin_right = 16
	return st


## Sobrevivencia: coracoes a esquerda e fome a direita da barra; criativo: so os coracoes, no centro.
func _layout_vida_fome() -> void:
	coracoes.offset_left = -282.0 if sobrevivencia else -99.0
	coracoes.offset_right = -82.0 if sobrevivencia else 99.0
	fomes.visible = sobrevivencia


func _refresh_hotbar() -> void:
	# sobrevivencia: quando o item acaba, o slot fica livre e some; o proximo item novo entra nele
	if sobrevivencia:
		for i in range(10):
			if hot[i] != Blk.AIR and int(inv.get(hot[i], 0)) < 1:
				hot[i] = Blk.AIR
	_pinta_barra(hot_slots)


## Pinta uma barra de 10 slots (a do jogo e a do inventario): o selecionado ganha borda branca.
func _pinta_barra(slots: Array) -> void:
	for i in range(10):
		var id: int = hot[i]
		var n: int = int(inv.get(id, 0))
		var sl: Dictionary = slots[i]
		var sel: bool = i == selected
		var p: Panel = sl["panel"]
		if sel:
			p.add_theme_stylebox_override("panel", _slot_style(Color(1, 1, 1, 0.3), Color(1, 1, 1), 3))
		else:
			p.add_theme_stylebox_override("panel", _slot_style(Color(1, 1, 1, 0.12), Color(0.333, 0.333, 0.333), 3))
		# item que acabou (no criativo o slot guarda o item): some, sem icone e sem numero
		var tem: bool = id != Blk.AIR and n > 0
		var icon: TextureRect = sl["icon"]
		icon.texture = Atlas.icon(id) if tem else null
		icon.modulate = Color(1, 1, 1, 1.0)
		(sl["count"] as Label).text = str(n) if tem else ""


func _say(text: String, secs: float) -> void:
	msg_label.text = text
	msg_t = secs


func _update_hud(dt: float) -> void:
	info_t -= dt
	if info_t <= 0.0:
		info_t = 0.5
		bio_name = Gen.BIO_NAME[Gen.biome_at(player.x, player.z)]
		var cdist: float = Gen.coast_dist(player.x, player.z)
		sea_name = ""
		if cdist < 40.0 and cdist > -40.0:
			sea_name = SEA_NAMES[Gen.sea_bio_at(player.x, player.z)]
		var mode: String = ""
		if player.fly:
			mode = " · Voando"
		elif player.in_water:
			mode = " · Nadando"
		var local: String = bio_name + ((" · " + sea_name) if sea_name != "" else "")
		local += " · %s %s" % [Dia.hora(dia_t), Dia.periodo(dia_t)]
		if clima != null and clima.forca > 0.5:
			local += " · " + ("Nevando" if Gen.biome_at(player.x, player.z) == Gen.BIO_SNOW else "Chovendo")
		if Dia.periodo(dia_t) == "Noite":
			local += " · " + Lua.nome(dias)
		info_label.text = "X %d  Y %d  Z %d\n%s\n%d FPS%s" % [floori(player.x), floori(player.y), floori(player.z), local, Engine.get_frames_per_second(), mode]
		if depuracao:
			info_label.text += "\n%.1f ms/quadro · chunks %d · fila terreno %d · fila malha %d · blocos alterados %d" % [dt * 1000.0, world.chunks.size(), world._gqueue.size(), world._mqueue.size(), world.edits_sujas.size()]
		_refresh_hotbar()
	if msg_t > 0.0:
		msg_t -= dt
		if msg_t <= 0.0:
			msg_label.text = ""


# ---------------------------------------------------------------- inventario (E)
func _refresh_inv_grid() -> void:
	for c in inv_grid.get_children():
		inv_grid.remove_child(c)
		c.queue_free()
	inv_modo.text = "Modo: " + ("Sobrevivência" if sobrevivencia else "Criativo")
	inv_hint.text = "Clique num item para colocá-lo no slot %d. Quebrar blocos enche o inventário; colocar gasta." % [selected + 1]
	var ids: Array = []
	# sobrevivencia: so os itens que voce tem; criativo: a barra padrao sempre aparece
	if not sobrevivencia:
		for id in HOT_DEFAULT:
			ids.append(id)
	for k in inv:
		if int(inv[k]) > 0 and not ids.has(int(k)):
			ids.append(int(k))
	for id in ids:
		var n: int = int(inv.get(id, 0))
		var s: Dictionary = _make_slot(2, false)
		var p: Panel = s["panel"]
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		var base_bg := Color(1, 1, 1, 0.1)
		var base_border := Color(0.333, 0.333, 0.333)
		p.add_theme_stylebox_override("panel", _slot_style(base_bg, base_border, 2))
		p.tooltip_text = Blk.name_of(id) + (" · %d" % n if n > 0 else " · esgotado")
		var icon: TextureRect = s["icon"]
		icon.texture = Atlas.icon(id)
		icon.modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.3)
		(s["count"] as Label).text = str(n)
		p.mouse_entered.connect(func() -> void: p.add_theme_stylebox_override("panel", _slot_style(Color(1, 1, 1, 0.22), Color(1, 1, 1), 2)))
		p.mouse_exited.connect(func() -> void: p.add_theme_stylebox_override("panel", _slot_style(base_bg, base_border, 2)))
		p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_coloca_na_barra(id)
				_refresh_inv_grid())
		inv_grid.add_child(p)
	# completa com casas vazias ate 3 linhas (ou mais, se tiver muitos itens), como na referencia
	var total: int = maxi(30, ceili(float(ids.size()) / 10.0) * 10)
	for k in range(total - ids.size()):
		inv_grid.add_child(_slot_vazio(""))
	_pinta_barra(inv_hot_slots)


func _open_inv() -> void:
	inv_open = true
	mouse_l = false
	mouse_r = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_inv_grid()
	inv_root.visible = true


func _close_inv(relock: bool) -> void:
	if not inv_open:
		return
	inv_open = false
	inv_root.visible = false
	if relock:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_hotbar()


# ---------------------------------------------------------------- agua: entrada e debaixo d'agua
func _setup_fx() -> void:
	# camada abaixo da interface: so escurece/azula a tela quando a camera esta debaixo d'agua
	var cl := CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	under_rect = ColorRect.new()
	under_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	under_rect.color = Color(0.03, 0.28, 0.46, 0.36)
	under_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under_rect.visible = false
	cl.add_child(under_rect)
	# pisca vermelho quando um monstro acerta o jogador
	dor_rect = ColorRect.new()
	dor_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dor_rect.color = Color(0.85, 0.0, 0.0, 0.0)
	dor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(dor_rect)
	_setup_rachadura()


func _water_fx(prev_vy: float) -> void:
	# entrou na agua caindo: respingo na superficie, com forca pela velocidade da queda
	var wet: bool = player.in_water
	var now_ms: int = Time.get_ticks_msec()
	if wet and not was_in_water and now_ms - last_splash_ms > 700:
		last_splash_ms = now_ms
		var forca: float = clampf(maxf(-prev_vy / 10.0, 0.3), 0.3, 1.0)
		_splash(player.x, float(Gen.SEA) + 1.0, player.z, forca)
		sea_sound.play_splash(forca)
	was_in_water = wet
	# olho dentro do bloco de agua: tela azulada e nevoa mais perto
	var eye_block: int = world.get_block(floori(player.x), floori(player.y + Player.EYE), floori(player.z))
	var under_now: bool = eye_block == Blk.WATER
	if under_now != under:
		under = under_now
		under_rect.visible = under
		sea_sound.set_under(under)
		env_ref.fog_depth_begin = 4.0 if under else 40.0
		env_ref.fog_depth_end = 22.0 if under else 90.0


func _splash(x: float, y: float, z: float, s: float) -> void:
	# gotas brancas que sobem e caem, uma rajada so
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.97, 1.0)
	bm.material = mat
	var p := CPUParticles3D.new()
	p.mesh = bm
	p.amount = 40
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 1.0
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 1.5 + 2.5 * s
	p.initial_velocity_max = 3.0 + 4.0 * s
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.position = Vector3(x, y, z)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- quadro
## Posicao da camera na terceira pessoa: atras do olho, sem atravessar bloco solido.
func _camera_terceira(olho: Vector3, dir: Vector3) -> Vector3:
	var ideal: Vector3 = olho - dir * DIST_3P
	var passos: int = 24
	var ultimo: Vector3 = olho
	for i in range(1, passos + 1):
		var p: Vector3 = olho.lerp(ideal, float(i) / passos)
		if world.bloqueia_camera(floori(p.x), floori(p.y), floori(p.z)):
			return ultimo
		ultimo = p
	return ideal


func _process(delta: float) -> void:
	_entrada_toque()
	if not in_world:
		_panorama_frame(minf(0.1, delta))
		return
	if paused:
		return
	var dt: float = minf(0.1, delta)
	# com toque nao ha mouse capturado: os botoes na tela contam como mouse preso
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (toque.mostra and not inv_open)
	var prev_vy: float = player.vy
	player.clock = water_time
	if captured:
		var steps: int = maxi(1, ceili(dt * 60.0))
		for i in range(steps):
			var ev: int = player.physics(dt / steps)
			if ev == Player.EV_BURN:
				_respawn()
				_say("Você caiu na lava! Voltou para a superfície.", 2.6)
			elif ev == Player.EV_FALL:
				_respawn()
			elif ev == Player.EV_QUEDA and sobrevivencia:
				_sofre(player.dano_queda)
				_say("Você caiu de um lugar alto!", 1.6)
	_water_fx(prev_vy)
	fish.update(dt, player.x, player.y, player.z)
	# bichos e monstros: no host, simulam e atacam o jogador mais perto; no cliente, so mostram o host
	var alvos: Array = _alvos_criaturas()
	if bichos != null:
		bichos.update(dt, alvos)
	if monstros != null:
		_aplica_danos(monstros.update(dt, alvos, Dia.luz(dia_t)))
	_envia_criaturas(dt)
	if pipas != null:
		pipas.update(player.x, player.z, dt, Dia.luz(dia_t))
	_vida_quadro(dt)
	_fome_quadro(dt)
	_passos(dt)
	world.update(player.x, player.z, Ajustes.rd(), 2, 2)
	var olho := Vector3(player.x, player.y + Player.EYE, player.z)
	camera.rotation = Vector3(player.pitch, player.yaw, player.roll)
	var dir: Vector3 = -camera.global_transform.basis.z
	# na terceira pessoa a camera fica atras do olho; a mira continua saindo do olho
	var cam_pos: Vector3 = olho
	if terceira:
		# a distancia so cresce devagar: parede aparece e a camera encolhe na hora, sem salto ao sair dela
		var alvo_d: float = olho.distance_to(_camera_terceira(olho, dir))
		cam_d = alvo_d if alvo_d < cam_d else minf(alvo_d, cam_d + dt * 5.0)
		cam_pos = olho - dir * cam_d
	else:
		cam_d = DIST_3P
	camera.position = cam_pos
	target = world.raycast(olho, dir, 6.0)
	if steve != null:
		# encostado numa parede ou morro a camera fica colada no modelo e ele aparece torto: some nesse caso
		steve.visible = terceira and cam_pos.distance_to(olho) > 1.3
		steve.minerando = mouse_l and captured and not target.is_empty()
		steve.atualizar(dt, player.x, player.y, player.z, player.yaw, player.pitch, Vector2(player.vx, player.vz).length(), player.on_ground)
	hl.visible = captured and not target.is_empty()
	if hl.visible:
		hl.position = Vector3(target["x"] + 0.5, target["y"] + 0.5, target["z"] + 0.5)
	if captured:
		_acoes_mouse(dt)
	water_time += dt
	# o dia so anda no host: quem entrou recebe a hora dele
	if not cur.get("remoto", false):
		var t_novo: float = dia_t + dt / Dia.DIA_SEG
		if t_novo >= 1.0:
			dias += 1
		dia_t = fposmod(t_novo, 1.0)
	_envia_mundo(dt)
	if cur.get("remoto", false):
		_clima_do_host(dt)
	else:
		clima.update(dt)
	_aplica_dia()
	_aplica_clima()
	_neva_no_chao(dt)
	_aplica_lua()
	world.mat_water.set_shader_parameter("time", water_time)
	world.mat_leaves.set_shader_parameter("time", water_time)
	if clouds != null:
		clouds.visible = Ajustes.nuvens == 0
		clouds.position = Vector3(player.x, CLOUD_Y, player.z)
		(clouds.material_override as ShaderMaterial).set_shader_parameter("time", water_time)
	_update_hud(dt)
	save_t += dt
	if save_t > 6.0:
		save_t = 0.0
		_save()


# ---------------------------------------------------------------- controles
func _unhandled_input(event: InputEvent) -> void:
	if not in_world:
		return
	# com os botoes de toque na tela, o mouse emulado do toque nao deve quebrar nem colocar de novo
	if event is InputEventMouse and toque != null and toque.mostra:
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var rel: Vector2 = (event as InputEventMouseMotion).relative
			player.yaw -= rel.x * LOOK
			player.pitch = clampf(player.pitch - rel.y * LOOK, -1.55, 1.55)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if inv_open:
			return
		if mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			# o golpe e a quebra acontecem em _acoes_mouse, quadro a quadro enquanto o botao estiver preso
			mouse_l = mb.pressed
			if not mb.pressed:
				_solta_mina()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			mouse_r = mb.pressed
			if mb.pressed and cool <= 0.0:
				_place()
				cool = ACAO_ATRASO
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			_pick()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_select((selected + 9) % 10)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_select((selected + 1) % 10)
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var k: int = ke.physical_keycode
		if inv_open:
			if k == KEY_E:
				_close_inv(true)
			elif k == KEY_ESCAPE:
				_close_inv(false)
			return
		if paused:
			if k == KEY_ESCAPE:
				_resume()
			return
		if k == KEY_ESCAPE:
			_pause()
		elif k == KEY_E:
			_open_inv()
		elif k == KEY_F:
			_alterna_voo()
		elif k == KEY_F3:
			depuracao = not depuracao
		elif k == KEY_F5:
			terceira = not terceira
			if steve != null:
				steve.visible = terceira
			_say("Visão de terceira pessoa (F5 volta)" if terceira else "Visão de primeira pessoa", 1.8)
		elif k == KEY_SPACE:
			var now: int = Time.get_ticks_msec()
			if now - last_space_ms < 280:
				_alterna_voo()
			last_space_ms = now
		elif k >= KEY_1 and k <= KEY_9:
			_select(k - KEY_1)
		elif k == KEY_0:
			_select(9)


## Clicar num item do inventario poe ele no slot selecionado. Se ele ja estava em outro slot, os dois trocam
## de lugar: o mesmo item nunca aparece em dois slots (o contador e um so).
func _coloca_na_barra(id: int) -> void:
	var antes: int = hot[selected]
	for j in range(10):
		if j != selected and hot[j] == id:
			hot[j] = antes
	hot[selected] = id
	_refresh_hotbar()


func _select(i: int) -> void:
	selected = clampi(i, 0, 9)
	_refresh_hotbar()
	# com o inventario aberto, a barra e a dica dele acompanham a selecao
	if inv_open:
		_refresh_inv_grid()


# ---------------------------------------------------------------- clima, chuva, neve e lua
func _setup_clima() -> void:
	clima = Clima.new()
	# em celular ou com a qualidade baixa, menos gotas
	var pouco: float = 0.45 if Ajustes.toque_ativo() or Ajustes.agua == 0 else 1.0
	chuva_p = _particulas(true, int(320.0 * pouco))
	neve_p = _particulas(false, int(300.0 * pouco))
	add_child(chuva_p)
	add_child(neve_p)
	lua = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(24.0, 24.0)
	lua.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/moon.gdshader")
	lua.material_override = mat
	lua.visible = false
	add_child(lua)


## Gotas (chuva, finas e rapidas) ou flocos (neve, brancos e lentos). Emitidos numa caixa acima do jogador.
func _particulas(chuva: bool, n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = true
	p.amount = maxi(10, n)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22.0, 1.0, 22.0)
	p.direction = Vector3(0.0, -1.0, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var box := BoxMesh.new()
	if chuva:
		p.lifetime = 1.0
		p.spread = 3.0
		p.initial_velocity_min = 16.0
		p.initial_velocity_max = 20.0
		box.size = Vector3(0.035, 0.7, 0.035)
		m.albedo_color = Color(0.72, 0.8, 1.0, 0.55)
	else:
		p.lifetime = 6.0
		p.spread = 30.0
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 2.2
		p.angular_velocity_min = -60.0
		p.angular_velocity_max = 60.0
		box.size = Vector3(0.2, 0.2, 0.2)
		m.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	box.material = m
	p.mesh = box
	p.emitting = false
	return p


## Chuva ou neve ao redor do jogador. Neve no bioma de neve; no deserto nao chove; debaixo d'agua
## ou com teto em cima (dentro de casa) nao cai nada.
func _aplica_clima() -> void:
	if clima == null or player == null or not in_world:
		return
	var bio: int = Gen.biome_at(player.x, player.z)
	var coberto: bool = world.solid_at(floori(player.x), floori(player.y) + 5, floori(player.z))
	var chove: bool = clima.forca > 0.05 and not under and not coberto and bio != Gen.BIO_DESERT
	var topo := Vector3(player.x, player.y + 12.0, player.z)
	chuva_p.position = topo
	neve_p.position = topo
	chuva_p.emitting = chove and bio != Gen.BIO_SNOW
	neve_p.emitting = chove and bio == Gen.BIO_SNOW


## Enquanto neva no bioma de neve, a neve fica no chao: de tempos em tempos um bloco de neve nasce
## numa coluna perto do jogador. Vai pelo World.set_block, entao fica salvo no mundo.
func _neva_no_chao(dt: float) -> void:
	if not in_world or not neve_p.emitting or world == null or player == null:
		return
	_neve_t -= dt
	if _neve_t > 0.0:
		return
	_neve_t = NEVE_INTERVALO
	var x: int = floori(player.x) + randi_range(-NEVE_RAIO, NEVE_RAIO)
	var z: int = floori(player.z) + randi_range(-NEVE_RAIO, NEVE_RAIO)
	if Gen.biome_at(x, z) != Gen.BIO_SNOW:
		return
	# desce a partir de um pouco acima da cabeca ate o primeiro bloco nao vazio
	var y: int = mini(floori(player.y) + 8, Gen.CH - 2)
	while y > 1 and world.get_block(x, y, z) == Blk.AIR:
		y -= 1
	var base: int = world.get_block(x, y, z)
	if base != Blk.SNOW and base != Blk.GRASS and base != Blk.DIRT and base != Blk.STONE:
		return
	# o bloco de cima tem que estar livre (a neve vai ali)
	if world.get_block(x, y + 1, z) != Blk.AIR:
		return
	# conta a neve empilhada; no limite, a coluna para de crescer
	var camadas: int = 0
	while camadas < NEVE_CAMADAS and world.get_block(x, y - camadas, z) == Blk.SNOW:
		camadas += 1
	if camadas >= NEVE_CAMADAS:
		return
	if _no_corpo(x, y + 1, z):
		return
	world.set_block(x, y + 1, z, Blk.SNOW)


## Verdadeiro se o bloco (x, y, z) cairia dentro do corpo do jogador (nao da para colocar ali).
func _no_corpo(x: int, y: int, z: int) -> bool:
	return x + 1 > player.x - Player.PW and x < player.x + Player.PW and z + 1 > player.z - Player.PW and z < player.z + Player.PW and y + 1 > player.y and y < player.y + Player.PH


## A lua fica do lado oposto ao sol, desenhada longe e sem neblina. Aparece de noite, quando sobe acima do horizonte.
func _aplica_lua() -> void:
	if lua == null or sun_ref == null or camera == null or not in_world:
		return
	var f: int = Lua.fase(dias)
	if f != lua_fase:
		lua_fase = f
		(lua.material_override as ShaderMaterial).set_shader_parameter("tex", Lua.textura(f))
	var dir: Vector3 = -sun_ref.transform.basis.z
	var noite: float = 1.0 - Dia.luz(dia_t)
	var visivel: float = noite * smoothstep(0.02, 0.2, dir.y)
	lua.visible = visivel > 0.01
	if not lua.visible:
		return
	lua.position = camera.global_position + dir * 330.0
	lua.look_at(camera.global_position, Vector3.UP)
	(lua.material_override as ShaderMaterial).set_shader_parameter("alfa", visivel)


func _para_clima() -> void:
	if chuva_p != null:
		chuva_p.emitting = false
	if neve_p != null:
		neve_p.emitting = false
	if lua != null:
		lua.visible = false


# ---------------------------------------------------------------- controles de toque
func _setup_toque() -> void:
	# acima da interface do jogo: os botoes ficam por cima do inventario e da barra
	var cl := CanvasLayer.new()
	cl.layer = 12
	add_child(cl)
	toque = Toque.new()
	toque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(toque)


## Le o toque a cada quadro: liga ou desliga os botoes, aplica o arrasto de visao e o
## andar, e roda as acoes de um toque (pausa, inventario, item, voar).
func _entrada_toque() -> void:
	toque.inv_aberto = inv_open
	toque.voar_ativo = not sobrevivencia
	toque.mostra = Ajustes.toque_ativo() and in_world and not paused
	if not toque.mostra or player == null:
		toque.pega_olhar()
		toque.pega_acoes()
		return
	if not _toque_avisado:
		_toque_avisado = true
		_say("Controles de toque: arraste à esquerda para andar e à direita para olhar. Os botões ficam nos cantos.", 6.0)
	for a in toque.pega_acoes():
		_acao_toque(a)
	if paused:
		toque.mostra = false   # o botao de pausa acabou de abrir o menu
		return
	if inv_open:
		mouse_l = false
		mouse_r = false
		toque.pega_olhar()
		player.toque_dir = Vector2.ZERO
		player.toque_pulo = false
		player.toque_correr = false
		return
	mouse_l = toque.quebrando
	mouse_r = toque.colocando
	var g: Vector2 = toque.pega_olhar()
	player.yaw -= g.x * LOOK_TOQUE
	player.pitch = clampf(player.pitch - g.y * LOOK_TOQUE, -1.55, 1.55)
	player.toque_dir = toque.dir
	player.toque_pulo = toque.pulando
	player.toque_correr = toque.correndo


## Liga e desliga o voo (F, pulo duplo ou botao Voar). Na sobrevivencia nao voa.
func _alterna_voo() -> void:
	if sobrevivencia:
		_say("Na sobrevivência não dá para voar", 1.6)
		return
	player.fly = not player.fly
	player.vy = 0.0


func _acao_toque(a: String) -> void:
	match a:
		"pausa":
			if inv_open:
				_close_inv(false)
			_pause()
		"inv":
			if inv_open:
				_close_inv(true)
			else:
				_open_inv()
		"item":
			_select((selected + 1) % 10)
		"voar":
			_alterna_voo()


func _add_item(id: int, n: int) -> void:
	inv[id] = mini(999, int(inv.get(id, 0)) + n)
	# item novo que ainda nao esta na barra entra no primeiro slot vazio (a sobrevivencia comeca com a barra vazia)
	if not hot.has(id) and hot.has(Blk.AIR):
		hot[hot.find(Blk.AIR)] = id


## Segurando o botao esquerdo: um bicho ou monstro na frente leva golpes com intervalo (e o bloco de tras
## nao quebra); sem criatura, o bloco da mira vai rachando ate quebrar. O botao direito coloca com intervalo.
func _acoes_mouse(dt: float) -> void:
	cool = maxf(0.0, cool - dt)
	if mouse_l:
		if _criatura_na_mira():
			_solta_mina()
			if cool <= 0.0:
				_golpe_criatura()
				cool = ACAO_ATRASO
		else:
			_mina(dt)
	else:
		_solta_mina()
		if mouse_r and cool <= 0.0:
			_place()
			cool = ACAO_ATRASO


## Dano no jogador: tira coracoes; com a vida no zero, volta para a superficie com a vida cheia.
## Passos: um som a cada meio segundo andando no chao (mais rapido quando corre). Parado ou voando, fica quieto.
func _passos(dt: float) -> void:
	if player == null or player.fly or player.in_water or not player.on_ground:
		passo_t = 0.0
		return
	var veloc: float = Vector2(player.vx, player.vz).length()
	if veloc < 0.8:
		passo_t = 0.0
		return
	passo_t -= dt
	if passo_t <= 0.0:
		passo_t = 0.46 if veloc < 5.5 else 0.32
		sons.toca("passo", -10.0, randf_range(0.9, 1.15))


func _sofre(d: float) -> void:
	if servidor:
		return
	sons.toca("dano", -2.0)
	vida = maxf(0.0, vida - d)
	sem_dano_t = 0.0
	regen_t = 0.0
	dor_t = 0.4
	if vida <= 0.0:
		_morre()


func _morre() -> void:
	_respawn()
	vida = VIDA_MAX
	_say("Os monstros te derrubaram. Você voltou para a superfície.", 3.0)


## Quadro da vida: volta meio coracao por segundo depois de 5 s sem apanhar; pisca de vermelho; atualiza os coracoes.
func _vida_quadro(dt: float) -> void:
	sem_dano_t += dt
	# na sobrevivencia a vida so volta com a barriga quase cheia (fome >= 6)
	if vida < VIDA_MAX and sem_dano_t > 5.0 and (not sobrevivencia or fome >= 6.0):
		regen_t += dt
		if regen_t >= 1.0:
			regen_t -= 1.0
			vida = minf(VIDA_MAX, vida + 0.5)
	dor_t = maxf(0.0, dor_t - dt)
	dor_rect.color = Color(0.85, 0.0, 0.0, clampf(dor_t / 0.4, 0.0, 1.0) * 0.35)
	coracoes.set_vida(vida)


## Fome (so na sobrevivencia): andar e correr gastam mais. Com a fome zerada a vida cai devagar, ate 1 coracao.
func _fome_quadro(dt: float) -> void:
	if not sobrevivencia:
		return
	var veloc: float = Vector2(player.vx, player.vz).length()
	var gasto: float = 0.01
	if veloc > 5.5:
		gasto = 0.05
	elif veloc > 0.5:
		gasto = 0.02
	fome = maxf(0.0, fome - gasto * dt)
	if fome <= 0.0 and vida > 1.0:
		vida = maxf(1.0, vida - 0.25 * dt)
	fomes.set_comida(fome)


## Alcance da mira: para no bloco mirado, assim nao acerta monstro que esta atras de parede.
func _alcance_mira() -> float:
	var olho := Vector3(player.x, player.y + Player.EYE, player.z)
	var alc: float = 3.6
	if not target.is_empty():
		alc = minf(alc, (Vector3(target["x"] + 0.5, target["y"] + 0.5, target["z"] + 0.5) - olho).length())
	return alc


func _criatura_na_mira() -> bool:
	var olho := Vector3(player.x, player.y + Player.EYE, player.z)
	var dir: Vector3 = -camera.global_transform.basis.z
	var alc: float = _alcance_mira()
	if monstros != null and monstros.mira(olho, dir, alc) >= 0:
		return true
	return bichos != null and bichos.mira(olho, dir, alc) >= 0


## Golpe na criatura da mira. Monstro tem prioridade. Bicho que morre solta carne crua.
## No mundo de outro (party) o golpe vai para o host, que decide e devolve o resultado.
func _golpe_criatura() -> void:
	var olho := Vector3(player.x, player.y + Player.EYE, player.z)
	var dir: Vector3 = -camera.global_transform.basis.z
	var alc: float = _alcance_mira()
	var im: int = monstros.mira(olho, dir, alc) if monstros != null else -1
	if im >= 0:
		if _remoto():
			party.envia_golpe_monstro(int(monstros.lista[im]["id"]), DANO_JOGADOR, olho)
			_toca_golpe()
		elif monstros.acerta(olho, dir, DANO_JOGADOR, alc):
			_toca_golpe()
		return
	if _remoto():
		var ib: int = bichos.mira(olho, dir, alc) if bichos != null else -1
		if ib >= 0:
			party.envia_golpe_bicho(ib, DANO_JOGADOR, olho)
			_toca_golpe()
		return
	var carne: int = bichos.acerta(olho, dir, DANO_JOGADOR, alc)
	if carne >= 0:
		sons.toca("golpe", -3.0, randf_range(0.9, 1.1))
	if carne >= 0 and steve != null:
		steve.balancar()
	if carne > 0:
		sons.toca("morte", -4.0, randf_range(0.95, 1.05))
		_add_item(Blk.CARNE, carne)
		var txt: String = "+%d %s" % [carne, Blk.name_of(Blk.CARNE).to_lower()]
		# o que a especie solta alem da carne (la, couro, pena...)
		for d in bichos.ultimo_drops:
			_add_item(d[0], d[1])
			txt += ", +%d %s" % [d[1], Blk.name_of(d[0]).to_lower()]
		_refresh_hotbar()
		_say(txt, 2.0)


func _toca_golpe() -> void:
	sons.toca("golpe", -3.0, randf_range(0.9, 1.1))
	if steve != null:
		steve.balancar()


## Este jogador esta no mundo de outro (party): bichos e monstros vem do host.
func _remoto() -> bool:
	return in_world and bool(cur.get("remoto", false))


## Jogadores no mundo para bichos e monstros: o host (id 1) e cada cliente pela posicao que ele mandou.
func _alvos_criaturas() -> Array:
	var r: Array = [{"id": 1, "pos": Vector3(player.x, player.y, player.z)}]
	if not party.e_host or not party.mundo_aberto:
		return r
	var pos: Dictionary = party.posicoes_atuais()
	for id in pos:
		if int(id) != 1:
			r.append({"id": int(id), "pos": pos[id][0]})
	return r


## Dano dos monstros: o do host sofre aqui; o de cada cliente vai para ele pela party.
func _aplica_danos(danos: Dictionary) -> void:
	for id in danos:
		if int(id) == 1:
			_sofre(float(danos[id]))
		else:
			party.envia_dano(int(id), float(danos[id]))


## Host: bichos, monstros e flechas para os clientes, 10 vezes por segundo.
func _envia_criaturas(dt: float) -> void:
	if not party.e_host or not party.mundo_aberto or bichos == null or monstros == null:
		return
	_criat_t += dt
	if _criat_t < 0.1:
		return
	_criat_t = 0.0
	party.envia_criaturas(bichos.snapshot(), monstros.snapshot(), monstros.snapshot_flechas())


## Cliente: recebe o estado das criaturas do host.
func _criaturas_chegaram(b: PackedFloat32Array, m: Array, f: PackedFloat32Array) -> void:
	if not _remoto() or bichos == null or monstros == null:
		return
	bichos.aplica(b)
	monstros.aplica(m)
	monstros.aplica_flechas(f)


## Cliente: um monstro do host bateu em mim.
func _dano_chegou(valor: float) -> void:
	if _remoto():
		_sofre(valor)


## Cliente: o host mandou a carne e os itens do bicho que eu matei.
func _recebeu_itens(carne: int, drops: Array) -> void:
	if not _remoto():
		return
	var txt: String = ""
	if carne > 0:
		_add_item(Blk.CARNE, carne)
		sons.toca("morte", -4.0, randf_range(0.95, 1.05))
		txt = "+%d %s" % [carne, Blk.name_of(Blk.CARNE).to_lower()]
	for d in drops:
		_add_item(d[0], d[1])
		txt += (", " if txt != "" else "") + "+%d %s" % [d[1], Blk.name_of(d[0]).to_lower()]
	_refresh_hotbar()
	_say(txt, 2.0)


## Host: um cliente bateu num monstro. Vale se o cliente estiver perto dele.
func _golpe_remoto_monstro(quem: int, id: int, dano: float, olho: Vector3) -> void:
	if monstros == null or not _perto_de_quem(quem, olho):
		return
	monstros.golpe_remoto(id, clampf(dano, 0.0, GOLPE_MAX), olho)


## Host: um cliente bateu num bicho. Se ele morre, a carne e os itens vao para quem matou.
func _golpe_remoto_bicho(quem: int, indice: int, dano: float, olho: Vector3) -> void:
	if bichos == null or not _perto_de_quem(quem, olho):
		return
	var carne: int = bichos.golpe_indice(indice, clampf(dano, 0.0, GOLPE_MAX), olho)
	if carne > 0:
		party.envia_recebe(quem, carne, bichos.ultimo_drops)


## Host: o golpe do cliente so vale se a posicao que ele mandou por ultimo estiver perto do olho dele.
func _perto_de_quem(quem: int, olho: Vector3) -> bool:
	var pos: Dictionary = party.posicoes_atuais()
	if not pos.has(quem):
		return false
	var p: Vector3 = pos[quem][0]
	return p.distance_to(olho) <= 8.0


## Quebra em andamento: segurando o botao no mesmo bloco, a rachadura avanca ate o bloco cair.
func _mina(dt: float) -> void:
	if target.is_empty() or int(target["y"]) <= 0:
		_solta_mina()
		return
	var chave := Vector3i(int(target["x"]), int(target["y"]), int(target["z"]))
	if chave != mina_key:
		mina_key = chave
		mina_t = 0.0
	mina_t += dt
	var dur: float = _dureza(int(target["id"]))
	_mostra_rachadura(chave, mina_t / dur)
	if mina_t >= dur:
		_quebra_bloco()
		_solta_mina()


func _solta_mina() -> void:
	mina_t = 0.0
	mina_key = Vector3i(-99999, 0, 0)
	crack_no.visible = false
	crack_stage = -1


func _mostra_rachadura(chave: Vector3i, frac: float) -> void:
	crack_no.position = Vector3(chave.x + 0.5, chave.y + 0.5, chave.z + 0.5)
	crack_no.visible = true
	var st: int = clampi(int(frac * RACHA_ESTAGIOS), 0, RACHA_ESTAGIOS - 1)
	if st != crack_stage:
		crack_stage = st
		crack_mat.albedo_texture = crack_tex[st]


## Segundos segurando o botao para quebrar cada tipo de bloco.
func _dureza(id: int) -> float:
	if id == Blk.LEAVES or id == Blk.PINE or id == Blk.GLASS or id == Blk.LAMP or id == Blk.ALGA:
		return 0.15
	if id == Blk.SAND or id == Blk.SANDW or id == Blk.DIRT or id == Blk.GRASS or id == Blk.SNOW or id == Blk.GRAVEL or id == Blk.MOONDUST:
		return 0.25
	if id == Blk.OBSIDIAN or id == Blk.MOONROCK:
		return 1.2
	if id == Blk.STONE or id == Blk.COAL_ORE or id == Blk.IRON_ORE or id == Blk.GOLD_ORE or id == Blk.DIAMOND_ORE or id == Blk.EMERALD_ORE:
		return 0.6
	return 0.4


## Bloco quebrado: some, vai para o inventario e solta pedacinhos da cor dele.
func _quebra_bloco() -> void:
	var id: int = int(target["id"])
	var x: int = int(target["x"])
	var y: int = int(target["y"])
	var z: int = int(target["z"])
	# so quebra e so da item se o bloco ainda esta la: alvo antigo ou chunk fora do mundo nao rende nada
	if id == Blk.AIR or world.get_block(x, y, z) != id:
		return
	if steve != null:
		steve.balancar()
	# buraco vazio: debaixo do mar, a agua de cima ou dos lados escorre para dentro (World._flow_tick)
	world.set_block(x, y, z, Blk.AIR)
	if world.get_block(x, y, z) != Blk.AIR:
		return
	sons.toca(Sons.quebra_de(id), -3.0, randf_range(0.92, 1.08))
	_add_item(id, 1)
	# folha as vezes solta uma maca
	if id == Blk.LEAVES and randf() < 0.05:
		_add_item(Blk.MACA, 1)
	_refresh_hotbar()
	_fx_quebra(Vector3(x + 0.5, y + 0.5, z + 0.5), id)


## Rachadura sobre o bloco em quebra: 10 estagios. Cada estagio repete as rachaduras do anterior e acrescenta uma.
func _setup_rachadura() -> void:
	crack_tex = []
	for s in range(RACHA_ESTAGIOS):
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var r := RandomNumberGenerator.new()
		r.seed = 4321
		for linha in range(2 + s):
			var x: float = float(r.randi_range(0, 15))
			var y: float = float(r.randi_range(0, 15))
			var a: float = r.randf() * TAU
			for passo in range(4 + r.randi_range(0, 4)):
				var px: int = int(x)
				var py: int = int(y)
				if px >= 0 and px < 16 and py >= 0 and py < 16:
					img.set_pixel(px, py, Color(0.08, 0.06, 0.05, 0.9))
				a += r.randf_range(-0.8, 0.8)
				x += cos(a)
				y += sin(a)
		crack_tex.append(ImageTexture.create_from_image(img))
	var bm := BoxMesh.new()
	bm.size = Vector3(1.01, 1.01, 1.01)
	crack_mat = StandardMaterial3D.new()
	crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crack_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	crack_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	crack_mat.albedo_texture = crack_tex[0]
	crack_no = MeshInstance3D.new()
	crack_no.mesh = bm
	crack_no.material_override = crack_mat
	crack_no.visible = false
	add_child(crack_no)


## Pedacinhos da cor do bloco que se espalham quando ele quebra.
func _fx_quebra(pos: Vector3, id: int) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Atlas.cor_medio(id)
	bm.material = mat
	var p := CPUParticles3D.new()
	p.mesh = bm
	p.amount = 16
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Bloco colocado: um cubo da cor dele, um pouco maior, encolhe e some: o bloco "encaixa" com um pulinho.
func _fx_coloca(x: int, y: int, z: int, id: int) -> void:
	var cor: Color = Atlas.cor_medio(id)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(cor.r, cor.g, cor.b, 0.7)
	m.material_override = mat
	m.position = Vector3(x + 0.5, y + 0.5, z + 0.5)
	m.scale = Vector3.ONE * 1.22
	add_child(m)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.chain().tween_callback(m.queue_free)


func _place() -> void:
	var id: int = hot[selected]
	# comida se come com o botao direito; item que nao e bloco nao se coloca
	if Blk.is_item(id):
		if sobrevivencia and Blk.comida_de(id) > 0.0:
			_come(id)
		return
	if target.is_empty() or id == Blk.AIR:
		return
	var x: int = target["x"] + target["nx"]
	var y: int = target["y"] + target["ny"]
	var z: int = target["z"] + target["nz"]
	var cur: int = world.get_block(x, y, z)
	if cur != Blk.AIR and cur != Blk.WATER and cur != Blk.LAVA:
		return
	# nao colocar dentro do proprio corpo
	if _no_corpo(x, y, z):
		return
	if int(inv.get(id, 0)) < 1:
		_say("Sem " + Blk.name_of(id) + " no inventário", 1.8)
		return
	if steve != null:
		steve.balancar()
	world.set_block(x, y, z, id)
	# so gasta o item se o bloco entrou de fato (set_block ignora chunk nao carregado)
	if world.get_block(x, y, z) != id:
		return
	inv[id] = int(inv[id]) - 1
	sons.toca("toc", -5.0, randf_range(0.95, 1.05))
	_fx_coloca(x, y, z, id)
	_refresh_hotbar()


## Come um pedaco de comida da mao: devolve fome. Nao come se ja esta satisfeito.
func _come(id: int) -> void:
	if int(inv.get(id, 0)) < 1:
		_say("Sem " + Blk.name_of(id) + " no inventário", 1.8)
		return
	if fome >= FOME_MAX - 0.01:
		_say("Você já está satisfeito", 1.6)
		return
	inv[id] = int(inv[id]) - 1
	fome = minf(FOME_MAX, fome + Blk.comida_de(id))
	sons.toca("mordida", -3.0, randf_range(0.9, 1.1))
	_say("Comeu " + Blk.name_of(id).to_lower(), 1.6)
	_refresh_hotbar()


func _pick() -> void:
	if target.is_empty():
		return
	var id: int = target["id"]
	var i: int = hot.find(id)
	if i >= 0:
		selected = i
	else:
		hot[selected] = id
	_refresh_hotbar()


# ---------------------------------------------------------------- salvamento
## Backup por mundo (o id do save entra no nome), para um backup nao apagar o de outro mundo.
func _backup_save(sd: Dictionary, id: String) -> void:
	var f := FileAccess.open("user://backup_mundo_%s.json" % id.validate_filename(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(sd))
		f.close()


func _load_inventory(sd: Dictionary) -> void:
	inv = {}
	# sobrevivencia com inventario salvo vazio continua vazio (o jogador gastou tudo)
	var tem_inv: bool = sd.has("inv") and sd["inv"] is Dictionary and (sobrevivencia or not sd["inv"].is_empty())
	if tem_inv:
		for k in sd["inv"]:
			inv[int(k)] = int(sd["inv"][k])
	elif not sobrevivencia:
		for id in HOT_DEFAULT:
			inv[id] = 64
	# criativo: barra padrao cheia; sobrevivencia: barra vazia (0 = slot livre)
	hot = HOT_DEFAULT.duplicate() if not sobrevivencia else [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	if sd.has("hot") and sd["hot"] is Array and sd["hot"].size() == 10:
		var h: Array = []
		for v in sd["hot"]:
			h.append(int(v))
		hot = h


func _load_edits(sd: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if not sd.has("edits") or not (sd["edits"] is Dictionary):
		return out
	var raw: Dictionary = sd["edits"]
	for ck in raw:
		var inner: Dictionary = {}
		var rawi: Dictionary = raw[ck]
		for ik in rawi:
			inner[int(ik)] = int(rawi[ik])
		out[str(ck)] = inner
	return out


func _save() -> void:
	# mundo do host (party): quem entrou nao grava nada neste PC
	if world == null or cur.is_empty() or cur.get("remoto", false):
		return
	var data: Dictionary = {"versao": SAVE_VERSAO, "world": WORLD_TAG, "seed": seed_val, "tempo": snappedf(dia_t, 0.0001), "dias": dias, "jogadores": party.estados}
	data.merge(_estado_jogador())
	Saves.write(cur, data)
	# blocos: so os chunks alterados desde o ultimo save sao regravados
	for ck in world.edits_sujas:
		Saves.write_chunk(cur, ck, _edits_json(world.edits.get(ck, {})))
	world.edits_sujas.clear()


## Edicoes de um chunk com as chaves em texto, como o JSON exige.
func _edits_json(inner: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for ik in inner:
		out[str(ik)] = inner[ik]
	return out
