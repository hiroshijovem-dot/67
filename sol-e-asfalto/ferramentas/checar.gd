extends Node
## Carrega todos os scripts e shaders e acusa erro de sintaxe. Uso: godot --headless res://ferramentas/checar.tscn
func _ready() -> void:
	var ruins := 0
	var pilha := ["res://scripts", "res://ferramentas"]
	while not pilha.is_empty():
		var d: String = pilha.pop_back()
		for s in DirAccess.get_directories_at(d):
			pilha.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd") and f != "checar.gd":
				var g: GDScript = load(d + "/" + f)
				if g == null or not g.can_instantiate():
					ruins += 1
					print("RUIM ", d + "/" + f)
	print("checagem: ", ruins, " com erro")
	get_tree().quit(1 if ruins else 0)
