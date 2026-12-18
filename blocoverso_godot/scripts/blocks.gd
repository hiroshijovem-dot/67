class_name Blk
extends RefCounted
## Ids de bloco: os mesmos numeros do game.js, para o mapa sair igual.

const AIR := 0
const GRASS := 1
const DIRT := 2
const STONE := 3
const SAND := 4
const LOG := 5
const LEAVES := 6
const PLANKS := 7
const WATER := 8
const BRICK := 9
const SNOW := 10
const GLASS := 11
const LAVA := 12
const SANDW := 13
const LAMP := 14
const MOONDUST := 15
const MOONROCK := 16
const ALGA := 17
const TBLUE := 18
const TPINK := 19
const TYELLOW := 20
const TGREEN := 21
const COAL_ORE := 23
const IRON_ORE := 25
const GOLD_ORE := 26
const DIAMOND_ORE := 27
const CACTUS := 28
const PINE := 29


static func name_of(id: int) -> String:
	match id:
		GRASS: return "Grama"
		DIRT: return "Terra"
		STONE: return "Pedra"
		SAND: return "Areia"
		LOG: return "Tronco"
		LEAVES: return "Folhas"
		PLANKS: return "Tábuas"
		WATER: return "Água"
		BRICK: return "Tijolo"
		SNOW: return "Neve"
		GLASS: return "Vidro"
		LAVA: return "Lava"
		SANDW: return "Areia molhada"
		LAMP: return "Lanterna"
		MOONDUST: return "Pó lunar"
		MOONROCK: return "Rocha lunar"
		ALGA: return "Alga"
		TBLUE: return "Parede azul"
		TPINK: return "Parede rosa"
		TYELLOW: return "Parede amarela"
		TGREEN: return "Parede verde"
		COAL_ORE: return "Minério de carvão"
		IRON_ORE: return "Minério de ferro"
		GOLD_ORE: return "Minério de ouro"
		DIAMOND_ORE: return "Diamante"
		CACTUS: return "Cacto"
		PINE: return "Folhas de pinheiro"
	return "?"


## Cor media de cada bloco por face: slot 0 topo, 1 base, 2 lado (substitui o atlas de texturas por enquanto).
static func color_of(id: int, slot: int) -> Color:
	match id:
		GRASS:
			if slot == 0: return Color(0.35, 0.63, 0.23)
			if slot == 1: return Color(0.53, 0.38, 0.26)
			return Color(0.45, 0.5, 0.25)
		DIRT: return Color(0.53, 0.38, 0.26)
		STONE: return Color(0.5, 0.5, 0.52)
		SAND: return Color(0.87, 0.81, 0.6)
		LOG:
			if slot == 0: return Color(0.6, 0.45, 0.27)
			return Color(0.38, 0.27, 0.17)
		LEAVES: return Color(0.25, 0.52, 0.2)
		PLANKS: return Color(0.69, 0.52, 0.31)
		WATER: return Color(0.3, 0.6, 0.9)
		BRICK: return Color(0.62, 0.3, 0.25)
		SNOW:
			if slot == 0: return Color(0.95, 0.96, 0.98)
			if slot == 1: return Color(0.53, 0.38, 0.26)
			return Color(0.85, 0.88, 0.9)
		GLASS: return Color(0.7, 0.85, 0.95)
		LAVA: return Color(1.0, 0.45, 0.1)
		SANDW: return Color(0.6, 0.55, 0.42)
		LAMP: return Color(1.0, 0.9, 0.55)
		MOONDUST: return Color(0.6, 0.6, 0.62)
		MOONROCK: return Color(0.45, 0.45, 0.48)
		ALGA: return Color(0.25, 0.6, 0.35)
		TBLUE: return Color(0.25, 0.45, 0.85)
		TPINK: return Color(0.9, 0.47, 0.67)
		TYELLOW: return Color(0.95, 0.8, 0.25)
		TGREEN: return Color(0.3, 0.7, 0.38)
		COAL_ORE: return Color(0.22, 0.22, 0.24)
		IRON_ORE: return Color(0.8, 0.62, 0.5)
		GOLD_ORE: return Color(0.95, 0.8, 0.25)
		DIAMOND_ORE: return Color(0.5, 0.9, 0.9)
		CACTUS:
			if slot == 0: return Color(0.25, 0.55, 0.2)
			return Color(0.2, 0.5, 0.18)
		PINE: return Color(0.12, 0.32, 0.2)
	return Color(1.0, 0.0, 1.0)


## Opaco = bloqueia a visao e gera face (igual ao isOpaque do JS).
static func is_opaque(id: int) -> bool:
	return id != AIR and id != WATER and id != GLASS and id != ALGA


## Solido = bloqueia o jogador (igual ao isSolid do JS).
static func is_solid(id: int) -> bool:
	return id != AIR and id != WATER and id != LAVA and id != ALGA
