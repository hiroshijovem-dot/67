class_name Modelo
## Monta um modelo de bloco (estilo Minecraft) a partir de uma lista de pecas, em pixels de modelo
## (16 px = 1 bloco, origem no chao, cabeca para -Z). Usado pelos bichos e pelos monstros.
## Cada peca (dicionario):
##   nome, tam (Vector3 px), centro (Vector3 px), cor (Color), papel ("corpo", "cabeca", "perna",
##   "braco", "cauda", "asa" ou ""), ruido (opcional), ops (opcional: [face, x, y, larg, alt, cor]).
## Posicao: "centro" e relativo ao pivo da peca, se ela tem "piv" ou "pivs"; ao no "pai" (se tem); ou a raiz.
##   piv: pivo de articulacao (cabeca, cauda). pivs: varios pivos iguais (patas, bracos, asas).
##   pai: nome de uma peca com piv, em que esta peca fica presa. espelho: faz tambem o lado oposto.

const PX := 0.0625


## Pinta as texturas e cria as malhas. Devolve {"mat", "mat_hit", "pecas"} para reusar em todos os bichos da especie.
static func constroi(defs: Array, semente: int, ts: int) -> Dictionary:
	var tela := Tela.new(ts, semente)
	var pecas: Array = []
	for d in defs:
		var tam: Vector3 = d["tam"]
		var w := int(tam.x)
		var h := int(tam.y)
		var dd := int(tam.z)
		var o := tela.reserva(w, h, dd)
		var fac := Tela.faces(o, w, h, dd)
		var ruido: float = d.get("ruido", 0.03)
		for nome in fac:
			tela.pinta(fac[nome], d["cor"], ruido)
		for op in d.get("ops", []):
			tela.ponto(fac[op[0]], op[1], op[2], op[3], op[4], op[5])
		pecas.append({"def": d, "malha": Tela.malha(tam, fac, ts)})
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(tela.img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# versao vermelha, para piscar quando leva um golpe
	var hit := mat.duplicate() as StandardMaterial3D
	hit.albedo_color = Color(1.0, 0.35, 0.35)
	return {"mat": mat, "mat_hit": hit, "pecas": pecas}


## Monta as pecas num no. Devolve as articulacoes para animar:
## perna, braco, asa (listas de pivos), cabeca e cauda (pivos ou null), e malhas (todas as MeshInstance3D).
static func monta(no: Node3D, sp: Dictionary) -> Dictionary:
	var mat: Material = sp["mat"]
	var nos_p: Dictionary = {}
	var out: Dictionary = {"perna": [], "braco": [], "asa": [], "cabeca": null, "cauda": null, "malhas": []}
	for p in sp["pecas"]:
		var d: Dictionary = p["def"]
		var malha: ArrayMesh = p["malha"]
		var centro: Vector3 = d["centro"]
		var papel: String = d.get("papel", "")
		var pai: Node3D = no
		if d.has("pai"):
			pai = nos_p[d["pai"]]
		if d.has("pivs"):
			for q in d["pivs"]:
				var pv := Node3D.new()
				pv.position = q * PX
				pai.add_child(pv)
				out["malhas"].append(_peca(pv, centro, malha, mat))
				if papel == "perna" or papel == "braco" or papel == "asa":
					out[papel].append(pv)
		elif d.has("piv"):
			var pv := Node3D.new()
			pv.position = d["piv"] * PX
			pai.add_child(pv)
			nos_p[d["nome"]] = pv
			out["malhas"].append(_peca(pv, centro, malha, mat))
			if papel == "cabeca":
				out["cabeca"] = pv
			elif papel == "cauda":
				out["cauda"] = pv
		else:
			out["malhas"].append(_peca(pai, centro, malha, mat))
			if d.get("espelho", false):
				out["malhas"].append(_peca(pai, Vector3(-centro.x, centro.y, centro.z), malha, mat))
	return out


static func _peca(pai: Node3D, centro: Vector3, malha: ArrayMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = mat
	mi.position = centro * PX
	pai.add_child(mi)
	return mi
