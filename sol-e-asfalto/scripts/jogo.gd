extends Node
## Estado global: referencias, dinheiro, progresso, configuracoes e controles.

signal dinheiro_mudou(valor: int, delta: int)
signal aviso(texto: String, sub: String)
signal dica(texto: String)

const SALVO := "user://sol_e_asfalto.json"

var cidade: Cidade
var mundo: Construtor
var clima: DiaNoite
var jogador: Jogador
var camera: Camera
var hud: Hud
var transito: Transito
var policia: Policia
var missoes: Missoes
var efeitos: Efeitos
var principal: Node
var lojas: Lojas
var vida: VidaUrbana
var interiores: Interiores

var veiculos: Array[Veiculo] = []
var pessoas: Array[Humano] = []

var dinheiro := 80
var toque := false
var jogando := false
var conf := {"sens": 1.0, "volume": 0.8, "musica": 0.7, "sombras": true, "densidade": 1.0, "inverter": false}
const NOVO := {"missao": 0, "cajus": [], "entregas": 0, "rachas": 0, "tempo": 0.0, "hora": 8.4, "dias": 0, "armas": {}, "garagem": ""}
var progresso := NOVO.duplicate(true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	toque = DisplayServer.is_touchscreen_available()
	_controles()
	_ler_conf()


func _process(dt: float) -> void:
	if jogando and not get_tree().paused:
		progresso.tempo += dt


func iniciar_cena(p: Node) -> void:
	principal = p
	jogador = null
	jogando = false
	veiculos.clear()
	pessoas.clear()
	Engine.time_scale = 1.0


func zerar() -> void:
	progresso = NOVO.duplicate(true)
	dinheiro = 80


## Remove um no depois de alguns segundos, mesmo que ele suma antes por outro motivo.
func sumir(n: Node, s: float) -> void:
	var id := n.get_instance_id()
	get_tree().create_timer(s, false).timeout.connect(func() -> void:
		if is_instance_id_valid(id):
			(instance_from_id(id) as Node).queue_free())


func ganhar(v: int) -> void:
	if v > 0 and progresso.get("sorte", false):
		v = int(v * 1.25)
	dinheiro = maxi(0, dinheiro + v)
	dinheiro_mudou.emit(dinheiro, v)
	if v > 0:
		Som.tocar("moeda", -6.0)


func avisar(t: String, sub := "") -> void:
	aviso.emit(t, sub)


func dizer_dica(t: String) -> void:
	dica.emit(t)


# ---------------------------------------------------------------- controles

func _controles() -> void:
	var K := {
		"frente": [KEY_W, KEY_UP], "tras": [KEY_S, KEY_DOWN], "esq": [KEY_A, KEY_LEFT], "dir": [KEY_D, KEY_RIGHT],
		"correr": [KEY_SHIFT], "pular": [KEY_SPACE], "usar": [KEY_F, KEY_ENTER], "falar": [KEY_E],
		"arma_prox": [KEY_Q], "mapa": [KEY_M, KEY_TAB], "pausa": [KEY_ESCAPE, KEY_P], "radio": [KEY_R], "celular": [KEY_T],
		"buzina": [KEY_H], "camera": [KEY_V], "olhar_tras": [KEY_C], "andar": [KEY_CTRL],
	}
	for a: String in K:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
		for k: int in K[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(a, e)
	for a: Array in [["atirar", MOUSE_BUTTON_LEFT], ["mirar", MOUSE_BUTTON_RIGHT], ["arma_prox", MOUSE_BUTTON_WHEEL_DOWN], ["arma_ant", MOUSE_BUTTON_WHEEL_UP]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0], 0.2)
		var e := InputEventMouseButton.new()
		e.button_index = a[1]
		InputMap.action_add_event(a[0], e)
	for a: Array in [["pular", JOY_BUTTON_A], ["usar", JOY_BUTTON_Y], ["falar", JOY_BUTTON_X], ["correr", JOY_BUTTON_B], ["arma_prox", JOY_BUTTON_RIGHT_SHOULDER], ["arma_ant", JOY_BUTTON_LEFT_SHOULDER], ["pausa", JOY_BUTTON_START], ["mapa", JOY_BUTTON_BACK], ["celular", JOY_BUTTON_DPAD_DOWN], ["radio", JOY_BUTTON_DPAD_RIGHT], ["camera", JOY_BUTTON_DPAD_UP], ["buzina", JOY_BUTTON_LEFT_STICK], ["olhar_tras", JOY_BUTTON_RIGHT_STICK]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0], 0.2)
		var e := InputEventJoypadButton.new()
		e.button_index = a[1]
		InputMap.action_add_event(a[0], e)
	for a: Array in [["frente", JOY_AXIS_LEFT_Y, -1.0], ["tras", JOY_AXIS_LEFT_Y, 1.0], ["esq", JOY_AXIS_LEFT_X, -1.0], ["dir", JOY_AXIS_LEFT_X, 1.0], ["atirar", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["mirar", JOY_AXIS_TRIGGER_LEFT, 1.0]]:
		var e := InputEventJoypadMotion.new()
		e.axis = a[1]
		e.axis_value = a[2]
		InputMap.action_add_event(a[0], e)


# ---------------------------------------------------------------- salvar

func tem_salvo() -> bool:
	return FileAccess.file_exists(SALVO)


func salvar() -> void:
	if jogador == null:
		return
	progresso.hora = clima.hora
	progresso.armas = jogador.municao.duplicate()
	progresso.lojas = lojas.estado()
	var d := {"dinheiro": dinheiro, "progresso": progresso}
	var f := FileAccess.open(SALVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func carregar() -> bool:
	if not tem_salvo():
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SALVO))
	if not d is Dictionary or not d.has("progresso"):
		return false
	dinheiro = int(d.get("dinheiro", 80))
	for k: String in d.progresso:
		progresso[k] = d.progresso[k]
	progresso.missao = int(progresso.missao)
	return true


