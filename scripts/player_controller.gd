extends CharacterBody3D

# Camera-relative CharacterBody3D. AnimationTree drives clips; physics never
# applies root motion. Hip XZ travel baked into the GLB is stripped at runtime.

@export var walk_speed: float = 4.0
@export var run_speed: float = 8.0
@export var boost_multiplier: float = 1.5
@export var acceleration: float = 14.0
@export var deceleration: float = 18.0
@export var air_control: float = 0.35
@export var jump_velocity: float = 5.45
@export var gravity: float = 9.81
@export var coyote_time: float = 0.1
@export var jump_buffer: float = 0.12
@export var rotation_speed: float = 12.0

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var speed_boost_timer: float = 0.0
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
	# input.x = strafe right, input.y = forward. Both axes are flattened.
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

func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_GROUNDED
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.08
	up_direction = Vector3.UP
	last_checkpoint = global_position
	_build_aura()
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
	mat.albedo_color = Color(0.25, 0.8, 1.0, 0.16)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.85, 1.0)
	mat.emission_energy_multiplier = 1.4
	_aura.material_override = mat
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.visible = false
	add_child(_aura)

func _setup_animations() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		push_warning("Robot model missing")
		return
	anim_player = _find_player(model)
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
	# Walk/run/fall carry the hips forward in the clip. Lock XZ to the first
	# key so the mesh stays inside the capsule. Y is kept (bob, crouch, defeat).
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

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if invuln > 0.0:
		invuln = maxf(invuln - delta, 0.0)
	if speed_boost_timer > 0.0:
		speed_boost_timer = maxf(speed_boost_timer - delta, 0.0)
	_sync_boost_visual()

	var on_floor := is_on_floor()
	coyote_timer = step_coyote(on_floor, coyote_timer, coyote_time, delta)
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer

	var wish := _wish_direction()
	var wish_len := wish.length()
	var wish_dir := wish / wish_len if wish_len > 0.001 else Vector3.ZERO
	var max_speed := walk_speed
	if Input.is_action_pressed("sprint"):
		max_speed = run_speed
	if speed_boost_timer > 0.0:
		max_speed *= boost_multiplier
	max_speed *= wish_len

	var rate := deceleration
	if wish_len > 0.05:
		rate = acceleration
	if not on_floor:
		rate *= air_control
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var target := wish_dir * max_speed
	horiz = horiz.move_toward(target, rate * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z

	if not on_floor:
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if jump_buffer_timer > 0.0 and (on_floor or coyote_timer > 0.0):
		velocity.y = jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		on_floor = false

	var face := horiz if horiz.length() > 0.75 else wish_dir
	if face.length() > 0.1:
		var target_yaw := atan2(face.x, face.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, rotation_speed * delta)

	move_and_slide()
	_update_locomotion()
	if global_position.y < -3.0:
		call_deferred("_deferred_respawn")

func _wish_direction() -> Vector3:
	var keys := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var stick := Vector2.ZERO
	var mobile := get_tree().get_first_node_in_group("mobile_controls")
	if mobile and mobile.has_method("get_stick"):
		stick = mobile.get_stick()
	var input := (keys + stick).limit_length(1.0)
	var cam := get_viewport().get_camera_3d()
	var forward := Vector3(0.0, 0.0, -1.0)
	var right := Vector3.RIGHT
	if cam:
		forward = -cam.global_transform.basis.z
		right = cam.global_transform.basis.x
	return camera_wish(forward, right, input)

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
	coyote_timer = 0.0

func set_checkpoint(pos: Vector3) -> void:
	last_checkpoint = pos

func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	_travel("defeat")
	died.emit()

func finish() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	finished.emit()
