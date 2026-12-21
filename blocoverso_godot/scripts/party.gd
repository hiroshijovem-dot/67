class_name Party
extends Node
## Party (etapa 1 do multijogador): o host abre uma sala, gera um codigo e os amigos entram com ele.
## A lista de jogadores fica igual para todos. O mundo ainda nao e sincronizado (proximas etapas).
## Sem servidor pago: o codigo leva o endereco do host (IPv4 + porta). Para entrar de fora da rede
## local, o host precisa aceitar conexao de fora: UPnP automatico ou porta liberada no roteador.
## Com CGNAT (comum em rede de celular) a conexao nao acontece.

signal lista_mudou
signal estado(texto: String)
signal encerrou
## o cliente recebeu o mundo do host: a main abre o mundo com estas informacoes
signal mundo_chegou(info: Dictionary)
## o host fechou o mundo: o cliente sai dele
signal mundo_fechou
## um bloco mudou no host (outro jogador): a main aplica no mundo local
signal bloco_chegou(x: int, y: int, z: int, id: int)
## o host recebeu um pedido de bloco de um cliente: a main aplica (e isso avisa todos)
signal bloco_pedido(x: int, y: int, z: int, id: int)
## posicoes dos jogadores do mundo: peer_id -> [Vector3, yaw] (inclui o host, id 1)
signal posicoes_chegaram(dados: Dictionary)
## hora do dia e chuva (0 a 1) que vieram do host
signal hora_chegou(dia: float, dias: int, chuva: float)
## Criaturas (so o host manda): bichos, monstros e flechas. Dano em quem esta na party. Itens de um bicho que o cliente matou.
signal criaturas_chegaram(bichos: PackedFloat32Array, monstros: Array, flechas: PackedFloat32Array)
signal dano_chegou(valor: float)
signal recebeu_itens(carne: int, drops: Array)
signal golpe_monstro_pedido(quem: int, id: int, dano: float, olho: Vector3)
signal golpe_bicho_pedido(quem: int, indice: int, dano: float, olho: Vector3)
## saiu da party (por qualquer motivo): a main sai do mundo remoto se estiver nele
signal saiu

const PORTA := 7777
const MAX_JOGADORES := 4
## segundos que o cliente espera o host aceitar antes de desistir (party cheia, codigo errado...)
const TEMPO_ENTRADA := 10.0
const VERSAO := "bloco-party-1"
## 32 simbolos, sem I e O (para nao confundir com 1 e 0)
const ALFABETO := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const ARQ_ID := "user://party.cfg"

var e_host: bool = false
var meu_nome: String = ""
var meu_uuid: String = ""
var codigo: String = ""
## peer_id -> {"nome": String, "uuid": String}. O host e o peer 1.
var jogadores: Dictionary = {}
var _peer: ENetMultiplayerPeer = null
var _thread: Thread = null
var _ligado: bool = false
## true enquanto o UPnP procura o roteador (a tela nao deixa criar outra party nesse meio tempo)
var ocupado: bool = false
## true enquanto o cliente espera o host aceitar a entrada
var _entrando: bool = false
## host: devolve o estado do mundo para mandar a quem entra {nome, seed, sobrevivencia, dia_t, dias, edits}
var fonte_mundo: Callable
## host: true quando ha um mundo aberto para a party
var mundo_aberto: bool = false
## host: ultima posicao de cada jogador do mundo: peer_id -> [Vector3, yaw]
var _posicoes: Dictionary = {}
var _t_pos: float = 0.0
## host: estado de cada cliente (inventario, barra, vida, fome), chave = uuid. Vai no save do mundo.
var estados: Dictionary = {}


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ARQ_ID) != OK:
		var r := RandomNumberGenerator.new()
		r.randomize()
		meu_uuid = "%08x%08x" % [r.randi(), r.randi()]
		cfg.set_value("jogador", "uuid", meu_uuid)
		cfg.save(ARQ_ID)
	else:
		meu_uuid = str(cfg.get_value("jogador", "uuid", ""))
	meu_nome = "Jogador " + meu_uuid.substr(0, 4).to_upper()


