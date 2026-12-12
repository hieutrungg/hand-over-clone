extends SceneTree
## In kích thước (AABB) của mọi mô hình glTF trong assets/models để căn tỉ lệ.


func _init() -> void:
	var dir: DirAccess = DirAccess.open("res://assets/models")
	var names: Array[String] = []
	for d: String in dir.get_directories():
		names.append(d)
	names.sort()
	for n: String in names:
		var sub: DirAccess = DirAccess.open("res://assets/models/" + n)
		for f: String in sub.get_files():
			if f.ends_with(".gltf"):
				var res: PackedScene = load("res://assets/models/%s/%s" % [n, f]) as PackedScene
				if res == null:
					print(n, " LOAD FAIL")
					continue
				var root: Node3D = res.instantiate() as Node3D
				var box: AABB = _aabb(root, Transform3D.IDENTITY)
				print("%s %s size=(%.2f %.2f %.2f) min=(%.2f %.2f %.2f)" % [n, f, box.size.x, box.size.y, box.size.z, box.position.x, box.position.y, box.position.z])
				root.free()
	quit()


func _aabb(node: Node, xf: Transform3D) -> AABB:
	var result: AABB = AABB()
	var first: bool = true
	var local: Transform3D = xf
	if node is Node3D:
		var n3: Node3D = node
		local = xf * n3.transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var b: AABB = local * mi.get_aabb()
		result = b
		first = false
	for c: Node in node.get_children():
		var cb: AABB = _aabb(c, local)
		if cb.size == Vector3.ZERO:
			continue
		result = cb if first else result.merge(cb)
		first = false
	return result
