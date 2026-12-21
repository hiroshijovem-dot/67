class_name World
extends Node3D
## Mundo: guarda os chunks, gera conforme o jogador anda, monta as malhas e aplica
## quebrar/colocar blocos (as edicoes ficam guardadas por chunk e por indice).
## Terreno e malhas saem em threads: o quadro principal so pede, recebe e liga os nos.

var chunks: Dictionary = {}     # Vector2i -> ChunkData
var edits: Dictionary = {}      # "cx,cz" -> {indice: id}
var offsets: Array = []         # deslocamentos de chunk, do mais perto para o mais longe
var mat_opaque: StandardMaterial3D
var mat_glass: StandardMaterial3D
var mat_algae: StandardMaterial3D
var mat_leaves: ShaderMaterial
var mat_water: ShaderMaterial
var edits_dirty: bool = false
## cliente de um mundo do host (party): nao roda a agua, que e so do host, e nao espalha mudancas sozinho
var cliente: bool = false
## mudanca de bloco feita aqui (quebrar, colocar ou agua): a party manda para os outros jogadores
signal bloco_mudou(x: int, y: int, z: int, id: int)
var edits_sujas: Dictionary = {}  # chunks ("cx,cz") com edicao desde o ultimo save: so esses viram arquivo
# threads: uma para o terreno (Gen.gen_chunk), outra para as malhas (Mesher.build).
# Cada pedido leva um numero de serie; resposta de pedido que ja nao vale e descartada.
var _mutex := Mutex.new()        # protege as filas, as respostas e _quit
# geracao e montagem usam caches estaticos (Gen, Mesher): so uma por vez, seja na thread ou no quadro principal
var _gen_mutex := Mutex.new()
var _mesh_mutex := Mutex.new()
var _gsem := Semaphore.new()     # um sinal por pedido de terreno, e um para encerrar
var _msem := Semaphore.new()     # o mesmo, para as malhas
var _gthread: Thread
var _mthread: Thread
## true quando o build tem threads (web com threads, PC, Android). No web sem threads
## o terreno e a malha saem no proprio quadro, um por quadro, sem travar o navegador.
var _threads: bool = false
## para testes: forca o caminho sem threads mesmo num build que tem threads
static var forcar_sincrono: bool = false
var _gqueue: Array = []          # pedidos de terreno [Vector2i, serie, edits do chunk]
var _gdone: Array = []           # terrenos prontos [Vector2i, serie, ChunkData]
var _gasked: Dictionary = {}     # Vector2i -> serie do pedido de terreno valido
var _mqueue: Array = []          # pedidos de malha [Vector2i, serie, instantaneo]
var _mdone: Array = []           # malhas prontas [Vector2i, serie, partes]
var _masked: Dictionary = {}     # Vector2i -> serie do pedido de malha valido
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
	# tabelas da montagem prontas antes de as threads comecarem
	Mesher.prepare()
	_threads = OS.has_feature("threads") and not forcar_sincrono
	if _threads:
		_gthread = Thread.new()
		_gthread.start(_gen_worker)
		_mthread = Thread.new()
		_mthread.start(_mesh_worker)


func _exit_tree() -> void:
	_mutex.lock()
	_quit = true
	_mutex.unlock()
	_gsem.post()
	_msem.post()
	if _gthread != null and _gthread.is_started():
		_gthread.wait_to_finish()
	if _mthread != null and _mthread.is_started():
		_mthread.wait_to_finish()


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


## Para a camera da terceira pessoa: so bloco de chunk ja gerado tampa a visao, e folhagem nao conta.
## Chunk nao gerado ou folha que bloqueasse faria a camera encolher ate a cabeca do jogador
## (dentro da arvore ou enquanto o mundo carrega) e saltar de volta quando ele sai.
func bloqueia_camera(x: int, y: int, z: int) -> bool:
	if y < 0:
		return true
	if y >= Gen.CH:
		return false
	var cd: ChunkData = chunks.get(Vector2i(x >> 4, z >> 4))
	if cd == null:
		return false
	var id: int = cd.data[Gen.cidx(x & 15, y, z & 15)]
	return Blk.is_solid(id) and not Blk.is_foliage(id)


