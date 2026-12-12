class_name Props
extends RefCounted
## Mô hình 3D ngoài (CC0, Poly Haven). Thiếu file thì trả null để cảnh dùng khối cơ bản thay thế.

const TABLE: String = "res://assets/models/round_wooden_table_01/round_wooden_table_01_1k.gltf"
const LANTERN: String = "res://assets/models/Lantern_01/Lantern_01_1k.gltf"
const CHAIR: String = "res://assets/models/ArmChair_01/ArmChair_01_1k.gltf"
const CHARACTERS: Array[String] = [
	"res://assets/models/characters/Superhero_Male_FullBody.gltf",
	"res://assets/models/characters/Superhero_Female_FullBody.gltf",
]


static func load_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var res: Variant = load(path)
	if res is PackedScene:
		var packed: PackedScene = res
		var node: Node = packed.instantiate()
		if node is Node3D:
			var model: Node3D = node
			return model
		node.queue_free()
	return null
