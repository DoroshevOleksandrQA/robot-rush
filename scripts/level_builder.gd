extends Node3D

# First 300 m of PORT ESCAPE, restyled for 0.1.2.
# Near props are real meshes with matching collisions. Far ships and crane
# silhouettes are visual only. Markings live in the ground shader, not extra cards.

const NAVY := Color(0.08, 0.2, 0.42)
const RED := Color(0.58, 0.12, 0.11)
const ORANGE := Color(0.78, 0.36, 0.08)
const TEAL := Color(0.08, 0.42, 0.46)
const GREY := Color(0.45, 0.47, 0.5)
const GREEN := Color(0.14, 0.38, 0.22)
const STEEL := Color(0.55, 0.58, 0.62)
const DARK := Color(0.12, 0.13, 0.15)
const YELLOW := Color(0.9, 0.72, 0.12)

const ISO_W := 2.44
const ISO_H := 2.59
const ISO_20 := 6.06
const ISO_40 := 12.19

var _mats: Dictionary = {}
var _box_meshes: Dictionary = {}
var _box_shapes: Dictionary = {}
var _cont_mesh: Dictionary = {}
var _solids: int = 0
var _pickups: int = 0
var _asphalt: Texture2D
var _concrete: Texture2D
var _corr: Texture2D
var _wood: Texture2D
var _hazard: Texture2D
var _metal: Texture2D
var _water: Texture2D
var _plates: Texture2D
var _road_mat: ShaderMaterial
var _yard_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _plate_i: int = 0

func _ready() -> void:
	_load_textures()
	_dress_world()
	_apron()
	_sector_start()
	_sector_labyrinth()
	_sector_cargo()
	_route()
	print("PORT ESCAPE built solids=", _solids, " pickups=", _pickups)

func _load_textures() -> void:
	_asphalt = load("res://assets/textures/asphalt.png")
	_concrete = load("res://assets/textures/concrete.png")
	_corr = load("res://assets/textures/corrugation.png")
	_wood = load("res://assets/textures/wood.png")
	_hazard = load("res://assets/textures/hazard.png")
	_metal = load("res://assets/textures/metal.png")
	_water = load("res://assets/textures/water.png")
	_plates = load("res://assets/textures/plates.png")
	var ground: Shader = load("res://assets/shaders/ground.gdshader")
	_road_mat = ShaderMaterial.new()
	_road_mat.shader = ground
	_road_mat.set_shader_parameter("surface_tex", _asphalt)
	_road_mat.set_shader_parameter("markings", 1.0)
	_road_mat.set_shader_parameter("uv_scale", Vector2(0.12, 0.12))
	_yard_mat = ShaderMaterial.new()
	_yard_mat.shader = ground
	_yard_mat.set_shader_parameter("surface_tex", _concrete)
	_yard_mat.set_shader_parameter("markings", 0.0)
	_yard_mat.set_shader_parameter("uv_scale", Vector2(0.1, 0.1))
	var water_shader: Shader = load("res://assets/shaders/water.gdshader")
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = water_shader
	_water_mat.set_shader_parameter("water_tex", _water)

func _lit(color: Color, rough: float, metal: float, tex: Texture2D = null) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s" % [color.to_html(), rough, metal, str(tex)]
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.albedo_texture = tex
		mat.roughness = rough
		mat.metallic = metal
		mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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

func _paint(mesh_instance: MeshInstance3D, color: Color, rough: float = 0.82, metal: float = 0.05, tex: Texture2D = null) -> void:
	mesh_instance.material_override = _lit(color, rough, metal, tex)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _solid(center: Vector3, size: Vector3, color: Color, rough: float = 0.85, metal: float = 0.08, tex: Texture2D = null, mat: Material = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(size)
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	if mat:
		mesh_instance.material_override = mat
	else:
		_paint(mesh_instance, color, rough, metal, tex)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_instance)
	add_child(body)
	_solids += 1
	return body

