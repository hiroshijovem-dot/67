class_name Mapa
extends Node
## Desenha a cidade vista de cima uma unica vez e guarda como textura.

const ORIGEM := Vector2(-620.0, -520.0)
const TAM := Vector2(1240.0, 960.0)
const PX := 1.6

var vp := SubViewport.new()
var tex: ViewportTexture


func _ready() -> void:
	vp.size = Vector2i(TAM * PX)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var d := Desenho.new()
	d.scale = Vector2.ONE * PX
	d.position = -ORIGEM * PX
	vp.add_child(d)
	add_child(vp)
	tex = vp.get_texture()


static func uv(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - ORIGEM) / TAM


class Desenho extends Node2D:
	func _draw() -> void:
		var agua := Color("1d6f7c")
		draw_rect(Rect2(ORIGEM, TAM), agua)
		var P := 8.0
		var y := ORIGEM.y
		while y < ORIGEM.y + TAM.y:
			var x := ORIGEM.x
			while x < ORIGEM.x + TAM.x:
				var p := Cidade.unwarp(Vector2(x + P * 0.5, y + P * 0.5))
				var h := Cidade.terreno(p)
				if h > Cidade.MAR - 1.6:
					var c := Color("2a8791")
					if h > Cidade.MAR:
						c = Color("e9d29a") if p.y > Cidade.limite().end.y else Color("6f9a5c").lerp(Color("4d6f4a"), clampf(h / 45.0, 0.0, 1.0))
					draw_rect(Rect2(x, y, P + 0.4, P + 0.4), c)
				x += P
			y += P
		var cd := Jogo.cidade
		var asf := Color("33474c")
		var l := Cidade.limite().grow_individual(0, 0, 0, -4)
		_poli(l, asf)
		var cores := {"M": Color("c9a97a"), "R": Color("a9b37a"), "C": Color("b9b5a6"), "O": Color("d8c08c"), "P": Color("9a9c97"), "I": Color("b3a48c"), "K": Color("6fa552"), "F": Color("83b257"), "X": Color("c79f5b"), "B": Color("cfc09b")}
		for q in cd.quarteiroes:
			_poli(q.r, cores[q.tipo])
		for e in cd.arestas:
			var a: Vector2 = cd.nos[e.a]
			var b: Vector2 = cd.nos[e.b]
			var pt := PackedVector2Array()
			for k in 9:
				pt.append(Cidade.warp(a.lerp(b, k / 8.0)))
			draw_polyline(pt, Color("eadfbf") if e.larg > 14.0 else Color("8fa09c"), 1.3 if e.larg > 14.0 else 0.8, true)
		for p: Array in Jogo.mundo.pegadas:
			var pol: PackedVector2Array = p[0]
			if pol.size() < 3:
				continue
			draw_colored_polygon(pol, (p[1] as Color).lerp(Color("efe3c6"), 0.25))
			var f := pol.duplicate()
			f.append(pol[0])
			draw_polyline(f, Color(0.12, 0.2, 0.2, 0.45), 0.7)

	func _poli(r: Rect2, c: Color) -> void:
		var pts := PackedVector2Array()
		var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			for i in 12:
				pts.append(Cidade.warp((cs[k] as Vector2).lerp(cs[(k + 1) % 4], i / 12.0)))
		draw_colored_polygon(pts, c)
