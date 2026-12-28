extends Node3D

# Builds the first 300 m of PORT ESCAPE. Every solid gets a mesh and a
# collision shape of the same size. Nothing reuses the road volume.

const COL_BLUE := Color(0.12, 0.32, 0.62)
const COL_RED := Color(0.62, 0.15, 0.13)
const COL_ORANGE := Color(0.78, 0.38, 0.1)
const COL_GREY := Color(0.45, 0.47, 0.5)
const COL_ASPHALT := Color(0.15, 0.155, 0.16)
const COL_YELLOW := Color(0.92, 0.76, 0.12)
const COL_WHITE := Color(0.88, 0.89, 0.86)
const COL_STEEL := Color(0.52, 0.55, 0.58)
const COL_DARK := Color(0.16, 0.18, 0.22)
const COL_BARREL := Color(0.16, 0.28, 0.32)
const COL_CRATE := Color(0.42, 0.3, 0.16)
const COL_CONCRETE := Color(0.38, 0.39, 0.4)

var _mats: Dictionary = {}
var _box_meshes: Dictionary = {}
var _box_shapes: Dictionary = {}
var _solids: int = 0
var _pickups: int = 0

func _ready() -> void:
	_apron()
	_sector_start()
	_sector_labyrinth()
	_sector_cargo()
	_backdrop()
	print("PORT ESCAPE built solids=", _solids, " pickups=", _pickups)

func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.92
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mats[key] = mat
	return _mats[key]

func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if not _box_meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_box_meshes[key] = mesh
	return _box_meshes[key]

func _box_shape(size: Vector3) -> BoxShape3D:
	var key := "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if not _box_shapes.has(key):
		var shape := BoxShape3D.new()
		shape.size = size
		_box_shapes[key] = shape
	return _box_shapes[key]

func _visual_box(center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.material_override = _mat(color)
	mesh_instance.position = center
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	return mesh_instance

func _solid_box(center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(size)
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.material_override = _mat(color)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_instance)
	add_child(body)
	_solids += 1
	return body

func _solid_cylinder(center: Vector3, radius: float, height: float, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _mat(color)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_instance)
	add_child(body)
	_solids += 1
	return body

func _slope(x: float, z_a: float, y_a: float, z_b: float, y_b: float, width: float, color: Color) -> void:
	var delta := Vector3(0.0, y_b - y_a, z_b - z_a)
	var length := delta.length()
	if length < 0.05:
		return
	var along := delta / length
	var side := Vector3(1.0, 0.0, 0.0)
	var up := side.cross(along).normalized()
	side = along.cross(up).normalized()
	var basis := Basis(side, up, along).orthonormalized()
	var thickness := 0.4
	var mid := Vector3(x, (y_a + y_b) * 0.5, (z_a + z_b) * 0.5)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(basis, mid - basis.y * (thickness * 0.5))
	var size := Vector3(width, thickness, length)
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(size)
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.material_override = _mat(color)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_instance)
	add_child(body)
	_solids += 1

func _mover(center: Vector3, size: Vector3, color: Color, distance: float, speed: float) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.sync_to_physics = true
	body.position = center
	body.set_script(load("res://scripts/obstacle.gd"))
	body.set("is_hazard", true)
	body.set("is_moving", true)
	body.set("move_axis", Vector3(1, 0, 0))
	body.set("move_distance", distance)
	body.set("move_speed", speed)
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(size)
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.material_override = _mat(color)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_instance)
	var area := Area3D.new()
	area.name = "Hazard"
	var hazard_shape := _box_shape(size)
	var hazard_collision := CollisionShape3D.new()
	hazard_collision.shape = hazard_shape
	area.add_child(hazard_collision)
	body.add_child(area)
	add_child(body)
	_solids += 1
	return body