func set_block(x: int, y: int, z: int, id: int) -> void:
	var keys := {}
	if not _put(x, y, z, id, keys):
		return
	# buraco debaixo do mar: a agua de cima ou dos lados entra nele (ver _flow_tick)
	if id == Blk.AIR and y <= Gen.SEA:
		_enqueue(Vector3i(x, y, z), 0)
	for k in keys:
		_remesh(k.x, k.y)
	bloco_mudou.emit(x, y, z, id)


## Aplica uma mudanca que veio do host (outro jogador). Nao avisa de volta: so troca o bloco.
func aplica_remoto(x: int, y: int, z: int, id: int) -> void:
	if y < 0 or y >= Gen.CH:
		return
	var cx: int = x >> 4
	var cz: int = z >> 4
	var lx: int = x & 15
	var lz: int = z & 15
	var i: int = Gen.cidx(lx, y, lz)
	var ek: String = str(cx) + "," + str(cz)
	if not edits.has(ek):
		edits[ek] = {}
	edits[ek][i] = id
	var cd: ChunkData = chunks.get(Vector2i(cx, cz))
	if cd == null:
		return
	cd.data[i] = id
	if id != 0 and y > cd.max_y:
		cd.max_y = y
	var keys := {Vector2i(cx, cz): true}
	if lx == 0:
		keys[Vector2i(cx - 1, cz)] = true
	if lx == 15:
		keys[Vector2i(cx + 1, cz)] = true
	if lz == 0:
		keys[Vector2i(cx, cz - 1)] = true
	if lz == 15:
		keys[Vector2i(cx, cz + 1)] = true
	for k in keys:
		_remesh(k.x, k.y)


## Troca um bloco e guarda a edicao, sem refazer malhas. Junta em keys os chunks que mudaram.
func _put(x: int, y: int, z: int, id: int, keys: Dictionary) -> bool:
	if y < 0 or y >= Gen.CH:
		return false
	var cx: int = x >> 4
	var cz: int = z >> 4
	var cd: ChunkData = chunks.get(Vector2i(cx, cz))
	if cd == null:
		return false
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
	edits_sujas[ek] = true
	keys[Vector2i(cx, cz)] = true
	if lx == 0:
		keys[Vector2i(cx - 1, cz)] = true
	if lx == 15:
		keys[Vector2i(cx + 1, cz)] = true
	if lz == 0:
		keys[Vector2i(cx, cz - 1)] = true
	if lz == 15:
		keys[Vector2i(cx, cz + 1)] = true
	return true


# ---------------------------------------------------------------- escoamento da agua
const FLOW_TICK_MS := 100      # intervalo entre tiques de escoamento
const FLOW_DELAY_MS := 250     # tempo entre uma camada de agua e a proxima
const FLOW_MAX := 150          # celulas examinadas por tique (para nao pesar no quadro)
var _flow: Array = []          # [Vector3i, instante em ms] celulas a examinar
var _flow_last: int = 0


func _enqueue(p: Vector3i, delay: int) -> void:
	if cliente:
		return
	_flow.append([p, Time.get_ticks_msec() + delay])


## A agua desce e se espalha para o ar vizinho, nunca para cima, e so ate o nivel do mar.
## Um buraco (ar debaixo do mar) recebe agua se a agua de cima ou dos lados o toca.
func _flow_tick() -> void:
	var now: int = Time.get_ticks_msec()
	var todo: Array = []
	var keep: Array = []
	for e in _flow:
		if e[1] <= now and todo.size() < FLOW_MAX:
			todo.append(e[0])
		else:
			keep.append(e)
	_flow = keep
	var keys := {}
	for p in todo:
		_examine(p, keys)
	for k in keys:
		_remesh(k.x, k.y)


