extends CharacterBody3D

# Route following for ROBOT RUSH 0.1.2.
# Forward motion is along a Path3D. Strafe, jump and climb are player-controlled.
# AnimationTree drives clips. Physics never applies root motion.

enum Gait { IDLE, RUN }

@export var run_speed: float = 8.0
@export var boost_speed: float = 14.0
@export var strafe_speed: float = 4.0
@export var acceleration: float = 6.0
@export var deceleration: float = 8.0
@export var air_control: float = 0.4
@export var jump_velocity: float = 5.45
@export var gravity: float = 9.81
@export var coyote_time: float = 0.1
@export var jump_buffer: float = 0.12
@export var rotation_speed: float = 10.0
@export var road_half_width: float = 6.1

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var speed_boost_timer: float = 0.0
var magnet_timer: float = 0.0
var has_shield: bool = false
var is_dead: bool = false
var invuln: float = 0.0
var last_checkpoint: Vector3 = Vector3.ZERO

var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var available_anims: PackedStringArray = PackedStringArray()
var _anim: Dictionary = {}
var _playback: AnimationNodeStateMachinePlayback
var _use_tree: bool = false
var _locomotion: String = ""
var _boost_on: bool = false
var _aura: MeshInstance3D
var _blob: MeshInstance3D

var _gait: int = Gait.IDLE
var _path_speed: float = 0.0
var _lateral_speed: float = 0.0
var _touch_strafe: float = 0.0
var _progress: float = -1.0
var _curve: Curve3D
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _climb: float = -1.0
var _climb_dur: float = 1.5
var _c0: Vector3 = Vector3.ZERO
var _c1: Vector3 = Vector3.ZERO
var _c2: Vector3 = Vector3.ZERO
var _climb_forward: Vector3 = Vector3(0, 0, -1)
var _skeleton: Skeleton3D
var _arm_bones: PackedInt32Array = PackedInt32Array()
var _arms_active: bool = false

signal shield_changed(active: bool)
signal energy_changed(amount: int)
signal died
signal finished

static func step_coyote(on_floor: bool, timer: float, window: float, delta: float) -> float:
	# Armed only while grounded. Once contact is lost the timer drains to zero
	# and is never refilled in the air.
	if on_floor:
		return window
	return maxf(timer - delta, 0.0)

static func camera_wish(cam_forward: Vector3, _cam_right: Vector3, input: Vector2) -> Vector3:
	# Kept for the 0.1.1 regression check. Gameplay no longer uses a stick.
	var forward := cam_forward
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0.0, 0.0, -1.0)
	else:
		forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3(1.0, 0.0, 0.0)
	else:
		right = right.normalized()
	var wish := right * input.x + forward * input.y
	var length := wish.length()
	if length > 1.0:
		wish /= length
	return wish

static func facing_yaw(forward: Vector3) -> float:
	# Godot looks down local -Z. yaw 0 faces world -Z.
	var flat := Vector3(forward.x, 0.0, forward.z)
	if flat.length_squared() < 0.0001:
		return 0.0
	flat = flat.normalized()
	return atan2(-flat.x, -flat.z)

static func approach(current: float, target: float, rate: float, delta: float) -> float:
	return move_toward(current, target, rate * delta)

func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_GROUNDED
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.08
	up_direction = Vector3.UP
	last_checkpoint = global_position
	_build_aura()
	_build_blob()
	_setup_animations()

func _build_aura() -> void:
	_aura = MeshInstance3D.new()
	_aura.name = "BoostAura"
	var sphere := SphereMesh.new()
	sphere.radius = 0.85
	sphere.height = 1.7
	_aura.mesh = sphere
	_aura.position = Vector3(0.0, 0.9, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.55, 0.15, 0.16)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.12)
	mat.emission_energy_multiplier = 1.2
	_aura.material_override = mat
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.visible = false
	add_child(_aura)

func _build_blob() -> void:
	_blob = MeshInstance3D.new()
	_blob.name = "BlobShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.15, 1.15)
	_blob.mesh = quad
	_blob.rotation.x = -PI * 0.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.0, 0.0, 0.0, 0.38)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blob.material_override = mat
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.top_level = true
	add_child(_blob)

