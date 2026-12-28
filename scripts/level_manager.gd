extends Node3D

@onready var player: CharacterBody3D = get_node_or_null("Robot") as CharacterBody3D
@onready var ui: CanvasLayer = get_node_or_null("../GameUI") as CanvasLayer
@onready var finish_area: Area3D = get_node_or_null("FinishArea") as Area3D

var _race_over: bool = false

func _ready() -> void:
	if player and ui:
		if not player.shield_changed.is_connected(ui.set_shield):
			player.shield_changed.connect(ui.set_shield)
		if not player.energy_changed.is_connected(ui.add_energy):
			player.energy_changed.connect(ui.add_energy)
	if finish_area:
		finish_area.monitoring = true
		finish_area.monitorable = false
		finish_area.collision_layer = 0
		finish_area.collision_mask = 2
		if not finish_area.body_entered.is_connected(_on_finish):
			finish_area.body_entered.connect(_on_finish)
	else:
		push_error("FinishArea is missing")

func _process(_delta: float) -> void:
	if player == null or ui == null or _race_over:
		return
	var dist := clampf(-player.global_position.z, 0.0, 300.0)
	if player.has_method("get_run_distance"):
		dist = clampf(player.get_run_distance(), 0.0, 300.0)
	ui.set_distance(dist)
	if ui.has_method("set_speed") and player.has_method("get_planar_speed"):
		ui.set_speed(player.get_planar_speed() * 3.6)
	if player.global_position.z < -302.0:
		_on_finish(player)

func _on_finish(body: Node) -> void:
	if _race_over:
		return
	if body == null or not body.is_in_group("player"):
		return
	_race_over = true
	if body.has_method("finish"):
		body.finish()
	if ui and ui.has_method("show_results"):
		ui.call_deferred("show_results", "PORT ESCAPE: 300 m")
