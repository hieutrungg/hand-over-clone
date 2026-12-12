class_name MachineParts
extends RefCounted
## Dựng nhanh các chi tiết cho mô hình máy (khối, trụ, bu-lông, thanh nối) với vật liệu kim loại/phát sáng.
## Dùng chung cho Jaw, Box, Wire để ba máy cùng một phong cách "máy sắt cũ trong hầm".

const STEEL: Color = Color(0.2, 0.21, 0.23)
const DARK_STEEL: Color = Color(0.1, 0.1, 0.12)
const BRASS: Color = Color(0.74, 0.55, 0.2)
const RUST: Color = Color(0.36, 0.17, 0.1)
const BONE: Color = Color(0.86, 0.82, 0.7)
const BLOOD: Color = Color(0.7, 0.05, 0.05)


static func mat(color: Color, metallic: float = 0.0, rough: float = 0.7, glow: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


static func metal(color: Color = STEEL, rough: float = 0.45) -> StandardMaterial3D:
	return mat(color, 0.85, rough)


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node


static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, top_radius: float = -1.0, sides: int = 24) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node


static func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node


## Thanh trụ nối hai điểm (cục bộ của `parent`).
static func beam(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	var node: MeshInstance3D = cyl(parent, radius, maxf(length, 0.0001), (a + b) * 0.5, material, -1.0, 10)
	if length > 0.0001:
		var n: Vector3 = dir / length
		if absf(n.dot(Vector3.UP)) < 0.9999:
			node.basis = Basis(Quaternion(Vector3.UP, n))
	return node


static func bolt(parent: Node3D, pos: Vector3, radius: float = 0.035) -> void:
	var head: MeshInstance3D = cyl(parent, radius, radius * 0.9, pos, metal(Color(0.5, 0.45, 0.35), 0.35), -1.0, 6)
	head.name = "Bolt"


## Bu-lông ở bốn góc của một tấm hình chữ nhật (nằm ở độ cao y, cách mép `inset`).
static func corner_bolts(parent: Node3D, size_x: float, size_z: float, y: float, inset: float = 0.09, radius: float = 0.035) -> void:
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			bolt(parent, Vector3(float(sx) * (size_x * 0.5 - inset), y, float(sz) * (size_z * 0.5 - inset)), radius)


## Đế chung: bệ thép dày + viền đồng + bu-lông + bốn chân. Trả về độ cao mặt trên.
static func pedestal(parent: Node3D, size_x: float, size_z: float) -> float:
	var steel: StandardMaterial3D = metal(STEEL, 0.5)
	var trim: StandardMaterial3D = metal(BRASS, 0.35)
	box(parent, Vector3(size_x, 0.14, size_z), Vector3(0, 0.1, 0), steel)
	box(parent, Vector3(size_x + 0.06, 0.03, size_z + 0.06), Vector3(0, 0.185, 0), trim)
	box(parent, Vector3(size_x - 0.1, 0.03, size_z - 0.1), Vector3(0, 0.215, 0), metal(DARK_STEEL, 0.6))
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			cyl(parent, 0.07, 0.08, Vector3(float(sx) * (size_x * 0.5 - 0.1), 0.04, float(sz) * (size_z * 0.5 - 0.1)), metal(DARK_STEEL, 0.5), 0.09)
	corner_bolts(parent, size_x, size_z, 0.215 + 0.02, 0.1)
	return 0.23
