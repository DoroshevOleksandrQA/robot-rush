extends Area3D

enum Type { ENERGY_ORB, SHIELD, SPEED_BOOST, CELL, MAGNET }

@export var pickup_type: Type = Type.ENERGY_ORB
@export var value: int = 10
@export var duration: float = 5.0

@onready var mesh: MeshInstance3D = $MeshInstance3D

var _taken: bool = false
var _base_y: float = 1.0
var _spin: float = 1.6

func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	monitorable = false
	_base_y = position.y
	body_entered.connect(_on_body_entered)
	if mesh == null:
		return
	mesh.mesh = _crystal_mesh()
	mesh.scale = Vector3(0.42, 0.62, 0.42)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 0.8
	mat.roughness = 0.25
	match pickup_type:
		Type.ENERGY_ORB:
			mat.albedo_color = Color(0.25, 0.75, 1.0, 0.9)
			mat.emission = Color(0.15, 0.55, 1.0)
			_spin = 1.3
		Type.SHIELD:
			mat.albedo_color = Color(0.35, 0.95, 0.55, 0.9)
			mat.emission = Color(0.2, 0.8, 0.4)
			_spin = 1.1
		Type.SPEED_BOOST:
			mat.albedo_color = Color(1.0, 0.5, 0.15, 0.92)
			mat.emission = Color(1.0, 0.4, 0.05)
			_spin = 2.0
		Type.CELL:
			mat.albedo_color = Color(1.0, 0.82, 0.28, 0.92)
			mat.emission = Color(1.0, 0.7, 0.15)
			_spin = 1.2
		Type.MAGNET:
			mat.albedo_color = Color(0.72, 0.35, 1.0, 0.9)
			mat.emission = Color(0.55, 0.2, 0.9)
			_spin = 1.5
	mesh.material_override = mat

func _crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, 1, 0)
	var bottom := Vector3(0, -1, 0)
	var ring := [
		Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)
	]
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		st.add_vertex(top)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(bottom)
		st.add_vertex(b)
		st.add_vertex(a)
	st.generate_normals()
	return st.commit()

func _process(delta: float) -> void:
	if _taken:
		var s := mesh.scale if mesh else Vector3.ONE
		if mesh:
			mesh.scale = s.lerp(Vector3(0.05, 0.05, 0.05), 1.0 - exp(-10.0 * delta))
		if s.x < 0.08:
			queue_free()
		return
	rotation.y += delta * _spin
	var pulse := 1.0 + sin(float(Time.get_ticks_msec()) * 0.004) * 0.06
	if mesh:
		mesh.scale = Vector3(0.42, 0.62, 0.42) * pulse
	position.y = _base_y + sin(float(Time.get_ticks_msec()) * 0.003) * 0.1
	_pull(delta)

func _pull(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not ("magnet_timer" in player) or player.magnet_timer <= 0.0:
		return
	var offset: Vector3 = player.global_position + Vector3(0, 0.9, 0) - global_position
	if offset.length() > 7.0 or offset.length() < 0.3:
		return
	global_position += offset.normalized() * 7.0 * delta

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
		Type.CELL:
			var ui_cell := _find_ui()
			if ui_cell and ui_cell.has_method("add_energy"):
				ui_cell.add_energy(25)
		Type.MAGNET:
			if body.has_method("apply_magnet"):
				body.apply_magnet(duration)
	# Shrink in place instead of vanishing on the same frame.

func _find_ui() -> Node:
	var grouped := get_tree().get_first_node_in_group("game_ui")
	if grouped:
		return grouped
	return get_tree().root.find_child("GameUI", true, false)
