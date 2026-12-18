class_name Dia
## Ciclo de dia e noite: o tempo anda sozinho e daqui saem o sol, a luz, as cores do ceu, da agua e das nuvens, e a hora.
## t vai de 0 a 1: 0 = nascer do sol (6h), 0.25 = meio-dia, 0.5 = por do sol, 0.75 = meia-noite.
## Sao so contas (sem nos), para dar para testar sem abrir o jogo.

## segundos de jogo para um dia inteiro: 15 minutos (o Minecraft tem 20)
const DIA_SEG := 900.0
## angulo maximo do sol (graus) e energia da luz do sol ao meio-dia
const SOL_ANGULO := 55.0
const SOL_MAX := 0.95
## luz do ambiente: de dia e de noite
const AMB_DIA := Color(0.62, 0.68, 0.78)
const AMB_NOITE := Color(0.3, 0.36, 0.6)
const AMB_E_DIA := 0.8
const AMB_E_NOITE := 0.55
## cores do ceu
const CEU_DIA := Color(0.53, 0.77, 1.0)
const CEU_NOITE := Color(0.03, 0.04, 0.1)
const CEU_POR := Color(0.98, 0.55, 0.32)
## céu dourado da tarde, antes do por do sol
const CEU_TARDE := Color(0.95, 0.8, 0.58)
## agua vista de baixo (olho dentro da agua), de dia e de noite
const AGUA_DIA := Color(0.08, 0.34, 0.5)
## nuvens: cor clara e sombra, de dia e de noite
const NUVEM_DIA := Color(1.0, 1.0, 1.0)
const NUVEM_NOITE := Color(0.14, 0.16, 0.26)
const SOMBRA_DIA := Color(0.68, 0.76, 0.86)
const SOMBRA_NOITE := Color(0.06, 0.07, 0.13)


## Altura do sol: 1 ao meio-dia, 0 no horizonte, -1 a meia-noite.
static func elevacao(t: float) -> float:
	return sin(TAU * t)


## Quanto de dia (0 = noite, 1 = dia cheio), com transicao suave ao nascer e por do sol.
static func luz(t: float) -> float:
	return smoothstep(-0.15, 0.2, elevacao(t))


## Quanto de nascer ou por do sol (1 com o sol no horizonte, 0 longe dele).
static func crepusculo(t: float) -> float:
	return clampf(1.0 - absf(elevacao(t)) / 0.28, 0.0, 1.0)


## Rotacao da luz direcional: x = -angulo deixa o sol de cima ao meio-dia; positivo a noite (sem energia).
static func rot_sol(t: float) -> Vector3:
	return Vector3(-SOL_ANGULO * elevacao(t), 35.0, 0.0)


static func energia_sol(t: float) -> float:
	return SOL_MAX * luz(t)


static func cor_ambiente(t: float) -> Color:
	return AMB_NOITE.lerp(AMB_DIA, luz(t))


static func energia_ambiente(t: float) -> float:
	return lerpf(AMB_E_NOITE, AMB_E_DIA, luz(t))


## Quanto de tarde (1 entre 16h e 18h30; sobe das 13h e some depois das 19h30).
static func tarde(t: float) -> float:
	var h: float = fposmod(6.0 + t * 24.0, 24.0)
	return smoothstep(13.0, 16.0, h) * (1.0 - smoothstep(18.5, 19.5, h))


## Cor do ceu: azul de dia, dourado de tarde, alaranjado no por do sol, quase preto de noite.
static func ceu(t: float) -> Color:
	return CEU_NOITE.lerp(CEU_DIA, luz(t)).lerp(CEU_TARDE, tarde(t) * 0.8).lerp(CEU_POR, crepusculo(t) * 0.85)


## Cor da agua vista de dentro: escurece de noite, mas nunca some.
static func cor_agua(t: float) -> Color:
	var k: float = lerpf(0.3, 1.0, luz(t))
	return Color(AGUA_DIA.r * k, AGUA_DIA.g * k, AGUA_DIA.b * k, 1.0)


static func nuvem(t: float) -> Color:
	return NUVEM_NOITE.lerp(NUVEM_DIA, luz(t))


static func nuvem_sombra(t: float) -> Color:
	return SOMBRA_NOITE.lerp(SOMBRA_DIA, luz(t))


## Hora no formato HH:MM (t = 0 e 6:00).
static func hora(t: float) -> String:
	var h: float = fposmod(6.0 + t * 24.0, 24.0)
	var hh: int = floori(h)
	var mm: int = floori((h - hh) * 60.0)
	return "%02d:%02d" % [hh, mm]


## Nome do periodo para mostrar na tela: Dia (6h as 16h), Tarde (16h as 19h), Noite (19h as 6h).
static func periodo(t: float) -> String:
	var h: float = fposmod(6.0 + t * 24.0, 24.0)
	if h >= 19.0 or h < 6.0:
		return "Noite"
	if h >= 16.0:
		return "Tarde"
	return "Dia"
