extends SceneTree
## Teste manual: roda a cena principal por alguns quadros, salva uma captura e sai.
## Uso: godot --path . -s res://tests/capture.gd -- caminho_saida.png [quadros]

var frames: int = 0
var max_frames: int = 180
var out_path: String = "/tmp/blocoverso_shot.png"
var main_node: Node


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = args[0]
	if args.size() > 1:
		max_frames = int(args[1])
	var scene: PackedScene = load("res://scenes/main.tscn")
	main_node = scene.instantiate()
	root.add_child(main_node)
	print("capture: cena carregada, quadros = ", max_frames)


func _process(_delta: float) -> bool:
	frames += 1
	# o jogo abre no menu: entra num mundo de teste (semente fixa, nao aparece na lista)
	if frames == 5:
		main_node._start_world({"id": "captura", "nome": "captura", "seed": 12345, "arquivo": "user://captura_teste.json", "ultimo": 0})
	# posicao opcional: x z altura pitch yaw (aplicada depois de alguns quadros)
	if frames == 30 and OS.get_cmdline_user_args().size() > 2:
		var a: PackedStringArray = OS.get_cmdline_user_args()
		var p = main_node.player
		p.x = float(a[2])
		p.z = float(a[3])
		p.y = float(a[4])
		p.pitch = float(a[5])
		p.yaw = float(a[6])
		p.fly = true
		p.vy = 0.0
	# opcao 7: "inv" abre o inventario (tecla E) para conferir a interface
	if frames == 30 and OS.get_cmdline_user_args().size() > 7 and OS.get_cmdline_user_args()[7] == "inv":
		main_node._open_inv()
	if frames >= max_frames:
		var img: Image = root.get_texture().get_image()
		var err: int = img.save_png(out_path)
		print("capture: salvo em ", out_path, " erro=", err, " tamanho=", img.get_width(), "x", img.get_height())
		quit(0)
	return false
