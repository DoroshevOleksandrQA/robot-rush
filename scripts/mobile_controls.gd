extends Control

# Portrait touch controls. Each finger keeps its own button or look role.
# There is no virtual joystick: БЕГ latches, СТОП releases, strafe is held.

const RoundButton = preload("res://scripts/round_button.gd")

var _buttons: Dictionary = {}
var _finger: Dictionary = {}
var _last: Dictionary = {}
var _look_fingers: Array[int] = []
var _pinch: float = -1.0
var _run_on: bool = false
var _strafe: float = 0.0
var _using_touch: bool = false
var _last_tap_ms: int = -1
var _ready_done: bool = false
var _font: Font

func _ready() -> void:
	add_to_group("mobile_controls")
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://assets/fonts/DejaVuSans.ttf")
	for child in get_children():
		child.queue_free()
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_ready_done = true

func _build() -> void:
	_make("left", "left", "ВЛЕВО")
	_make("right", "right", "ВПРАВО")
	_make("run", "run", "БЕГ")
	_make("stop", "stop", "СТОП")
	_make("jump", "jump", "ПРЫЖОК")
	_make("climb", "climb", "ЗАЛЕЗТЬ")
	_make("camera", "camera", "КАМЕРА")
	_make("plus", "plus", "+")
	_make("minus", "minus", "−")

func _make(id: String, glyph: String, caption: String) -> void:
	var button: Control = RoundButton.new()
	button.name = id
	button.setup(glyph, caption, _font)
	add_child(button)
	_buttons[id] = button

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _ready_done:
		_layout()

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 8.0 or vp.y < 8.0:
		return
	var safe := _safe_padding(vp)
	var diameter := clampf(minf(vp.x, vp.y) * 0.16, 84.0, 124.0)
	var gap := 10.0
	var bottom := vp.y - safe.y - diameter
	var left := safe.x
	var right := vp.x - safe.z - diameter
	var mid := vp.x * 0.5 - diameter - gap * 0.5
	_place("left", Vector2(left, bottom))
	_place("right", Vector2(left + diameter + gap, bottom))
	_place("run", Vector2(mid, bottom))
	_place("stop", Vector2(mid + diameter + gap, bottom))
	_place("jump", Vector2(right - diameter - gap, bottom))
	_place("climb", Vector2(right, bottom))
	var small := diameter * 0.72
	var top := safe.w + 168.0
	_place_size("camera", Vector2(right, top), small)
	_place_size("plus", Vector2(right, top + small + gap), small)
	_place_size("minus", Vector2(right - small - gap, top + small + gap), small)
	for id in _buttons.keys():
		(_buttons[id] as Control).size = (_buttons[id] as Control).size

func _place(id: String, pos: Vector2) -> void:
	var vp := get_viewport().get_visible_rect().size
	var diameter := clampf(minf(vp.x, vp.y) * 0.16, 84.0, 124.0)
	_place_size(id, pos, diameter)

func _place_size(id: String, pos: Vector2, diameter: float) -> void:
	if not _buttons.has(id):
		return
	var button := _buttons[id] as Control
	if button == null:
		return
	button.position = pos
	button.size = Vector2(diameter, diameter)

func _safe_padding(vp: Vector2) -> Vector4:
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 2.0 or win.y < 2.0:
		win = vp
	var safe := DisplayServer.get_display_safe_area()
	var left := safe.position.x / win.x * vp.x
	var top := safe.position.y / win.y * vp.y
	var right := (win.x - safe.end.x) / win.x * vp.x
	var bottom := (win.y - safe.end.y) / win.y * vp.y
	return Vector4(maxf(left, 12.0), maxf(bottom, 16.0), maxf(right, 12.0), maxf(top, 12.0))

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("set_touch_strafe"):
		player.set_touch_strafe(_strafe)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_using_touch = true
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index, event.position)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif not _using_touch and event is InputEventMouseButton:
		if event.pressed:
			_press(-1, event.position)
		else:
			_release(-1, event.position)
	elif not _using_touch and event is InputEventMouseMotion and _finger.has(-1):
		_drag(-1, event.position)