# ---------------------------------------------------------------- codigo da party

## Codigo BLV-XXXXX-XXXXX: 4 bytes do IP + 2 bytes da porta, em base 32. Devolve "" se for invalido.
static func codigo_de(ip: String, porta: int) -> String:
	var partes: PackedStringArray = ip.split(".")
	if partes.size() != 4 or porta < 1 or porta > 65535:
		return ""
	var bits: int = 0
	for s in partes:
		if not s.is_valid_int():
			return ""
		var n: int = int(s)
		if n < 0 or n > 255:
			return ""
		bits = (bits << 8) | n
	bits = (bits << 16) | porta
	bits = bits << 2
	var txt: String = ""
	for i in range(10):
		txt += ALFABETO[(bits >> ((9 - i) * 5)) & 31]
	return "BLV-%s-%s" % [txt.substr(0, 5), txt.substr(5, 5)]


## Lê um codigo digitado (aceita minusculas, espacos e sem hifens). Devolve {ok, ip, porta} ou {ok, erro}.
static func endereco_de(entrada: String) -> Dictionary:
	var t: String = entrada.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if t.begins_with("BLV"):
		t = t.substr(3)
	if t.length() != 10:
		return {"ok": false, "erro": "O código tem 10 letras e números (ex.: BLV-ABCDE-FGHJK)."}
	var bits: int = 0
	for i in range(10):
		var k: int = ALFABETO.find(t[i])
		if k < 0:
			return {"ok": false, "erro": "O código tem um caractere que não existe (use letras e números, sem I e O)."}
		bits = (bits << 5) | k
	bits = bits >> 2
	var porta: int = bits & 0xFFFF
	bits = bits >> 16
	var ip: String = "%d.%d.%d.%d" % [(bits >> 24) & 255, (bits >> 16) & 255, (bits >> 8) & 255, bits & 255]
	if porta < 1:
		return {"ok": false, "erro": "O código não tem uma porta válida."}
	return {"ok": true, "ip": ip, "porta": porta}


# ---------------------------------------------------------------- host

## Abre a party neste PC. ip: endereco que vai dentro do codigo (publico ou da rede local).
func criar(ip: String, porta: int = PORTA) -> bool:
	sair()
	var cod: String = codigo_de(ip, porta)
	if cod == "":
		estado.emit("Endereço inválido para a Party: %s" % ip)
		return false
	var p := ENetMultiplayerPeer.new()
	if p.create_server(porta, MAX_JOGADORES - 1) != OK:
		estado.emit("Não consegui abrir a porta %d. Feche o programa que a está usando." % porta)
		return false
	_liga(p)
	e_host = true
	codigo = cod
	jogadores = {1: {"nome": meu_nome, "uuid": meu_uuid}}
	estado.emit("Party aberta. Mande o código para seus amigos.")
	lista_mudou.emit()
	return true


## Abre a party tentando o UPnP do roteador (IP publico e porta). Sem UPnP, usa o IP da rede local.
## Roda em outra thread para a tela nao travar enquanto procura o roteador.
func criar_auto(porta: int = PORTA) -> void:
	sair()
	# Com o Tailscale ligado, o endereco dele funciona de qualquer rede: nao precisa do roteador
	var ts: String = _ip_tailscale()
	if ts != "":
		if criar(ts, porta):
			estado.emit("Party aberta pela rede do Tailscale (%s). Mande o código para seus amigos." % ts)
		lista_mudou.emit()
		return
	ocupado = true
	estado.emit("Procurando o roteador (UPnP)...")
	lista_mudou.emit()
	_thread = Thread.new()
	_thread.start(_descobre.bind(porta))


func _descobre(porta: int) -> void:
	var r: Dictionary = _consulta_upnp(porta)
	call_deferred("_upnp_pronto", r, porta)


