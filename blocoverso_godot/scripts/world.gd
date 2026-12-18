class_name World
extends Node3D
## Mundo: guarda os chunks, gera conforme o jogador anda, monta as malhas e aplica
## quebrar/colocar blocos (as edicoes ficam guardadas por chunk e por indice).

var chunks: Dictionary = {}     # Vector2i -> ChunkData
var edits: Dictionary = {}      # "cx,cz" -> {indice: id}
var offsets: Array = []         # deslocamentos de chunk, do mais perto para o mais longe
var mat_opaque: StandardMaterial3D
var mat_glass: StandardMaterial3D
var mat_algae: StandardMaterial3D
var mat_leaves: ShaderMaterial
var mat_water: ShaderMaterial
var edits_dirty: bool = false
# geracao em segundo plano: uma thread so roda Gen.gen_chunk; chunks e malhas ficam no quadro principal
var _mutex := Mutex.new()        # protege _queue e _done
var _sem := Semaphore.new()      # um sinal por pedido na fila, e um para encerrar
var _thread: Thread
var _queue: Array = []           # pedidos [Vector2i, serial, edits do chunk]
var _done: Array = []            # prontos [Vector2i, serial, ChunkData]
var _asked: Dictionary = {}      # Vector2i -> serial do pedido valido (so o quadro principal mexe aqui)
var _serial: int = 0
var _quit: bool = false


func _ready() -> void:
	# texturas do atlas em pixel art, com vizinho mais proximo (igual ao NearestFilter do site)
	var atlas_tex: Texture2D = Atlas.get_texture()
	mat_opaque = StandardMaterial3D.new()
	mat_opaque.vertex_color_use_as_albedo = true
	mat_opaque.albedo_texture = atlas_tex
	mat_opaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat_opaque.roughness = 0.95
	mat_glass = StandardMaterial3D.new()
	mat_glass.vertex_color_use_as_albedo = true
	mat_glass.albedo_texture = atlas_tex
	mat_glass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_algae = StandardMaterial3D.new()
	mat_algae.vertex_color_use_as_albedo = true
	mat_algae.albedo_texture = atlas_tex
	mat_algae.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat_algae.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat_algae.alpha_scissor_threshold = 0.5
	mat_algae.cull_mode = BaseMaterial3D.CULL_DISABLED
	# folhagem: recorte alfa e balanco com o vento (shaders/leaves.gdshader)
	mat_leaves = ShaderMaterial.new()
	mat_leaves.shader = load("res://shaders/leaves.gdshader")
	mat_leaves.set_shader_parameter("albedo_tex", atlas_tex)
	mat_water = ShaderMaterial.new()
	mat_water.shader = load("res://shaders/water.gdshader")
	_make_offsets(12)
	_thread = Thread.new()
	_thread.start(_gen_worker)


func _make_offsets(rmax: int) -> void:
	offsets.clear()
	for dz in range(-rmax, rmax + 1):
		for dx in range(-rmax, rmax + 1):
			offsets.append(Vector2i(dx, dz))
	offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x * a.x + a.y * a.y < b.x * b.x + b.y * b.y)


func get_block(x: int, y: int, z: int) -> int:
	if y < 0:
		return Blk.STONE
	if y >= Gen.CH:
		return Blk.AIR
	var cd: ChunkData = chunks.get(Vector2i(x >> 4, z >> 4))
	if cd == null:
		return Blk.AIR
	return cd.data[Gen.cidx(x & 15, y, z & 15)]


## Para colisao: chunk ainda nao gerado conta como parede (igual ao JS).
func solid_at(x: int, y: int, z: int) -> bool:
	if y < 0:
		return true
	if y >= Gen.CH:
		return false
	var cd: ChunkData = chunks.get(Vector2i(x >> 4, z >> 4))
	if cd == null:
		return true
	return Blk.is_solid(cd.data[Gen.cidx(x & 15, y, z & 15)])