func _visual(parent: Node, local: Vector3, size: Vector3, color: Color, rough: float = 0.8, metal: float = 0.1, tex: Texture2D = null) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.position = local
	_paint(mesh_instance, color, rough, metal, tex)
	parent.add_child(mesh_instance)
	return mesh_instance

func _cylinder(parent: Node, local: Vector3, radius: float, height: float, color: Color, metal: float = 0.2) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh_instance.mesh = mesh
	mesh_instance.position = local
	_paint(mesh_instance, color, 0.7, metal, _metal)
	parent.add_child(mesh_instance)
	return mesh_instance

func _container_mesh(length: float) -> ArrayMesh:
	var key := "%.2f" % length
	if _cont_mesh.has(key):
		return _cont_mesh[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st, Vector3.ZERO, Vector3(ISO_W, ISO_H, length), 1.6)
	var cs := 0.18
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var corner := Vector3(sx * (ISO_W * 0.5), sy * (ISO_H * 0.5), sz * (length * 0.5))
				_st_box(st, corner, Vector3(cs, cs, cs), 0.15)
	var door_z := length * 0.5 + 0.03
	_st_box(st, Vector3(-0.42, 0.0, door_z), Vector3(0.07, ISO_H * 0.82, 0.07), 0.2)
	_st_box(st, Vector3(0.42, 0.0, door_z), Vector3(0.07, ISO_H * 0.82, 0.07), 0.2)
	_st_box(st, Vector3(0.0, 0.05, door_z), Vector3(0.16, 0.22, 0.08), 0.2)
	for hy in [-0.7, 0.0, 0.7]:
		_st_box(st, Vector3(-ISO_W * 0.5 - 0.02, hy, length * 0.42), Vector3(0.06, 0.16, 0.08), 0.2)
	st.generate_normals()
	var mesh := st.commit()
	var plate := SurfaceTool.new()
	plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_quad(plate, Vector3(0.0, 0.35, door_z + 0.05), Vector2(0.95, 0.32))
	plate.generate_normals()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plate.commit().surface_get_arrays(0))
	_cont_mesh[key] = mesh
	return mesh

func _st_box(st: SurfaceTool, center: Vector3, size: Vector3, uv_repeat: float) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		[Vector3(0, 0, -1), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		[Vector3(1, 0, 0), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz)],
		[Vector3(-1, 0, 0), Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, 1, 0), Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, -1, 0), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
	]
	for face in faces:
		var normal: Vector3 = face[0]
		var quad: Array = [face[1], face[2], face[3], face[4]]
		var uvs := [Vector2(0, 1), Vector2(uv_repeat, 1), Vector2(uv_repeat, 0), Vector2(0, 0)]
		_st_face(st, center, quad, uvs, normal)

func _st_quad(st: SurfaceTool, center: Vector3, size: Vector2) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var z := center.z
	var quad := [
		center + Vector3(-hx, -hy, 0),
		center + Vector3(hx, -hy, 0),
		center + Vector3(hx, hy, 0),
		center + Vector3(-hx, hy, 0),
	]
	# one plate from the atlas
	var uvs := [Vector2(0, 1), Vector2(0.25, 1), Vector2(0.25, 0), Vector2(0, 0)]
	_st_face(st, Vector3.ZERO, quad, uvs, Vector3(0, 0, 1))
	z = z

func _st_face(st: SurfaceTool, center: Vector3, quad: Array, uvs: Array, normal: Vector3) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	for idx in order:
		st.set_normal(normal)
		st.set_uv(uvs[idx])
		st.add_vertex(center + quad[idx])

