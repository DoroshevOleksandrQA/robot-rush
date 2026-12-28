extends Node3D

# One Camera3D. Modes only change the offset. Portrait third-person, always able
# to sit behind the robot. Manual orbit is cleared when a run starts if auto-center is on.

const MODE_NAMES := ["Близко", "Стандарт", "Далеко", "Слева", "Справа", "Бок", "Кино"]
const MODE_DIST := [2.5, 4.5, 7.0, 4.0, 4.0, 5.5, 5.2]
const MODE_HEIGHT := [1.6, 2.5, 3.8, 2.3, 2.3, 2.2, 1.8]
const MODE_YAW := [0.0, 0.0, 0.0, 35.0, -35.0, 90.0, 18.0]

var mode: int = 1
var user_zoom: float = 0.0
var manual_yaw: float = 0.0
var manual_pitch: float = 0.0
var auto_center: bool = true
var dynamic_fov: bool = true
var cinematic: bool = false
var side_sign: float = 1.0
var sensitivity: float = 1.0

var _shown_dist: float = 4.5
var _shown_height: float = 2.5
var _shown_yaw: float = 0.0
var _focus: Vector3 = Vector3.ZERO
var _focus_ready: bool = false
var _recenter: bool = false
var _manual_until: float = 0.0
var _cine_time: float = 6.0
var _cine_shot: int = 0
var _base_fov: float = 68.0

@onready var player: CharacterBody3D = get_node_or_null("../Robot") as CharacterBody3D
@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

func _ready() -> void:
	add_to_group("camera_rig")
	_load()
	if spring_arm:
		spring_arm.collision_mask = 1
		spring_arm.margin = 0.28
	if camera:
		_base_fov = 68.0
		camera.fov = _base_fov
	_shown_dist = MODE_DIST[mode]
	_shown_height = MODE_HEIGHT[mode]
	_shown_yaw = deg_to_rad(_mode_yaw())

func _load() -> void:
	var gfx := get_node_or_null("/root/Graphics")
	if gfx == null or not gfx.has_method("read_value"):
		return
	mode = clampi(int(gfx.read_value("camera", "mode", 1)), 0, 5)
	user_zoom = float(gfx.read_value("camera", "zoom", 0.0))
	auto_center = bool(gfx.read_value("camera", "auto_center", true))
	dynamic_fov = bool(gfx.read_value("camera", "dynamic_fov", true))
	cinematic = bool(gfx.read_value("camera", "cinematic", false))
	sensitivity = float(gfx.read_value("camera", "sensitivity", 1.0))
	side_sign = 1.0 if float(gfx.read_value("camera", "side", 1.0)) >= 0.0 else -1.0

func _save() -> void:
	var gfx := get_node_or_null("/root/Graphics")
	if gfx == null or not gfx.has_method("save_value"):
		return
	gfx.save_value("camera", "mode", mode)
	gfx.save_value("camera", "zoom", user_zoom)
	gfx.save_value("camera", "auto_center", auto_center)
	gfx.save_value("camera", "dynamic_fov", dynamic_fov)
	gfx.save_value("camera", "cinematic", cinematic)
	gfx.save_value("camera", "sensitivity", sensitivity)
	gfx.save_value("camera", "side", side_sign)

func cycle_mode() -> void:
	if mode == 5:
		side_sign *= -1.0
		mode = 0 if not cinematic else 6
	elif mode == 6:
		mode = 0
	else:
		mode += 1
		if mode == 6 and not cinematic:
			mode = 0
	_save()

func enable_cinematic(on: bool) -> void:
	cinematic = on
	if not on and mode == 6:
		mode = 1
	_save()

func add_zoom(delta_meters: float) -> void:
	user_zoom = clampf(user_zoom + delta_meters, -2.4, 4.0)
	_save()

func set_look(yaw_delta: float, pitch_delta: float) -> void:
	manual_yaw += yaw_delta * sensitivity
	manual_pitch = clampf(manual_pitch + pitch_delta * sensitivity, deg_to_rad(-35.0), deg_to_rad(28.0))
	_recenter = false
	_manual_until = Time.get_ticks_msec() / 1000.0 + 2.5

func reset_standard() -> void:
	mode = 1
	user_zoom = 0.0
	manual_yaw = 0.0
	manual_pitch = 0.0
	_recenter = false
	_save()

