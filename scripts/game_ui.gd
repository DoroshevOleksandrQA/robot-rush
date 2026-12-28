extends CanvasLayer

@onready var score_label: Label = $HUD/Score
@onready var orbs_label: Label = $HUD/Orbs
@onready var distance_label: Label = $HUD/Distance
@onready var energy_bar: ProgressBar = $HUD/Energy
@onready var shield_label: Label = $HUD/Shield
@onready var boost_label: Label = $HUD/Boost
@onready var pause_button: Button = $HUD/Pause
@onready var results_panel: Panel = $Results
@onready var results_label: Label = $Results/Label
@onready var restart_button: Button = $Results/Restart

var score: int = 0
var orbs: int = 0
var energy: int = 100
var distance: float = 0.0
var total_distance: float = 300.0
var speed_kmh: float = 0.0
var show_fps: bool = false
var _over: bool = false
var _font: Font
var _speed_label: Label
var _fps_label: Label
var _quality_button: Button
var _fps_button: Button
var _cam_label: Label

func _ready() -> void:
	add_to_group("game_ui")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://assets/fonts/DejaVuSans.ttf")
	results_panel.visible = false
	results_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	restart_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	restart_button.pressed.connect(_on_restart)
	pause_button.pressed.connect(_on_pause)
	_style_label(score_label, 22)
	_style_label(orbs_label, 18)
	_style_label(distance_label, 18)
	_style_label(shield_label, 18)
	_style_label(boost_label, 18)
	_style_label(results_label, 22)
	pause_button.add_theme_font_override("font", _font)
	restart_button.add_theme_font_override("font", _font)
	pause_button.text = "ПАУЗА"
	restart_button.text = "ЗАНОВО"
	if shield_label:
		shield_label.visible = false
		shield_label.text = "ЩИТ"
	if boost_label:
		boost_label.visible = false
		boost_label.text = "ТУРБО"
	_speed_label = _make_label("Speed")
	_fps_label = _make_label("Fps")
	_cam_label = _make_label("Cam")
	_fps_label.visible = false
	_quality_button = _make_button("Графика")
	_fps_button = _make_button("FPS")
	_quality_button.pressed.connect(_on_quality)
	_fps_button.pressed.connect(_on_fps)
	get_viewport().size_changed.connect(_layout)
	_layout()
	update_ui()

func _make_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(label)
	_style_label(label, 18)
	return label

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 16)
	$HUD.add_child(button)
	return button

func _style_label(label: Label, size: int) -> void:
	if label == null:
		return
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1))
	label.add_theme_constant_override("outline_size", 6)

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 8.0:
		return
	var safe := _safe_padding(vp)
	var x := safe.x
	var y := safe.w
	score_label.position = Vector2(x, y)
	score_label.size = Vector2(vp.x * 0.62, 32)
	orbs_label.position = Vector2(x, y + 30)
	orbs_label.size = Vector2(vp.x * 0.62, 26)
	distance_label.position = Vector2(x, y + 56)
	distance_label.size = Vector2(vp.x * 0.7, 26)
	_speed_label.position = Vector2(x, y + 82)
	_speed_label.size = Vector2(vp.x * 0.45, 26)
	energy_bar.position = Vector2(x, y + 112)
	energy_bar.size = Vector2(minf(220.0, vp.x * 0.42), 18)
	shield_label.position = Vector2(x, y + 134)
	boost_label.position = Vector2(x + 120, y + 134)
	_fps_label.position = Vector2(x, y + 160)
	_cam_label.position = Vector2(x + 140, y + 160)
	pause_button.position = Vector2(vp.x - safe.z - 132.0, safe.w)
	pause_button.size = Vector2(120, 52)
	_quality_button.position = Vector2(vp.x - safe.z - 132.0, safe.w + 58)
	_quality_button.size = Vector2(120, 44)
	_fps_button.position = Vector2(vp.x - safe.z - 132.0, safe.w + 108)
	_fps_button.size = Vector2(120, 40)
	results_panel.position = vp * 0.5 - results_panel.size * 0.5

func _safe_padding(vp: Vector2) -> Vector4:
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 2.0 or win.y < 2.0:
		win = vp
	var safe := DisplayServer.get_display_safe_area()
	var left := safe.position.x / win.x * vp.x
	var top := safe.position.y / win.y * vp.y
	var right := (win.x - safe.end.x) / win.x * vp.x
	return Vector4(maxf(left, 16.0), 0, maxf(right, 12.0), maxf(top, 12.0))

func _process(_delta: float) -> void:
	if show_fps and _fps_label:
		_fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam and cam.has_method("mode_label") and _cam_label:
		_cam_label.text = String(cam.mode_label())
	var gfx := get_node_or_null("/root/Graphics")
	if gfx and gfx.has_method("label") and _quality_button:
		_quality_button.text = String(gfx.label())

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_pause()
		get_viewport().set_input_as_handled()

func register_orb(points: int) -> void:
	orbs += 1
	score += points
	update_ui()

func add_energy(amount: int) -> void:
	energy = clampi(energy + amount, 0, 100)
	update_ui()
	if energy <= 0 and not _over:
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("die"):
			player.die()
		show_results("Энергия закончилась")

func set_distance(dist: float) -> void:
	distance = dist
	update_ui()

func set_speed(kmh: float) -> void:
	speed_kmh = kmh
	if _speed_label:
		_speed_label.text = "Скорость: %.0f км/ч" % kmh

func set_shield(active: bool) -> void:
	if shield_label:
		shield_label.visible = active

func set_boost(active: bool) -> void:
	if boost_label:
		boost_label.visible = active

func update_ui() -> void:
	score_label.text = "Очки: %d" % score
	orbs_label.text = "Кристаллы: %d" % orbs
	distance_label.text = "Дистанция: %.0f / %.0f м" % [distance, total_distance]
	energy_bar.value = energy
	if _speed_label:
		_speed_label.text = "Скорость: %.0f км/ч" % speed_kmh

func show_results(msg: String = "Участок пройден") -> void:
	if _over and results_panel.visible:
		return
	_over = true
	results_panel.visible = true
	results_label.text = "%s\nОчки: %d\nКристаллы: %d\nДистанция: %.0f м" % [msg, score, orbs, distance]
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func _on_pause() -> void:
	if _over:
		return
	var paused := not get_tree().paused
	get_tree().paused = paused
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_button.text = "ДАЛЬШЕ"
	else:
		pause_button.text = "ПАУЗА"

func _on_quality() -> void:
	var gfx := get_node_or_null("/root/Graphics")
	if gfx and gfx.has_method("cycle"):
		gfx.cycle()

func _on_fps() -> void:
	show_fps = not show_fps
	if _fps_label:
		_fps_label.visible = show_fps
		if not show_fps:
			_fps_label.text = ""