func _container(center: Vector3, along_z: float, color: Color, floors: int = 1) -> void:
	var length := ISO_20 if along_z < 9.0 else ISO_40
	var mesh := _container_mesh(length)
	var plate := _lit(Color.WHITE, 0.6, 0.0, _plates)
	plate.uv1_scale = Vector3(1, 1, 1)
	plate.uv1_offset = Vector3(float(_plate_i % 4) * 0.25, 0, 0)
	_plate_i += 1
	for floor_i in floors:
		var pos := Vector3(center.x, ISO_H * 0.5 + float(floor_i) * ISO_H, center.z)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var collision := CollisionShape3D.new()
		collision.shape = _box_shape(Vector3(ISO_W, ISO_H, length))
		body.add_child(collision)
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		mesh_instance.set_surface_override_material(0, _lit(color, 0.55, 0.42, _corr))
		if mesh.get_surface_count() > 1:
			var plate_mat := plate.duplicate() as StandardMaterial3D
			plate_mat.uv1_offset = Vector3(float(( _plate_i + floor_i) % 4) * 0.25, 0, 0)
			mesh_instance.set_surface_override_material(1, plate_mat)
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mesh_instance)
		add_child(body)
		_solids += 1

func _barrier(center: Vector3, size: Vector3) -> void:
	_solid(center, size, YELLOW, 0.7, 0.05, _hazard)

func _slope(x: float, z_a: float, y_a: float, z_b: float, y_b: float, width: float) -> void:
	var delta := Vector3(0.0, y_b - y_a, z_b - z_a)
	var length := delta.length()
	if length < 0.05:
		return
	var along := delta / length
	var side := Vector3(1.0, 0.0, 0.0)
	var up := side.cross(along).normalized()
	side = along.cross(up).normalized()
	var basis := Basis(side, up, along).orthonormalized()
	var thickness := 0.35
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
	mesh_instance.material_override = _yard_mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_instance)
	add_child(body)
	_solids += 1

func _forklift(center: Vector3, distance: float, speed: float) -> void:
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
	var size := Vector3(1.55, 1.7, 2.7)
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(size)
	collision.position = Vector3(0, 0.85, 0.1)
	body.add_child(collision)
	_visual(body, Vector3(0, 0.35, -0.15), Vector3(1.35, 0.55, 1.7), ORANGE, 0.55, 0.25, _metal)
	_visual(body, Vector3(0, 1.05, -0.55), Vector3(1.15, 0.85, 1.05), Color(0.2, 0.23, 0.26), 0.35, 0.1)
	_visual(body, Vector3(0, 0.95, -0.15), Vector3(1.0, 0.55, 0.08), Color(0.45, 0.7, 0.85, 1), 0.15, 0.0)
	_visual(body, Vector3(-0.28, 0.42, 1.15), Vector3(0.08, 0.08, 1.15), STEEL, 0.45, 0.6, _metal)
	_visual(body, Vector3(0.28, 0.42, 1.15), Vector3(0.08, 0.08, 1.15), STEEL, 0.45, 0.6, _metal)
	for x in [-0.55, 0.55]:
		for z in [-0.7, 0.55]:
			var wheel := _cylinder(body, Vector3(x, 0.28, z), 0.28, 0.22, DARK, 0.05)
			wheel.rotation.z = PI * 0.5
	var beacon := _visual(body, Vector3(0, 1.55, -0.55), Vector3(0.16, 0.12, 0.16), ORANGE, 0.4, 0.1)
	beacon.set_script(load("res://scripts/prop_motion.gd"))
	beacon.set("bob", 0.04)
	beacon.set("period", 1.6)
	beacon.set("yaw_degrees", 0.0)
	var area := Area3D.new()
	area.name = "Hazard"
	var hazard_collision := CollisionShape3D.new()
	hazard_collision.shape = _box_shape(size)
	hazard_collision.position = Vector3(0, 0.15, 0)
	area.add_child(hazard_collision)
	body.add_child(area)
	add_child(body)
	_solids += 1

func _sweep_bar(center: Vector3, distance: float, speed: float) -> void:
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
	var size := Vector3(4.8, 0.9, 0.45)
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(size)
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	_paint(mesh_instance, YELLOW, 0.65, 0.05, _hazard)
	body.add_child(mesh_instance)
	var area := Area3D.new()
	area.name = "Hazard"
	var hazard_collision := CollisionShape3D.new()
	hazard_collision.shape = _box_shape(size)
	area.add_child(hazard_collision)
	body.add_child(area)
	add_child(body)
	_solids += 1

