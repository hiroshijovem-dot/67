class_name Ajustes
extends RefCounted
## Ajustes do jogo, guardados em user://ajustes.json: qualidade da agua e volume do som.
## Qualidade baixa desliga o que mais pesa na placa (marolas e bolhas) e encurta o detalhe fino.

const ARQ := "user://ajustes.json"
const NOMES := ["Baixa", "Média", "Alta"]
const SOM_NOMES := ["Alto", "Médio", "Baixo", "Mudo"]
## volume do barramento principal (dB) para cada nivel de som
const SOM_DB := [0.0, -8.0, -16.0, -80.0]
## padrao: Baixo (o som do mar estava alto demais)
const SOM_PADRAO := 2

## 0 = baixa, 1 = media, 2 = alta
static var agua: int = 1
## 0 = alto, 1 = medio, 2 = baixo, 3 = mudo
static var som: int = SOM_PADRAO
## otimizacao, escolhida pelo jogador no menu de opcoes
const DIST_NOMES := ["Perto", "Médio", "Longe"]
## raio de chunks desenhados para cada distancia
const DIST_RD := [2, 3, 4]
const FPS_NOMES := ["30", "60", "Sem limite"]
const FPS_VALOR := [30, 60, 0]
## 0 = perto, 1 = medio, 2 = longe (padrao: longe, como antes)
static var distancia: int = 2
## 0 = 30 FPS, 1 = 60 FPS, 2 = sem limite (padrao, como antes)
static var fps: int = 2
## 0 = nuvens ligadas, 1 = desligadas
static var nuvens: int = 0
## controles de toque: 0 = automatico (liga sozinho no celular), 1 = ligado, 2 = desligado
const TOQUE_NOMES := ["Automático", "Ligado", "Desligado"]
static var toque: int = 0
## true quando o aparelho e de toque (ver Toque.detectado); definido ao carregar
static var _auto_toque: bool = false


static func carregar() -> void:
	_auto_toque = Toque.detectado()
	if (_auto_toque or OS.has_feature("web")) and not FileAccess.file_exists(ARQ):
		# primeira vez no celular: ja comeca com a configuracao leve
		agua = 0
		distancia = 0
		nuvens = 1
		fps = 0
	if FileAccess.file_exists(ARQ):
		var f := FileAccess.open(ARQ, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(d) == TYPE_DICTIONARY:
				agua = clampi(int(d.get("agua", 1)), 0, 2)
				som = clampi(int(d.get("som", SOM_PADRAO)), 0, 3)
				distancia = clampi(int(d.get("distancia", 2)), 0, 2)
				fps = clampi(int(d.get("fps", 2)), 0, 2)
				nuvens = clampi(int(d.get("nuvens", 0)), 0, 1)
				toque = clampi(int(d.get("toque", 0)), 0, 2)
	# navegador (celular principalmente): sem threads e com a tela cheia de pixels, o jogo fica pesado.
	# Sempre no modo leve: raio "Perto", agua simples e sem nuvens.
	if OS.has_feature("web"):
		distancia = 0
		agua = 0
		nuvens = 1
	aplicar_som()
	aplicar_fps()


static func salvar() -> void:
	var f := FileAccess.open(ARQ, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"agua": agua, "som": som, "distancia": distancia, "fps": fps, "nuvens": nuvens, "toque": toque}))
		f.close()


## Leva o volume escolhido para o barramento principal do audio.
static func aplicar_som() -> void:
	AudioServer.set_bus_volume_db(0, SOM_DB[som])


## Passa para o proximo nivel de som, aplica e guarda.
static func girar_som() -> void:
	som = (som + 1) % 4
	aplicar_som()
	salvar()


static func nome_som() -> String:
	return SOM_NOMES[som]


## Parametros do shader da agua para o nivel atual:
## lod_near = distancia (blocos) em que o detalhe fino da onda some;
## lod_chop = distancia das marolas (0 = desligadas);
## bubbles = bolhas da arrebentacao (1 = ligadas).
static func agua_params() -> Dictionary:
	match agua:
		0:
			return {"lod_near": 16.0, "lod_chop": 0.0, "bubbles": 0.0}
		2:
			return {"lod_near": 44.0, "lod_chop": 28.0, "bubbles": 1.0}
	return {"lod_near": 30.0, "lod_chop": 18.0, "bubbles": 1.0}


static func nome_agua() -> String:
	return NOMES[agua]


## Limite de quadros por segundo escolhido (0 = sem limite).
static func aplicar_fps() -> void:
	Engine.max_fps = FPS_VALOR[fps]


static func girar_distancia() -> void:
	distancia = (distancia + 1) % 3
	salvar()


static func girar_fps() -> void:
	fps = (fps + 1) % 3
	aplicar_fps()
	salvar()


static func girar_nuvens() -> void:
	nuvens = (nuvens + 1) % 2
	salvar()


## Raio de chunks desenhados para a distancia escolhida.
static func rd() -> int:
	return DIST_RD[distancia]


static func nome_distancia() -> String:
	return DIST_NOMES[distancia]


static func nome_fps() -> String:
	return FPS_NOMES[fps]


static func nome_nuvens() -> String:
	return "Ligadas" if nuvens == 0 else "Desligadas"


## Controles de toque em uso agora: ligado, ou automatico num aparelho de toque.
static func toque_ativo() -> bool:
	return toque == 1 or (toque == 0 and _auto_toque)


static func girar_toque() -> void:
	toque = (toque + 1) % 3
	salvar()


static func nome_toque() -> String:
	return TOQUE_NOMES[toque]

