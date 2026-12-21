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
## gelo dos icebergs: branco em todas as faces (a neve de terreno tem terra embaixo)
const GELO := 30
## cascalho (praia e fundo do mar), obsidiana (piso sob a lava das cavernas) e minerio de esmeralda (raro)
const GRAVEL := 31
const OBSIDIAN := 32
const EMERALD_ORE := 33
## itens (nao ocupam bloco): comida. Ids a partir de 40 para nunca colidir com os blocos.
const CARNE := 40
const MACA := 41
# drops de animais (tiles 40 a 45 do atlas)
const LA := 42
const COURO := 43
const PENA := 44
const OVO := 45
const PELE := 46
const PELO_CAMELO := 47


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
		GELO: return "Gelo"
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
		GRAVEL: return "Cascalho"
		OBSIDIAN: return "Obsidiana"
		EMERALD_ORE: return "Minério de esmeralda"
		CARNE: return "Carne crua"
		MACA: return "Maçã"
		LA: return "Lã"
		COURO: return "Couro"
		PENA: return "Pena"
		OVO: return "Ovo"
		PELE: return "Pele"
		PELO_CAMELO: return "Pelo de camelo"
	return "?"


## Tiles do atlas por face: [topo, base, lado]. Mesma tabela BLOCKS do game.js.
static func tiles_of(id: int) -> Array:
	match id:
		GRASS: return [0, 2, 1]
		DIRT: return [2, 2, 2]
		STONE: return [3, 3, 3]
		SAND: return [4, 4, 4]
		LOG: return [6, 6, 5]
		LEAVES: return [7, 7, 7]
		PLANKS: return [8, 8, 8]
		WATER: return [9, 9, 9]
		BRICK: return [10, 10, 10]
		SNOW: return [11, 2, 12]
		GELO: return [11, 11, 11]
		GLASS: return [13, 13, 13]
		LAVA: return [14, 14, 14]
		SANDW: return [15, 15, 15]
		LAMP: return [16, 16, 16]
		MOONDUST: return [17, 17, 17]
		MOONROCK: return [18, 18, 18]
		ALGA: return [24, 24, 24]
		TBLUE: return [19, 19, 19]
		TPINK: return [20, 20, 20]
		TYELLOW: return [21, 21, 21]
		TGREEN: return [22, 22, 22]
		COAL_ORE: return [23, 23, 23]
		IRON_ORE: return [25, 25, 25]
		GOLD_ORE: return [26, 26, 26]
		DIAMOND_ORE: return [27, 27, 27]
		CACTUS: return [29, 28, 28]
		PINE: return [30, 30, 30]
		GRAVEL: return [32, 32, 32]
		OBSIDIAN: return [33, 33, 33]
		EMERALD_ORE: return [34, 34, 34]
		CARNE: return [35, 35, 35]
		MACA: return [36, 36, 36]
		LA: return [40, 40, 40]
		COURO: return [41, 41, 41]
		PENA: return [42, 42, 42]
		OVO: return [43, 43, 43]
		PELE: return [44, 44, 44]
		PELO_CAMELO: return [45, 45, 45]
	return [0, 0, 0]


## Opaco = bloqueia a visao e gera face (igual ao isOpaque do JS).
static func is_opaque(id: int) -> bool:
	return id != AIR and id != WATER and id != GLASS and id != ALGA


## Folhagem: continua opaca para luz e sombra, mas a textura tem furos (recorte alfa).
static func is_foliage(id: int) -> bool:
	return id == LEAVES or id == PINE


## Solido = bloqueia o jogador (igual ao isSolid do JS).
static func is_solid(id: int) -> bool:
	return id != AIR and id != WATER and id != LAVA and id != ALGA


## Item (nao e bloco): desenhado como figura plana no inventario, nao como cubo.
static func is_item(id: int) -> bool:
	return id >= CARNE


## Comida: quantos pedacos de fome (de 10) o item devolve; 0 se nao for comida.
static func comida_de(id: int) -> float:
	if id == CARNE:
		return 3.0
	if id == MACA:
		return 2.0
	if id == OVO:
		return 1.0
	return 0.0