func _pickup(center: Vector3, kind: int) -> void:
	var area := Area3D.new()
	area.position = center
	area.set_script(load("res://scripts/pickup.gd"))
	area.set("pickup_type", kind)
	area.set("value", 10 if kind != 4 else 15)
	area.set("duration", 6.0)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := SphereShape3D.new()
	shape.radius = 0.55
	collision.shape = shape
	area.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "MeshInstance3D"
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
	shape.size = Vector3(18.0, 5.0, 2.5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	area.set_meta("spawn", Vector3(0.0, 0.2, z + 2.0))
	area.body_entered.connect(_on_checkpoint.bind(area))
	add_child(area)
	_solid(Vector3(-5.2, 1.3, z), Vector3(0.18, 2.6, 0.18), YELLOW, 0.6, 0.2, _metal)
	_solid(Vector3(5.2, 1.3, z), Vector3(0.18, 2.6, 0.18), YELLOW, 0.6, 0.2, _metal)

func _on_checkpoint(body: Node, area: Area3D) -> void:
	if body.is_in_group("player") and body.has_method("set_checkpoint"):
		body.set_checkpoint(area.get_meta("spawn"))

func _decal(center: Vector3, size: Vector3, mat: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.position = center
	mesh_instance.material_override = mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)

func _apron() -> void:
	_solid(Vector3(0.0, -0.5, -117.5), Vector3(22.0, 1.0, 275.0), Color.WHITE, 0.9, 0.0, null, _road_mat)
	_solid(Vector3(0.0, -0.5, -294.0), Vector3(22.0, 1.0, 72.0), Color.WHITE, 0.9, 0.0, null, _road_mat)
	_decal(Vector3(0.0, -1.6, -256.5), Vector3(14.0, 2.2, 2.7), _lit(DARK, 0.95, 0.0))
	_solid(Vector3(-16.5, -0.35, -150.0), Vector3(12.0, 0.5, 380.0), Color.WHITE, 0.9, 0.0, null, _yard_mat)
	_solid(Vector3(16.5, -0.35, -150.0), Vector3(12.0, 0.5, 380.0), Color.WHITE, 0.9, 0.0, null, _yard_mat)
	_solid(Vector3(-13.2, 0.85, -150.0), Vector3(0.35, 1.5, 340.0), STEEL, 0.45, 0.55, _metal)
	_solid(Vector3(13.2, 0.85, -150.0), Vector3(0.35, 1.5, 340.0), STEEL, 0.45, 0.55, _metal)

func _sector_start() -> void:
	_hangar()
	var colors := [NAVY, RED, ORANGE, TEAL, GREY, GREEN]
	for i in 8:
		var z := -16.0 - float(i) * 11.0
		var floors := 2 if i % 3 == 0 else 1
		_container(Vector3(-8.2, 0.0, z), 6.2, colors[i % colors.size()], floors)
		if i != 3:
			_container(Vector3(8.2, 0.0, z), 6.2, colors[(i + 2) % colors.size()], 1 if i % 4 else 2)
	_barrier(Vector3(0.0, 0.28, -28.0), Vector3(7.2, 0.5, 0.42))
	_barrier(Vector3(0.0, 0.32, -58.0), Vector3(10.0, 0.55, 0.42))
	_barrier(Vector3(0.0, 0.26, -86.0), Vector3(6.0, 0.46, 0.4))
	for z in [-18.0, -40.0, -64.0, -78.0, -96.0]:
		_pickup(Vector3(0.0, 1.15, z), 0)
	_pickup(Vector3(2.4, 1.2, -50.0), 2)
	_pickup(Vector3(-2.2, 1.2, -72.0), 1)
	_pickup(Vector3(-8.2, ISO_H * 2.0 + 0.9, -16.0), 0)
	_pickup(Vector3(0.0, 1.15, -34.0), 3)
	_checkpoint(-100.0)

func _hangar() -> void:
	_solid(Vector3(-7.2, 3.2, 14.0), Vector3(0.4, 6.2, 16.0), STEEL, 0.55, 0.35, _corr)
	_solid(Vector3(7.2, 3.2, 14.0), Vector3(0.4, 6.2, 16.0), STEEL, 0.55, 0.35, _corr)
	_solid(Vector3(0.0, 3.2, 22.0), Vector3(14.8, 6.2, 0.4), STEEL, 0.55, 0.35, _corr)
	_solid(Vector3(0.0, 6.4, 14.0), Vector3(14.8, 0.28, 16.4), DARK, 0.7, 0.2, _metal)
	_truck(Vector3(-4.2, 0.0, 6.5))
	_cones(Vector3(3.4, 0.0, 2.0))

func _sector_labyrinth() -> void:
	_container(Vector3(0.0, 0.0, -116.0), 12.0, NAVY, 2)
	_container(Vector3(0.0, 0.0, -132.0), 12.0, RED, 1)
	_pickup(Vector3(-5.4, 1.2, -112.0), 0)
	_pickup(Vector3(-5.2, 1.2, -128.0), 0)
	_pickup(Vector3(5.4, 1.2, -122.0), 4)
	_barrels(Vector3(5.6, 0.0, -140.0))
	_crate(Vector3(4.6, 0.0, -108.0))
	_container(Vector3(-7.6, 0.0, -152.0), 12.0, ORANGE, 2)
	_container(Vector3(7.2, 0.0, -158.0), 12.0, GREY, 1)
	_crate(Vector3(-1.6, 0.0, -150.0))
	_barrels(Vector3(2.4, 0.0, -166.0))
	_pickup(Vector3(-3.5, 1.2, -146.0), 0)
	_solid(Vector3(-6.2, 0.55, -146.0), Vector3(0.16, 1.05, 4.5), STEEL, 0.4, 0.6, _metal)
	_solid(Vector3(3.8, 0.55, -160.0), Vector3(0.16, 1.05, 4.2), STEEL, 0.4, 0.6, _metal)
	_slope(0.0, -168.0, 0.0, -182.0, 1.5, 8.0)
	_solid(Vector3(0.0, 0.75, -188.0), Vector3(8.5, 1.5, 12.0), Color.WHITE, 0.9, 0.0, null, _yard_mat)
	_solid(Vector3(-4.1, 1.95, -188.0), Vector3(0.18, 0.9, 12.0), STEEL, 0.4, 0.55, _metal)
	_solid(Vector3(4.1, 1.95, -188.0), Vector3(0.18, 0.9, 12.0), STEEL, 0.4, 0.55, _metal)
	_pickup(Vector3(0.0, 2.35, -188.0), 3)
	_slope(0.0, -194.0, 1.5, -208.0, 0.0, 8.0)
	_checkpoint(-205.0)

func _sector_cargo() -> void:
	var colors := [NAVY, GREY, RED, ORANGE, TEAL, GREEN]
	for i in 4:
		var z := -218.0 - float(i) * 8.5
		_container(Vector3(-8.4, 0.0, z), 6.0, colors[i % 6], 2 if i == 1 else 1)
		_container(Vector3(8.4, 0.0, z - 2.0), 6.0, colors[(i + 2) % 6], 3 if i == 2 else 1)
	_barrier(Vector3(0.0, 0.32, -214.0), Vector3(6.4, 0.5, 0.4))
	_pickup(Vector3(0.0, 1.15, -210.0), 0)
	_pickup(Vector3(4.5, 1.25, -230.0), 2)
	_pickup(Vector3(8.4, ISO_H * 3.0 + 0.85, -237.0), 0)
	_forklift(Vector3(0.0, 0.0, -224.0), 4.6, 2.4)
	_sweep_bar(Vector3(0.0, 0.55, -242.0), 4.2, 2.1)
	_pickup(Vector3(-4.2, 1.15, -248.0), 0)
	_checkpoint(-250.0)
	_barrier(Vector3(-3.2, 0.45, -254.2), Vector3(2.2, 0.7, 0.35))
	_barrier(Vector3(3.2, 0.45, -254.2), Vector3(2.2, 0.7, 0.35))
	for i in 3:
		var z := -268.0 - float(i) * 9.0
		_container(Vector3(-8.6, 0.0, z), 6.0, colors[i % 6], 1)
		_container(Vector3(8.6, 0.0, z), 6.0, colors[(i + 1) % 6], 2 if i == 1 else 1)
	_crate(Vector3(-3.4, 0.0, -280.0))
	_crate(Vector3(3.2, 0.0, -286.0))
	_barrels(Vector3(0.2, 0.0, -276.0))
	_pickup(Vector3(0.0, 1.2, -270.0), 1)
	_pickup(Vector3(0.0, 1.15, -290.0), 0)
	_checkpoint(-278.0)
	_finish_arch()

func _finish_arch() -> void:
	_solid(Vector3(-4.4, 2.4, -300.0), Vector3(0.55, 4.8, 0.55), ORANGE, 0.5, 0.3, _metal)
	_solid(Vector3(4.4, 2.4, -300.0), Vector3(0.55, 4.8, 0.55), ORANGE, 0.5, 0.3, _metal)
	_solid(Vector3(0.0, 4.7, -300.0), Vector3(9.4, 0.45, 0.55), YELLOW, 0.6, 0.15, _hazard)

func _crate(origin: Vector3) -> void:
	_solid(origin + Vector3(0, 0.45, 0), Vector3(1.15, 0.9, 1.15), Color(0.55, 0.38, 0.2), 0.85, 0.0, _wood)

func _barrels(origin: Vector3) -> void:
	var spots := [Vector3(0, 0.48, 0), Vector3(0.62, 0.48, 0.2), Vector3(-0.5, 0.48, 0.28)]
	var colors := [TEAL, GREY, ORANGE]
	for i in spots.size():
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = origin + spots[i]
		var shape := CylinderShape3D.new()
		shape.radius = 0.32
		shape.height = 0.95
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		var mesh_instance := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.32
		mesh.bottom_radius = 0.32
		mesh.height = 0.95
		mesh.radial_segments = 10
		mesh_instance.mesh = mesh
		_paint(mesh_instance, colors[i], 0.45, 0.55, _metal)
		body.add_child(mesh_instance)
		add_child(body)
		_solids += 1

func _cones(origin: Vector3) -> void:
	for i in 4:
		var mesh_instance := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.04
		mesh.bottom_radius = 0.2
		mesh.height = 0.55
		mesh.radial_segments = 8
		mesh_instance.mesh = mesh
		mesh_instance.position = origin + Vector3(float(i) * 0.7, 0.28, 0)
		_paint(mesh_instance, ORANGE, 0.7, 0.0, _hazard)
		add_child(mesh_instance)

func _truck(origin: Vector3) -> void:
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	root.position = origin
	var collision := CollisionShape3D.new()
	collision.shape = _box_shape(Vector3(2.3, 2.4, 6.4))
	collision.position = Vector3(0, 1.2, 0)
	root.add_child(collision)
	_visual(root, Vector3(0, 0.85, 1.5), Vector3(2.2, 1.5, 2.3), Color(0.75, 0.76, 0.78), 0.45, 0.35, _metal)
	_visual(root, Vector3(0, 1.15, 0.15), Vector3(2.05, 0.7, 0.08), Color(0.5, 0.75, 0.85), 0.1, 0.0)
	_visual(root, Vector3(0, 1.15, -1.6), Vector3(2.15, 1.7, 3.3), NAVY, 0.55, 0.25, _corr)
	for x in [-0.85, 0.85]:
		for z in [1.7, 0.4, -1.2, -2.5]:
			var wheel := _cylinder(root, Vector3(x, 0.38, z), 0.38, 0.28, DARK, 0.0)
			wheel.rotation.z = PI * 0.5
	add_child(root)
	_solids += 1

func _dress_world() -> void:
	_apply_sky()
	_water_plane(Vector3(42.0, -0.85, -140.0), Vector3(70.0, 1.0, 460.0))
	_water_plane(Vector3(-42.0, -0.85, -140.0), Vector3(70.0, 1.0, 460.0))
	_distant_containers(-24.0)
	_distant_containers(24.0)
	var crane_z := [30.0, -50.0, -120.0, -190.0, -260.0, -330.0]
	var crane_x := [26.0, -27.0, 28.0, -26.0, 27.0, -28.0]
	for i in crane_z.size():
		_crane(crane_x[i], crane_z[i], i > 3)
	_ship(Vector3(58.0, 0.2, -30.0))
	_ship(Vector3(-60.0, 0.2, -170.0))
	_ship(Vector3(62.0, 0.2, -300.0))
	var lamp_z := 10.0
	while lamp_z > -310.0:
		_lamp(11.4, lamp_z)
		_lamp(-11.4, lamp_z + 18.0)
		lamp_z -= 42.0
	_pallet(Vector3(5.5, 0.0, -8.0))
	_pallet(Vector3(-5.0, 0.0, -92.0))

func _apply_sky() -> void:
	var env_node := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		return
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/textures/sky.png")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := env_node.environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.64, 0.78, 0.9)
	env.fog_density = 0.0035
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 95.0

func _water_plane(center: Vector3, size: Vector3) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _box_mesh(size)
	mesh_instance.position = center
	mesh_instance.material_override = _water_mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var uv_mesh := mesh_instance.mesh as BoxMesh
	if uv_mesh:
		# BoxMesh UVs are 0-1. Stretch less by scaling the node is already the size.
		pass
	add_child(mesh_instance)

func _distant_containers(x: float) -> void:
	var mesh := _container_mesh(ISO_20)
	var colors := [NAVY, RED, TEAL, GREY, GREEN, ORANGE]
	for color_i in colors.size():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = 8
		var n := 0
		for i in 24:
			if i % colors.size() != color_i:
				continue
			if n >= 8:
				break
			var z := 20.0 - float(i) * 16.0
			multi.set_instance_transform(n, Transform3D(Basis(), Vector3(x, ISO_H * 0.5, z)))
			n += 1
		multi.instance_count = n
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.material_override = _lit(colors[color_i], 0.6, 0.3, _corr)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)

