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
var _over: bool = false

func _ready() -> void:
	add_to_group("game_ui")
	process_mode = Node.PROCESS_MODE_ALWAYS
	results_panel.visible = false
	results_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	restart_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	restart_button.pressed.connect(_on_restart)
	pause_button.pressed.connect(_on_pause)
	if shield_label:
		shield_label.visible = false
	if boost_label:
		boost_label.visible = false
	update_ui()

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
		show_results("Energy depleted")

func set_distance(dist: float) -> void:
	distance = dist
	update_ui()

func set_shield(active: bool) -> void:
	if shield_label:
		shield_label.visible = active

func set_boost(active: bool) -> void:
	if boost_label:
		boost_label.visible = active

func update_ui() -> void:
	score_label.text = "Score: %d" % score
	orbs_label.text = "Orbs: %d" % orbs
	distance_label.text = "Distance: %.0f / %.0f m" % [distance, total_distance]
	energy_bar.value = energy

func show_results(msg: String = "Section complete") -> void:
	if _over and results_panel.visible:
		return
	_over = true
	results_panel.visible = true
	results_label.text = "%s\nScore: %d\nOrbs: %d\nDistance: %.0f m" % [msg, score, orbs, distance]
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
		pause_button.text = "Resume"
	else:
		pause_button.text = "Pause"
