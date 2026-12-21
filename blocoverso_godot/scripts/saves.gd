class_name Saves
extends RefCounted
## Mundos salvos. Cada mundo tem um arquivo JSON em user://mundos/ (edicoes, inventario, barra).
## O indice guarda nome, semente e a ultima vez que foi jogado. O save antigo (um arquivo so)
## aparece na lista como "Mundo 1", sem perder nada.

const DIR := "user://mundos"
const INDEX := "user://mundos/indice.json"
const LEGACY := "user://blocoverso_godot.json"


## Todos os mundos, do jogado por ultimo para o mais antigo.
static func list() -> Array:
	DirAccess.make_dir_recursive_absolute(DIR)
	var mundos: Array = []
	if FileAccess.file_exists(INDEX):
		mundos = _read(INDEX).get("mundos", [])
	elif FileAccess.file_exists(LEGACY):
		var old: Dictionary = _read(LEGACY)
		mundos = [{"id": "principal", "nome": "Mundo 1", "seed": int(old.get("seed", 0)), "arquivo": LEGACY, "ultimo": 0}]
		_store(mundos)
	mundos.sort_custom(func(a, b) -> bool: return int(a["ultimo"]) > int(b["ultimo"]))
	return mundos


## Cria um mundo vazio na lista e devolve a entrada. Sobrevivencia: sem voar, com fome e inventario vazio no inicio.
static func create(nome: String, seed_val: int, sobrevivencia: bool = false) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(DIR)
	var agora: int = int(Time.get_unix_time_from_system())
	var id: String = "%d%d" % [agora, randi() % 100000]
	var entry: Dictionary = {"id": id, "nome": nome, "seed": seed_val, "arquivo": DIR + "/" + id + ".json", "ultimo": agora, "sobrevivencia": sobrevivencia}
	var mundos: Array = list()
	mundos.append(entry)
	_store(mundos)
	return entry


static func data(entry: Dictionary) -> Dictionary:
	return _read(String(entry["arquivo"]))


## Grava o save do mundo e marca a hora em que foi jogado.
static func write(entry: Dictionary, sd: Dictionary) -> void:
	var f := FileAccess.open(String(entry["arquivo"]), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(sd))
		f.close()
	var mundos: Array = list()
	for m in mundos:
		if m["id"] == entry["id"]:
			m["ultimo"] = int(Time.get_unix_time_from_system())
	_store(mundos)


static func remove(entry: Dictionary) -> void:
	DirAccess.remove_absolute(String(entry["arquivo"]))
	var keep: Array = []
	for m in list():
		if m["id"] != entry["id"]:
			keep.append(m)
	_store(keep)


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
	var f := FileAccess.open(INDEX, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"mundos": mundos}))
		f.close()