func _crane(x: float, z: float, far: bool) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, z)
	var height := 11.0 if far else 18.0
	_visual(root, Vector3(0, height * 0.5, 0), Vector3(0.7 if far else 1.0, height, 0.7 if far else 1.0), Color(0.72, 0.18, 0.12), 0.5, 0.25, _metal)
	_visual(root, Vector3(0, 1.1, 0), Vector3(2.4, 2.2, 3.2), DARK, 0.6, 0.2, _metal)
	var jib_sign := -1.0 if x > 0.0 else 1.0
	var jib := Node3D.new()
	jib.position = Vector3(0, height - 0.4, 0)
	_visual(jib, Vector3(jib_sign * 6.0, 0, 0), Vector3(13.0, 0.35, 0.45), YELLOW, 0.55, 0.2, _hazard)
	_visual(jib, Vector3(jib_sign * 2.0, -0.8, 0), Vector3(0.12, 1.6, 0.12), STEEL, 0.4, 0.5, _metal)
	var hook := _visual(jib, Vector3(jib_sign * 8.5, -4.5, 0), Vector3(0.08, 6.0, 0.08), STEEL, 0.35, 0.6, _metal)
	hook.set_script(load("res://scripts/prop_motion.gd"))
	hook.set("bob", 0.8)
	hook.set("period", 9.0)
	hook.set("yaw_degrees", 0.0)
	jib.set_script(load("res://scripts/prop_motion.gd"))
	jib.set("yaw_degrees", 7.0 if not far else 4.0)
	jib.set("period", 18.0)
	root.add_child(jib)
	add_child(root)

