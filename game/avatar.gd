class_name Avatar
extends Node3D
## Người chơi ngồi quanh bàn, dựng bằng khối cơ bản. Tay mất thì đổi hình; người bị loại gục xuống bàn.

const SKIN: Color = Color(0.86, 0.72, 0.6)
const BANDAGE: Color = Color(0.92, 0.9, 0.82)
const BLOOD: Color = Color(0.62, 0.08, 0.08)
## Tư thế ngồi: đùi đưa ngang về phía bàn, cẳng chân thả xuống trước mép ghế.
const SIT_POSITION: Vector3 = Vector3(0, -0.43, 0.6)
const HIP_BEND: float = 1.5
const KNEE_BEND: float = 1.5
const LEAN: float = 0.3
## Cổ tay đặt trên mặt bàn (bàn cao 0,76 m, avatar thu nhỏ 0,85).
const HAND_REST_X: float = 0.24
const HAND_REST_Y: float = 0.94
const HAND_REST_Z: float = 0.06
## Tay của mình duỗi xa hơn để thấy cả cánh tay.
const MY_HAND_REST_Z: float = -0.04
## Hạ vai của mình để cánh tay nằm dọc mặt bàn thay vì chĩa vào camera.
const MY_SHOULDER_DROP: float = 0.2
## Cử chỉ số 5, meme "6-7": hai tay ngửa nhấp nhô luân phiên.
const SIX_SEVEN: int = 5
const SIX_SEVEN_SPEED: float = 9.0
## Theo thứ tự `_hands`: tay 0 ở -X của avatar là tay trái mô hình (mô hình quay 180 độ).
const SIDES: Array[String] = ["l", "r"]
const ARM_BONES: Array[String] = ["lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"]
## Chạm máy: đứng dậy, gập người qua mép bàn, một tay chống xuống mặt bàn, tay kia với tới.
## Tay giữ đúng chiều dài thật: chỗ quá tầm thì duỗi hết cỡ về phía đó, không kéo giãn.
const TOUCH_IN_SECONDS: float = 0.22
const TOUCH_OUT_SECONDS: float = 0.45
const TOUCH_SLOPE: float = 0.4
## Tên nổi trên đầu, nhấc theo khi đứng dậy.
const LABEL_Y: float = 1.62
const STAND_Y: float = -0.055
const STAND_Z: float = 0.115
const STAND_BEND: float = 1.4
const STAND_TURN: float = 0.5
## Bước ngang tối đa để vai đối diện chỗ cần bấm.
const STAND_STEP: float = 0.25
const SUPPORT_HAND: Vector3 = Vector3(0.36, HAND_REST_Y, -0.13)
const MY_TOUCH_SHOULDER: Vector3 = Vector3(0, 0.3, -0.1)
const FINGERS: Array[String] = ["index", "middle", "ring", "pinky"]
const FINGER_CURL: float = 1.2
## Bị loại: gục người xuống mặt bàn, má áp bàn, hai tay buông về phía trước.
const SLUMP_SECONDS: float = 0.7
const SLUMP_LABEL_Y: float = 1.35
const SLUMP_HEAD_TURN: float = 1.2
const SLUMP_POSITION: Vector3 = Vector3(0, -0.37, 0.66)
const SLUMP_BENDS: Dictionary = {"spine_01": 0.95, "spine_02": 0.35, "spine_03": 0.1, "neck_01": -0.2}
const SLUMP_HANDS: Array[Vector3] = [Vector3(-0.4, HAND_REST_Y, -0.12), Vector3(0.42, HAND_REST_Y, 0.02)]
const SEE_THROUGH: float = 0.65

