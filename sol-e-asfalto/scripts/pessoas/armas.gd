class_name Armas
extends RefCounted
## Tabela de armas e suas malhas.

const LISTA := ["punho", "chave", "pistola", "rajada", "lancacoco"]
const D := {
	"punho": {"nome": "Punhos", "dano": 14.0, "cad": 0.36, "perto": true},
	"chave": {"nome": "Chave de roda", "dano": 34.0, "cad": 0.48, "perto": true},
	"pistola": {"nome": "Pistola", "dano": 24.0, "cad": 0.24, "abre": 0.012, "som": "tiro", "alc": 110.0, "preco": 180, "lote": 24},
	"rajada": {"nome": "Rajada", "dano": 15.0, "cad": 0.085, "abre": 0.03, "som": "tiro_leve", "alc": 90.0, "auto": true, "preco": 550, "lote": 90},
	"lancacoco": {"nome": "Lança-coco", "dano": 260.0, "cad": 1.05, "abre": 0.0, "som": "lanca", "alc": 90.0, "explode": true, "preco": 1200, "lote": 6},
}
static var _c := {}


static func malha(t: String) -> ArrayMesh:
	if t == "punho":
		return null
	if _c.has(t):
		return _c[t]
	var m := Malha.new()
	m.extra = Vector2(0.55, 0)
	var ac := Color(0.2, 0.21, 0.23)
	# no espaco da mao: -Y e a direcao do braco (cano aponta para -Y)
	match t:
		"chave":
			m.tubo(Vector3(0, 0.03, -0.02), Vector3(0, 0.03, -0.46), 0.017, 7, Color(0.62, 0.64, 0.66))
			m.tubo(Vector3(-0.13, 0.03, -0.46), Vector3(0.13, 0.03, -0.46), 0.02, 7, Color(0.62, 0.64, 0.66))
			m.tubo(Vector3(0, 0.03, 0.06), Vector3(0, 0.03, -0.1), 0.024, 7, Color(0.9, 0.35, 0.12))
		"pistola":
			m.caixa(Vector3(0, -0.17, -0.055), Vector3(0.032, 0.2, 0.042), ac, 7)
			m.caixa(Vector3(0, -0.05, 0.0), Vector3(0.03, 0.055, 0.11), Color(0.42, 0.24, 0.14), 7)
		"rajada":
			m.caixa(Vector3(0, -0.3, -0.06), Vector3(0.045, 0.36, 0.065), ac, 7)
			m.tubo(Vector3(0, -0.3, -0.06), Vector3(0, -0.42, -0.06), 0.013, 6, ac)
			m.caixa(Vector3(0, -0.17, 0.07), Vector3(0.028, 0.05, 0.2), Color(0.95, 0.65, 0.12), 7)
			m.caixa(Vector3(0, -0.04, 0.0), Vector3(0.03, 0.05, 0.1), ac, 7)
		"lancacoco":
			m.xf = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
			m.cilindro(Vector3(0, -0.2, 0.09), 0.085, 0.085, 0.75, 12, Color(0.13, 0.5, 0.46))
			m.cilindro(Vector3(0, 0.5, 0.09), 0.1, 0.11, 0.09, 12, Color(0.95, 0.7, 0.15))
			m.cilindro(Vector3(0, -0.24, 0.09), 0.1, 0.1, 0.07, 12, Color(0.95, 0.7, 0.15))
			m.bola(Vector3(0, 0.1, 0.23), Vector3(0.09, 0.09, 0.09), 9, 6, Color(0.4, 0.26, 0.15))
			m.caixa(Vector3(0, 0.0, 0.0), Vector3(0.03, 0.05, 0.1), ac, 7)
	_c[t] = m.malha()
	return _c[t]


## Disparo com raio: devolve o que foi atingido.
static func disparar(quem: Humano, de: Vector3, para: Vector3, arma: String, dano := -1.0) -> void:
	var a: Dictionary = D[arma]
	var dir := (para - de).normalized()
	var ab: float = a.abre
	dir = (dir + Vector3(randf_range(-ab, ab), randf_range(-ab, ab), randf_range(-ab, ab))).normalized()
	Som.em(a.som, de, 2.0 if quem is Jogador else -1.0, randf_range(0.94, 1.06), 24.0)
	Jogo.efeitos.clarao_tiro(de, dir)
	if a.get("explode", false):
		var c := Coco.new()
		c.dono = quem
		Jogo.principal.add_child(c)
		c.global_position = de + dir * 0.5
		c.linear_velocity = dir * 34.0 + Vector3(0, 2.5, 0)
		return
	var q := PhysicsRayQueryParameters3D.create(de, de + dir * a.alc, 1 | 2 | 4 | 8)
	var ex: Array[RID] = [quem.get_rid()]
	if quem is Jogador and quem.carro:
		ex.append(quem.carro.get_rid())
	q.exclude = ex
	var h := quem.get_world_3d().direct_space_state.intersect_ray(q)
	var fim: Vector3 = h.position if not h.is_empty() else de + dir * a.alc
	Jogo.efeitos.traco(de, fim)
	if h.is_empty():
		return
	var dn: float = a.dano if dano < 0.0 else dano
	var o: Object = h.collider
	if o is Humano:
		Jogo.efeitos.impacto(fim, h.normal, true)
		o.ferir(dn, quem, dir * 2.5)
	else:
		Jogo.efeitos.impacto(fim, h.normal)
		if o is Veiculo:
			Som.em("lata", fim, -9.0, 1.5)
			o.ferir(dn * 1.7, quem)
			if o.motorista is Jogador and randf() < 0.3:
				o.motorista.ferir(dn * 0.3, quem, Vector3.ZERO)
		elif o.has_meta("alvo"):
			(o.get_meta("alvo") as Callable).call(dn)


class Coco extends RigidBody3D:
	var dono: Humano
	var t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 1 | 2 | 4
		contact_monitor = true
		max_contacts_reported = 2
		mass = 2.0
		var c := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.16
		c.shape = s
		add_child(c)
		var m := Malha.new()
		m.bola(Vector3.ZERO, Vector3.ONE * 0.16, 9, 7, Color(0.4, 0.25, 0.14))
		var mi := MeshInstance3D.new()
		mi.mesh = m.malha()
		mi.material_override = Jogo.mundo.mat_solido
		add_child(mi)
		body_entered.connect(func(_b: Node) -> void: t = 9.0)
		angular_velocity = Vector3(8, 3, 0)

	func _physics_process(dt: float) -> void:
		t += dt
		if t > 3.0 or global_position.y < Cidade.MAR:
			Jogo.efeitos.explosao(global_position, 6.5, 330.0, dono)
			queue_free()