func _ship(origin: Vector3) -> void:
	var root := Node3D.new()
	root.position = origin
	_visual(root, Vector3(0, 2.2, 0), Vector3(9.0, 4.0, 46.0), Color(0.16, 0.2, 0.26), 0.55, 0.25, _metal)
	_visual(root, Vector3(0, 4.6, 0), Vector3(8.2, 0.6, 40.0), Color(0.22, 0.24, 0.28), 0.6, 0.2)
	_visual(root, Vector3(0, 6.4, -12.0), Vector3(5.5, 3.4, 8.0), Color(0.82, 0.83, 0.8), 0.5, 0.15, _metal)
	_visual(root, Vector3(0, 8.6, -12.0), Vector3(2.2, 1.4, 2.2), Color(0.75, 0.2, 0.12), 0.5, 0.1)
	for i in 5:
		_visual(root, Vector3(0, 5.4, 6.0 - float(i) * 4.2), Vector3(2.3, 1.3, 3.4), NAVY if i % 2 == 0 else RED, 0.6, 0.2, _corr)
	root.set_script(load("res://scripts/prop_motion.gd"))
	root.set("yaw_degrees", 0.4)
	root.set("bob", 0.15)
	root.set("period", 22.0)
	add_child(root)

func _lamp(x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, z)
	_visual(root, Vector3(0, 3.2, 0), Vector3(0.16, 6.4, 0.16), DARK, 0.45, 0.4, _metal)
	_visual(root, Vector3(0, 6.45, 0.4), Vector3(0.5, 0.12, 1.1), DARK, 0.4, 0.3, _metal)
	var glow := _visual(root, Vector3(0, 6.32, 0.7), Vector3(0.28, 0.08, 0.28), Color(1.0, 0.92, 0.7), 0.4, 0.0)
	var mat := glow.material_override as StandardMaterial3D
	if mat:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.9, 0.65)
		mat.emission_energy_multiplier = 0.6
	add_child(root)