func _press(idx: int, pos: Vector2) -> void:
	var id := _hit(pos)
	_last[idx] = pos
	if id == "":
		_finger[idx] = "look"
		if not _look_fingers.has(idx):
			_look_fingers.append(idx)
		_note_tap()
		return
	_finger[idx] = id
	(_buttons[id] as Control).set_held(true)
	_down(id)

func _release(idx: int, _pos: Vector2) -> void:
	var id := String(_finger.get(idx, ""))
	_finger.erase(idx)
	_last.erase(idx)
	_look_fingers.erase(idx)
	_pinch = -1.0
	if id != "" and id != "look" and _buttons.has(id):
		if not _still_held(id):
			(_buttons[id] as Control).set_held(false)
			_up(id)

func _drag(idx: int, pos: Vector2) -> void:
	var id := String(_finger.get(idx, ""))
	var prev: Vector2 = _last.get(idx, pos)
	_last[idx] = pos
	if id != "look":
		return
	if _look_fingers.size() >= 2:
		_pinch_zoom()
		return
	var rel := pos - prev
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam and cam.has_method("set_look"):
		var height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
		var sens := 2.4 / height
		cam.set_look(-rel.x * sens, -rel.y * sens)

func _pinch_zoom() -> void:
	if _look_fingers.size() < 2:
		return
	var a: Vector2 = _last.get(_look_fingers[0], Vector2.ZERO)
	var b: Vector2 = _last.get(_look_fingers[1], Vector2.ZERO)
	var dist := a.distance_to(b)
	if _pinch < 0.0:
		_pinch = dist
		return
	var delta := dist - _pinch
	_pinch = dist
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam and cam.has_method("add_zoom") and absf(delta) > 1.5:
		cam.add_zoom(-delta * 0.01)

func _down(id: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	match id:
		"left":
			_refresh_strafe()
		"right":
			_refresh_strafe()
		"run":
			_run_on = true
			if player and player.has_method("set_run_enabled"):
				player.set_run_enabled(true)
		"stop":
			_run_on = false
			if player and player.has_method("set_run_enabled"):
				player.set_run_enabled(false)
		"jump":
			if player and player.has_method("request_jump"):
				player.request_jump()
		"climb":
			if player and player.has_method("request_climb"):
				player.request_climb()
		"camera":
			var cam := get_tree().get_first_node_in_group("camera_rig")
			if cam and cam.has_method("cycle_mode"):
				cam.cycle_mode()
		"plus":
			var cam_in := get_tree().get_first_node_in_group("camera_rig")
			if cam_in and cam_in.has_method("add_zoom"):
				cam_in.add_zoom(-0.45)
		"minus":
			var cam_out := get_tree().get_first_node_in_group("camera_rig")
			if cam_out and cam_out.has_method("add_zoom"):
				cam_out.add_zoom(0.45)

func _up(id: String) -> void:
	if id == "left" or id == "right":
		_refresh_strafe()

func _refresh_strafe() -> void:
	var left := _still_held("left")
	var right := _still_held("right")
	if left and not right:
		_strafe = -1.0
	elif right and not left:
		_strafe = 1.0
	else:
		_strafe = 0.0

func _still_held(id: String) -> bool:
	for role in _finger.values():
		if String(role) == id:
			return true
	return false

func _hit(pos: Vector2) -> String:
	var found := ""
	var best := INF
	for id in _buttons.keys():
		var button := _buttons[id] as Control
		var center := button.position + button.size * 0.5
		var radius := minf(button.size.x, button.size.y) * 0.5
		var dist := center.distance_to(pos)
		if dist <= radius and dist < best:
			best = dist
			found = id
	return found

func _note_tap() -> void:
	var now := Time.get_ticks_msec()
	if _last_tap_ms > 0 and now - _last_tap_ms < 320:
		var cam := get_tree().get_first_node_in_group("camera_rig")
		if cam and cam.has_method("reset_standard"):
			cam.reset_standard()
		_last_tap_ms = -1
		return
	_last_tap_ms = now

func get_stick() -> Vector2:
	# Joystick removed in 0.1.2. Kept so older callers do not crash.
	return Vector2.ZERO
