extends Node3D

## Slow looping motion for distant port machinery. Disabled when the node is hidden.

@export var yaw_degrees: float = 8.0
@export var bob: float = 0.0
@export var period: float = 16.0

var _yaw: float = 0.0
var _origin_y: float = 0.0

func _ready() -> void:
	_yaw = rotation.y
	_origin_y = position.y

func _process(_delta: float) -> void:
	if not visible:
		return
	var wave := sin(float(Time.get_ticks_msec()) * 0.001 * TAU / maxf(period, 0.5))
	rotation.y = _yaw + deg_to_rad(yaw_degrees) * wave
	if bob > 0.0:
		position.y = _origin_y + bob * wave