var _body: MeshInstance3D
var _head: MeshInstance3D
## Vị trí cổ tay. Có mô hình thì đây chỉ là mốc vô hình, tay thật bám theo (`_reach`); thiếu mô hình thì là khối hộp.
var _hands: Array[MeshInstance3D] = []
var _skeleton: Skeleton3D = null
var _stumps: Array[Node3D] = []
var _lost: Array[bool] = [false, false]
var _label: Label3D
var _gesture_label: Label3D = null
var _gesture_serial: int = 0
## Giây đã làm cử chỉ 67; âm = không làm.
var _six_seven: float = -1.0
## Vật đang chạm (nút, tay quay, vòng dây) và điểm chạm gần nhất theo tọa độ thế giới.
var _touch_node: Node3D = null
var _touch_offset: Vector3 = Vector3.ZERO
var _touch_point: Vector3 = Vector3.ZERO
var _touch_hand: int = 0
var _touch_hold: float = 0.0
var _touch_weight: float = 0.0
## Đang chạm thì tay mờ đi để không che chỗ phải nhìn (vòng dây của mình).
var _see_through: bool = false
var _alive: bool = true
## 0 = ngồi, 1 = đã gục hẳn.
var _slump: float = 0.0
var _body_material: StandardMaterial3D
var _head_material: StandardMaterial3D
var _hand_materials: Array[StandardMaterial3D] = []
var _base_color: Color = Color.WHITE
var _model: Node3D = null
var _sit_y: float = SIT_POSITION.y
var _breath: float = 0.0
var _active: bool = false


## `show_body` = false cho ghế người chơi (góc nhìn thứ nhất: chỉ thấy tay).
## `look`: ngoại hình (xem Wardrobe).
func build(p_name: String, color: Color, show_body: bool, look: Dictionary) -> void:
	_base_color = color
	_body_material = _material(color)
	_head_material = _material(SKIN)

	_body = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.38
	capsule.height = 1.5
	_body.mesh = capsule
	_body.material_override = _body_material
	_body.position = Vector3(0, 0.95, 0.45)
	_body.visible = show_body
	add_child(_body)

	_head = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.26
	sphere.height = 0.52
	_head.mesh = sphere
	_head.material_override = _head_material
	_head.position = Vector3(0, 1.95, 0.45)
	_head.visible = show_body
	add_child(_head)
	var worn: Dictionary = look.duplicate()
	if not show_body:
		worn["hair"] = 0  # tóc của chính mình sẽ che camera
	_attach_character(worn, show_body)

	for side: int in [-1, 1]:
		var hand: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.22, 0.1, 0.3)
		if _model == null:
			hand.mesh = box
		var material: StandardMaterial3D = _material(SKIN)
		hand.material_override = material
		hand.position = Vector3(HAND_REST_X * float(side), HAND_REST_Y, HAND_REST_Z if show_body else MY_HAND_REST_Z)
		add_child(hand)
		_hands.append(hand)
		_hand_materials.append(material)

	if show_body:
		var chair: Node3D = Props.load_model(Props.CHAIR)
		if chair != null:
			chair.position = Vector3(0, 0, 0.7)
			chair.rotation.y = PI
			chair.scale = Vector3(1.4, 1.4, 1.4)
			add_child(chair)

	_label = Label3D.new()
	_label.text = p_name
	_label.font_size = 48
	_label.fixed_size = true
	_label.pixel_size = 0.0011
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, LABEL_Y, 0.45)
	_label.visible = show_body
	add_child(_label)


## Thay thân và đầu khối bằng mô hình người (CC0, Quaternius); thiếu file thì giữ khối cơ bản.
## Ghế của mình (`show_body` = false) chỉ giữ cẳng tay và bàn tay.
func _attach_character(look: Dictionary, show_body: bool) -> void:
	var model: Node3D = Wardrobe.model_for(look)
	if model == null:
		return
	_body.visible = false
	_head.visible = false
	if not show_body:
		_sit_y -= MY_SHOULDER_DROP
	model.position = Vector3(SIT_POSITION.x, _sit_y, SIT_POSITION.z)
	model.scale = Vector3(1.15, 1.15, 1.15)
	model.rotation.y = PI
	add_child(model)
	_model = model
	_breath = float(get_instance_id() % 628) / 100.0
	_skeleton = _find_skeleton(model)
	if _skeleton == null:
		return
	Wardrobe.dress(model, _skeleton, look)
	_sit(_skeleton)
	for side: String in SIDES:
		_stumps.append(_build_stump(side))
	if not show_body:
		_keep_arms_only()
		for side: String in SIDES:
			_build_sleeve(side, Wardrobe.sleeve_color(look, _base_color.darkened(0.55)))


