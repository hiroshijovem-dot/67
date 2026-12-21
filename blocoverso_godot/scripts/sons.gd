class_name Sons
extends Node
## Efeitos sonoros gerados em codigo (sem arquivos de audio), no mesmo jeito do som do mar:
## quebrar (timbre por material), colocar, comer, apanhar, passos, golpe e morte de bicho.
## Tocam no barramento principal, entao respeitam o volume escolhido nos ajustes.

const RATE := 22050
const POOL := 8

var _players: Array = []
var _proximo: int = 0
var _streams: Dictionary = {}


func _ready() -> void:
	for i in range(POOL):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


## Toca um efeito pelo nome. vol_db: ganho do efeito; tom: variacao de altura (1.0 = normal).
func toca(nome: String, vol_db: float = 0.0, tom: float = 1.0) -> void:
	if not _streams.has(nome):
		_streams[nome] = Sons._gera(nome)
	var p: AudioStreamPlayer = _players[_proximo]
	_proximo = (_proximo + 1) % POOL
	p.stream = _streams[nome]
	p.volume_db = vol_db
	p.pitch_scale = tom
	p.play()


## Efeito de quebrar de acordo com o material do bloco.
static func quebra_de(id: int) -> String:
	if id == Blk.LEAVES or id == Blk.PINE or id == Blk.ALGA:
		return "folha"
	if id == Blk.GLASS or id == Blk.LAMP:
		return "vidro"
	if id == Blk.LOG or id == Blk.PLANKS or id == Blk.CACTUS:
		return "madeira"
	if id == Blk.DIRT or id == Blk.GRASS or id == Blk.SAND or id == Blk.SANDW or id == Blk.SNOW or id == Blk.GRAVEL or id == Blk.MOONDUST:
		return "terra"
	return "pedra"


static func _gera(nome: String) -> AudioStreamWAV:
	match nome:
		"pedra":
			return _wav(_soma(_ruido(0.09, 60.0, 0.9, 0.9, 1), _tom(0.06, 1800.0, 900.0, 40.0, 0.25)))
		"terra":
			return _wav(_soma(_ruido(0.14, 30.0, 0.8, 0.12, 2), _tom(0.12, 160.0, 70.0, 25.0, 0.4)))
		"madeira":
			return _wav(_soma(_tom(0.15, 420.0, 300.0, 22.0, 0.55), _ruido(0.05, 80.0, 0.4, 0.5, 3)))
		"folha":
			return _wav(_ruido(0.28, 12.0, 0.6, 0.35, 4))
		"vidro":
			return _wav(_soma(_tom(0.35, 2600.0, 2400.0, 9.0, 0.3), _tom(0.35, 3900.0, 3700.0, 11.0, 0.15)))
		"toc":
			return _wav(_tom(0.07, 320.0, 240.0, 45.0, 0.6))
		"pop":
			return _wav(_tom(0.12, 620.0, 980.0, 25.0, 0.5))
		"mordida":
			return _wav(_ruido(0.12, 22.0, 0.9, 0.5, 5))
		"dano":
			return _wav(_tom(0.28, 320.0, 120.0, 7.0, 0.7))
		"passo":
			return _wav(_ruido(0.06, 55.0, 0.35, 0.2, 7))
		"golpe":
			return _wav(_soma(_ruido(0.08, 40.0, 0.8, 0.6, 8), _tom(0.1, 260.0, 180.0, 30.0, 0.4)))
		"morte":
			return _wav(_soma(_tom(0.5, 380.0, 90.0, 5.0, 0.55), _ruido(0.25, 10.0, 0.45, 0.3, 9)))
	return _wav(PackedFloat32Array())


## Converte amostras (-1..1) em WAV de 16 bits, mono, sem loop.
static func _wav(amostras: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(amostras.size() * 2)
	for i in range(amostras.size()):
		data.encode_s16(i * 2, int(clampf(amostras[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	w.data = data
	return w


## Tom senoidal que desliza de f0 a f1 e some com um decaimento exponencial.
static func _tom(dur: float, f0: float, f1: float, decai: float, amp: float) -> PackedFloat32Array:
	var n: int = int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var fase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(RATE)
		var f: float = lerpf(f0, f1, float(i) / float(maxi(n - 1, 1)))
		fase += TAU * f / float(RATE)
		out[i] = sin(fase) * exp(-t * decai) * amp
	return out


## Ruido com ataque curto e queda; "suave" perto de 0 deixa o ruido mais grave (passa-baixa simples).
static func _ruido(dur: float, decai: float, amp: float, suave: float, semente: int) -> PackedFloat32Array:
	var n: int = int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var y: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(RATE)
		y += suave * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * exp(-t * decai) * minf(1.0, t * 400.0) * amp
	return out


static func _soma(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var n: int = maxi(a.size(), b.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var v: float = 0.0
		if i < a.size():
			v += a[i]
		if i < b.size():
			v += b[i]
		out[i] = v
	return out
