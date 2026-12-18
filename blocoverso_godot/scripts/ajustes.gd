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


static func carregar() -> void:
	if FileAccess.file_exists(ARQ):
		var f := FileAccess.open(ARQ, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(d) == TYPE_DICTIONARY:
				agua = clampi(int(d.get("agua", 1)), 0, 2)
				som = clampi(int(d.get("som", SOM_PADRAO)), 0, 3)
	aplicar_som()


static func salvar() -> void:
	var f := FileAccess.open(ARQ, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"agua": agua, "som": som}))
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
