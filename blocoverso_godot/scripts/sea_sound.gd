class_name SeaSound
extends Node
## Som do mar, gerado em codigo (sem arquivos de audio): marulho em loop que sobe e desce
## a cada 2 s, estalo curto ao cair na agua, e abafado quando a camera esta debaixo d'agua.

const RATE := 22050
const LOOP_S := 6.0
const BUS := "Mar"

var wash: AudioStreamPlayer
var splash: AudioStreamPlayer
var lp: AudioEffectLowPassFilter


func _ready() -> void:
	_make_bus()
	wash = AudioStreamPlayer.new()
	wash.stream = _wash_stream()
	wash.bus = BUS
	wash.volume_db = -12.0
	add_child(wash)
	wash.play()
	splash = AudioStreamPlayer.new()
	splash.stream = _splash_stream()
	splash.bus = BUS
	add_child(splash)


# barramento proprio com passa-baixa: o som do mar fica abafado debaixo d'agua
func _make_bus() -> void:
	var idx: int = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx, BUS)
	lp = AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(idx, lp)


func set_under(under: bool) -> void:
	lp.cutoff_hz = 700.0 if under else 20000.0
	wash.volume_db = -6.0 if under else -12.0


func play_splash(strength: float) -> void:
	splash.volume_db = lerpf(-18.0, -6.0, strength)
	splash.play()


# marulho: ruido marrom (passa-baixa) com envelope que zera nas pontas, para o loop nao estalar
static func _wash_stream() -> AudioStreamWAV:
	var n: int = int(RATE * LOOP_S)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var y: float = 0.0
	for i in range(n):
		y += 0.06 * (rng.randf_range(-1.0, 1.0) - y)
		var t: float = float(i) / float(n)
		var env: float = sin(PI * t) * sin(PI * t)
		# ondas: a cada 2 s o volume sobe e desce
		var sw: float = 0.7 + 0.3 * sin(TAU * t * 3.0)
		var s: float = clampf(y * 5.0 * env * sw, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	w.data = data
	return w


# estalo: ruido com ataque curto e queda rapida
static func _splash_stream() -> AudioStreamWAV:
	var n: int = int(RATE * 0.9)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var y: float = 0.0
	for i in range(n):
		y += 0.4 * (rng.randf_range(-1.0, 1.0) - y)
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 4.5) * minf(1.0, t * 90.0)
		var s: float = clampf(y * 3.0 * env, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	w.data = data
	return w