## Thở nhẹ và đung đưa; người đang đến lượt nhấp nhô rõ hơn một chút.
func _process(delta: float) -> void:
	if _model == null:
		return
	_breath += delta
	var amount: float = 0.022 if _active else 0.012
	_update_touch(delta)
	_model.position.y = _sit_y + amount * sin(_breath * 1.7)
	# Ghế của mình chỉ có hai tay, không có thân để đứng dậy.
	if _skeleton != null and _label.visible:
		_stand(smoothstep(0.0, 1.0, _touch_weight))
		if _alive:
			_slump = 0.0
		elif _touch_weight <= 0.0:
			_slump = minf(_slump + delta / SLUMP_SECONDS, 1.0)
		if _slump > 0.0:
			_collapse(_slump * _slump)
	_model.rotation.z = 0.015 * sin(_breath * 0.9)
	if _six_seven >= 0.0:
		_six_seven += delta
		var swing: float = sin(_six_seven * SIX_SEVEN_SPEED)
		_gesture_label.text = "6" if swing >= 0.0 else "7"
		for i: int in _hands.size():
			_hands[i].position.y = HAND_REST_Y + 0.28 + 0.14 * (swing if i == 0 else -swing)
	for i: int in _hands.size():
		_reach(i)
	if _label != null and _active:
		_label.scale = Vector3.ONE * (1.0 + 0.04 * sin(_breath * 5.0))
	elif _label != null:
		_label.scale = Vector3.ONE


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		var found: Skeleton3D = node
		return found
	for child: Node in node.get_children():
		var result: Skeleton3D = _find_skeleton(child)
		if result != null:
			return result
	return null


## Mô hình dựng tư thế đứng; gập hông và gối để ngồi lên ghế.
func _sit(skeleton: Skeleton3D) -> void:
	for side: String in ["l", "r"]:
		_bend(skeleton, "thigh_" + side, -HIP_BEND)
		_bend(skeleton, "calf_" + side, KNEE_BEND)
	_bend(skeleton, "spine_01", LEAN)
	_bend(skeleton, "neck_01", -LEAN * 0.6)


func _bend(skeleton: Skeleton3D, bone_name: String, angle: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	if bone >= 0:
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, angle))


