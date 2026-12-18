class_name Ajustes
extends RefCounted
## Ajustes do jogo, guardados em user://ajustes.json. Hoje: qualidade da agua.
## Qualidade baixa desliga o que mais pesa na placa (marolas e bolhas) e encurta o detalhe fino.

const ARQ := "user://ajustes.json"
const NOMES := ["Baixa", "Média", "Alta"]

## 0 = baixa, 1 = media, 2 = alta
static var agua: int = 1


static func carregar() -> void:
	if not FileAccess.file_exists(ARQ):
		return
	var f := FileAccess.open(ARQ, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY:
		agua = clampi(int(d.get("agua", 1)), 0, 2)


static func salvar() -> void:
	var f := FileAccess.open(ARQ, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"agua": agua}))
		f.close()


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