func _ler_conf() -> void:
	var c := ConfigFile.new()
	if c.load("user://conf.cfg") == OK:
		for k: String in conf:
			conf[k] = c.get_value("jogo", k, conf[k])
	elif OS.has_feature("web") and toque:
		conf.sombras = false
		conf.densidade = 0.7


func gravar_conf() -> void:
	var c := ConfigFile.new()
	for k: String in conf:
		c.set_value("jogo", k, conf[k])
	c.save("user://conf.cfg")


func aplicar_conf() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(conf.volume, 0.0001)))
	Som.volume_musica(conf.musica)
	if clima:
		clima.sol.shadow_enabled = conf.sombras


# ---------------------------------------------------------------- roupa

func aparencia(look: String) -> Dictionary:
	var a: Dictionary = Pessoa.FIXOS.faisca.duplicate()
	var d: Dictionary = Loja.LOOKS.get(look, {"d": {}}).d
	for k: String in d:
		a[k] = d[k]
	var c: Array = Interiores.CABELOS[int(progresso.get("cabelo", 0))]
	a["cabelo"] = c[0]
	a["cor_cabelo"] = c[1]
	return a


func vestir(look: String) -> void:
	progresso.look = look
	var l: Array = progresso.get("roupas", ["Macacão da oficina"])
	if not look in l:
		l.append(look)
	progresso.roupas = l
	var c := int(progresso.get("cabelo", 0))
	jogador.trocar_roupa(aparencia(look), "faisca" if look == "Macacão da oficina" and c == 0 else "faisca_%s_%d" % [look, c])


# ---------------------------------------------------------------- Buxixo, a rede social da cidade

const PERFIS := ["@nanda.da.orla", "@tio_do_coco", "@motoca_ligeira", "@vo_jurema", "@caio_do_porto", "@bia.pixels", "@seu_nonato", "@largo_da_matriz", "@surfista_cansado", "@fofoca_da_baia"]


