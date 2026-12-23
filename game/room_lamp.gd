class_name RoomLamp
extends Node3D
## Đèn treo trên bàn: chụp đèn, chùm sáng đổ bóng và ánh hắt nhẹ. Gốc nằm ở trần nên xoay là cả đèn đung đưa.

const BEAM_ENERGY: float = 5.0
const FILL_ENERGY: float = 1.1
const DROP: float = 1.36
const WARM: Color = Color(1.0, 0.8, 0.52)

var _beam: SpotLight3D
var _fill: OmniLight3D
var _bulb: StandardMaterial3D


func _init() -> void:
	var model: Node3D = Props.polyhaven("hanging_industrial_lamp")
	if model != null:
		add_child(model)
		# Bóng của chính cái chụp đã do góc chùm sáng lo; để nó đổ bóng thì tối cả phòng.
		for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		MachineParts.cyl(self, 0.015, DROP, Vector3(0, -DROP * 0.5, 0), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 6)
	_bulb = MachineParts.mat(WARM, 0.0, 0.3, 6.0)
	MachineParts.sphere(self, 0.07, Vector3(0, -DROP + 0.04, 0), _bulb).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam = SpotLight3D.new()
	_beam.position = Vector3(0, -DROP, 0)
	_beam.rotation.x = -PI * 0.5
	_beam.light_color = WARM
	_beam.light_size = 0.06
	_beam.spot_range = 9.0
	_beam.spot_angle = 62.0
	_beam.spot_angle_attenuation = 1.4
	_beam.shadow_enabled = true
	_beam.shadow_blur = 1.5
	add_child(_beam)
	_fill = OmniLight3D.new()
	_fill.position = Vector3(0, -DROP - 0.2, 0)
	_fill.light_color = WARM
	_fill.omni_range = 10.0
	add_child(_fill)
	shine(1.0)


## Độ sáng so với bình thường (0 = tắt).
func shine(level: float) -> void:
	_beam.light_energy = BEAM_ENERGY * level
	_fill.light_energy = FILL_ENERGY * level
	_bulb.emission_energy_multiplier = 6.0 * level


## Độ sáng đang có, đã tính chập chờn nhẹ; `clock` là giây của cảnh.
func flicker(clock: float, level: float = 1.0) -> void:
	shine(level * (1.0 + 0.05 * sin(clock * 7.3) + 0.03 * sin(clock * 17.1 + 1.3)))
	rotation = Vector3(sin(clock * 0.7) * 0.012, 0.0, sin(clock * 0.9) * 0.025)
