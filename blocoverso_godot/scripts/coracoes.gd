class_name Coracoes
extends Control
## Coracoes da vida do jogador, desenhados em pixels (estilo Minecraft): 10 coracoes, cada um vale 1 de vida.
## Vida fracionaria (ex.: 9.5) mostra meio coracao.

const N := 10
const ESC := 2
const PASSO := 20
const VAZIO := Color(0.12, 0.04, 0.04)
const CHEIO := Color(0.86, 0.1, 0.12)
const BRILHO := Color(1.0, 0.55, 0.55)
const MASCARA := [
	".XX...XX.",
	"XXXX.XXXX",
	"XXXXXXXXX",
	"XXXXXXXXX",
	".XXXXXXX.",
	"..XXXXX..",
	"...XXX...",
	"....X....",
]

var vida: float = 10.0


func _init() -> void:
	var w: float = float(N * PASSO - 2)
	custom_minimum_size = Vector2(w, float(MASCARA.size() * ESC))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_vida(v: float) -> void:
	var nv: float = clampf(v, 0.0, float(N))
	if nv != vida:
		vida = nv
		queue_redraw()


func _draw() -> void:
	for i in range(N):
		var cheio: float = clampf(vida - float(i), 0.0, 1.0)
		var x0: float = float(i * PASSO)
		for y in range(MASCARA.size()):
			var linha: String = MASCARA[y]
			for x in range(linha.length()):
				if linha[x] != "X":
					continue
				var pinta: bool = cheio >= 1.0 or (cheio >= 0.5 and x <= 4)
				var cor: Color = VAZIO
				if pinta:
					cor = BRILHO if (x <= 2 and y <= 1) else CHEIO
				draw_rect(Rect2(x0 + float(x * ESC), float(y * ESC), float(ESC), float(ESC)), cor)