func _examine(p: Vector3i, keys: Dictionary) -> void:
	var here: int = get_block(p.x, p.y, p.z)
	if here == Blk.WATER:
		for d in [Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var q: Vector3i = p + d
			if q.y < 0 or q.y > Gen.SEA:
				continue
			if get_block(q.x, q.y, q.z) == Blk.AIR and _put(q.x, q.y, q.z, Blk.WATER, keys):
				_enqueue(q, FLOW_DELAY_MS)
	elif here == Blk.AIR and p.y <= Gen.SEA:
		for d in [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if get_block(p.x + d.x, p.y + d.y, p.z + d.z) == Blk.WATER:
				if _put(p.x, p.y, p.z, Blk.WATER, keys):
					_enqueue(p, FLOW_DELAY_MS)
				return


## Refaz a malha de um chunk (em thread). Se ja havia um pedido, ele passa a valer menos: o novo ganha.
func _remesh(cx: int, cz: int) -> void:
	var k := Vector2i(cx, cz)
	var cd: ChunkData = chunks.get(k)
	if cd != null and (cd.built or _masked.has(k)):
		_ask_mesh(k)


## Gera chunks e malhas em volta do jogador e descarrega os que ficaram longe.
## max_gen: pedidos novos de terreno por quadro. max_mesh: pedidos novos de malha por quadro.
func update(px: float, pz: float, rd: int, max_gen: int, max_mesh: int) -> void:
	if not _threads:
		# sem threads, cada chunk gerado ou malhado trava o quadro: nunca os dois no mesmo quadro,
		# um quadro gera um chunk e o seguinte malha outro (o pico de cada quadro cai pela metade)
		if Engine.get_process_frames() % 2 == 0:
			max_gen = mini(max_gen, 1)
			max_mesh = 0
		else:
			max_gen = 0
			max_mesh = mini(max_mesh, 1)
	var now_ms: int = Time.get_ticks_msec()
	if not _flow.is_empty() and now_ms - _flow_last >= FLOW_TICK_MS:
		_flow_last = now_ms
		_flow_tick()
	var pcx: int = floori(px) >> 4
	var pcz: int = floori(pz) >> 4
	_collect(pcx, pcz, rd)
	_collect_meshes()
	_drop_far(pcx, pcz, rd)
	var asked_n: int = 0
	for o in offsets:
		if absi(o.x) > rd + 1 or absi(o.y) > rd + 1:
			continue
		var k := Vector2i(pcx + o.x, pcz + o.y)
		if chunks.has(k) or _gasked.has(k):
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
		if cd == null or (cd.built and not cd.dirty) or _masked.has(k2):
			continue
		if not _has_neighbors(k2):
			continue
		_ask_mesh(k2)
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
	_gen_mutex.lock()
	for o in offsets:
		if absi(o.x) > rd or absi(o.y) > rd:
			continue
		var k := Vector2i(pcx + o.x, pcz + o.y)
		if chunks.has(k):
			continue
		_gasked.erase(k)   # um pedido antigo desse chunk nao vale mais
		chunks[k] = Gen.gen_chunk(k.x, k.y, edits)
	_gen_mutex.unlock()


## Monta na hora, no quadro principal, as malhas em volta do ponto. So no inicio, antes do primeiro quadro.
func build_now(px: float, pz: float, rd: int) -> void:
	var pcx: int = floori(px) >> 4
	var pcz: int = floori(pz) >> 4
	for o in offsets:
		if absi(o.x) > rd or absi(o.y) > rd:
			continue
		var k := Vector2i(pcx + o.x, pcz + o.y)
		var cd: ChunkData = chunks.get(k)
		if cd == null or (cd.built and not cd.dirty) or not _has_neighbors(k):
			continue
		_masked.erase(k)   # um pedido de malha desse chunk nao vale mais
		_mesh_mutex.lock()
		var parts: Array = Mesher.build(_snapshot(cd))
		_mesh_mutex.unlock()
		_attach(cd, parts)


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
	_masked.erase(k)


# ---------------------------------------------------------------- threads

## Thread do terreno: so roda Gen.gen_chunk. Nao toca em chunks, edits nem em nos da cena.
func _gen_worker() -> void:
	while true:
		_gsem.wait()
		_mutex.lock()
		if _quit:
			_mutex.unlock()
			return
		var job: Array = []
		if not _gqueue.is_empty():
			job = _gqueue.pop_front()
		_mutex.unlock()
		if job.is_empty():
			continue   # pedido descartado enquanto esperava
		var k: Vector2i = job[0]
		_gen_mutex.lock()
		var cd: ChunkData = Gen.gen_chunk(k.x, k.y, job[2])
		_gen_mutex.unlock()
		_mutex.lock()
		_gdone.append([k, job[1], cd])
		_mutex.unlock()


## Thread das malhas: so roda Mesher.build sobre o instantaneo recebido. Nao toca no mundo.
func _mesh_worker() -> void:
	while true:
		_msem.wait()
		_mutex.lock()
		if _quit:
			_mutex.unlock()
			return
		var job: Array = []
		if not _mqueue.is_empty():
			job = _mqueue.pop_front()
		_mutex.unlock()
		if job.is_empty():
			continue
		_mesh_mutex.lock()
		var parts: Array = Mesher.build(job[2])
		_mesh_mutex.unlock()
		_mutex.lock()
		_mdone.append([job[0], job[1], parts])
		_mutex.unlock()


## Pede a thread o terreno do chunk k. Os edits vao como copia: o quadro principal segue mexendo neles.
func _ask(k: Vector2i) -> void:
	_serial += 1
	_gasked[k] = _serial
	var key: String = str(k.x) + "," + str(k.y)
	var one: Dictionary = {}
	var e = edits.get(key)
	if e != null:
		one[key] = e.duplicate()
	if not _threads:
		# sem thread: gera agora e entrega no proximo quadro (_collect)
		_gdone.append([k, _serial, Gen.gen_chunk(k.x, k.y, one)])
		return
	_mutex.lock()
	_gqueue.append([k, _serial, one])
	_mutex.unlock()
	_gsem.post()


## Pede a thread a malha do chunk k, com um instantaneo do chunk e dos vizinhos agora.
func _ask_mesh(k: Vector2i) -> void:
	var cd: ChunkData = chunks.get(k)
	if cd == null:
		return
	_serial += 1
	_masked[k] = _serial
	cd.dirty = true
	var snap: Dictionary = _snapshot(cd)
	if not _threads:
		_mdone.append([k, _serial, Mesher.build(snap)])
		return
	_mutex.lock()
	_mqueue.append([k, _serial, snap])
	_mutex.unlock()
	_msem.post()


## Copia dos blocos do chunk e dos 8 vizinhos, para a malha ser montada sem tocar no mundo.
func _snapshot(cd: ChunkData) -> Dictionary:
	var nb: Dictionary = {}
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var n: ChunkData = chunks.get(Vector2i(cd.cx + dx, cd.cz + dz))
			if n != null:
				nb[Vector2i(dx, dz)] = n.data.duplicate()
	return {"cx": cd.cx, "cz": cd.cz, "max_y": cd.max_y, "data": nb[Vector2i(0, 0)], "bio": cd.bio.duplicate(), "nb": nb}


## Entrega os terrenos que a thread terminou. Resposta de pedido que ja nao vale e descartada.
func _collect(pcx: int, pcz: int, rd: int) -> void:
	_mutex.lock()
	var got: Array = _gdone.duplicate()
	_gdone.clear()
	_mutex.unlock()
	for item in got:
		var k: Vector2i = item[0]
		if _gasked.get(k) != item[1]:
			continue
		_gasked.erase(k)
		if chunks.has(k) or absi(k.x - pcx) > rd + 3 or absi(k.y - pcz) > rd + 3:
			continue
		chunks[k] = item[2]


## Liga as malhas que a thread terminou. Resposta de pedido que ja nao vale e descartada.
func _collect_meshes() -> void:
	_mutex.lock()
	var got: Array = _mdone.duplicate()
	_mdone.clear()
	_mutex.unlock()
	for item in got:
		var k: Vector2i = item[0]
		if _masked.get(k) != item[1]:
			continue
		_masked.erase(k)
		var cd: ChunkData = chunks.get(k)
		if cd != null:
			_attach(cd, item[2])


## Tira das filas os pedidos que ja ficaram longe do jogador (terreno e malha).
func _drop_far(pcx: int, pcz: int, rd: int) -> void:
	_mutex.lock()
	_gqueue = _keep_near(_gqueue, _gasked, pcx, pcz, rd + 2)
	_mqueue = _keep_near(_mqueue, _masked, pcx, pcz, rd + 2)
	_mutex.unlock()


## Mantem os pedidos perto do jogador. Os que saem tambem somem do registro de pedidos validos.
func _keep_near(queue: Array, asked: Dictionary, pcx: int, pcz: int, r: int) -> Array:
	var keep: Array = []
	for job in queue:
		var k: Vector2i = job[0]
		if absi(k.x - pcx) <= r and absi(k.y - pcz) <= r:
			keep.append(job)
		elif asked.get(k) == job[1]:
			asked.erase(k)
	return keep


## Liga a malha pronta ao chunk: troca o no antigo pelo novo.
func _attach(cd: ChunkData, parts: Array) -> void:
	if cd.node != null:
		cd.node.queue_free()
		cd.node = null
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