func _setup_animations() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		push_warning("Robot model missing")
		return
	anim_player = _find_player(model)
	_skeleton = _find_skeleton(model)
	if _skeleton:
		for bone_i in _skeleton.get_bone_count():
			var bone_name := String(_skeleton.get_bone_name(bone_i)).to_lower()
			if bone_name.find("leftarm") >= 0 or bone_name.find("rightarm") >= 0 or bone_name.find("leftforearm") >= 0 or bone_name.find("rightforearm") >= 0:
				_arm_bones.append(bone_i)
		print("Robot Rush arm bones: ", _arm_bones.size())
	if anim_player == null:
		push_warning("No AnimationPlayer in GLB")
		return
	available_anims = anim_player.get_animation_list()
	print("Robot Rush animations: ", available_anims)
	_lock_locomotion_in_place()
	_anim = {
		"idle": _pick_exact("idle"),
		"walk": _pick_exact("walk"),
		"run": _pick_exact("run"),
		"fall": _pick_exact("fall"),
		"jump": _pick_jump(),
		"defeat": _pick_exact("defeat_03"),
	}
	print("Robot Rush anim map: ", _anim)
	_build_tree()

func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null

func _pick_exact(name: String) -> String:
	var want := name.to_lower()
	for anim_name in available_anims:
		if String(anim_name).to_lower() == want:
			return String(anim_name)
	return ""

func _pick_jump() -> String:
	for anim_name in available_anims:
		if String(anim_name).to_lower().begins_with("realistic"):
			return String(anim_name)
	return _pick_exact("jump")

func _lock_locomotion_in_place() -> void:
	var libs: PackedStringArray = anim_player.get_animation_library_list()
	var locked := 0
	for lib_name in libs:
		var lib := anim_player.get_animation_library(lib_name)
		var names := lib.get_animation_list()
		for anim_name in names:
			var src := lib.get_animation(anim_name)
			var copy := src.duplicate(true) as Animation
			var did := _lock_hips_xz(copy)
			_set_loop(copy, String(anim_name))
			lib.remove_animation(anim_name)
			lib.add_animation(anim_name, copy)
			if did:
				locked += 1
	anim_player.root_motion_track = NodePath("")
	anim_player.active = false
	print("Robot Rush in-place hip locks: ", locked)

func _set_loop(anim: Animation, anim_name: String) -> void:
	var lower := anim_name.to_lower()
	if lower == "idle" or lower == "walk" or lower == "run" or lower == "fall":
		anim.loop_mode = Animation.LOOP_LINEAR
	else:
		anim.loop_mode = Animation.LOOP_NONE

func _lock_hips_xz(anim: Animation) -> bool:
	var changed := false
	for track_i in anim.get_track_count():
		if anim.track_get_type(track_i) != Animation.TYPE_POSITION_3D:
			continue
		var path := str(anim.track_get_path(track_i))
		if path.find("Hips") < 0:
			continue
		if anim.track_is_compressed(track_i):
			push_warning("Compressed hips track left unchanged: %s" % path)
			continue
		var keys := anim.track_get_key_count(track_i)
		if keys == 0:
			continue
		var origin: Vector3 = anim.track_get_key_value(track_i, 0)
		for key_i in keys:
			var value: Vector3 = anim.track_get_key_value(track_i, key_i)
			value.x = origin.x
			value.z = origin.z
			anim.track_set_key_value(track_i, key_i, value)
		changed = true
	return changed

func _build_tree() -> void:
	var machine := AnimationNodeStateMachine.new()
	var added: Dictionary = {}
	var columns := {
		"idle": Vector2(0, 0),
		"walk": Vector2(220, 0),
		"run": Vector2(440, 0),
		"jump": Vector2(220, 180),
		"fall": Vector2(440, 180),
		"defeat": Vector2(0, 180),
	}
	for state_name in ["idle", "walk", "run", "jump", "fall", "defeat"]:
		var clip: String = String(_anim.get(state_name, ""))
		if clip == "":
			continue
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		machine.add_node(state_name, node, columns.get(state_name, Vector2.ZERO))
		added[state_name] = true
	if not added.has("idle"):
		push_warning("idle clip missing, AnimationTree not used")
		anim_player.active = true
		return
	_link(machine, "Start", "idle", 0.0, added)
	var moving := ["idle", "walk", "run", "jump", "fall"]
	for from_state in moving:
		for to_state in moving:
			if from_state == to_state:
				continue
			var blend := 0.2
			if from_state == "jump" or to_state == "jump" or from_state == "fall" or to_state == "fall":
				blend = 0.12
			_link(machine, from_state, to_state, blend, added)
		_link(machine, from_state, "defeat", 0.15, added)
	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.tree_root = machine
	anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim_tree.active = true
	anim_player.active = false
	_use_tree = true
	var playback_value = anim_tree.get("parameters/playback")
	if playback_value is AnimationNodeStateMachinePlayback:
		_playback = playback_value