func _consulta_upnp(porta: int) -> Dictionary:
	var u := UPNP.new()
	if u.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return {"ip": "", "erro": "o roteador não respondeu ao UPnP"}
	var gw = u.get_gateway()
	if gw == null or not gw.is_valid_gateway():
		return {"ip": "", "erro": "o roteador está sem UPnP ativo"}
	# concessao de 1 hora: a porta fecha sozinha se o jogo cair
	if u.add_port_mapping(porta, porta, "Blocoverso", "UDP", 3600) != UPNP.UPNP_RESULT_SUCCESS:
		return {"ip": "", "erro": "o roteador recusou abrir a porta %d" % porta}
	var ext: String = u.query_external_address()
	if ext == "":
		return {"ip": "", "erro": "não consegui descobrir o IP público"}
	return {"ip": ext, "erro": ""}


func _upnp_pronto(r: Dictionary, porta: int) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	ocupado = false
	if r["ip"] != "":
		criar(r["ip"], porta)
	else:
		var ip_local: String = _ip_local()
		estado.emit("Sem acesso de fora (%s). A Party vai aceitar só a rede local: %s." % [r["erro"], ip_local])
		criar(ip_local, porta)
	lista_mudou.emit()


## Endereco do Tailscale deste PC (faixa 100.64.0.0 a 100.127.255.255), ou "" se ele nao estiver ligado.
static func _ip_tailscale() -> String:
	return _escolhe_tailscale(IP.get_local_addresses())


## Escolhe o endereco da faixa do Tailscale numa lista de IPs. Funcao pura (testada sem rede).
static func _escolhe_tailscale(ips: PackedStringArray) -> String:
	for ip in ips:
		var p: PackedStringArray = ip.split(".")
		if p.size() != 4 or not p[0].is_valid_int() or not p[1].is_valid_int():
			continue
		if int(p[0]) == 100 and int(p[1]) >= 64 and int(p[1]) <= 127:
			return ip
	return ""


static func _ip_local() -> String:
	for ip in IP.get_local_addresses():
		if ip.count(".") != 3:
			continue
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172.16."):
			return ip
	return "127.0.0.1"


## Tira alguem da party (so o host). Quem foi removido recebe um aviso antes da desconexao.
func expulsar(quem: int) -> void:
	if not e_host or quem == 1 or not jogadores.has(quem):
		return
	_fora.rpc_id(quem, "Você foi removido da Party pelo host.")
	_derruba_depois(quem)
	jogadores.erase(quem)
	_posicoes.erase(quem)
	_envia_lista()
	lista_mudou.emit()


func _derruba_depois(quem: int) -> void:
	# espera um pouco para o aviso chegar antes de cortar a conexao
	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if _peer != null and multiplayer.get_peers().has(quem):
			_peer.disconnect_peer(quem))


func _envia_lista() -> void:
	_lista.rpc(jogadores)


# ---------------------------------------------------------------- cliente

## Entra numa party pelo codigo. Devolve false se o codigo for invalido.
func entrar(entrada: String) -> bool:
	sair()
	var r: Dictionary = endereco_de(entrada)
	if not r["ok"]:
		estado.emit(r["erro"])
		return false
	var p := ENetMultiplayerPeer.new()
	if p.create_client(r["ip"], r["porta"]) != OK:
		estado.emit("Não consegui preparar a conexão com %s:%d." % [r["ip"], r["porta"]])
		return false
	_liga(p)
	e_host = false
	codigo = codigo_de(r["ip"], r["porta"])
	_entrando = true
	get_tree().create_timer(TEMPO_ENTRADA).timeout.connect(_tempo_entrada.bind(p))
	estado.emit("Procurando a Party em %s:%d..." % [r["ip"], r["porta"]])
	return true


## Se o host nao aceitou a tempo, desiste e avisa. Cobre a party cheia: o ENet recusa o 4o cliente em silencio.
func _tempo_entrada(p: ENetMultiplayerPeer) -> void:
	if _entrando and _peer == p:
		estado.emit("Não consegui entrar: o host não respondeu. A Party pode estar cheia (%d jogadores), o código pode estar errado, ou o host não aceita conexão de fora." % MAX_JOGADORES)
		_limpa()


