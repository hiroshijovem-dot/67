class_name Lua
extends RefCounted
## Fases da lua: uma volta completa a cada 8 dias de jogo. A textura desenha o disco com a parte iluminada da fase.
## Sao so contas e imagem (sem nos), para dar para testar sem abrir o jogo.

const NOMES := ["Lua nova", "Lua crescente", "Quarto crescente", "Gibosa crescente", "Lua cheia", "Gibosa minguante", "Quarto minguante", "Lua minguante"]
const DIAS_CICLO := 8
const TAM := 32
## raio do disco em pixels da textura
const RAIO := 14.0


## Fase (0 a 7) para o numero de dias que o mundo ja viveu.
static func fase(dias: int) -> int:
	return posmod(dias, DIAS_CICLO)


static func nome(dias: int) -> String:
	return NOMES[fase(dias)]


## Textura da lua numa fase: clara onde o sol ilumina, apagada no lado escuro, com algumas crateras.
static func textura(f: int) -> ImageTexture:
	var img := Image.create(TAM, TAM, false, Image.FORMAT_RGBA8)
	var frac: float = float(f) / float(DIAS_CICLO)
	# c: posicao do terminador (a linha entre o claro e o escuro); 1 = lua nova, -1 = lua cheia
	var c: float = cos(TAU * frac)
	var c_claro := Color(0.98, 0.97, 0.86)
	var c_cratera := Color(0.8, 0.79, 0.7)
	var c_escuro := Color(0.25, 0.27, 0.35, 0.35)
	for y in range(TAM):
		for x in range(TAM):
			var u: float = (float(x) + 0.5 - TAM / 2.0) / RAIO
			var v: float = (float(y) + 0.5 - TAM / 2.0) / RAIO
			if u * u + v * v > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var s: float = sqrt(1.0 - v * v)
			# crescente e minguante iluminam lados opostos
			var claro: bool = (u > c * s) if frac <= 0.5 else (u < -c * s)
			if not claro:
				img.set_pixel(x, y, c_escuro)
			elif (x * 7 + y * 13) % 11 == 0 and u * u + v * v < 0.5:
				img.set_pixel(x, y, c_cratera)
			else:
				img.set_pixel(x, y, c_claro)
	return ImageTexture.create_from_image(img)