func _link(machine: AnimationNodeStateMachine, from_state: String, to_state: String, blend: float, added: Dictionary) -> void:
	if from_state != "Start" and not added.has(from_state):
		return
	if not added.has(to_state):
		return
	var transition := AnimationNodeStateMachineTransition.new()
	transition.xfade_time = blend
	transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
	machine.add_transition(from_state, to_state, transition)

func is_running() -> bool:
	return _gait == Gait.RUN and not is_dead

func get_run_distance() -> float:
	return maxf(_progress, 0.0)

func get_planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func set_run_enabled(enabled: bool) -> void:
	if is_dead or _climb >= 0.0:
		return
	var next := Gait.RUN if enabled else Gait.IDLE
	if next == _gait:
		return
	_gait = next
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam and cam.has_method("on_gait"):
		cam.on_gait(next == Gait.RUN)

func set_touch_strafe(value: float) -> void:
	_touch_strafe = clampf(value, -1.0, 1.0)

func request_jump() -> void:
	if is_dead or _climb >= 0.0:
		return
	jump_buffer_timer = jump_buffer

func request_climb() -> void:
	try_climb()

func hazard_ahead() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var forward := _route_forward()
	var origin := global_position + Vector3(0.0, 0.45, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * 8.0 + Vector3(0, -1.2, 0))
	query.collision_mask = 1
	query.exclude = [self]
	return not space.intersect_ray(query).is_empty()

func _physics_process(delta: float) -> void:
	if is_dead:
		_update_blob()
		return
	if invuln > 0.0:
		invuln = maxf(invuln - delta, 0.0)
	if speed_boost_timer > 0.0:
		speed_boost_timer = maxf(speed_boost_timer - delta, 0.0)
	if magnet_timer > 0.0:
		magnet_timer = maxf(magnet_timer - delta, 0.0)
	_sync_boost_visual()
	_read_keys()
	if _curve == null:
		_bind_path()
	if _climb >= 0.0:
		_step_climb(delta)
		_update_blob()
		return

	var on_floor := is_on_floor()
	coyote_timer = step_coyote(on_floor, coyote_timer, coyote_time, delta)
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	if not on_floor:
		_fall_speed = minf(_fall_speed, velocity.y)

	var forward := _route_forward()
	var right := forward.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	if _curve:
		_progress = _closest_offset(global_position)
		var center := _curve.sample_baked(_progress)
		var side_off := (global_position - center).dot(right)
		if absf(side_off) > road_half_width and signf(_strafe_axis()) == signf(side_off):
			_touch_strafe = 0.0

	var target_forward := 0.0
	if _gait == Gait.RUN:
		target_forward = boost_speed if speed_boost_timer > 0.0 else run_speed
	var rate := acceleration if target_forward > _path_speed else deceleration
	if not on_floor:
		rate = maxf(rate * 0.35, 1.0)
		target_forward = _path_speed
	_path_speed = approach(_path_speed, target_forward, rate, delta)
	if _path_speed < 0.05 and _gait == Gait.IDLE:
		_path_speed = 0.0

	var lat_rate := 12.0 if on_floor else 12.0 * air_control
	_lateral_speed = approach(_lateral_speed, _strafe_axis() * strafe_speed, lat_rate, delta)

	var wish := forward * _path_speed + right * _lateral_speed
	velocity.x = wish.x
	velocity.z = wish.z
	if not on_floor:
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if jump_buffer_timer > 0.0 and (on_floor or coyote_timer > 0.0):
		velocity.y = jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		on_floor = false

	if on_floor and not _was_on_floor:
		if _fall_speed < -7.0:
			_path_speed *= 0.75
		_fall_speed = 0.0
	_was_on_floor = on_floor

	rotation.y = lerp_angle(rotation.y, facing_yaw(forward), rotation_speed * delta)
	move_and_slide()
	_update_locomotion()
	_update_blob()
	if global_position.y < -3.0:
		call_deferred("_deferred_respawn")

func _process(_delta: float) -> void:
	# AnimationTree writes poses during physics. Arm override is applied after that.
	if _climb >= 0.0 and not _arm_bones.is_empty():
		var lift := sin(clampf(_climb / _climb_dur, 0.0, 0.72) / 0.72 * PI)
		_apply_arm_lift(lift)
		_arms_active = true
	elif _arms_active:
		_clear_arms()

