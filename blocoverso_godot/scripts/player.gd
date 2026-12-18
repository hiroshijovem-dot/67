class_name Player
extends RefCounted
## Jogador: fisica e colisao de voxel, a mesma logica do physics() do game.js.

const PW := 0.3
const PH := 1.8
const EYE := 1.62
const EV_NONE := 0
const EV_BURN := 1
const EV_FALL := 2

var world
var x: float = 8.5
var y: float = 40.0
var z: float = 8.5
var vx: float = 0.0
var vy: float = 0.0
var vz: float = 0.0
var yaw: float = 0.0
var pitch: float = -0.12
var on_ground: bool = false
var fly: bool = false
var in_water: bool = false


func _init(w) -> void:
	world = w


func collides(px: float, py: float, pz: float) -> bool:
	var e: float = 1e-4
	for yy in range(floori(py + e), floori(py + PH - e) + 1):
		for zz in range(floori(pz - PW + e), floori(pz + PW - e) + 1):
			for xx in range(floori(px - PW + e), floori(px + PW - e) + 1):
				if world.solid_at(xx, yy, zz):
					return true
	return false


## Degrau automatico: sobe 1 bloco ao andar contra uma borda baixa.
func can_step(nx: float, nz: float) -> bool:
	return on_ground and not fly and not in_water and not collides(nx, y + 1.0, nz)


## Um passo de fisica. Devolve um evento (EV_*) para o jogo reagir.
func physics(dt: float) -> int:
	var wb: int = world.get_block(floori(x), floori(y + 0.5), floori(z))
	in_water = wb == Blk.WATER or wb == Blk.ALGA
	var fxi: float = 0.0
	var fzi: float = 0.0
	if Input.is_physical_key_pressed(KEY_W):
		fzi -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		fzi += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		fxi -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		fxi += 1.0
	var ln: float = sqrt(fxi * fxi + fzi * fzi)
	if ln == 0.0:
		ln = 1.0
	fxi /= ln
	fzi /= ln
	var sy: float = sin(yaw)
	var cy: float = cos(yaw)
	var wx: float = fxi * cy + fzi * sy
	var wz: float = -fxi * sy + fzi * cy
	var sprint: bool = Input.is_physical_key_pressed(KEY_SHIFT)
	var space: bool = Input.is_physical_key_pressed(KEY_SPACE)
	var speed: float
	if fly:
		speed = 20.0 if sprint else 11.0
	else:
		speed = 6.4 if sprint else 4.3
	if in_water and not fly:
		speed *= 0.6
	var k: float = minf(1.0, dt * (14.0 if (on_ground or fly or in_water) else 3.5))
	vx += (wx * speed - vx) * k
	vz += (wz * speed - vz) * k
	if fly:
		var ty: float = (1.0 if space else 0.0) - (1.0 if sprint else 0.0)
		vy += (ty * 9.0 - vy) * minf(1.0, dt * 10.0)
	elif in_water:
		vy -= 9.0 * dt
		if space:
			vy += 22.0 * dt
		vy = clampf(vy, -3.0, 3.2)
	else:
		vy -= 28.0 * dt
		if vy < -40.0:
			vy = -40.0
		if space and on_ground:
			vy = 8.6
			on_ground = false
	var nx: float = x + vx * dt
	if collides(nx, y, z):
		if can_step(nx, z):
			y += 1.0
			x = nx
		else:
			vx = 0.0
	else:
		x = nx
	var nz2: float = z + vz * dt
	if collides(x, y, nz2):
		if can_step(x, nz2):
			y += 1.0
			z = nz2
		else:
			vz = 0.0
	else:
		z = nz2
	var ny: float = y + vy * dt
	if collides(x, ny, z):
		if vy < 0.0:
			on_ground = true
		vy = 0.0
	else:
		y = ny
		on_ground = false
	if fly and on_ground:
		fly = false
	var bx: int = floori(x)
	var bz: int = floori(z)
	if world.get_block(bx, floori(y + 0.2), bz) == Blk.LAVA or world.get_block(bx, floori(y + 1.0), bz) == Blk.LAVA:
		return EV_BURN
	if y < -20.0:
		return EV_FALL
	return EV_NONE
