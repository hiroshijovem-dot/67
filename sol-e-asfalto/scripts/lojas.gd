class_name Lojas
extends Node3D
## Economia das lojas: todas funcionam o tempo todo, mesmo longe do jogador.

var todas: Array[Loja] = []
var perto: Loja


func montar() -> void:
	var i := 0
	for d in Jogo.mundo.lojas:
		var l := Loja.new()
		l.d = d
		l.id = i
		add_child(l)
		todas.append(l)
		i += 1


func _physics_process(_dt: float) -> void:
	if Jogo.jogador == null:
		return
	var p := Jogo.jogador.global_position
	var m := 1e9
	perto = null
	for l in todas:
		var dd: float = l.d.centro.distance_to(p)
		if dd < m and dd < 24.0:
			m = dd
			perto = l


func estado() -> Array:
	var r := []
	for l in todas:
		r.append({"caixa": l.caixa, "cofre": l.cofre, "roubos": l.roubos, "fama": l.fama})
	return r


func restaurar(a: Array) -> void:
	for i in mini(a.size(), todas.size()):
		todas[i].caixa = a[i].caixa
		todas[i].cofre = a[i].cofre
		todas[i].roubos = int(a[i].roubos)
		todas[i].fama = a[i].fama