func _read_keys() -> void:
	if Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("sprint"):
		set_run_enabled(true)
	if Input.is_action_just_pressed("move_back") or Input.is_action_just_pressed("stop"):
		set_run_enabled(false)
	if Input.is_action_just_pressed("jump"):
		request_jump()
	if Input.is_action_just_pressed("climb"):
		request_climb()

func _strafe_axis() -> float:
	var keys := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	return clampf(_touch_strafe + keys, -1.0, 1.0)

func _bind_path() -> void:
	var path := get_tree().get_first_node_in_group("race_path") as Path3D
	if path == null or path.curve == null or path.curve.point_count < 2:
		return
	_curve = path.curve
	_curve.bake_interval = 0.4
	_progress = _closest_offset(global_position, true)

func _route_forward() -> Vector3:
	if _curve == null:
		return Vector3(0.0, 0.0, -1.0)
	var length := _curve.get_baked_length()
	var dist := 0.0 if _progress < 0.0 else _progress
	var ahead := clampf(dist + 1.25, 0.0, length)
	var behind := clampf(dist - 0.2, 0.0, length)
	var delta := _curve.sample_baked(ahead) - _curve.sample_baked(behind)
	delta.y = 0.0
	if delta.length_squared() < 0.0001:
		return Vector3(0.0, 0.0, -1.0)
	return delta.normalized()

func _closest_offset(point: Vector3, full: bool = false) -> float:
	var length := _curve.get_baked_length()
	var start := 0.0
	var end := length
	if not full and _progress >= 0.0:
		start = maxf(_progress - 14.0, 0.0)
		end = minf(_progress + 14.0, length)
	var best := start
	var best_d := INF
	var dist := start
	while dist <= end:
		var sample := _curve.sample_baked(dist)
		var flat := Vector2(sample.x - point.x, sample.z - point.z)
		var score := flat.length_squared()
		if score < best_d:
			best_d = score
			best = dist
		dist += 0.5
	return best

func try_climb() -> bool:
	if is_dead or _climb >= 0.0:
		return false
	var forward := _route_forward()
	if forward.length_squared() < 0.01:
		forward = Vector3(0, 0, -1)
	var right := forward.cross(Vector3.UP).normalized()
	var dirs: Array[Vector3] = [
		forward,
		-right,
		right,
		(forward - right).normalized(),
		(forward + right).normalized(),
	]
	for dir in dirs:
		if _begin_climb(dir):
			return true
	return false

func _begin_climb(forward: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var hit: Dictionary = {}
	for height in [0.45, 0.95, 1.45]:
		var origin := global_position + Vector3(0.0, height, 0.0)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * 1.2)
		query.collision_mask = 1
		query.exclude = [self]
		hit = space.intersect_ray(query)
		if not hit.is_empty():
			break
	if hit.is_empty():
		return false
	var wall: Vector3 = hit.position
	var probe := wall + forward * 0.5 + Vector3(0.0, 3.2, 0.0)
	var down := PhysicsRayQueryParameters3D.create(probe, probe + Vector3(0.0, -3.3, 0.0))
	down.collision_mask = 1
	down.exclude = [self]
	var top := space.intersect_ray(down)
	if top.is_empty():
		return false
	var ledge_y: float = top.position.y
	var rise := ledge_y - global_position.y
	if rise < 0.4 or rise > 2.65:
		return false
	var head := PhysicsRayQueryParameters3D.create(top.position + Vector3(0, 0.35, 0), top.position + Vector3(0, 1.9, 0))
	head.collision_mask = 1
	head.exclude = [self]
	if not space.intersect_ray(head).is_empty():
		return false
	_c0 = global_position
	_c1 = wall + Vector3(0.0, rise * 0.92, 0.0)
	_c1.y = ledge_y - 0.02
	_c2 = top.position + forward * 0.55
	_c2.y = ledge_y + 0.02
	_climb_forward = forward
	_climb = 0.0
	_climb_dur = 1.45
	velocity = Vector3.ZERO
	rotation.y = facing_yaw(forward)
	return true

