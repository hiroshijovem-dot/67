class_name Remotos
extends Node3D
## Os outros jogadores do mundo da party: um Steve com o nome em cima. Recebem a posicao do host
## e andam suave ate ela. Existem so enquanto o mundo esta aberto.

const SteveScript = preload("res://scripts/steve.gd")

## peer_id -> {"steve": Node3D, "pos": Vector3 (onde esta), "alvo": Vector3 (onde deve estar), "yaw": float}
var nos: Dictionary = {}


## dados: peer_id -> [Vector3, yaw]. nomes: peer_id -> {"nome": ...}. meu_id: o id deste jogador (nao se mostra).
func atualizar(dados: Dictionary, nomes: Dictionary, meu_id: int) -> void:
	for id in nos.keys():
		if not dados.has(id) or id == meu_id:
			nos[id]["steve"].queue_free()
			nos.erase(id)
	for id in dados:
		if id == meu_id:
			continue
		if not nos.has(id):
			var nome: String = String(nomes.get(id, {}).get("nome", "Jogador"))
			nos[id] = _cria(nome, dados[id][0])
		nos[id]["alvo"] = dados[id][0]
		nos[id]["yaw"] = float(dados[id][1])


func _cria(nome: String, p: Vector3) -> Dictionary:
	var steve = SteveScript.new()
	add_child(steve)
	var rotulo := Label3D.new()
	rotulo.text = nome
	rotulo.font_size = 32
	rotulo.pixel_size = 0.01
	rotulo.outline_size = 8
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.position = Vector3(0.0, 2.1, 0.0)
	steve.add_child(rotulo)
	return {"steve": steve, "pos": p, "alvo": p, "yaw": 0.0}


func _process(dt: float) -> void:
	for id in nos:
		var n: Dictionary = nos[id]
		var antes: Vector3 = n["pos"]
		var nova: Vector3 = antes.lerp(n["alvo"], clampf(dt * 12.0, 0.0, 1.0))
		var anda: float = (nova - antes).length() / maxf(dt, 0.0001)
		n["pos"] = nova
		n["steve"].atualizar(dt, nova.x, nova.y, nova.z, n["yaw"], 0.0, anda, true)