## Đưa cổ tay thật tới mốc `_hands[i]`: tính khuỷu từ độ dài hai đoạn tay, bàn tay úp và hướng vào bàn.
func _reach(i: int) -> void:
	if _skeleton == null or not is_inside_tree():
		return
	var side: String = SIDES[i]
	var out: float = 1.0 if side == "l" else -1.0
	var upper: int = _skeleton.find_bone("upperarm_" + side)
	var lower: int = _skeleton.find_bone("lowerarm_" + side)
	var hand: int = _skeleton.find_bone("hand_" + side)
	if upper < 0 or lower < 0 or hand < 0:
		return
	# Tính từ xương đòn: chính xương bắp tay bị dời khi với, đọc lại nó thì vai trôi dần.
	var shoulder: Vector3 = _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(upper)) * _skeleton.get_bone_rest(upper).origin
	var upper_length: float = _skeleton.get_bone_rest(lower).origin.length()
	var lower_length: float = _skeleton.get_bone_rest(hand).origin.length()
	var weight: float = smoothstep(0.0, 1.0, _touch_weight)
	var goal: Vector3 = _hands[i].position
	if weight > 0.0 and i != _touch_hand and _label.visible:
		goal = goal.lerp(Vector3(SUPPORT_HAND.x * signf(goal.x) + _step(to_local(_touch_point).x), SUPPORT_HAND.y, SUPPORT_HAND.z), weight)
	goal = goal.lerp(SLUMP_HANDS[i], _slump)
	goal = _skeleton.to_local(to_global(goal))
	var fingers: Vector3 = Vector3(-0.15 * out, 0.0, 1.0).normalized()
	var reaching: bool = weight > 0.0 and i == _touch_hand
	if reaching and _label.visible:
		var point: Vector3 = _skeleton.to_local(_touch_point)
		var down: Vector3 = (((point - shoulder) * Vector3(1, 0, 1)).normalized() + Vector3.DOWN * TOUCH_SLOPE).normalized()
		goal = goal.lerp(point - down * _finger_length(side), weight)
		fingers = fingers.lerp(down, weight).normalized()
	var to_target: Vector3 = goal - shoulder
	var distance: float = clampf(to_target.length(), absf(upper_length - lower_length) + 0.01, upper_length + lower_length - 0.005)
	var forward: Vector3 = to_target.normalized()
	var along: float = (upper_length * upper_length - lower_length * lower_length + distance * distance) / (2.0 * distance)
	var pole: Vector3 = Vector3(out, lerpf(-0.6, 0.15, _slump), -0.2).slide(forward).normalized()
	var elbow: Vector3 = shoulder + forward * along + pole * sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	var wrist: Vector3 = shoulder + forward * distance
	if reaching and not _label.visible:
		# Tay của mình: duỗi thẳng từ vai nằm ngay dưới camera (vai và bắp tay ở ngoài khung hình).
		var point: Vector3 = _skeleton.to_local(_touch_point)
		var straight: Vector3 = (point - shoulder - MY_TOUCH_SHOULDER).normalized()
		var touch_wrist: Vector3 = point - straight * _finger_length(side)
		wrist = wrist.lerp(touch_wrist, weight)
		elbow = elbow.lerp(touch_wrist - straight * lower_length, weight)
		shoulder = elbow - (elbow - shoulder - MY_TOUCH_SHOULDER).normalized() * upper_length
		fingers = fingers.lerp((wrist - elbow).normalized(), weight).normalized()
	_aim(upper, shoulder, elbow)
	# Bàn tay ngửa thì cẳng tay xoay theo một nửa, nếu không cổ tay bị thắt lại.
	_aim(lower, elbow, wrist, 0.0 if _six_seven < 0.0 else out * PI * 0.5)
	var palm: Vector3 = Vector3(0.0, -out if _six_seven < 0.0 else out, 0.0).slide(fingers).normalized()
	var hand_basis: Basis = Basis(palm, fingers, palm.cross(fingers)).scaled(Vector3.ONE * (0.001 if _lost[i] else 1.0))
	_skeleton.set_bone_global_pose(hand, Transform3D(hand_basis, wrist))


## Đưa tay chạm vào `node` (cộng `offset` theo hệ của node) rồi rút về sau `hold` giây.
## `grip` = nắm cả bàn tay (tay quay, vòng dây); không thì chỉ bằng ngón trỏ. Dùng tay sẽ mất kế tiếp.
func touch(node: Node3D, offset: Vector3, hold: float, grip: bool, see_through: bool = false) -> void:
	if node == null or _skeleton == null:
		return
	if see_through != _see_through:
		_see_through = see_through
		_fade()
	if _touch_weight <= 0.0:
		_touch_hand = 1 if _lost[0] else 0
		_touch_point = node.to_global(offset)
	_touch_node = node
	_touch_offset = offset
	_touch_hold = hold
	for finger: String in FINGERS:
		_curl(finger, 0.0 if finger == "index" and not grip else FINGER_CURL)


func _update_touch(delta: float) -> void:
	if _touch_hold <= 0.0 and _touch_weight <= 0.0:
		return
	if is_instance_valid(_touch_node) and _touch_node.is_inside_tree():
		# Chạm liên tiếp nhiều nút thì tay lướt sang, không nhảy.
		_touch_point = _touch_point.lerp(_touch_node.to_global(_touch_offset), clampf(delta * 20.0, 0.0, 1.0))
	if _touch_hold > 0.0:
		_touch_weight = minf(_touch_weight + delta / TOUCH_IN_SECONDS, 1.0)
		if _touch_weight >= 1.0:
			_touch_hold -= delta
	else:
		_touch_weight = maxf(_touch_weight - delta / TOUCH_OUT_SECONDS, 0.0)
		if _touch_weight <= 0.0:
			_touch_node = null
			_see_through = false
			_fade()
			for finger: String in FINGERS:
				_curl(finger, 0.0)


