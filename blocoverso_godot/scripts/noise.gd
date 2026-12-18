class_name JsNoise
extends RefCounted
## Ruido deterministico identico ao game.js: mesma semente, mesmos numeros.
## Os inteiros de 32 bits do JS (Math.imul) sao emulados com mascara 0xFFFFFFFF.

const M32 := 0xFFFFFFFF
static var seed: int = 0


static func hash2(x: int, y: int) -> float:
	var h: int = ((x * 374761393) & M32) + ((y * 668265263) & M32) + ((seed * 1442695041) & M32)
	h = h & M32
	h = ((h ^ (h >> 13)) * 1274126177) & M32
	h = h ^ (h >> 16)
	return float(h) / 4294967296.0


static func vnoise(x: float, y: float) -> float:
	var xf: float = floor(x)
	var yf: float = floor(y)
	var xi: int = int(xf)
	var yi: int = int(yf)
	var fx: float = x - xf
	var fy: float = y - yf
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = hash2(xi, yi)
	var b: float = hash2(xi + 1, yi)
	var c: float = hash2(xi, yi + 1)
	var d: float = hash2(xi + 1, yi + 1)
	return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy


static func fbm(x: float, y: float, oct: int) -> float:
	var s: float = 0.0
	var amp: float = 1.0
	var norm: float = 0.0
	var f: float = 1.0
	for i in range(oct):
		s += (vnoise(x * f, y * f) * 2.0 - 1.0) * amp
		norm += amp
		amp *= 0.5
		f *= 2.0
	return s / norm


static func hash3(x: int, y: int, z: int) -> float:
	return hash2(((x * 73856093) & M32) ^ ((z * 19349663) & M32), y + 1013)


static func n3(x: float, y: float, z: float) -> float:
	var xf: float = floor(x)
	var yf: float = floor(y)
	var zf: float = floor(z)
	var xi: int = int(xf)
	var yi: int = int(yf)
	var zi: int = int(zf)
	var fx: float = x - xf
	var fy: float = y - yf
	var fz: float = z - zf
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a00: float = hash3(xi, yi, zi) + (hash3(xi + 1, yi, zi) - hash3(xi, yi, zi)) * fx
	var a10: float = hash3(xi, yi + 1, zi) + (hash3(xi + 1, yi + 1, zi) - hash3(xi, yi + 1, zi)) * fx
	var b00: float = hash3(xi, yi, zi + 1) + (hash3(xi + 1, yi, zi + 1) - hash3(xi, yi, zi + 1)) * fx
	var b10: float = hash3(xi, yi + 1, zi + 1) + (hash3(xi + 1, yi + 1, zi + 1) - hash3(xi, yi + 1, zi + 1)) * fx
	var ya: float = a00 + (a10 - a00) * fy
	var yb: float = b00 + (b10 - b00) * fy
	return ya + (yb - ya) * fz


## Math.round do JS: arredonda .5 para cima (o round do Godot arredonda para longe de zero).
static func jround(v: float) -> int:
	return floori(v + 0.5)
