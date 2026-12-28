extends Control

# Multi-touch: each finger has its own role. Joystick, jump, boost and camera
# swipe can be held at the same time. Positions come from the viewport size,
# not a hardcoded 1280x720 layout.

@onready var joy_base: ColorRect = $Joystick/Base
@onready var joy_knob: ColorRect = $Joystick/Knob
@onready var jump_button: Button = $Buttons/Jump
@onready var sprint_button: Button = $Buttons/Sprint

var stick: Vector2 = Vector2.ZERO
var _radius: float = 90.0
var _home: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _last: Dictionary = {}
var _stick_origin: Vector2 = Vector2.ZERO
var _release_jump: bool = false

func _ready() -> void:
	add_to_group("mobile_controls")
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if joy_base:
		joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if joy_knob:
		joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if jump_button:
		jump_button.pressed.connect(_on_jump_pressed)
	if sprint_button:
		sprint_button.button_down.connect(_on_sprint_down)
		sprint_button.button_up.connect(_on_sprint_up)
	get_viewport().size_changed.connect(_layout_home)
	_layout_home()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_home()

func _process(_delta: float) -> void:
	if _release_jump:
		Input.action_release("jump")
		_release_jump = false

func get_stick() -> Vector2:
	if stick.length() < 0.16:
		return Vector2.ZERO
	return stick.limit_length(1.0)

func _layout_home() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0 or vp.y < 2.0:
		return
	var shorter := minf(vp.x, vp.y)
	_radius = shorter * 0.11
	var base_size := _radius * 2.35
	if joy_base:
		joy_base.size = Vector2(base_size, base_size)
		_home = Vector2(vp.x * 0.05, vp.y - base_size - vp.y * 0.06)
		if not _touches.values().has("stick"):
			joy_base.position = _home
	if joy_knob:
		var knob := _radius * 0.72
		joy_knob.size = Vector2(knob, knob)
		_place_knob(Vector2.ZERO)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)

func _press(idx: int, pos: Vector2) -> void:
	if _over_control(pos):
		return
	var vp := get_viewport().get_visible_rect().size
	_last[idx] = pos
	if pos.x < vp.x * 0.46:
		_touches[idx] = "stick"
		_stick_origin = pos
		stick = Vector2.ZERO
		_show_stick_at(pos)
	else:
		_touches[idx] = "camera"

func _release(idx: int) -> void:
	var role := String(_touches.get(idx, ""))
	_touches.erase(idx)
	_last.erase(idx)
	if role == "stick":
		stick = Vector2.ZERO
		if joy_base:
			joy_base.position = _home
		_place_knob(Vector2.ZERO)

func _drag(idx: int, pos: Vector2) -> void:
	var role := String(_touches.get(idx, ""))
	var prev: Vector2 = _last.get(idx, pos)
	_last[idx] = pos
	if role == "stick":
		var delta := pos - _stick_origin
		if delta.length() > _radius:
			delta = delta.normalized() * _radius
		stick = Vector2(delta.x / _radius, -delta.y / _radius)
		_place_knob(delta)
	elif role == "camera":
		var rel := pos - prev
		var cam := get_tree().get_first_node_in_group("camera_rig")
		if cam and cam.has_method("set_look"):
			var height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
			var sens := 2.35 / height
			cam.set_look(-rel.x * sens, -rel.y * sens)

func _over_control(pos: Vector2) -> bool:
	for node in [jump_button, sprint_button]:
		if node and node.get_global_rect().has_point(pos):
			return true
	var pause := get_node_or_null("../GameUI/HUD/Pause") as Control
	if pause and pause.get_global_rect().has_point(pos):
		return true
	return false

func _show_stick_at(pos: Vector2) -> void:
	if joy_base == null:
		return
	joy_base.position = pos - joy_base.size * 0.5
	_place_knob(Vector2.ZERO)

func _place_knob(local_delta: Vector2) -> void:
	if joy_knob == null or joy_base == null:
		return
	joy_knob.position = joy_base.size * 0.5 + local_delta - joy_knob.size * 0.5

func _on_jump_pressed() -> void:
	Input.action_press("jump")
	_release_jump = true

func _on_sprint_down() -> void:
	Input.action_press("sprint")

func _on_sprint_up() -> void:
	Input.action_release("sprint")