func _curl(finger: String, angle: float) -> void:
	for joint: int in [1, 2, 3]:
		_bend(_skeleton, "%s_%02d_%s" % [finger, joint, SIDES[_touch_hand]], angle)


## Từ cổ tay tới đầu ngón trỏ, theo hệ của khung xương.
func _finger_length(side: String) -> float:
	var wrist: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone("hand_" + side)).origin
	return wrist.distance_to(_skeleton.get_bone_global_rest(_skeleton.find_bone("index_04_leaf_" + side)).origin)


## Máy sắp xoay sang người khác: tay giữ nguyên chỗ vừa chạm thay vì đuổi theo nút.
func let_go() -> void:
	_touch_node = null


func is_touching() -> bool:
	return _touch_weight > 0.4


func _step(target_x: float) -> float:
	return clampf(target_x - signf(_hands[_touch_hand].position.x) * 0.17, -STAND_STEP, STAND_STEP)


## `weight` 0 = ngồi, 1 = đứng gập người về phía điểm chạm.
func _stand(weight: float) -> void:
	var aim: Vector3 = to_local(_touch_point) - Vector3(0.0, 0.0, STAND_Z)
	var step: float = _step(aim.x)
	aim.x -= step
	_model.position.x = SIT_POSITION.x + step * weight
	var turn: float = clampf(atan2(-aim.x, -aim.z), -STAND_TURN, STAND_TURN)
	# Điểm gần thì chỉ cúi nhẹ.
	var bend: float = STAND_BEND * clampf((Vector2(aim.x, aim.z).length() - 0.3) / 0.6, 0.3, 1.0)
	_model.position.y += (STAND_Y - _sit_y) * weight
	_label.position.y = LABEL_Y + 0.33 * weight
	_model.position.z = lerpf(SIT_POSITION.z, STAND_Z, weight)
	_model.rotation.y = PI + turn * weight
	for side: String in SIDES:
		_bend(_skeleton, "thigh_" + side, lerpf(-HIP_BEND, 0.22, weight))
		_bend(_skeleton, "calf_" + side, lerpf(KNEE_BEND, 0.05, weight))
	for spine: String in ["spine_01", "spine_02", "spine_03"]:
		_bend(_skeleton, spine, lerpf(LEAN if spine == "spine_01" else 0.0, bend / 3.0, weight))
	# Ngẩng đầu lên để nhìn máy.
	_bend(_skeleton, "neck_01", lerpf(-LEAN * 0.6, -bend * 0.45, weight))


## `weight` 0 = ngồi, 1 = nằm gục trên bàn.
func _collapse(weight: float) -> void:
	_model.position = _model.position.lerp(SLUMP_POSITION, weight)
	_label.position.y = lerpf(LABEL_Y, SLUMP_LABEL_Y, weight)
	for bone: String in SLUMP_BENDS:
		var bend: float = SLUMP_BENDS[bone]
		_bend(_skeleton, bone, lerpf(LEAN if bone == "spine_01" else (-LEAN * 0.6 if bone == "neck_01" else 0.0), bend, weight))
	var head: int = _skeleton.find_bone("Head")
	_skeleton.set_bone_pose_rotation(head, _skeleton.get_bone_rest(head).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, SLUMP_HEAD_TURN * weight))


## Đặt gốc xương ở `from` và xoay trục Y (dọc xương) về phía `to`.
func _aim(bone: int, from: Vector3, to: Vector3, twist: float = 0.0) -> void:
	var rest: Basis = _skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	var turn: Quaternion = Quaternion(rest.y, (to - from).normalized())
	_skeleton.set_bone_global_pose(bone, Transform3D(Basis(turn) * rest * Basis(Vector3.UP, twist), from))


func _on_bone(bone_name: String) -> BoneAttachment3D:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	attachment.bone_name = bone_name
	_skeleton.add_child(attachment)
	return attachment