func _step_climb(delta: float) -> void:
	_climb += delta
	var t := clampf(_climb / _climb_dur, 0.0, 1.0)
	var pos: Vector3
	if t < 0.22:
		pos = _c0.lerp(_c0 + _climb_forward * 0.35, _smooth(t / 0.22))
	elif t < 0.62:
		pos = (_c0 + _climb_forward * 0.35).lerp(_c1, _smooth((t - 0.22) / 0.4))
	else:
		pos = _c1.lerp(_c2, _smooth((t - 0.62) / 0.38))
	global_position = pos
	rotation.y = facing_yaw(_climb_forward)
	_travel("jump" if t < 0.85 else "idle")
	if t >= 1.0:
		_climb = -1.0
		velocity = Vector3.ZERO
		_fall_speed = 0.0
		_was_on_floor = false

func _smooth(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

func _apply_arm_lift(amount: float) -> void:
	if _skeleton == null:
		return
	for idx in _arm_bones:
		var current := _skeleton.get_bone_global_pose(idx)
		var bone_name := String(_skeleton.get_bone_name(idx)).to_lower()
		var angle := -1.15 * amount
		if bone_name.find("fore") >= 0:
			angle = -0.75 * amount
		current.basis = current.basis * Basis(Quaternion(Vector3(1, 0, 0), angle))
		_skeleton.set_bone_global_pose_override(idx, current, clampf(amount, 0.0, 1.0), true)

func _clear_arms() -> void:
	_arms_active = false
	if _skeleton == null:
		return
	for idx in _arm_bones:
		_skeleton.set_bone_global_pose_override(idx, Transform3D.IDENTITY, 0.0, false)

func _update_blob() -> void:
	if _blob == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var origin := global_position + Vector3(0.0, 0.4, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(0, -6.0, 0))
	query.collision_mask = 1
	query.exclude = [self]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		_blob.visible = false
		return
	var height := maxf(global_position.y - hit.position.y, 0.0)
	_blob.visible = height < 5.0
	_blob.global_position = hit.position + Vector3(0.0, 0.03, 0.0)
	var spread := clampf(1.0 + height * 0.22, 0.7, 2.2)
	_blob.scale = Vector3(spread, spread, 1.0)
	var mat := _blob.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color.a = clampf(0.42 - height * 0.07, 0.08, 0.42)

func _update_locomotion() -> void:
	if _playback == null and _use_tree and anim_tree:
		var playback_value = anim_tree.get("parameters/playback")
		if playback_value is AnimationNodeStateMachinePlayback:
			_playback = playback_value
	var state := "idle"
	var on_floor := is_on_floor()
	var speed := Vector2(velocity.x, velocity.z).length()
	if not on_floor:
		state = "jump" if velocity.y > 0.15 else "fall"
	elif speed < 0.45:
		state = "idle"
	elif speed < 5.2:
		state = "walk"
	else:
		state = "run"
	_travel(state)

func _travel(state: String) -> void:
	if state == _locomotion:
		return
	if String(_anim.get(state, "")) == "":
		return
	_locomotion = state
	if _use_tree and _playback:
		_playback.travel(state)
		return
	if anim_player:
		anim_player.play(String(_anim[state]), 0.18)

func _sync_boost_visual() -> void:
	var on := speed_boost_timer > 0.0
	if on == _boost_on:
		return
	_boost_on = on
	if _aura:
		_aura.visible = on
	var ui := get_tree().get_first_node_in_group("game_ui")
	if ui and ui.has_method("set_boost"):
		ui.set_boost(on)

func apply_speed_boost(duration: float) -> void:
	speed_boost_timer = maxf(speed_boost_timer, duration)
	_sync_boost_visual()

func apply_magnet(duration: float) -> void:
	magnet_timer = maxf(magnet_timer, duration)

func add_shield() -> void:
	has_shield = true
	shield_changed.emit(true)

func take_damage() -> void:
	if invuln > 0.0 or is_dead:
		return
	invuln = 1.15
	if has_shield:
		has_shield = false
		shield_changed.emit(false)
		return
	energy_changed.emit(-20)
	call_deferred("_deferred_respawn")

func _deferred_respawn() -> void:
	if is_dead:
		return
	respawn()

func respawn() -> void:
	global_position = last_checkpoint
	velocity = Vector3.ZERO
	_path_speed = 0.0
	_lateral_speed = 0.0
	_gait = Gait.IDLE
	_climb = -1.0
	coyote_timer = 0.0
	_fall_speed = 0.0
	if _curve:
		_progress = _closest_offset(global_position, true)

func set_checkpoint(pos: Vector3) -> void:
	last_checkpoint = pos

func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	_gait = Gait.IDLE
	_travel("defeat")
	died.emit()

func finish() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	_gait = Gait.IDLE
	finished.emit()