func set_block(x: int, y: int, z: int, id: int) -> void:
	if y < 0 or y >= Gen.CH:
		return
	var cx: int = x >> 4
	var cz: int = z >> 4
	var cd: ChunkData = chunks.get(Vector2i(cx, cz))
	if cd == null:
		return
	var lx: int = x & 15
	var lz: int = z & 15
	var i: int = Gen.cidx(lx, y, lz)
	cd.data[i] = id
	if id != 0 and y > cd.max_y:
		cd.max_y = y
	var ek: String = str(cx) + "," + str(cz)
	if not edits.has(ek):
		edits[ek] = {}
	edits[ek][i] = id
	edits_dirty = true
	_remesh(cx, cz)
	if lx == 0:
		_remesh(cx - 1, cz)
	if lx == 15:
		_remesh(cx + 1, cz)
	if lz == 0:
		_remesh(cx, cz - 1)
	if lz == 15:
		_remesh(cx, cz + 1)


func _remesh(cx: int, cz: int) -> void:
	var cd: ChunkData = chunks.get(Vector2i(cx, cz))
	if cd != null and cd.built:
		_build_mesh(cd)


## Gera chunks e malhas em volta do jogador e descarrega os que ficaram longe.
func update(px: float, pz: float, rd: int, max_gen: int, max_mesh: int) -> void:
	var pcx: int = floori(px) >> 4
	var pcz: int = floori(pz) >> 4
	_collect(pcx, pcz, rd)
	_drop_far(pcx, pcz, rd)
	var asked_n: int = 0
	for o in offsets:
		if absi(o.x) > rd + 1 or absi(o.y) > rd + 1:
			continue
		var k := Vector2i(pcx + o.x, pcz + o.y)
		if chunks.has(k) or _asked.has(k):
			continue
		if asked_n >= max_gen:
			break
		_ask(k)
		asked_n += 1
	var mesh_n: int = 0
	for o in offsets:
		if mesh_n >= max_mesh:
			break
		if absi(o.x) > rd or absi(o.y) > rd:
			continue
		var k2 := Vector2i(pcx + o.x, pcz + o.y)
		var cd: ChunkData = chunks.get(k2)
		if cd == null or (cd.built and not cd.dirty):
			continue
		if not _has_neighbors(k2):
			continue
		_build_mesh(cd)
		mesh_n += 1
	var far: Array = []
	for k3 in chunks.keys():
		if absi(k3.x - pcx) > rd + 3 or absi(k3.y - pcz) > rd + 3:
			far.append(k3)
	for k4 in far:
		_unload(k4)


## Gera na hora, no quadro principal, os chunks em volta do ponto, sem esperar a thread.
## Usado no inicio e ao renascer: sem isso o jogador cairia no vazio.
func load_now(px: float, pz: float, rd: int) -> void:
	var pcx: int = floori(px) >> 4
	var pcz: int = floori(pz) >> 4
	for o in offsets:
		if absi(o.x) > rd or absi(o.y) > rd:
			continue
		var k := Vector2i(pcx + o.x, pcz + o.y)
		if chunks.has(k):
			continue
		_asked.erase(k)   # um pedido antigo desse chunk nao vale mais
		chunks[k] = Gen.gen_chunk(k.x, k.y, edits)


## Thread de geracao: so roda Gen.gen_chunk. Nao toca em chunks, edits nem em nos da cena.
func _gen_worker() -> void:
	while true:
		_sem.wait()
		_mutex.lock()
		if _quit:
			_mutex.unlock()
			return
		var job: Array = []
		if not _queue.is_empty():
			job = _queue.pop_front()
		_mutex.unlock()
		if job.is_empty():
			continue   # pedido descartado enquanto esperava
		var k: Vector2i = job[0]
		var cd: ChunkData = Gen.gen_chunk(k.x, k.y, job[2])
		_mutex.lock()
		_done.append([k, job[1], cd])
		_mutex.unlock()


## Pede a thread o chunk k. Os edits do chunk vao como copia: o quadro principal segue mexendo neles.
func _ask(k: Vector2i) -> void:
	_serial += 1
	_asked[k] = _serial
	var key: String = str(k.x) + "," + str(k.y)
	var one: Dictionary = {}
	var e = edits.get(key)
	if e != null:
		one[key] = e.duplicate()
	_mutex.lock()
	_queue.append([k, _serial, one])
	_mutex.unlock()
	_sem.post()