func _pickup(center: Vector3, kind: int) -> void:
	var area := Area3D.new()
	area.position = center
	area.set_script(load("res://scripts/pickup.gd"))
	area.set("pickup_type", kind)
	area.set("value", 10)
	area.set("duration", 5.0)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := SphereShape3D.new()
	shape.radius = 0.42
	collision.shape = shape
	area.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "MeshInstance3D"
	var mesh := SphereMesh.new()
	mesh.radius = 0.42
	mesh.height = 0.84
	mesh.radial_segments = 12
	mesh_instance.mesh = mesh
	area.add_child(mesh_instance)
	add_child(area)
	_pickups += 1

func _checkpoint(z: float) -> void:
	var area := Area3D.new()
	area.position = Vector3(0.0, 2.0, z)
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitoring = true
	var shape := BoxShape3D.new()
	shape.size = Vector3(26.0, 4.0, 2.5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	area.set_meta("spawn", Vector3(0.0, 0.2, z + 2.0))
	area.body_entered.connect(_on_checkpoint.bind(area))
	add_child(area)
	_visual_box(Vector3(0.0, 0.03, z), Vector3(8.0, 0.04, 0.35), COL_YELLOW)

func _on_checkpoint(body: Node, area: Area3D) -> void:
	if body.is_in_group("player") and body.has_method("set_checkpoint"):
		body.set_checkpoint(area.get_meta("spawn"))

func _container(center: Vector3, along_z: float, color: Color) -> void:
	_solid_box(center, Vector3(2.4, 2.6, along_z), color)

func _apron() -> void:
	_visual_box(Vector3(0.0, -0.2, -150.0), Vector3(90.0, 0.2, 420.0), Color(0.2, 0.21, 0.22))
	# Collision slabs. The gap between them is the jump at ~256 m.
	_solid_box(Vector3(0.0, -0.5, -117.5), Vector3(28.0, 1.0, 275.0), COL_ASPHALT)
	_solid_box(Vector3(0.0, -0.5, -294.0), Vector3(28.0, 1.0, 72.0), COL_ASPHALT)
	_solid_box(Vector3(-13.3, 1.0, -155.0), Vector3(0.7, 2.0, 360.0), COL_CONCRETE)
	_solid_box(Vector3(13.3, 1.0, -155.0), Vector3(0.7, 2.0, 360.0), COL_CONCRETE)

func _sector_start() -> void:
	# Hangar the robot walks out of, open toward -Z.
	_solid_box(Vector3(-6.6, 2.4, 12.0), Vector3(0.45, 4.8, 12.0), COL_STEEL)
	_solid_box(Vector3(6.6, 2.4, 12.0), Vector3(0.45, 4.8, 12.0), COL_STEEL)
	_solid_box(Vector3(0.0, 2.4, 18.0), Vector3(13.6, 4.8, 0.45), COL_STEEL)
	_solid_box(Vector3(0.0, 4.9, 12.0), Vector3(13.6, 0.28, 12.0), COL_DARK)
	var colors := [COL_BLUE, COL_RED, COL_ORANGE, COL_GREY]
	for i in 8:
		var z := -14.0 - float(i) * 11.0
		var color: Color = colors[i % colors.size()]
		_container(Vector3(-8.4, 1.3, z), 6.2, color)
		if i != 3:
			_container(Vector3(8.4, 1.3, z), 6.2, colors[(i + 1) % colors.size()])
	# Jump lessons. Collision height matches the mesh, all under 0.6 m.
	_solid_box(Vector3(0.0, 0.24, -28.0), Vector3(8.0, 0.48, 0.55), COL_YELLOW)
	_solid_box(Vector3(0.0, 0.28, -58.0), Vector3(11.0, 0.56, 0.5), COL_YELLOW)
	_solid_box(Vector3(0.0, 0.22, -86.0), Vector3(6.5, 0.44, 0.5), COL_YELLOW)
	for z in [-18.0, -40.0, -64.0, -78.0, -96.0]:
		_pickup(Vector3(0.0, 1.15, z), 0)
	_pickup(Vector3(3.0, 1.15, -50.0), 1)
	_pickup(Vector3(-3.0, 1.2, -70.0), 2)
	_checkpoint(-100.0)
	_lane_marks(8.0, -100.0, 6.6)

func _sector_labyrinth() -> void:
	# Center divider with one cross-opening. Each lane is about 11 m.
	_container(Vector3(0.0, 1.3, -114.0), 10.0, COL_BLUE)
	_container(Vector3(0.0, 1.3, -132.0), 10.0, COL_RED)
	_pickup(Vector3(-6.0, 1.15, -112.0), 0)
	_pickup(Vector3(-6.0, 1.15, -130.0), 0)
	_pickup(Vector3(6.0, 1.15, -120.0), 0)
	_barrel_cluster(Vector3(6.2, 0.0, -118.0))
	_solid_box(Vector3(5.2, 0.92, -128.0), Vector3(1.6, 1.85, 1.6), COL_CRATE)
	# Offset corridor, inner width about 11.6 m.
	_container(Vector3(-8.2, 1.3, -150.0), 16.0, COL_ORANGE)
	_container(Vector3(6.4, 1.3, -156.0), 14.0, COL_GREY)
	_solid_box(Vector3(-2.0, 0.92, -152.0), Vector3(1.7, 1.85, 1.7), COL_CRATE)
	_barrel_cluster(Vector3(2.2, 0.0, -160.0))
	_pickup(Vector3(-4.0, 1.15, -148.0), 0)
	_solid_box(Vector3(-6.5, 0.55, -146.0), Vector3(0.2, 1.1, 6.0), COL_STEEL)
	_solid_box(Vector3(3.5, 0.55, -158.0), Vector3(0.2, 1.1, 5.0), COL_STEEL)
	# Ramp onto a low platform, then back down. Slope collision matches the deck.
	_slope(0.0, -166.0, 0.0, -180.0, 1.5, 8.0, COL_CONCRETE)
	_solid_box(Vector3(0.0, 0.75, -187.0), Vector3(10.0, 1.5, 14.0), COL_CONCRETE)
	_solid_box(Vector3(-4.7, 2.0, -187.0), Vector3(0.35, 1.0, 14.0), COL_STEEL)
	_solid_box(Vector3(4.7, 2.0, -187.0), Vector3(0.35, 1.0, 14.0), COL_STEEL)
	_pickup(Vector3(0.0, 2.3, -187.0), 0)
	_slope(0.0, -194.0, 1.5, -208.0, 0.0, 8.0, COL_CONCRETE)
	_checkpoint(-205.0)

func _sector_cargo() -> void:
	var colors := [COL_BLUE, COL_GREY, COL_RED, COL_ORANGE]
	for i in 4:
		var z := -214.0 - float(i) * 9.0
		_container(Vector3(-9.6, 1.3, z), 6.0, colors[i % 4])
		_container(Vector3(9.6, 1.3, z - 3.0), 6.0, colors[(i + 2) % 4])
	_solid_box(Vector3(0.0, 0.25, -214.0), Vector3(7.0, 0.5, 0.5), COL_YELLOW)
	_pickup(Vector3(0.0, 1.15, -210.0), 0)
	_pickup(Vector3(5.5, 1.2, -232.0), 2)
	# Forklift sweeps X. Its collision box is the visible body, not the road.
	_mover(Vector3(0.0, 0.9, -224.0), Vector3(2.1, 1.8, 3.6), COL_ORANGE, 5.5, 3.1)
	_mover(Vector3(0.0, 0.7, -238.0), Vector3(5.4, 1.4, 0.7), COL_YELLOW, 4.6, 2.3)
	_pickup(Vector3(-5.0, 1.15, -246.0), 0)
	_checkpoint(-248.0)
	# 3 m hole between the asphalt slabs (ends at z=-255 and z=-258).
	_visual_box(Vector3(0.0, 0.04, -255.0), Vector3(12.0, 0.06, 0.25), COL_YELLOW)
	_visual_box(Vector3(0.0, 0.04, -258.0), Vector3(12.0, 0.06, 0.25), COL_YELLOW)
	for i in 3:
		var z := -266.0 - float(i) * 10.0
		_container(Vector3(-9.6, 1.3, z), 6.0, colors[i % 4])
		_container(Vector3(9.6, 1.3, z), 6.0, colors[(i + 1) % 4])
	_solid_box(Vector3(-4.0, 0.7, -280.0), Vector3(1.5, 1.4, 1.5), COL_CRATE)
	_solid_box(Vector3(3.5, 0.7, -284.0), Vector3(1.4, 1.4, 1.4), COL_CRATE)
	_barrel_cluster(Vector3(0.0, 0.0, -276.0))
	_pickup(Vector3(0.0, 1.2, -268.0), 1)
	_pickup(Vector3(0.0, 1.15, -288.0), 0)
	_checkpoint(-275.0)
	_finish_arch()

func _finish_arch() -> void:
	_solid_box(Vector3(-4.3, 2.3, -300.0), Vector3(0.7, 4.6, 0.7), COL_ORANGE)
	_solid_box(Vector3(4.3, 2.3, -300.0), Vector3(0.7, 4.6, 0.7), COL_ORANGE)
	_solid_box(Vector3(0.0, 4.4, -300.0), Vector3(9.3, 0.55, 0.7), COL_YELLOW)
	_visual_box(Vector3(0.0, 3.6, -300.0), Vector3(3.2, 0.7, 0.08), COL_WHITE)

func _barrel_cluster(origin: Vector3) -> void:
	var offsets := [Vector3(0, 0.48, 0), Vector3(0.7, 0.48, 0.25), Vector3(-0.55, 0.48, 0.35), Vector3(0.15, 0.48, -0.6)]
	for offset in offsets:
		_solid_cylinder(origin + offset, 0.34, 0.95, COL_BARREL)

func _lane_marks(z_from: float, z_to: float, edge_x: float) -> void:
	var z := z_from
	while z > z_to:
		_visual_box(Vector3(0.0, 0.02, z), Vector3(0.14, 0.03, 3.2), COL_YELLOW)
		z -= 9.0
	_visual_box(Vector3(-edge_x, 0.02, (z_from + z_to) * 0.5), Vector3(0.1, 0.03, absf(z_from - z_to)), COL_WHITE)
	_visual_box(Vector3(edge_x, 0.02, (z_from + z_to) * 0.5), Vector3(0.1, 0.03, absf(z_from - z_to)), COL_WHITE)

func _backdrop() -> void:
	_distant_row(-18.5, COL_BLUE)
	_distant_row(18.5, COL_RED)
	var crane_z := [20.0, -40.0, -110.0, -180.0, -250.0, -320.0]
	var crane_x := [22.0, -23.0, 24.0, -22.0, 23.0, -24.0]
	for i in crane_z.size():
		_crane(crane_x[i], crane_z[i])

func _distant_row(x: float, color: Color) -> void:
	var size := Vector3(2.4, 2.6, 6.0)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _box_mesh(size)
	multi.instance_count = 36
	for i in 36:
		var z := 16.0 - float(i) * 9.5
		multi.set_instance_transform(i, Transform3D(Basis(), Vector3(x, size.y * 0.5, z)))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = _mat(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _crane(x: float, z: float) -> void:
	_visual_box(Vector3(x, 8.0, z), Vector3(1.1, 16.0, 1.1), COL_DARK)
	var jib_sign := -1.0 if x > 0.0 else 1.0
	_visual_box(Vector3(x + jib_sign * 4.5, 15.6, z), Vector3(10.0, 0.4, 0.55), COL_DARK)
	_visual_box(Vector3(x + jib_sign * 8.5, 10.0, z), Vector3(0.08, 11.0, 0.08), COL_STEEL)