## Sai da party. Se for o host, a sala fecha e os outros recebem o aviso.
## esperar_envio: o cliente deixa o ultimo estado chegar ao host antes de cortar a conexao.
func sair(esperar_envio: bool = false) -> void:
	if _peer == null and jogadores.is_empty() and codigo == "":
		return
	if esperar_envio and not e_host and _peer != null:
		get_tree().create_timer(0.3).timeout.connect(_limpa_depois.bind(_peer))
		return
	_limpa()


func _limpa_depois(p: ENetMultiplayerPeer) -> void:
	if _peer == p:
		_limpa()


# ---------------------------------------------------------------- ligacao e eventos

func _liga(p: ENetMultiplayerPeer) -> void:
	_peer = p
	multiplayer.multiplayer_peer = p
	if not _ligado:
		_ligado = true
		multiplayer.peer_disconnected.connect(_on_saiu)
		multiplayer.connected_to_server.connect(_on_entrou)
		multiplayer.connection_failed.connect(_on_falhou)
		multiplayer.server_disconnected.connect(_on_servidor_caiu)


func _limpa() -> void:
	_fecha_peer()
	_entrando = false
	e_host = false
	jogadores = {}
	codigo = ""
	mundo_aberto = false
	_posicoes = {}
	lista_mudou.emit()
	saiu.emit()


func _fecha_peer() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _on_entrou() -> void:
	estado.emit("Conectado. Entrando na Party...")
	_pede_entrada.rpc_id(1, meu_nome, meu_uuid, VERSAO)


func _on_falhou() -> void:
	estado.emit("Não consegui entrar. Confira o código e se o host aceita conexão de fora.")
	_limpa()


func _on_servidor_caiu() -> void:
	estado.emit("O host fechou a Party.")
	_limpa()
	encerrou.emit()


func _on_saiu(id: int) -> void:
	if not e_host or not jogadores.has(id):
		return
	var nome: String = str(jogadores[id]["nome"])
	jogadores.erase(id)
	_posicoes.erase(id)
	estado.emit("%s saiu da Party." % nome)
	_envia_lista()
	lista_mudou.emit()


# ---------------------------------------------------------------- mensagens (RPC)

## Cliente pede para entrar. Roda no host.
@rpc("any_peer", "reliable")
func _pede_entrada(nome: String, uuid: String, versao: String) -> void:
	if not e_host:
		return
	var quem: int = multiplayer.get_remote_sender_id()
	if versao != VERSAO:
		_fora.rpc_id(quem, "A versão do seu jogo é diferente da Party.")
		_derruba_depois(quem)
		return
	if jogadores.size() >= MAX_JOGADORES:
		_fora.rpc_id(quem, "A Party está cheia (%d jogadores)." % MAX_JOGADORES)
		_derruba_depois(quem)
		return
	jogadores[quem] = {"nome": _nome_limpo(nome), "uuid": uuid.substr(0, 32)}
	_aceito.rpc_id(quem)
	_envia_lista()
	if mundo_aberto:
		_mundo.rpc_id(quem, _info_para(str(jogadores[quem]["uuid"])))
	lista_mudou.emit()


## Lista de jogadores, enviada pelo host a todos.
@rpc("authority", "reliable")
func _lista(dados: Dictionary) -> void:
	if e_host:
		return
	jogadores = dados
	lista_mudou.emit()


@rpc("authority", "reliable")
func _aceito() -> void:
	_entrando = false
	estado.emit("Você entrou na Party.")


## Aviso de saida forcada (recusa, expulsao ou versao diferente). O cliente sai da party.
@rpc("authority", "reliable")
func _fora(motivo: String) -> void:
	estado.emit(motivo)
	_limpa()


# ---------------------------------------------------------------- mundo (etapa 2)

func _process(dt: float) -> void:
	# o host manda as posicoes dos jogadores 10 vezes por segundo
	if not e_host or codigo == "" or not mundo_aberto:
		return
	_t_pos += dt
	if _t_pos < 0.1:
		return
	_t_pos = 0.0
	_posicoes_todos.rpc(_posicoes)
	posicoes_chegaram.emit(_posicoes)


