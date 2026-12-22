class_name Item
extends Node3D
## Coisa que se pega passando por cima: dinheiro, vida, colete, municao, caju dourado.

var tipo := "grana"
var valor := 20
var tempo := 0.0
var dura := 40.0
var ao_pegar := Callable()
var mi := MeshInstance3D.new()


static func soltar(pai: Node, tipo_: String, valor_: int, p: Vector3, dura_ := 40.0) -> Item:
	var i := Item.new()
	i.tipo = tipo_
	i.valor = valor_
	i.dura = dura_
	pai.add_child(i)
	i.global_position = p
	return i


func _ready() -> void:
	var m := Malha.new()
	m.extra = Vector2(0.4, 0)
	match tipo:
		"grana":
			for k in 3:
				m.xf = Transform3D(Basis(Vector3.UP, k * 0.5), Vector3(0, 0.3 + k * 0.07, 0))
				m.caixa(Vector3.ZERO, Vector3(0.34, 0.05, 0.18), Color(0.55, 0.78, 0.45, 0.8), 7)
				m.caixa(Vector3(0, -0.002, 0), Vector3(0.07, 0.055, 0.19), Color(0.95, 0.9, 0.7, 0.8), 7)
		"vida":
			m.bola(Vector3(0, 0.45, 0), Vector3(0.24, 0.24, 0.24), 12, 9, Color(0.4, 0.65, 0.2, 0.8))
			m.cilindro(Vector3(0, 0.62, 0), 0.16, 0.14, 0.06, 10, Color(0.97, 0.95, 0.88, 0.8))
			m.tubo(Vector3(0.03, 0.6, 0), Vector3(0.13, 0.95, 0), 0.02, 6, Color(0.95, 0.3, 0.25, 0.8))
		"colete":
			m.caixa(Vector3(0, 0.25, 0), Vector3(0.38, 0.42, 0.16), Color(0.15, 0.4, 0.55, 0.8), 7)
			for s: float in [-0.13, 0.13]:
				m.caixa(Vector3(s, 0.67, 0), Vector3(0.08, 0.12, 0.16), Color(0.15, 0.4, 0.55, 0.8), 7)
		"caju":
			mi.mesh = Jogo.mundo.moldes["caju"]
		"pasta":
			m.caixa(Vector3(0, 0.3, 0), Vector3(0.5, 0.36, 0.12), Color(0.55, 0.3, 0.14, 0.7), 7)
			m.tubo(Vector3(-0.1, 0.72, 0), Vector3(0.1, 0.72, 0), 0.02, 5, Color(0.9, 0.75, 0.3, 0.7))
		_:
			mi.mesh = Armas.malha(tipo)
			mi.position.y = 0.45
			mi.scale = Vector3.ONE * 1.6
	if mi.mesh == null:
		mi.mesh = m.malha()
	mi.material_override = Jogo.mundo.mat_solido
	add_child(mi)


func _process(dt: float) -> void:
	tempo += dt
	mi.rotation.y = tempo * 2.2
	mi.position.y = sin(tempo * 2.6) * 0.07 + (0.45 if tipo in Armas.LISTA else 0.0)
	if dura > 0.0 and tempo > dura:
		queue_free()
		return
	var j := Jogo.jogador
	if j == null or j.morto or tempo < 0.35:
		return
	var p := j.carro.global_position if j.carro else j.global_position
	if p.distance_to(global_position) > (2.6 if j.carro else 1.35):
		return
	match tipo:
		"grana": Jogo.ganhar(valor)
		"vida":
			if j.vida >= 100.0:
				return
			j.vida = minf(100.0, j.vida + valor)
			Som.tocar("item")
		"colete":
			j.colete = 100.0
			Som.tocar("item")
		"caju", "pasta": Som.tocar("caju")
		_: j.dar_arma(tipo, valor)
	if ao_pegar.is_valid():
		ao_pegar.call()
	queue_free()