## Mỏm cụt: băng quấn cuối cẳng tay, đầu băng thấm máu. Chỉ hiện khi mất tay đó.
func _build_stump(side: String) -> Node3D:
	var stump: BoneAttachment3D = _on_bone("lowerarm_" + side)
	var length: float = _skeleton.get_bone_rest(_skeleton.find_bone("hand_" + side)).origin.length()
	MachineParts.cyl(stump, 0.044, 0.13, Vector3(0, length - 0.05, 0), _material(BANDAGE), 0.04, 16)
	MachineParts.sphere(stump, 0.04, Vector3(0, length + 0.01, 0), _material(BLOOD))
	stump.visible = false
	return stump


## Tay áo che chỗ cắt ở khuỷu khi chỉ vẽ cẳng tay.
func _build_sleeve(side: String, color: Color) -> void:
	for bone_name: String in ["upperarm_" + side, "lowerarm_" + side]:
		var sleeve: MeshInstance3D = MeshInstance3D.new()
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.radius = 0.052 if bone_name.begins_with("upper") else 0.062
		# Bắp tay áo dài quá vai để khi với xa không thấy đầu cụt.
		capsule.height = 1.6 if bone_name.begins_with("upper") else 0.16
		sleeve.mesh = capsule
		sleeve.material_override = _material(color)
		sleeve.position = Vector3(0, -0.495 if bone_name.begins_with("upper") else 0.03, 0)
		_on_bone(bone_name).add_child(sleeve)


