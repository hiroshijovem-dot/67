class_name Fome
extends Control
## Fome do jogador, desenhada em pixels como os coracoes: 10 coxas de carne (1 por coxa de comida).
## Comida fracionaria (ex.: 9.5) mostra meia coxa. So aparece no modo sobrevivencia.

const N := 10
const ESC := 2
const PASSO := 20
const VAZIO := Color(0.16, 0.1, 0.07)
const CARNE_CHEIA := Color(0.82, 0.42, 0.22)
const CARNE_BRILHO := Color(0.98, 0.66, 0.4)
const OSSO := Color(0.96, 0.93, 0.86)
const OSSO_VAZIO := Color(0.36, 0.33, 0.3)
const MASCARA := [
	"..XXXX...",
	".XXXXXX..",
	"XXXXXXX..",
	"XXXXXXX..",
	".XXXXXXX.",
	"..XXXXXXO",
	"...XXXOOO",
	"....XXOO.",
]

var comida: float = 10.0


func _init() -> void:
	var w: float = float(N * PASSO - 2)
	custom_minimum_size = Vector2(w, float(MASCARA.size() * ESC))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_comida(v: float) -> void:
	var nv: float = clampf(v, 0.0, float(N))
	if nv != comida:
		comida = nv
		queue_redraw()


func _draw() -> void:
	for i in range(N):
		var cheio: float = clampf(comida - float(i), 0.0, 1.0)
		var x0: float = float(i * PASSO)
		for y in range(MASCARA.size()):
			var linha: String = MASCARA[y]
			for x in range(linha.length()):
				var c: String = linha[x]
				if c == ".":
					continue
				var pinta: bool = cheio >= 1.0 or (cheio >= 0.5 and x <= 4)
				var cor: Color
				if c == "O":
					cor = OSSO if pinta else OSSO_VAZIO
				else:
					cor = VAZIO
					if pinta:
						cor = CARNE_BRILHO if (x <= 2 and y <= 2) else CARNE_CHEIA
				draw_rect(Rect2(x0 + float(x * ESC), float(y * ESC), float(ESC), float(ESC)), cor)
