class_name Caminhos
extends RefCounted
## Pastas do Blocoverso no PC e a configuracao do launcher.
## A configuracao fica sempre na pasta padrao, para o launcher achar a raiz mesmo depois de trocada.

const NOME := "Blocoverso"
const VERSAO_LAUNCHER := "0.1"


## Pasta padrao: Blocoverso dentro da pasta do usuario.
static func pasta_padrao() -> String:
	var casa: String = OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME")
	return casa.replace("\\", "/").rstrip("/") + "/" + NOME


static func pasta_config() -> String:
	return pasta_padrao() + "/Launcher"


static func arquivo_config() -> String:
	return pasta_config() + "/config.json"


## Le a configuracao (lista de versoes e pasta do jogo). Sem arquivo, usa os padroes.
static func carrega_config() -> Dictionary:
	var padrao: Dictionary = {"url_lista": "", "raiz": pasta_padrao()}
	if not FileAccess.file_exists(arquivo_config()):
		return padrao
	var f: FileAccess = FileAccess.open(arquivo_config(), FileAccess.READ)
	if f == null:
		return padrao
	var j: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(j) != TYPE_DICTIONARY:
		return padrao
	return {
		"url_lista": str(j.get("url_lista", "")),
		"raiz": str(j.get("raiz", pasta_padrao())),
	}


static func salva_config(cfg: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(pasta_config())
	var f: FileAccess = FileAccess.open(arquivo_config(), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(cfg, "  "))
	f.close()
	return true


static func versoes(raiz: String) -> String:
	return raiz + "/Versions"


static func saves(raiz: String) -> String:
	return raiz + "/Saves"


static func capturas(raiz: String) -> String:
	return raiz + "/Screenshots"


static func ajustes(raiz: String) -> String:
	return raiz + "/Settings"


static func launcher(raiz: String) -> String:
	return raiz + "/Launcher"


static func downloads(raiz: String) -> String:
	return raiz + "/Launcher/downloads"


## Cria as pastas da raiz que faltam. Devolve false se nao deu (sem permissao, por exemplo).
static func garante_pastas(raiz: String) -> bool:
	for p in [raiz, versoes(raiz), saves(raiz), capturas(raiz), ajustes(raiz), launcher(raiz), downloads(raiz)]:
		if DirAccess.make_dir_recursive_absolute(p) != OK:
			return false
	return true


## Pasta da versao instalada.
static func pasta_versao(raiz: String, versao: String) -> String:
	return versoes(raiz) + "/" + versao


## Executavel do jogo dentro da pasta da versao.
static func exe_da_versao(raiz: String, versao: String, exe: String) -> String:
	return pasta_versao(raiz, versao) + "/" + exe
