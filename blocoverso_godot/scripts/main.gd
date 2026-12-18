extends Node3D
## Blocoverso (Godot): cena principal. Liga mundo, jogador, camera, luz, ceu com nevoa,
## interface, controles e salvamento.

const SAVE_PATH := "user://blocoverso_godot.json"
const RD := 4
const LOOK := 0.0022
const HOT_DEFAULT := [1, 2, 3, 4, 5, 7, 9, 11, 6, 14]
const SEA_NAMES := ["Mar tropical", "Mar temperado", "Mar frio"]

var world: World
var player: Player
var camera: Camera3D
var hl: MeshInstance3D
var inv: Dictionary = {}
var hot: Array = []
var selected: int = 0
var target: Dictionary = {}
var seed_val: int = 0
var water_time: float = 0.0
var msg_t: float = 0.0
var hold_l: float = 0.0
var hold_r: float = 0.0
var mouse_l: bool = false
var mouse_r: bool = false
var last_space_ms: int = -1000
var save_t: float = 0.0
var info_t: float = 0.0
var bio_name: String = ""
var sea_name: String = ""
var info_label: Label
var msg_label: Label
var slot_styles: Array = []
var slot_counts: Array = []


func _ready() -> void:
	var sd: Dictionary = _read_save()
	if sd.has("seed"):
		seed_val = int(sd["seed"])
	else:
		randomize()
		seed_val = randi() % 1000000000
	JsNoise.seed = seed_val
	Gen.reset_caches()
	_load_inventory(sd)
	_setup_environment()
	world = World.new()
	add_child(world)
	world.edits = _load_edits(sd)
	player = Player.new(world)
	_spawn_player(3.0)
	# gera o chunk do jogador antes do primeiro quadro (senao ele cai no vazio)
	for i in range(3):
		world.update(player.x, player.z, 2, 999, 999)
	hl = _make_highlight()
	add_child(hl)
	_setup_hud()
	_refresh_hotbar()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world != null:
		_save()


# ---------------------------------------------------------------- ambiente
func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.53, 0.77, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.78)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.53, 0.77, 1.0)
	env.fog_depth_begin = 40.0
	env.fog_depth_end = 90.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.light_energy = 0.95
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 400.0
	add_child(camera)
	camera.current = true


func _make_highlight() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.02, 1.02, 1.02)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.18)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.visible = false
	return m


func _spawn_player(dy: float) -> void:
	var s: Array = Gen.find_spawn()
	player.x = s[0] + 0.5
	player.z = s[2] + 0.5
	player.y = s[1] + dy
	player.yaw = s[3]
	player.pitch = -0.12
	player.vx = 0.0
	player.vy = 0.0
	player.vz = 0.0
	player.fly = false


func _respawn() -> void:
	_spawn_player(3.0)


# ---------------------------------------------------------------- interface
func _setup_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	info_label = Label.new()
	info_label.position = Vector2(12, 8)
	info_label.add_theme_font_size_override("font_size", 16)
	info_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	info_label.add_theme_constant_override("outline_size", 4)
	cl.add_child(info_label)
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.add_theme_font_size_override("font_size", 22)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(cross)
	msg_label = Label.new()
	msg_label.anchor_left = 0.5
	msg_label.anchor_right = 0.5
	msg_label.offset_left = -400
	msg_label.offset_right = 400
	msg_label.offset_top = 90
	msg_label.offset_bottom = 130
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_font_size_override("font_size", 20)
	msg_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	msg_label.add_theme_constant_override("outline_size", 5)
	cl.add_child(msg_label)
	var hb := HBoxContainer.new()
	hb.anchor_left = 0.5
	hb.anchor_right = 0.5
	hb.anchor_top = 1.0
	hb.anchor_bottom = 1.0
	hb.offset_left = -330
	hb.offset_right = 330
	hb.offset_top = -74
	hb.offset_bottom = -12
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	cl.add_child(hb)
	for i in range(10):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(56, 56)
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(4)
		p.add_theme_stylebox_override("panel", st)
		var lab := Label.new()
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lab.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		lab.add_theme_font_size_override("font_size", 13)
		lab.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		lab.add_theme_constant_override("outline_size", 3)
		p.add_child(lab)
		hb.add_child(p)
		slot_styles.append(st)
		slot_counts.append(lab)


func _refresh_hotbar() -> void:
	for i in range(10):
		var id: int = hot[i]
		var st: StyleBoxFlat = slot_styles[i]
		var col: Color = Blk.color_of(id, 0)
		st.bg_color = Color(col.r, col.g, col.b, 0.92)
		var sel: bool = i == selected
		st.border_color = Color(1, 1, 1) if sel else Color(0.12, 0.12, 0.14)
		st.set_border_width_all(3 if sel else 1)
		var n: int = int(inv.get(id, 0))
		var lab: Label = slot_counts[i]
		lab.text = str(n)
		lab.modulate = Color(1, 1, 1) if n > 0 else Color(0.55, 0.55, 0.55)


func _say(text: String, secs: float) -> void:
	msg_label.text = text
	msg_t = secs


func _update_hud(dt: float) -> void:
	info_t -= dt
	if info_t <= 0.0:
		info_t = 0.5
		bio_name = Gen.BIO_NAME[Gen.biome_at(player.x, player.z)]
		var cdist: float = Gen.coast_dist(player.x, player.z)
		sea_name = ""
		if cdist < 40.0 and cdist > -40.0:
			sea_name = SEA_NAMES[Gen.sea_bio_at(player.x, player.z)]
	var mode: String = ""
	if player.fly:
		mode = " · Voando"
	elif player.in_water:
		mode = " · Nadando"
	var local: String = bio_name + ((" · " + sea_name) if sea_name != "" else "")
	info_label.text = "X %d  Y %d  Z %d · %s%s · %d FPS" % [floori(player.x), floori(player.y), floori(player.z), local, mode, Engine.get_frames_per_second()]
	if msg_t > 0.0:
		msg_t -= dt
		if msg_t <= 0.0:
			msg_label.text = ""
	_refresh_hotbar()


