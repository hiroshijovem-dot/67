class_name Versoes
extends RefCounted
## Le a lista de versoes (JSON) e valida cada entrada. Entrada invalida e descartada, nao derruba a lista.

const EXE_PADRAO_WINDOWS := "Blocoverso.exe"
const EXE_PADRAO_LINUX := "Blocoverso.x86_64"
## url de uma versao que ja vem dentro do launcher: nao baixa nada, usa o zip embutido
const URL_EMBUTIDA := "embutido"


## Devolve {ok, erro, versoes: Array[Dictionary], novidades: Array[Dictionary], descartadas: int}.
static func le(texto: String) -> Dictionary:
	var j: Variant = JSON.parse_string(texto)
	if typeof(j) != TYPE_DICTIONARY:
		return {"ok": false, "erro": "A lista não é um JSON válido."}
	var bruto: Variant = j.get("versoes", null)
	if not (bruto is Array):
		return {"ok": false, "erro": "A lista não tem o campo 'versoes'."}
	var boas: Array = []
	var descartadas: int = 0
	for v in bruto:
		var item: Dictionary = valida(v)
		if item.is_empty():
			descartadas += 1
		else:
			boas.append(item)
	var novidades: Array = []
	var nov: Variant = j.get("novidades", [])
	if nov is Array:
		for n in nov:
			if n is Dictionary:
				novidades.append({
					"titulo": str(n.get("titulo", "")),
					"data": str(n.get("data", "")),
					"texto": str(n.get("texto", "")),
				})
	return {"ok": true, "erro": "", "versoes": boas, "novidades": novidades, "descartadas": descartadas}


## Uma entrada da lista, ou {} se estiver faltando algo essencial ou for insegura.
static func valida(d: Variant) -> Dictionary:
	if not (d is Dictionary):
		return {}
	var versao: String = str(d.get("versao", ""))
	if not nome_de_pasta_valido(versao):
		return {}
	var url: String = str(d.get("url", ""))
	if not (url.begins_with("https://") or url.begins_with("http://") or url == URL_EMBUTIDA):
		return {}
	var sha: String = str(d.get("sha256", "")).to_lower()
	if not e_sha256(sha):
		return {}
	var exe: String = str(d.get("exe", EXE_PADRAO_WINDOWS))
	if exe.contains("/") or exe.contains("\\") or exe.contains(".."):
		return {}
	return {
		"versao": versao,
		"nome": str(d.get("nome", "Blocoverso " + versao)),
		"url": url,
		"sha256": sha,
		"exe": exe,
		"formato_saves": int(d.get("formato_saves", 1)),
		"tamanho": int(d.get("tamanho", 0)),
	}


## So letras, numeros, ponto, traco e sublinhado: vira nome de pasta sem risco.
static func nome_de_pasta_valido(s: String) -> bool:
	if s.is_empty() or s.length() > 32 or s == "." or s == "..":
		return false
	var rx := RegEx.new()
	rx.compile("^[0-9A-Za-z._-]+$")
	return rx.search(s) != null


static func e_sha256(s: String) -> bool:
	if s.length() != 64:
		return false
	var rx := RegEx.new()
	rx.compile("^[0-9a-f]{64}$")
	return rx.search(s) != null


## Compara versoes como 0.5, 0.5.1 ou 1.10. Devolve -1, 0 ou 1.
static func compara(a: String, b: String) -> int:
	var pa: PackedStringArray = a.split(".")
	var pb: PackedStringArray = b.split(".")
	for i in range(maxi(pa.size(), pb.size())):
		var na: int = int(pa[i]) if i < pa.size() and pa[i].is_valid_int() else 0
		var nb: int = int(pb[i]) if i < pb.size() and pb[i].is_valid_int() else 0
		if na != nb:
			return -1 if na < nb else 1
	return 0


## A versao mais nova da lista, ou "" se a lista estiver vazia.
static func mais_nova(lista: Array) -> String:
	var melhor: String = ""
	for v in lista:
		if melhor == "" or compara(str(v["versao"]), melhor) > 0:
			melhor = str(v["versao"])
	return melhor
