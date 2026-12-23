class_name MachineParts
extends RefCounted
## Dựng nhanh các chi tiết cho mô hình máy (khối vát cạnh, khối tiện, bu-lông, thanh nối) với vật liệu cũ mòn/phát sáng.
## Dùng chung để năm máy cùng một phong cách "máy sắt cũ trong hầm".

const STEEL: Color = Color(0.34, 0.35, 0.37)
const DARK_STEEL: Color = Color(0.17, 0.17, 0.19)
const BRASS: Color = Color(0.74, 0.55, 0.2)
const RUST: Color = Color(0.36, 0.17, 0.1)
const BONE: Color = Color(0.86, 0.82, 0.7)
const BLOOD: Color = Color(0.7, 0.05, 0.05)
const GUM: Color = Color(0.5, 0.11, 0.12)
## Đoạn ngắn hơn chừng này trên biên dạng tiện được coi là cạnh vát (bị mòn sáng lên).
const EDGE: float = 0.035

static var _meshes: Dictionary = {}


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


static func metal(color: Color = STEEL, rough: float = 0.45) -> ShaderMaterial:
	return worn(color, 0.65, rough, 0.0)


## Bề mặt cũ có vết xước, loang màu và cạnh mòn; `rust` 0..1 là mức gỉ.
static func worn(color: Color, metallic: float, rough: float, rust: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/shaders/worn.gdshader")
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("metal", metallic)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("rust", rust)
	return m


static func _place(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	return _place(parent, _beveled_box(size), pos, material)


## Khối hộp vát cạnh, pháp tuyến ở cạnh chuyển dần giữa hai mặt nên trông bo tròn.
static func _beveled_box(size: Vector3) -> ArrayMesh:
	var key: String = "box%s" % size
	if _meshes.has(key):
		return _meshes[key]
	var bevel: float = minf(0.018, minf(size.x, minf(size.y, size.z)) * 0.25)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for a: float in [-1.0, 1.0]:
			# Mặt vuông góc với trục.
			var face: Array[Array] = []
			for uv: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var sign: Vector3 = Vector3.ZERO
				sign[axis] = a
				sign[u] = uv.x
				sign[v] = uv.y
				face.append(_corner(size, bevel, sign, axis))
			_polygon(tool, face, Color.WHITE)
			# Cạnh song song với trục.
			for b: float in [-1.0, 1.0]:
				var low: Vector3 = Vector3.ZERO
				low[u] = a
				low[v] = b
				low[axis] = -1.0
				var high: Vector3 = low
				high[axis] = 1.0
				_polygon(tool, [_corner(size, bevel, low, u), _corner(size, bevel, high, u), _corner(size, bevel, high, v), _corner(size, bevel, low, v)], Color.BLACK)
	for i: int in 8:
		var sign: Vector3 = Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
		_polygon(tool, [_corner(size, bevel, sign, 0), _corner(size, bevel, sign, 1), _corner(size, bevel, sign, 2)], Color.BLACK)
	var mesh: ArrayMesh = tool.commit()
	_meshes[key] = mesh
	return mesh


## Đỉnh của khối vát ở góc `sign`, phía mặt vuông góc với `axis`: [vị trí, pháp tuyến].
static func _corner(size: Vector3, bevel: float, sign: Vector3, axis: int) -> Array:
	var normal: Vector3 = Vector3.ZERO
	normal[axis] = sign[axis]
	return [sign * (size * 0.5 - Vector3.ONE * bevel) + normal * bevel, normal]


## Đa giác lồi từ các cặp [vị trí, pháp tuyến]; tự chọn chiều để mặt ngoài hướng theo pháp tuyến.
static func _polygon(tool: SurfaceTool, points: Array[Array], color: Color) -> void:
	var at: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var outward: Vector3 = Vector3.ZERO
	for entry: Array in points:
		var p: Vector3 = entry[0]
		var n: Vector3 = entry[1]
		at.append(p)
		normals.append(n)
		outward += n
	var flip: bool = (at[1] - at[0]).cross(at[2] - at[0]).dot(outward) > 0.0
	for k: int in range(1, at.size() - 1):
		var order: Array[int] = [0, k, k + 1]
		if flip:
			order = [0, k + 1, k]
		for i: int in order:
			tool.set_color(color)
			tool.set_normal(normals[i])
			tool.add_vertex(at[i])


## Khối tiện: quay biên dạng (x = bán kính, y = độ cao, đi từ dưới lên) quanh trục Y.
## `smooth`: mặt cong liền mạch. `pleat`: độ sâu nếp gấp ở đáy, nhạt dần lên trên (váy).
static func lathe(parent: Node3D, profile: PackedVector2Array, pos: Vector3, material: Material, sides: int = 32, smooth: bool = false, pleat: float = 0.0) -> MeshInstance3D:
	return _place(parent, _lathe_mesh(profile, sides, smooth, pleat), pos, material)


static func _lathe_mesh(profile: PackedVector2Array, sides: int, smooth: bool, pleat: float) -> ArrayMesh:
	var key: String = "lathe%s/%d/%s/%f" % [profile, sides, smooth, pleat]
	if _meshes.has(key):
		return _meshes[key]
	var normals: PackedVector2Array = PackedVector2Array()
	for i: int in range(1, profile.size()):
		var d: Vector2 = (profile[i] - profile[i - 1]).normalized()
		normals.append(Vector2(d.y, -d.x))
	var vertices: PackedVector3Array = PackedVector3Array()
	var directions: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var bottom: float = profile[0].y
	var height: float = maxf(profile[profile.size() - 1].y - bottom, 0.0001)
	for i: int in normals.size():
		var worn_edge: bool = not smooth and profile[i].distance_to(profile[i + 1]) < EDGE
		var first: int = vertices.size()
		for end: int in 2:
			var p: Vector2 = profile[i + end]
			var n: Vector2 = normals[i]
			if smooth:
				n = (n + normals[clampi(i + end * 2 - 1, 0, normals.size() - 1)]).normalized()
			for s: int in sides + 1:
				var angle: float = TAU * float(s) / float(sides)
				var fold: float = pleat * (1.0 - (p.y - bottom) / height)
				var r: float = p.x * (1.0 + fold * sin(angle * 18.0))
				var tilt: float = angle - fold * 18.0 * cos(angle * 18.0)
				vertices.append(Vector3(cos(angle) * r, p.y, sin(angle) * r))
				directions.append(Vector3(cos(tilt) * n.x, n.y, sin(tilt) * n.x).normalized())
				colors.append(Color.BLACK if worn_edge else Color.WHITE)
		for s: int in sides:
			var a: int = first + s
			var b: int = a + sides + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = directions
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[key] = mesh
	return mesh


## Trụ (hoặc nón cụt) vát hai mép.
static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, top_radius: float = -1.0, sides: int = 24) -> MeshInstance3D:
	var top: float = radius if top_radius < 0.0 else top_radius
	var half: float = height * 0.5
	var bevel: float = minf(0.014, minf(radius, height) * 0.25)
	return lathe(parent, PackedVector2Array([
		Vector2(0, -half), Vector2(radius - bevel, -half), Vector2(radius, -half + bevel),
		Vector2(top, half - bevel), Vector2(maxf(top - bevel, 0.0), half), Vector2(0, half),
	]), pos, material, sides)


static func ring(parent: Node3D, inner: float, outer: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 40
	mesh.ring_segments = 12
	return _place(parent, mesh, pos, material)


static func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	return _place(parent, mesh, pos, material)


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
	var steel: ShaderMaterial = metal(Color(0.5, 0.45, 0.35), 0.35)
	cyl(parent, radius * 1.35, radius * 0.3, pos - Vector3(0, radius * 0.35, 0), steel, -1.0, 16)
	var head: MeshInstance3D = cyl(parent, radius, radius * 0.9, pos, steel, radius * 0.9, 6)
	head.name = "Bolt"


## Bu-lông ở bốn góc của một tấm hình chữ nhật (nằm ở độ cao y, cách mép `inset`).
static func corner_bolts(parent: Node3D, size_x: float, size_z: float, y: float, inset: float = 0.09, radius: float = 0.035) -> void:
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			bolt(parent, Vector3(float(sx) * (size_x * 0.5 - inset), y, float(sz) * (size_z * 0.5 - inset)), radius)


## Đế chung: bệ sắt sơn `paint` đã tróc gỉ + viền đồng + mặt thép + bu-lông + bốn chân tiện. Trả về độ cao mặt trên.
static func pedestal(parent: Node3D, size_x: float, size_z: float, paint: Color = STEEL) -> float:
	box(parent, Vector3(size_x, 0.14, size_z), Vector3(0, 0.1, 0), worn(paint, 0.25, 0.5, 0.8))
	box(parent, Vector3(size_x + 0.06, 0.03, size_z + 0.06), Vector3(0, 0.185, 0), metal(BRASS, 0.35))
	box(parent, Vector3(size_x - 0.1, 0.03, size_z - 0.1), Vector3(0, 0.215, 0), worn(DARK_STEEL, 0.5, 0.55, 0.35))
	var foot: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.09, 0), Vector2(0.1, 0.015), Vector2(0.06, 0.04), Vector2(0.09, 0.08)])
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			lathe(parent, foot, Vector3(float(sx) * (size_x * 0.5 - 0.1), 0, float(sz) * (size_z * 0.5 - 0.1)), metal(BRASS, 0.4), 20)
	corner_bolts(parent, size_x, size_z, 0.215 + 0.02, 0.1)
	return 0.23