# ---------------------------------------------------------------- quadro
func _process(delta: float) -> void:
	var dt: float = minf(0.1, delta)
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured:
		var steps: int = maxi(1, ceili(dt * 60.0))
		for i in range(steps):
			var ev: int = player.physics(dt / steps)
			if ev == Player.EV_BURN:
				_respawn()
				_say("Você caiu na lava! Voltou para a superfície.", 2.6)
			elif ev == Player.EV_FALL:
				_respawn()
	world.update(player.x, player.z, RD, 2, 2)
	camera.position = Vector3(player.x, player.y + Player.EYE, player.z)
	camera.rotation = Vector3(player.pitch, player.yaw, 0.0)
	var dir: Vector3 = -camera.global_transform.basis.z
	target = world.raycast(camera.global_position, dir, 6.0)
	hl.visible = captured and not target.is_empty()
	if hl.visible:
		hl.position = Vector3(target["x"] + 0.5, target["y"] + 0.5, target["z"] + 0.5)
	if captured:
		if mouse_l:
			hold_l -= dt
			if hold_l <= 0.0:
				_break()
				hold_l = 0.22
		if mouse_r:
			hold_r -= dt
			if hold_r <= 0.0:
				_place()
				hold_r = 0.25
	water_time += dt
	world.mat_water.set_shader_parameter("time", water_time)
	_update_hud(dt)
	save_t += dt
	if save_t > 6.0:
		save_t = 0.0
		_save()


# ---------------------------------------------------------------- controles
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var rel: Vector2 = (event as InputEventMouseMotion).relative
			player.yaw -= rel.x * LOOK
			player.pitch = clampf(player.pitch - rel.y * LOOK, -1.55, 1.55)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			mouse_l = mb.pressed
			if mb.pressed:
				_break()
				hold_l = 0.22
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			mouse_r = mb.pressed
			if mb.pressed:
				_place()
				hold_r = 0.25
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			_pick()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_select((selected + 9) % 10)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_select((selected + 1) % 10)
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var k: int = ke.physical_keycode
		if k == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif k == KEY_F:
			player.fly = not player.fly
			player.vy = 0.0
		elif k == KEY_SPACE:
			var now: int = Time.get_ticks_msec()
			if now - last_space_ms < 280:
				player.fly = not player.fly
				player.vy = 0.0
			last_space_ms = now
		elif k >= KEY_1 and k <= KEY_9:
			_select(k - KEY_1)
		elif k == KEY_0:
			_select(9)


func _look_dummy() -> void:
	pass


func _select(i: int) -> void:
	selected = clampi(i, 0, 9)


func _add_item(id: int, n: int) -> void:
	inv[id] = mini(999, int(inv.get(id, 0)) + n)


func _break() -> void:
	if target.is_empty():
		return
	var y: int = target["y"]
	if y <= 0:
		return
	var id: int = target["id"]
	world.set_block(target["x"], y, target["z"], Blk.AIR)
	_add_item(id, 1)


func _place() -> void:
	if target.is_empty():
		return
	var x: int = target["x"] + target["nx"]
	var y: int = target["y"] + target["ny"]
	var z: int = target["z"] + target["nz"]
	var cur: int = world.get_block(x, y, z)
	if cur != Blk.AIR and cur != Blk.WATER and cur != Blk.LAVA:
		return
	# nao colocar dentro do proprio corpo
	if x + 1 > player.x - Player.PW and x < player.x + Player.PW and z + 1 > player.z - Player.PW and z < player.z + Player.PW and y + 1 > player.y and y < player.y + Player.PH:
		return
	var id: int = hot[selected]
	if int(inv.get(id, 0)) < 1:
		_say("Sem " + Blk.name_of(id) + " no inventário", 1.8)
		return
	inv[id] = int(inv[id]) - 1
	world.set_block(x, y, z, id)


func _pick() -> void:
	if target.is_empty():
		return
	var id: int = target["id"]
	var i: int = hot.find(id)
	if i >= 0:
		selected = i
	else:
		hot[selected] = id


# ---------------------------------------------------------------- salvamento
func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _load_inventory(sd: Dictionary) -> void:
	inv = {}
	if sd.has("inv") and sd["inv"] is Dictionary:
		for k in sd["inv"]:
			inv[int(k)] = int(sd["inv"][k])
	else:
		for id in HOT_DEFAULT:
			inv[id] = 64
	hot = HOT_DEFAULT.duplicate()
	if sd.has("hot") and sd["hot"] is Array and sd["hot"].size() == 10:
		var h: Array = []
		for v in sd["hot"]:
			h.append(int(v))
		hot = h


func _load_edits(sd: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if not sd.has("edits") or not (sd["edits"] is Dictionary):
		return out
	var raw: Dictionary = sd["edits"]
	for ck in raw:
		var inner: Dictionary = {}
		var rawi: Dictionary = raw[ck]
		for ik in rawi:
			inner[int(ik)] = int(rawi[ik])
		out[str(ck)] = inner
	return out


func _save() -> void:
	if world == null:
		return
	var ed: Dictionary = {}
	for ck in world.edits:
		var inner: Dictionary = {}
		for ik in world.edits[ck]:
			inner[str(ik)] = world.edits[ck][ik]
		ed[ck] = inner
	var iv: Dictionary = {}
	for k in inv:
		iv[str(k)] = inv[k]
	var data: Dictionary = {"seed": seed_val, "edits": ed, "inv": iv, "hot": hot}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
