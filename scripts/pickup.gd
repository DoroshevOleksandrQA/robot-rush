extends Area3D

enum Type { ENERGY_ORB, SHIELD, SPEED_BOOST }

@export var pickup_type: Type = Type.ENERGY_ORB
@export var value: int = 10
@export var duration: float = 5.0

@onready var mesh: MeshInstance3D = $MeshInstance3D

var _taken: bool = false
var _base_y: float = 1.0

func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	monitorable = false
	_base_y = position.y
	body_entered.connect(_on_body_entered)
	if mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 1.6
	match pickup_type:
		Type.ENERGY_ORB:
			mat.albedo_color = Color(0.25, 0.7, 1.0)
			mat.emission = Color(0.2, 0.65, 1.0)
		Type.SHIELD:
			mat.albedo_color = Color(1.0, 0.82, 0.25)
			mat.emission = Color(1.0, 0.78, 0.2)
		Type.SPEED_BOOST:
			mat.albedo_color = Color(0.35, 1.0, 0.55)
			mat.emission = Color(0.25, 1.0, 0.45)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	rotation.y += delta * 1.8
	position.y = _base_y + sin(float(Time.get_ticks_msec()) * 0.003) * 0.12

func _on_body_entered(body: Node) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	set_deferred("monitoring", false)
	match pickup_type:
		Type.ENERGY_ORB:
			var ui := _find_ui()
			if ui and ui.has_method("register_orb"):
				ui.register_orb(value)
			else:
				push_error("Energy orb collected but GameUI.register_orb is missing")
		Type.SHIELD:
			if body.has_method("add_shield"):
				body.add_shield()
		Type.SPEED_BOOST:
			if body.has_method("apply_speed_boost"):
				body.apply_speed_boost(duration)
	queue_free()

func _find_ui() -> Node:
	var grouped := get_tree().get_first_node_in_group("game_ui")
	if grouped:
		return grouped
	return get_tree().root.find_child("GameUI", true, false)