## Host: abre o mundo para a party. Quem ja esta na party recebe o mundo na hora.
func abrir_mundo() -> void:
	if not e_host:
		return
	mundo_aberto = true
	for id in jogadores:
		if id != 1:
			_mundo.rpc_id(id, _info_para(str(jogadores[id]["uuid"])))


## Host: o mundo foi fechado (saiu para o titulo). Quem estava nele sai do mundo e da party.
func fechar_mundo() -> void:
	if not e_host:
		return
	mundo_aberto = false
	_posicoes = {}
	_mundo_fechou.rpc()


## Mudanca de bloco feita aqui. O host manda para todos; quem nao e host pede ao host, que decide.
func avisa_bloco(x: int, y: int, z: int, id: int) -> void:
	if codigo == "":
		return
	if e_host:
		_bloco_todos.rpc(x, y, z, id)
	else:
		_bloco.rpc_id(1, x, y, z, id)


## Posicao deste jogador. O host guarda a sua; quem nao e host manda ao host.
func envia_posicao(p: Vector3, yaw: float) -> void:
	if codigo == "":
		return
	if e_host:
		_posicoes[1] = [p, yaw]
	else:
		_posicao.rpc_id(1, p, yaw)


## Hora do dia e chuva: so o host manda (o dia e o clima so andam la).
func envia_hora(dia: float, dias: int, chuva: float) -> void:
	if e_host and codigo != "" and mundo_aberto:
		_hora.rpc(dia, dias, chuva)


@rpc("authority", "reliable")
func _mundo(info: Dictionary) -> void:
	if not e_host:
		mundo_chegou.emit(info)


@rpc("authority", "reliable")
func _mundo_fechou() -> void:
	if not e_host:
		estado.emit("O host fechou o mundo.")
		mundo_fechou.emit()


## Cliente pediu um bloco. Roda no host: valida e manda a mudanca pela main (que avisa todos).
@rpc("any_peer", "reliable")
func _bloco(x: int, y: int, z: int, id: int) -> void:
	if not e_host or not mundo_aberto:
		return
	if id < 0 or Blk.is_item(id) or y < 0 or y >= Gen.CH:
		return
	bloco_pedido.emit(x, y, z, id)


@rpc("authority", "reliable")
func _bloco_todos(x: int, y: int, z: int, id: int) -> void:
	if not e_host:
		bloco_chegou.emit(x, y, z, id)


## Posicao de um cliente, roda no host.
@rpc("any_peer", "unreliable")
func _posicao(p: Vector3, yaw: float) -> void:
	if not e_host:
		return
	var quem: int = multiplayer.get_remote_sender_id()
	if jogadores.has(quem):
		_posicoes[quem] = [p, yaw]


@rpc("authority", "unreliable")
func _posicoes_todos(dados: Dictionary) -> void:
	if not e_host:
		posicoes_chegaram.emit(dados)


@rpc("authority", "unreliable")
func _hora(dia: float, dias: int, chuva: float) -> void:
	if not e_host:
		hora_chegou.emit(dia, dias, chuva)


# ---------------------------------------------------------------- criaturas (bichos, monstros, flechas)

## Posicoes dos jogadores (host): {id: [Vector3, yaw]}. O host tambem esta la, com id 1.
func posicoes_atuais() -> Dictionary:
	return _posicoes


## Host: manda o estado das criaturas a todos da party, 10 vezes por segundo. Sem garantia: a proxima logo chega.
func envia_criaturas(b: PackedFloat32Array, m: Array, f: PackedFloat32Array) -> void:
	if codigo == "" or not e_host or not mundo_aberto or jogadores.size() <= 1:
		return
	_criaturas.rpc(b, m, f)


@rpc("authority", "unreliable")
func _criaturas(b: PackedFloat32Array, m: Array, f: PackedFloat32Array) -> void:
	if not e_host:
		criaturas_chegaram.emit(b, m, f)


## Host: um monstro bateu num jogador da party. O id 1 e o proprio host, que sofre direto.
func envia_dano(quem: int, valor: float) -> void:
	if e_host and quem != 1 and jogadores.has(quem):
		_dano.rpc_id(quem, valor)


