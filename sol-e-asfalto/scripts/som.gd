extends Node
## Sons: efeitos 2D/3D em piscina, radios do carro e ambiente (mar, cidade, chuva).

const RADIOS := [["Onda Mansa 88.1", "radio_onda"], ["Dendê FM 97.7", "radio_dende"], ["Sucata FM 103.3", "radio_sucata"], ["Rádio desligado", ""]]
const LACOS := ["motor", "motor_moto", "motor_grave", "pneu", "sirene", "mar", "cidade", "chuva"]

var _c := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var musica := AudioStreamPlayer.new()
var radio := randi() % 2
var no_carro := false
var amb := {}
var _vm := 0.7


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus()
	AudioServer.set_bus_name(1, "Musica")
	for _k in 22:
		var a := AudioStreamPlayer3D.new()
		a.max_distance = 170.0
		a.unit_size = 12.0
		add_child(a)
		_p3.append(a)
	for _k in 8:
		var b := AudioStreamPlayer.new()
		add_child(b)
		_p2.append(b)
	musica.bus = "Musica"
	add_child(musica)
	for n: String in ["mar", "cidade", "chuva"]:
		var p := AudioStreamPlayer.new()
		p.stream = som(n)
		p.volume_db = -80.0
		add_child(p)
		amb[n] = p


func som(n: String) -> AudioStream:
	if not _c.has(n):
		var ogg := "res://audio/%s.ogg" % n
		var s: AudioStream = load(ogg if ResourceLoader.exists(ogg) else "res://audio/%s.wav" % n)
		if s is AudioStreamOggVorbis:
			s.loop = true
		elif s is AudioStreamWAV and n in LACOS:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		_c[n] = s
	return _c[n]


func tocar(n: String, db := 0.0, tom := 1.0) -> void:
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % _p2.size()
	p.stream = som(n)
	p.volume_db = db
	p.pitch_scale = tom
	p.play()


func em(n: String, pos: Vector3, db := 0.0, tom := 1.0, tam := 12.0) -> void:
	var c := get_viewport().get_camera_3d()
	if c and c.global_position.distance_to(pos) > 165.0:
		return
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % _p3.size()
	p.stream = som(n)
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = maxf(0.05, tom)
	p.unit_size = tam
	p.play()


func fonte(n: String, pai: Node3D, tam: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = som(n)
	p.unit_size = tam
	p.max_distance = 170.0
	pai.add_child(p)
	return p


func volume_musica(v: float) -> void:
	_vm = v
	AudioServer.set_bus_volume_db(1, linear_to_db(maxf(v * 0.75, 0.0001)))


func tema(liga: bool) -> void:
	if liga:
		musica.stream = som("tema")
		musica.volume_db = -3.0
		musica.play()
	elif not no_carro:
		musica.stop()


func radio_ligada(v: bool) -> void:
	no_carro = v
	if not v:
		musica.stop()
		return
	_sintonizar(false)


func trocar_radio() -> void:
	radio = (radio + 1) % RADIOS.size()
	_sintonizar(true)


func _sintonizar(mostra: bool) -> void:
	var r: Array = RADIOS[radio]
	if r[1] == "":
		musica.stop()
	else:
		musica.stream = som(r[1])
		musica.volume_db = -5.0
		musica.play(fmod(Time.get_ticks_msec() * 0.001, 38.0))
	if mostra or true:
		Jogo.hud.nome_radio(r[0])


func ambiente(dt: float) -> void:
	var j := Jogo.jogador
	if j == null or Jogo.clima == null:
		return
	var p := Cidade.unwarp(Vector2(j.global_position.x, j.global_position.z))
	var l := Cidade.limite()
	var d := minf(absf(l.end.y + 40.0 - p.y), minf(absf(p.x - l.position.x + 45.0), absf(l.end.x + 35.0 - p.x)))
	var mar := clampf(1.0 - d / 150.0, 0.0, 1.0)
	var ab := 0.55 if j.carro else 1.0
	_vai("mar", mar * 0.6 * ab, dt)
	_vai("cidade", (1.0 - mar * 0.6) * 0.4 * ab, dt)
	_vai("chuva", Jogo.clima.chuva * 0.7 * ab, dt)


func _vai(n: String, v: float, dt: float) -> void:
	var p: AudioStreamPlayer = amb[n]
	var a := lerpf(db_to_linear(p.volume_db), v, 1.0 - exp(-dt * 2.0))
	p.volume_db = linear_to_db(maxf(a, 0.0001))
	if a > 0.005 and not p.playing:
		p.play()
	elif a <= 0.004 and p.playing:
		p.stop()


func _process(dt: float) -> void:
	if Jogo.jogando:
		ambiente(dt)
