class_name Instalador
extends RefCounted
## Instala, lista e remove versoes do jogo. Nunca mexe na pasta Saves.

const EXES := ["Blocoverso.exe", "Blocoverso.x86_64"]


## Extrai o zip em uma pasta nova. Devolve {ok, erro}.
static func extrai(zip_path: String, destino: String) -> Dictionary:
	var z := ZIPReader.new()
	var err: int = z.open(zip_path)
	if err != OK:
		return {"ok": false, "erro": "não consegui abrir o arquivo baixado (erro %d)" % err}
	DirAccess.make_dir_recursive_absolute(destino)
	for nome in z.get_files():
		if not e_seguro(nome):
			z.close()
			return {"ok": false, "erro": "o arquivo tem um caminho não permitido: %s" % nome}
		var alvo: String = destino + "/" + nome
		if nome.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(alvo)
			continue
		DirAccess.make_dir_recursive_absolute(alvo.get_base_dir())
		var f: FileAccess = FileAccess.open(alvo, FileAccess.WRITE)
		if f == null:
			z.close()
			return {"ok": false, "erro": "não consegui gravar %s" % nome}
		f.store_buffer(z.read_file(nome))
		f.close()
		if OS.get_name() != "Windows":
			# o zip nao guarda a permissao de execucao; sem isso o jogo nao abre no Linux
			FileAccess.set_unix_permissions(alvo, 493)  # 0o755 em decimal: rwxr-xr-x
	z.close()
	return {"ok": true, "erro": ""}


## Caminho de zip sem volta (..), sem barra inicial e sem unidade de disco.
static func e_seguro(nome: String) -> bool:
	return not (nome.begins_with("/") or nome.begins_with("\\") or nome.contains("..") or nome.contains(":") or nome.contains("\\"))


## Apaga uma pasta e tudo dentro dela. So usar em Versions/<versao>.
static func remove_pasta(caminho: String) -> bool:
	var d: DirAccess = DirAccess.open(caminho)
	if d == null:
		return not DirAccess.dir_exists_absolute(caminho)
	d.list_dir_begin()
	var nome: String = d.get_next()
	var ok: bool = true
	while nome != "":
		if nome != "." and nome != "..":
			var sub: String = caminho + "/" + nome
			if d.current_is_dir():
				ok = remove_pasta(sub) and ok
			else:
				ok = (DirAccess.remove_absolute(sub) == OK) and ok
		nome = d.get_next()
	d.list_dir_end()
	return (DirAccess.remove_absolute(caminho) == OK) and ok


## Nomes das versoes instaladas (pastas em Versions/ com um executavel do jogo dentro).
static func instaladas(raiz: String) -> Array:
	var out: Array = []
	var d: DirAccess = DirAccess.open(Caminhos.versoes(raiz))
	if d == null:
		return out
	d.list_dir_begin()
	var nome: String = d.get_next()
	while nome != "":
		if d.current_is_dir() and Versoes.nome_de_pasta_valido(nome):
			for exe in EXES:
				if FileAccess.file_exists(Caminhos.exe_da_versao(raiz, nome, exe)):
					out.append(nome)
					break
		nome = d.get_next()
	d.list_dir_end()
	out.sort_custom(func(a: String, b: String) -> bool: return Versoes.compara(a, b) < 0)
	return out


## Formato de save mais novo ja usado pelas versoes do jogo. 0 se nunca jogou.
static func formato_saves_usado(raiz: String) -> int:
	var arq: String = Caminhos.saves(raiz) + "/formato.json"
	if not FileAccess.file_exists(arq):
		return 0
	var f: FileAccess = FileAccess.open(arq, FileAccess.READ)
	var j: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(j) == TYPE_DICTIONARY:
		return int(j.get("formato", 0))
	return 0


## Guarda o formato mais novo usado. Nunca diminui.
static func grava_formato_saves(raiz: String, formato: int) -> void:
	if formato <= formato_saves_usado(raiz):
		return
	var f: FileAccess = FileAccess.open(Caminhos.saves(raiz) + "/formato.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"formato": formato}))
		f.close()