## Entrega os chunks que a thread terminou. Resultado de pedido que ja nao vale (serial diferente) e descartado.
func _collect(pcx: int, pcz: int, rd: int) -> void:
	_mutex.lock()
	var got: Array = _done.duplicate()
	_done.clear()
	_mutex.unlock()
	for item in got:
		var k: Vector2i = item[0]
		if _asked.get(k) != item[1]:
			continue
		_asked.erase(k)
		if chunks.has(k) or absi(k.x - pcx) > rd + 3 or absi(k.y - pcz) > rd + 3:
			continue
		chunks[k] = item[2]


## Tira da fila os pedidos que ja ficaram longe do jogador.
func _drop_far(pcx: int, pcz: int, rd: int) -> void:
	_mutex.lock()
	var keep: Array = []
	for job in _queue:
		var k: Vector2i = job[0]
		if absi(k.x - pcx) <= rd + 2 and absi(k.y - pcz) <= rd + 2:
			keep.append(job)
		elif _asked.get(k) == job[1]:
			_asked.erase(k)
	_queue = keep
	_mutex.unlock()


func _exit_tree() -> void:
	_mutex.lock()
	_quit = true
	_mutex.unlock()
	_sem.post()
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func _has_neighbors(k: Vector2i) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if not chunks.has(Vector2i(k.x + dx, k.y + dz)):
				return false
	return true


func _unload(k: Vector2i) -> void:
	var cd: ChunkData = chunks.get(k)
	if cd != null and cd.node != null:
		cd.node.queue_free()
	chunks.erase(k)


func _build_mesh(cd: ChunkData) -> void:
	if cd.node != null:
		cd.node.queue_free()
		cd.node = null
	var parts: Array = Mesher.build(self, cd)
	var root := Node3D.new()
	add_child(root)
	_add_part(root, parts[0], mat_opaque)
	_add_part(root, parts[1], mat_glass)
	_add_part(root, parts[2], mat_water)
	_add_part(root, parts[3], mat_algae)
	_add_part(root, parts[4], mat_leaves)
	cd.node = root
	cd.built = true
	cd.dirty = false


func _add_part(root: Node3D, buf, mat: Material) -> void:
	if buf.idx.is_empty():
		return
	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = buf.p
	arrs[Mesh.ARRAY_NORMAL] = buf.n
	arrs[Mesh.ARRAY_COLOR] = buf.c
	if buf.uv.size() == buf.p.size():
		arrs[Mesh.ARRAY_TEX_UV] = buf.uv
	if buf.wv.size() == buf.p.size():
		arrs[Mesh.ARRAY_TEX_UV2] = buf.wv
	arrs[Mesh.ARRAY_INDEX] = buf.idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	am.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	root.add_child(mi)


## Raio na mira: anda pela grade de blocos (DDA), igual ao raycast do JS.
func raycast(origin: Vector3, d: Vector3, maxd: float) -> Dictionary:
	var x: int = floori(origin.x)
	var y: int = floori(origin.y)
	var z: int = floori(origin.z)
	var sx: int = int(signf(d.x))
	var sy: int = int(signf(d.y))
	var sz: int = int(signf(d.z))
	var tdx: float = absf(1.0 / d.x) if d.x != 0.0 else 1e30
	var tdy: float = absf(1.0 / d.y) if d.y != 0.0 else 1e30
	var tdz: float = absf(1.0 / d.z) if d.z != 0.0 else 1e30
	var tx: float = ((x + 1 - origin.x) if sx > 0 else (origin.x - x)) * tdx if d.x != 0.0 else 1e30
	var ty: float = ((y + 1 - origin.y) if sy > 0 else (origin.y - y)) * tdy if d.y != 0.0 else 1e30
	var tz: float = ((z + 1 - origin.z) if sz > 0 else (origin.z - z)) * tdz if d.z != 0.0 else 1e30
	var nx: int = 0
	var ny: int = 0
	var nz: int = 0
	var t: float = 0.0
	while t <= maxd:
		var id: int = get_block(x, y, z)
		if Blk.is_solid(id):
			return {"x": x, "y": y, "z": z, "id": id, "nx": nx, "ny": ny, "nz": nz}
		if tx < ty and tx < tz:
			x += sx
			t = tx
			tx += tdx
			nx = -sx
			ny = 0
			nz = 0
		elif ty < tz:
			y += sy
			t = ty
			ty += tdy
			nx = 0
			ny = -sy
			nz = 0
		else:
			z += sz
			t = tz
			tz += tdz
			nx = 0
			ny = 0
			nz = -sz
	return {}
