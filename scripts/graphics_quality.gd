extends Node

## Three graphics presets. Default is LOW so weak Android devices start safely.
## UI resolution is not scaled; only the 3D viewport is.

enum Quality { LOW, MEDIUM, HIGH }

var quality: int = Quality.LOW
var cfg := ConfigFile.new()
const PATH := "user://settings.cfg"

func _ready() -> void:
	_load()
	get_tree().node_added.connect(_on_node_added)
	call_deferred("apply")

func _load() -> void:
	if cfg.load(PATH) == OK:
		quality = clampi(int(cfg.get_value("graphics", "quality", Quality.LOW)), 0, 2)

func save_value(section: String, key: String, value: Variant) -> void:
	cfg.set_value(section, key, value)
	cfg.save(PATH)

func read_value(section: String, key: String, fallback: Variant) -> Variant:
	return cfg.get_value(section, key, fallback)

func cycle() -> void:
	quality = (quality + 1) % 3
	save_value("graphics", "quality", quality)
	apply()

func label() -> String:
	match quality:
		Quality.LOW:
			return "НИЗКАЯ"
		Quality.MEDIUM:
			return "СРЕДНЯЯ"
		_:
			return "ВЫСОКАЯ"
	return "НИЗКАЯ"

func apply() -> void:
	var vp := get_tree().root.get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var scale := 0.75
	var far := 90.0
	var shadows := false
	match quality:
		Quality.MEDIUM:
			scale = 1.0
			far = 120.0
			shadows = true
		Quality.HIGH:
			scale = 1.0
			far = 160.0
			shadows = true
	vp.scaling_3d_scale = scale
	var sun := get_tree().get_first_node_in_group("sun") as DirectionalLight3D
	if sun:
		sun.shadow_enabled = shadows
	var cam := vp.get_camera_3d()
	if cam:
		cam.far = far
	var env_node := get_tree().get_first_node_in_group("world_env") as WorldEnvironment
	if env_node and env_node.environment:
		env_node.environment.fog_enabled = true
		env_node.environment.fog_depth_begin = 24.0
		env_node.environment.fog_depth_end = far

func _on_node_added(node: Node) -> void:
	if node.is_in_group("sun") or node.is_in_group("world_env") or node is Camera3D:
		call_deferred("apply")