## Bỏ mọi tam giác không thuộc cẳng tay/bàn tay, giữ nguyên xương và vật liệu.
func _keep_arms_only() -> void:
	for node: Node in _model.find_children("*", "MeshInstance3D", true, true):
		var part: MeshInstance3D = node as MeshInstance3D
		if part == null or part.skin == null:
			continue
		var is_arm: Array[bool] = []
		for b: int in part.skin.get_bind_count():
			is_arm.append(ARM_BONES.has(String(part.skin.get_bind_name(b)).get_slice("_", 0)))
		var arms: ArrayMesh = ArrayMesh.new()
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = Wardrobe.surface_arrays(part.mesh, surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var per_vertex: int = bones.size() / vertices.size()
			var keep: PackedByteArray = PackedByteArray()
			for v: int in vertices.size():
				var weight: float = 0.0
				for k: int in range(v * per_vertex, (v + 1) * per_vertex):
					if is_arm[bones[k]]:
						weight += weights[k]
				keep.append(1 if weight > 0.5 else 0)
			var kept: PackedInt32Array = PackedInt32Array()
			for t: int in range(0, indices.size(), 3):
				if keep[indices[t]] + keep[indices[t + 1]] + keep[indices[t + 2]] == 3:
					kept.append_array(indices.slice(t, t + 3))
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
			arms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			arms.surface_set_material(arms.get_surface_count() - 1, part.get_active_material(surface))
		part.mesh = arms


func _material(color: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m


## `hands_lost`: 0, 1 hoặc 2. Tay mất = bàn tay biến mất, còn mỏm cụt quấn băng.
func apply_state(p_name: String, hands_lost: int, alive: bool, active: bool) -> void:
	_active = active
	_label.text = p_name if alive else "%s (%s)" % [p_name, EventText.t("HUD_GHOST")]
	_label.modulate = Color(1, 0.95, 0.5) if active else Color(1, 1, 1, 0.85 if alive else 0.45)
	for i: int in _hands.size():
		var lost: bool = hands_lost > i
		_lost[i] = lost
		if i < _stumps.size():
			_stumps[i].visible = lost
		_hands[i].scale = Vector3(1, 1, 0.45) if lost else Vector3.ONE
		_hand_materials[i].albedo_color = BANDAGE if lost else SKIN
		_hand_materials[i].emission_enabled = lost
		_hand_materials[i].emission = BLOOD
		_hand_materials[i].emission_energy_multiplier = 0.35
	var alpha: float = 1.0 if alive else 0.28
	for m: StandardMaterial3D in [_body_material, _head_material]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if not alive else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.albedo_color.a = alpha
	_alive = alive
	_fade()
	_body_material.emission_enabled = active
	_body_material.emission = _base_color
	_body_material.emission_energy_multiplier = 0.5


## Mô hình người dùng vật liệu riêng nên phải làm mờ từng mesh; tay cũng mờ theo.
func _fade() -> void:
	var faded: Array[Node] = []
	faded.append_array(_hands)
	if _model != null:
		faded.append_array(_model.find_children("*", "MeshInstance3D", true, false))
	for node: Node in faded:
		if node is GeometryInstance3D:
			var mesh: GeometryInstance3D = node
			mesh.transparency = SEE_THROUGH if _see_through else 0.0


## Mất tay: tay giật mạnh, máu bắn tung tóe, người rung một nhịp.
## Tay mất theo thứ tự 0 rồi 1, khớp với `apply_state` (còn 1 tay = vừa mất tay 0).
func play_hand_loss(hands_left: int) -> void:
	if _hands.is_empty():
		return
	var i: int = clampi(_hands.size() - 1 - hands_left, 0, _hands.size() - 1)
	var hand: MeshInstance3D = _hands[i]
	var burst: CPUParticles3D = CPUParticles3D.new()
	var drop: SphereMesh = SphereMesh.new()
	drop.radius = 0.03
	drop.height = 0.06
	var blood_material: StandardMaterial3D = _material(BLOOD)
	blood_material.emission_enabled = true
	blood_material.emission = BLOOD
	drop.material = blood_material
	burst.mesh = drop
	burst.amount = 48
	burst.lifetime = 0.9
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.direction = Vector3(0, 1, 0.3)
	burst.spread = 70.0
	burst.initial_velocity_min = 1.4
	burst.initial_velocity_max = 3.2
	burst.gravity = Vector3(0, -9.0, 0)
	burst.position = hand.position
	# Đang chạm máy thì máu bắn ở ngay bàn tay, rồi mới giật về.
	if _touch_hold > 0.0 and _touch_hand == i:
		_touch_hold = minf(_touch_hold, 0.1)
		burst.position = to_local(_skeleton.to_global(_skeleton.get_bone_global_pose(_skeleton.find_bone("hand_" + SIDES[i])).origin))
	add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)
	if not is_inside_tree():
		return
	var base: Vector3 = Vector3(hand.position.x, HAND_REST_Y, hand.position.z)
	var tween: Tween = create_tween()
	tween.tween_property(hand, "position", base + Vector3(0, 0.45, 0.2), 0.08)
	tween.tween_property(hand, "position", base, 0.35)
	var body_tween: Tween = create_tween()
	body_tween.tween_property(self, "rotation:z", 0.12, 0.05)
	body_tween.tween_property(self, "rotation:z", -0.08, 0.07)
	body_tween.tween_property(self, "rotation:z", 0.0, 0.12)


## Cử chỉ tay: hiện chữ nổi trên đầu và nhấc tay lên một lúc.
func show_gesture(text: String, six_seven: bool = false) -> void:
	if _gesture_label == null:
		_gesture_label = Label3D.new()
		_gesture_label.font_size = 40
		_gesture_label.pixel_size = 0.006
		_gesture_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_gesture_label.no_depth_test = true
		_gesture_label.modulate = Color(1, 0.85, 0.5)
		_gesture_label.position = Vector3(0, 2.5, 0.45)
		add_child(_gesture_label)
	# Ghế của mình được phóng to nên chữ phải thu lại, đặt thấp để không che máy.
	_gesture_label.position.y = 2.5 if _label.visible else 1.35
	_gesture_label.scale = Vector3.ONE * (1.0 if _label.visible else 0.5)
	_gesture_label.text = text
	_gesture_label.visible = true
	_gesture_serial += 1
	var serial: int = _gesture_serial
	_rest_hands()
	if six_seven:
		_six_seven = 0.0
	elif not _hands.is_empty():
		_hands[0].position.y = HAND_REST_Y + 0.35
	await get_tree().create_timer(2.0).timeout
	if serial == _gesture_serial:
		_gesture_label.visible = false
		_rest_hands()


func _rest_hands() -> void:
	_six_seven = -1.0
	for hand: MeshInstance3D in _hands:
		hand.position.y = HAND_REST_Y
