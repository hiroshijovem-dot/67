class_name Saves
extends RefCounted
## Mundos salvos. Cada mundo tem um arquivo JSON na pasta de saves (edicoes, inventario, barra).
## Pasta padrao: user://mundos. O launcher passa --pasta-saves=<caminho> para os mundos serem compartilhados entre versoes.
## O indice guarda nome, semente e a ultima vez que foi jogado. O save antigo (um arquivo so)
## aparece na lista como "Mundo 1", sem perder nada.

const PASTA_PADRAO := "user://mundos"
const LEGACY := "user://blocoverso_godot.json"


## Pasta dos mundos. --pasta-saves=<caminho> troca a padrao.
static func pasta() -> String:
	for a in OS.get_cmdline_args():
		if a.begins_with("--pasta-saves="):
			var p: String = a.trim_prefix("--pasta-saves=").replace("\\", "/").rstrip("/")
			if p != "":
				return p
	return PASTA_PADRAO


static func _indice() -> String:
	return pasta() + "/indice.json"


## Caminho real do arquivo de um mundo. Vale so o nome: a pasta vem de pasta(), assim a pasta de saves pode ser movida.
## O save antigo (LEGACY) e arquivos fora da pasta de mundos continuam onde estao.
static func _arquivo(entry: Dictionary) -> String:
	var a: String = String(entry["arquivo"])
	if a == LEGACY or not (a.begins_with(PASTA_PADRAO + "/") or not a.contains("/")):
		return a
	return pasta() + "/" + a.get_file()


## Todos os mundos, do jogado por ultimo para o mais antigo.
static func list() -> Array:
	DirAccess.make_dir_recursive_absolute(pasta())
	var mundos: Array = []
	if FileAccess.file_exists(_indice()):
		mundos = _read(_indice()).get("mundos", [])
	elif FileAccess.file_exists(LEGACY):
		var old: Dictionary = _read(LEGACY)
		mundos = [{"id": "principal", "nome": "Mundo 1", "seed": int(old.get("seed", 0)), "arquivo": LEGACY, "ultimo": 0}]
		_store(mundos)
	mundos.sort_custom(func(a, b) -> bool: return int(a["ultimo"]) > int(b["ultimo"]))
	return mundos


## Cria um mundo vazio na lista e devolve a entrada. Sobrevivencia: sem voar, com fome e inventario vazio no inicio.
static func create(nome: String, seed_val: int, sobrevivencia: bool = false) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(pasta())
	var agora: int = int(Time.get_unix_time_from_system())
	var id: String = "%d%d" % [agora, randi() % 100000]
	var entry: Dictionary = {"id": id, "nome": nome, "seed": seed_val, "arquivo": id + ".json", "ultimo": agora, "sobrevivencia": sobrevivencia}
	var mundos: Array = list()
	mundos.append(entry)
	_store(mundos)
	return entry


static func data(entry: Dictionary) -> Dictionary:
	return _read(_arquivo(entry))


## Grava o save do mundo e marca a hora em que foi jogado.
static func write(entry: Dictionary, sd: Dictionary) -> void:
	var f := FileAccess.open(_arquivo(entry), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(sd))
		f.close()
	var mundos: Array = list()
	for m in mundos:
		if m["id"] == entry["id"]:
			m["ultimo"] = int(Time.get_unix_time_from_system())
	_store(mundos)


static func remove(entry: Dictionary) -> void:
	limpa_chunks(entry)
	DirAccess.remove_absolute(_arquivo(entry))
	var keep: Array = []
	for m in list():
		if m["id"] != entry["id"]:
			keep.append(m)
	_store(keep)


## Pasta dos blocos alterados do mundo: um arquivo JSON por chunk (cx,cz) que tem edicoes.
static func _pasta_chunks(entry: Dictionary) -> String:
	return pasta() + "/" + String(entry["id"]) + "_blocos"


static func _arquivo_chunk(entry: Dictionary, ck: String) -> String:
	return _pasta_chunks(entry) + "/" + ck.replace(",", "_") + ".json"


## Grava as edicoes de um chunk. Sem edicoes, apaga o arquivo (o chunk voltou ao terreno original).
static func write_chunk(entry: Dictionary, ck: String, dados: Dictionary) -> void:
	var arq: String = _arquivo_chunk(entry, ck)
	if dados.is_empty():
		if FileAccess.file_exists(arq):
			DirAccess.remove_absolute(arq)
		return
	DirAccess.make_dir_recursive_absolute(_pasta_chunks(entry))
	var f := FileAccess.open(arq, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(dados))
		f.close()


## Le todos os chunks com edicoes: chave "cx,cz" -> {indice: id}.
static func load_chunks(entry: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var pasta_c: String = _pasta_chunks(entry)
	if not DirAccess.dir_exists_absolute(pasta_c):
		return out
	var d := DirAccess.open(pasta_c)
	if d == null:
		return out
	for nome in d.get_files():
		if not nome.ends_with(".json"):
			continue
		var raw: Dictionary = _read(pasta_c + "/" + nome)
		var inner: Dictionary = {}
		for ik in raw:
			inner[int(ik)] = int(raw[ik])
		out[nome.trim_suffix(".json").replace("_", ",")] = inner
	return out


## Apaga todos os blocos alterados do mundo (usado ao trocar de layout ou ao remover o mundo).
static func limpa_chunks(entry: Dictionary) -> void:
	var pasta_c: String = _pasta_chunks(entry)
	if not DirAccess.dir_exists_absolute(pasta_c):
		return
	var d := DirAccess.open(pasta_c)
	if d != null:
		for nome in d.get_files():
			DirAccess.remove_absolute(pasta_c + "/" + nome)
	DirAccess.remove_absolute(pasta_c)


## Texto digitado vira semente: numero vai direto, palavra vira um numero fixo, vazio = aleatoria.
static func seed_from_text(t: String) -> int:
	var s: String = t.strip_edges()
	if s == "":
		randomize()
		return randi() % 1000000000
	if s.is_valid_int():
		return absi(s.to_int()) % 1000000000
	return (s.hash() & 0x7fffffff) % 1000000000


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


static func _store(mundos: Array) -> void:
	var f := FileAccess.open(_indice(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"mundos": mundos}))
		f.close()
