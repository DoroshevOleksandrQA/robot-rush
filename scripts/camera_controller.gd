extends Node3D

@export var follow_distance: float = 4.5
@export var follow_height: float = 1.55
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 28.0
@export var mouse_sensitivity: float = 0.0032
@export var zoom_speed: float = 3.0

var yaw: float = 0.0
var pitch: float = deg_to_rad(-14.0)
var current_distance: float = 4.5

@onready var player: CharacterBody3D = get_node_or_null("../Robot") as CharacterBody3D
@onready var spring_arm: SpringArm3D = $SpringArm3D

func _ready() -> void:
	add_to_group("camera_rig")
	current_distance = follow_distance
	if spring_arm:
		spring_arm.spring_length = follow_distance
		spring_arm.collision_mask = 1
		spring_arm.margin = 0.25
	rotation.y = yaw
	if spring_arm:
		spring_arm.rotation.x = pitch

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		set_look(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var target_pos := player.global_position + Vector3(0.0, follow_height, 0.0)
	global_position = global_position.lerp(target_pos, 1.0 - exp(-10.0 * delta))
	rotation.y = yaw
	if spring_arm:
		spring_arm.rotation.x = pitch
		var extra := clampf(player.velocity.length() * 0.12, 0.0, 1.6)
		var target_distance := follow_distance + extra
		current_distance = lerpf(current_distance, target_distance, 1.0 - exp(-zoom_speed * delta))
		spring_arm.spring_length = current_distance

func set_look(yaw_delta: float, pitch_delta: float) -> void:
	yaw += yaw_delta
	pitch = clampf(pitch + pitch_delta, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

func release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