func postar_evento(tipo: String, d: Dictionary) -> void:
	if hud == null or not jogando:
		return
	var l: Array = []
	match tipo:
		"assalto":
			progresso.assaltos = progresso.get("assaltos", 0) + 1
			l = ["Assaltaram a %s agora! Levaram R$ %d, segundo o balconista." % [d.loja, d.valor], "%s fechou as portas. Alguém viu uma moça de faixa azul?" % d.loja, "Já é a %dª loja assaltada esse mês. Cadê a segurança?" % progresso.assaltos]
		"heroi": l = ["Uma mecânica correu atrás do ladrão e devolveu a bolsa. Ainda existe gente boa!", "Heroína do dia: ninguém sabe o nome, só o macacão laranja."]
		"conserto": l = ["Meu carro morreu na avenida e uma moça consertou em TRÊS segundos.", "Quem é a mecânica que aparece do nada? Quero casar."]
		"caramelo": l = ["O caramelo da praça arrumou dona. Chorei.", "Vira-lata andando atrás da mecânica é a coisa mais bonita de hoje."]
		"briga": l = ["Pancadaria na calçada por causa de fila. Só na Baía.", "Tão se estapeando aqui na esquina kkkkk"]
		"video": l = ["VÍDEO: olha o que acabou de acontecer aqui na rua", "Gravei tudo, já tá com 40 mil views", "Gente, não acreditem em mim, acreditem no vídeo."]
		"racha": l = ["Racha na orla de novo. Ganhou a do cabelo cacheado.", "Meu retrovisor não aguenta mais esses rachas."]
		"cajus": l = ["Lenda urbana confirmada: acharam TODOS os cajus dourados."]
		"missao": l = [["Marmita da Zuleide chegou quente. Quentinha mesmo!", "Sumiu um carro do pátio da Colosso. Bem feito.", "A DENDÊ FM VOLTOU!", "O sobrinho do Valdir perdeu o racha e chorou no pódio.", "Caminhão da Colosso parado e papel voando pra todo lado.", "O LARGO FICA! O LARGO FICA! O LARGO FICA!"][d.n]]
	if l.is_empty():
		return
	get_tree().create_timer(2.5, false).timeout.connect(func() -> void:
		if hud and jogando:
			hud.postar(PERFIS[randi() % PERFIS.size()], l[randi() % l.size()]))


## Posts soltos que refletem o que esta rolando na cidade agora.
func postar_ambiente() -> void:
	var l := []
	var h := clima.hora
	if clima.chuva > 0.5:
		l.append_array(["Chuva e eu de chinelo. Clássico.", "Alagou a esquina de novo, prefeitura.", "Praia vazia, só eu e a teimosia."])
	elif h > 7.0 and h < 9.5:
		l.append_array(["Trânsito parado e nem são nove horas.", "Café, pão de queijo e buzina. Bom dia, Baía!"])
	elif h > 17.0 and h < 19.0:
		l.append_array(["Esse pôr do sol na orla é de graça, viu?", "Hora do rush: horário em que ninguém corre."])
	elif clima.noite > 0.5:
		l.append_array(["Roda de som rolando no Largo da Matriz!", "Alguém mais ouviu sirene ou é minha cabeça?", "O farol pisca e eu aqui sem sono."])
	else:
		l.append_array(["Pelada no campinho agora, tá faltando goleiro.", "Coco gelado, sombra e um banco livre. Zerei a vida.", "A Colosso colou outro cartaz. Alguém já descolou."])
	# dica quente: loja com mais dinheiro no caixa
	var m: Loja = null
	for lj in lojas.todas:
		if lj.aberta() and (m == null or lj.caixa > m.caixa):
			m = lj
	if m and randf() < 0.45:
		l = ["Fila dando volta na %s." % m.d.nome, "%s tá bombando hoje, o caixa não para." % m.d.nome, "Impossível comprar na %s, tá lotada." % m.d.nome]
	hud.postar(PERFIS[randi() % PERFIS.size()], l[randi() % l.size()])
