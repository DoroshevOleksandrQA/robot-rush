extends StaticBody3D

@export var is_hazard: bool = true
@export var is_moving: bool = false
@export var move_axis: Vector3 = Vector3(1, 0, 0)
@export var move_distance: float = 5.0
@export var move_speed: float = 2.5

var _origin: Vector3 = Vector3.ZERO
var _dir: float = 1.0
var _cooldown: float = 0.0

func _ready() -> void:
	_origin = global_position
	var area := get_node_or_null("Hazard") as Area3D
	if area and is_hazard:
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitoring = true
		area.monitorable = false
		if not area.body_entered.is_connected(_on_body_entered):
			area.body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)
	if not is_moving:
		return
	var axis := move_axis
	if axis.length_squared() < 0.0001:
		return
	axis = axis.normalized()
	var traveled := (global_position - _origin).dot(axis)
	if traveled * _dir > move_distance:
		_dir *= -1.0
	global_position += axis * _dir * move_speed * delta

func _on_body_entered(body: Node) -> void:
	if _cooldown > 0.0:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage()
		_cooldown = 0.6
