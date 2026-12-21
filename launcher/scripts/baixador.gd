class_name Baixador
extends Node
## Baixa um arquivo com progresso, tenta de novo se a rede falhar e confere o sha256 no fim.
## O arquivo so vira o destino final depois de conferido. Nunca fica meio baixado com nome final.

signal progresso(fracao: float, texto: String)
signal terminou(ok: bool, erro: String)

var _req: HTTPRequest
var _url: String = ""
var _destino: String = ""
var _parcial: String = ""
var _sha: String = ""
var _max: int = 3
var _n: int = 0
var _ativo: bool = false


func _ready() -> void:
	_req = HTTPRequest.new()
	_req.timeout = 60.0
	add_child(_req)
	_req.request_completed.connect(_ao_concluir)


func baixando() -> bool:
	return _ativo


## Inicia o download. Quando termina, emite terminou(ok, erro).
func baixa(url: String, destino: String, sha256: String, tentativas: int = 3) -> void:
	_url = url
	_destino = destino
	_parcial = destino + ".part"
	_sha = sha256.to_lower()
	_max = maxi(1, tentativas)
	_n = 0
	_ativo = true
	DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
	_tenta()


func cancela() -> void:
	if _ativo:
		_ativo = false
		_req.cancel_request()
		terminou.emit(false, "Download cancelado.")


func _tenta() -> void:
	_n += 1
	_req.download_file = _parcial
	var err: int = _req.request(_url)
	if err != OK:
		_falhou("não consegui começar o download (erro %d)" % err)


func _ao_concluir(resultado: int, codigo: int, _cabecalhos: PackedStringArray, _corpo: PackedByteArray) -> void:
	if not _ativo:
		return
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		_falhou("falha na rede (resultado %d, HTTP %d)" % [resultado, codigo])
		return
	var sha: String = FileAccess.get_sha256(_parcial)
	if sha != _sha:
		DirAccess.remove_absolute(_parcial)
		_falhou("o arquivo baixado não confere (sha256 diferente)")
		return
	if FileAccess.file_exists(_destino):
		DirAccess.remove_absolute(_destino)
	DirAccess.rename_absolute(_parcial, _destino)
	_ativo = false
	terminou.emit(true, "")


func _falhou(motivo: String) -> void:
	if _n >= _max:
		_ativo = false
		if FileAccess.file_exists(_parcial):
			DirAccess.remove_absolute(_parcial)
		terminou.emit(false, "%s. Depois de %d tentativas." % [motivo, _max])
		return
	progresso.emit(0.0, "%s. Tentando de novo (%d de %d)..." % [motivo, _n + 1, _max])
	await get_tree().create_timer(2.0 * _n).timeout
	if _ativo:
		_tenta()


func _process(_dt: float) -> void:
	if not _ativo:
		return
	var total: int = _req.get_body_size()
	var feito: int = _req.get_downloaded_bytes()
	if total > 0:
		progresso.emit(float(feito) / float(total), "Baixando: %s de %s" % [_mb(feito), _mb(total)])
	elif feito > 0:
		progresso.emit(0.0, "Baixando: %s" % _mb(feito))


static func _mb(n: int) -> String:
	return "%.1f MB" % (float(n) / 1048576.0)