@rpc("authority", "reliable")
func _dano(valor: float) -> void:
	if not e_host:
		dano_chegou.emit(valor)


## Cliente: bateu num monstro (id dado pelo host) com o olho nessa posicao.
func envia_golpe_monstro(id: int, dano: float, olho: Vector3) -> void:
	if codigo == "" or e_host or _peer == null:
		return
	_golpe_monstro.rpc_id(1, id, dano, olho)


@rpc("any_peer", "reliable")
func _golpe_monstro(id: int, dano: float, olho: Vector3) -> void:
	if not e_host or not mundo_aberto:
		return
	var quem: int = multiplayer.get_remote_sender_id()
	if jogadores.has(quem):
		golpe_monstro_pedido.emit(quem, id, dano, olho)


## Cliente: bateu num bicho (indice dado pelo host) com o olho nessa posicao.
func envia_golpe_bicho(indice: int, dano: float, olho: Vector3) -> void:
	if codigo == "" or e_host or _peer == null:
		return
	_golpe_bicho.rpc_id(1, indice, dano, olho)


@rpc("any_peer", "reliable")
func _golpe_bicho(indice: int, dano: float, olho: Vector3) -> void:
	if not e_host or not mundo_aberto:
		return
	var quem: int = multiplayer.get_remote_sender_id()
	if jogadores.has(quem):
		golpe_bicho_pedido.emit(quem, indice, dano, olho)


## Host: manda a carne e os itens de um bicho a quem o matou.
func envia_recebe(quem: int, carne: int, drops: Array) -> void:
	if e_host and quem != 1 and jogadores.has(quem):
		_recebe.rpc_id(quem, carne, drops)


@rpc("authority", "reliable")
func _recebe(carne: int, drops: Array) -> void:
	if not e_host:
		recebeu_itens.emit(carne, drops)


# ---------------------------------------------------------------- estado de cada jogador (inventario, vida, fome)

## Cliente: manda o proprio estado ao host, que guarda pelo uuid e grava no save do mundo.
func envia_estado(d: Dictionary) -> void:
	if codigo == "" or e_host or _peer == null:
		return
	_estado.rpc_id(1, d)


## Host: guarda o estado de quem mandou. O cliente pode mandar qualquer coisa, entao o host so aceita o formato certo.
@rpc("any_peer", "reliable")
func _estado(d: Dictionary) -> void:
	if not e_host:
		return
	var quem: int = multiplayer.get_remote_sender_id()
	if not jogadores.has(quem):
		return
	estados[str(jogadores[quem]["uuid"])] = estado_limpo(d)


## Estado de um jogador no formato do save (inventario com chaves em texto). Valores fora da faixa sao cortados.
static func estado_limpo(d: Dictionary) -> Dictionary:
	var inv: Dictionary = {}
	var bruto: Variant = d.get("inv", {})
	if bruto is Dictionary:
		for k in bruto:
			if str(k).is_valid_int() and int(k) >= 0 and inv.size() < 200:
				inv[str(int(k))] = clampi(int(bruto[k]), 0, 999)
	var barra: Array = []
	var hot: Variant = d.get("hot", [])
	if hot is Array and hot.size() == 10:
		for v in hot:
			barra.append(int(v))
	# vida e fome vao de 0 a 10 (coracoes e coxas)
	return {
		"inv": inv,
		"hot": barra,
		"vida": clampf(float(d.get("vida", 10.0)), 0.0, 10.0),
		"fome": clampf(float(d.get("fome", 10.0)), 0.0, 10.0),
	}


## Dados do mundo para quem entra, com o estado que o host guardou desse jogador (vazio na primeira vez).
func _info_para(uuid: String) -> Dictionary:
	var info: Dictionary = fonte_mundo.call()
	info["estado"] = estados.get(uuid, {})
	return info


static func _nome_limpo(n: String) -> String:
	var t: String = n.strip_edges().substr(0, 20)
	return t if t != "" else "Jogador"
