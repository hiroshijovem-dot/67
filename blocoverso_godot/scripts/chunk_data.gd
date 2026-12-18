class_name ChunkData
extends RefCounted
## Um pedaco de 16x64x16 do mundo: os blocos, o bioma de cada coluna e o nó da malha.

var cx: int = 0
var cz: int = 0
var data: PackedByteArray
var bio: PackedByteArray
var max_y: int = 0
var node: Node3D = null
var built: bool = false
var dirty: bool = true