func on_gait(running: bool) -> void:
	if running and auto_center:
		_recenter = true

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			add_zoom(-0.35)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			add_zoom(0.35)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		set_look(-event.relative.x * 0.004, -event.relative.y * 0.003)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or spring_arm == null:
		return
	_update_cinematic(delta)
	if _recenter:
		manual_yaw = lerp_angle(manual_yaw, 0.0, 1.0 - exp(-4.5 * delta))
		manual_pitch = lerpf(manual_pitch, 0.0, 1.0 - exp(-4.5 * delta))
		if absf(manual_yaw) < 0.02 and absf(manual_pitch) < 0.02:
			manual_yaw = 0.0
			manual_pitch = 0.0
			_recenter = false
	var target_dist: float = MODE_DIST[clampi(mode, 0, MODE_DIST.size() - 1)] + user_zoom
	var speed := 0.0
	if player.has_method("get_planar_speed"):
		speed = player.get_planar_speed()
	target_dist += clampf(speed * 0.08, 0.0, 1.3)
	target_dist = clampf(target_dist, 1.8, 10.0)
	var target_height: float = MODE_HEIGHT[clampi(mode, 0, MODE_HEIGHT.size() - 1)]
	var target_yaw := deg_to_rad(_mode_yaw()) + manual_yaw
	var blend := 1.0 - exp(-delta / 0.22)
	_shown_dist = lerpf(_shown_dist, target_dist, blend)
	_shown_height = lerpf(_shown_height, target_height, blend)
	_shown_yaw = lerp_angle(_shown_yaw, target_yaw, blend)

	var feet := player.global_position
	var goal := Vector3(feet.x, feet.y + 1.15, 0.0)
	goal.z = feet.z
	if not _focus_ready:
		_focus = goal
		_focus_ready = true
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0, 0, -1)
	else:
		fwd = fwd.normalized()
	var right := player.global_transform.basis.x
	right.y = 0.0
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var delta_h := Vector3(goal.x - _focus.x, 0.0, goal.z - _focus.z)
	var along := delta_h.dot(fwd)
	var side := delta_h.dot(right)
	var dead := 1.15
	if absf(side) < dead:
		side = 0.0
	else:
		side -= signf(side) * dead
	var catch := right * side + fwd * along
	var running := false
	if player.has_method("is_running"):
		running = bool(player.is_running())
	var follow := 2.0 if running else 5.5
	if not running and along < 0.0:
		follow = 6.5
	var gain := 1.0 - exp(-follow * delta)
	_focus.x += catch.x * gain
	_focus.z += catch.z * gain
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-2.4 * delta))
	global_position = _focus
	rotation = Vector3.ZERO

	var behind := player.global_transform.basis.z
	behind.y = 0.0
	if behind.length_squared() < 0.0001:
		behind = Vector3(0, 0, 1)
	else:
		behind = behind.normalized()
	behind = behind.rotated(Vector3.UP, _shown_yaw)
	var offset := behind * _shown_dist + Vector3(0.0, _shown_height - 1.15, 0.0)
	offset = offset.rotated(right, manual_pitch)
	if offset.length_squared() < 0.25:
		offset = Vector3(0, 2.0, 3.0)
	_aim_spring(offset)

	if camera and dynamic_fov:
		var target_fov := lerpf(65.0, 78.0, clampf(speed / 14.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-3.0 * delta))
	elif camera:
		camera.fov = lerpf(camera.fov, _base_fov, 1.0 - exp(-3.0 * delta))

func _mode_yaw() -> float:
	var yaw: float = MODE_YAW[clampi(mode, 0, MODE_YAW.size() - 1)]
	if mode == 5:
		yaw *= side_sign
	if mode == 6:
		yaw = _cine_yaw()
	return yaw

func _cine_yaw() -> float:
	match _cine_shot % 5:
		0:
			return 22.0
		1:
			return 90.0 * side_sign
		2:
			return -16.0
		3:
			return 140.0
		_:
			return 8.0
	return 18.0

func _update_cinematic(delta: float) -> void:
	if mode != 6:
		return
	if Time.get_ticks_msec() / 1000.0 < _manual_until:
		return
	var blocked := false
	if player.has_method("hazard_ahead"):
		blocked = bool(player.hazard_ahead())
	if blocked:
		_shown_yaw = lerp_angle(_shown_yaw, 0.0, 1.0 - exp(-6.0 * delta))
		return
	_cine_time -= delta
	if _cine_time <= 0.0:
		_cine_shot += 1
		_cine_time = randf_range(8.0, 15.0)
		if _cine_shot % 2 == 0:
			side_sign *= -1.0

func _aim_spring(offset: Vector3) -> void:
	var z_axis := offset.normalized()
	var x_axis := z_axis.cross(Vector3.UP)
	if x_axis.length_squared() < 0.0001:
		x_axis = Vector3.RIGHT
	x_axis = x_axis.normalized()
	var y_axis := x_axis.cross(z_axis).normalized()
	spring_arm.transform = Transform3D(Basis(x_axis, y_axis, z_axis), Vector3.ZERO)
	spring_arm.spring_length = maxf(offset.length(), 1.2)

func mode_label() -> String:
	if mode == 5:
		return "Бок " + ("Л" if side_sign > 0.0 else "П")
	return MODE_NAMES[clampi(mode, 0, MODE_NAMES.size() - 1)]