func _pallet(origin: Vector3) -> void:
	_visual(self, origin + Vector3(0, 0.08, 0), Vector3(1.2, 0.12, 1.0), Color(0.45, 0.3, 0.16), 0.9, 0.0, _wood)
	_visual(self, origin + Vector3(0, 0.42, 0), Vector3(1.05, 0.55, 0.9), Color(0.5, 0.34, 0.18), 0.9, 0.0, _wood)

func _route() -> void:
	var path := Path3D.new()
	path.name = "RacePath"
	path.add_to_group("race_path")
	var curve := Curve3D.new()
	var points := PackedVector3Array([
		Vector3(0.0, 0.05, 8.0),
		Vector3(0.2, 0.05, -12.0),
		Vector3(2.4, 0.05, -42.0),
		Vector3(-1.8, 0.05, -78.0),
		Vector3(0.6, 0.05, -108.0),
		Vector3(-2.6, 0.05, -142.0),
		Vector3(-0.4, 0.15, -168.0),
		Vector3(0.0, 1.55, -188.0),
		Vector3(0.2, 0.1, -210.0),
		Vector3(1.8, 0.05, -232.0),
		Vector3(0.0, 0.05, -250.0),
		Vector3(0.0, 0.05, -262.0),
		Vector3(-1.4, 0.05, -286.0),
		Vector3(0.0, 0.05, -304.0),
	])
	for point in points:
		curve.add_point(point)
	curve.bake_interval = 0.5
	path.curve = curve
	add_child(path)
	print("PORT ESCAPE route length ", curve.get_baked_length())
