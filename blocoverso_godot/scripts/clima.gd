class_name Clima
extends RefCounted
## Clima: o tempo limpo e a chuva se revezam sozinhos, com duracao sorteada. Chuva ou neve
## aparecem conforme o bioma (quem decide isso e a cena principal).
## forca vai de 0 (limpo) a 1 (chuva cheia), com transicao suave para a chuva nao aparecer de repente.

const LIMPO_MIN := 200.0   # segundos de tempo limpo
const LIMPO_MAX := 400.0
const CHUVA_MIN := 80.0    # segundos de chuva
const CHUVA_MAX := 170.0
const TRANSICAO := 8.0     # segundos para a chuva chegar (ou ir embora) por inteiro

var chovendo: bool = false
var forca: float = 0.0
var _tempo: float = 0.0


func _init() -> void:
	reiniciar()


## Volta ao comeco: tempo limpo, com um primeiro intervalo mais curto para a chuva aparecer logo.
func reiniciar() -> void:
	chovendo = false
	forca = 0.0
	_tempo = randf_range(LIMPO_MIN, LIMPO_MAX) * 0.5


func update(dt: float) -> void:
	_tempo -= dt
	if _tempo <= 0.0:
		chovendo = not chovendo
		_tempo = randf_range(CHUVA_MIN, CHUVA_MAX) if chovendo else randf_range(LIMPO_MIN, LIMPO_MAX)
	forca = move_toward(forca, 1.0 if chovendo else 0.0, dt / TRANSICAO)
