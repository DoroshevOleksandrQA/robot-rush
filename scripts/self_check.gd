extends SceneTree

const Player = preload("res://scripts/player_controller.gd")

func _init() -> void:
	var ok := true
	var armed: float = Player.step_coyote(true, 0.0, 0.1, 0.016)
	if absf(armed - 0.1) > 0.0001:
		ok = false
		print("FAIL coyote arm ", armed)
	var decay: float = Player.step_coyote(false, armed, 0.1, 0.016)
	if decay >= 0.1 or decay <= 0.0:
		ok = false
		print("FAIL coyote decay ", decay)
	var air: float = Player.step_coyote(false, 0.04, 0.1, 0.016)
	if air > 0.04:
		ok = false
		print("FAIL coyote refilled in air ", air)
	var drained := air
	for _i in 20:
		drained = Player.step_coyote(false, drained, 0.1, 0.016)
	if drained != 0.0:
		ok = false
		print("FAIL coyote not exhausted ", drained)

	var forward := Vector3(0, 0, -1)
	var right := Vector3(1, 0, 0)
	var wish_w: Vector3 = Player.camera_wish(forward, right, Vector2(0, 1))
	if wish_w.distance_to(Vector3(0, 0, -1)) > 0.001:
		ok = false
		print("FAIL W ", wish_w)
	var wish_d: Vector3 = Player.camera_wish(forward, right, Vector2(1, 0))
	if wish_d.distance_to(Vector3(1, 0, 0)) > 0.001:
		ok = false
		print("FAIL D ", wish_d)
	var wish_s: Vector3 = Player.camera_wish(forward, right, Vector2(0, -1))
	if wish_s.distance_to(Vector3(0, 0, 1)) > 0.001:
		ok = false
		print("FAIL S ", wish_s)
	var wish_a: Vector3 = Player.camera_wish(forward, right, Vector2(-1, 0))
	if wish_a.distance_to(Vector3(-1, 0, 0)) > 0.001:
		ok = false
		print("FAIL A ", wish_a)
	var diag := Vector2(0.70710678, 0.70710678)
	var wish_wd: Vector3 = Player.camera_wish(forward, right, diag)
	if absf(wish_wd.length() - 1.0) > 0.02 or wish_wd.x < 0.6 or wish_wd.z > -0.6:
		ok = false
		print("FAIL diagonal ", wish_wd, " len ", wish_wd.length())
	var pitched := Vector3(0, -0.6, -0.8)
	var flat: Vector3 = Player.camera_wish(pitched, Vector3(1, 0.4, 0), Vector2(0, 1))
	if absf(flat.y) > 0.001 or flat.z >= 0.0 or absf(flat.length() - 1.0) > 0.02:
		ok = false
		print("FAIL pitched flatten ", flat)
	# Yawed camera: facing +X, forward input must move +X and strafe-right must move +Z.
	var facing_east := Vector3(1, 0, 0)
	var east: Vector3 = Player.camera_wish(facing_east, Vector3.ZERO, Vector2(0, 1))
	var east_right: Vector3 = Player.camera_wish(facing_east, Vector3.ZERO, Vector2(1, 0))
	if east.distance_to(Vector3(1, 0, 0)) > 0.001 or east_right.distance_to(Vector3(0, 0, 1)) > 0.001:
		ok = false
		print("FAIL yawed camera ", east, east_right)

	var yaw_track: float = Player.facing_yaw(Vector3(0, 0, -1))
	if absf(yaw_track) > 0.001:
		ok = false
		print("FAIL facing down track ", yaw_track)
	var yaw_east: float = Player.facing_yaw(Vector3(1, 0, 0))
	if absf(wrapf(yaw_east + PI * 0.5, -PI, PI)) > 0.001:
		ok = false
		print("FAIL facing east ", yaw_east)
	var sped: float = Player.approach(0.0, 8.0, 6.0, 0.5)
	if absf(sped - 3.0) > 0.001:
		ok = false
		print("FAIL accel ", sped)
	var stopped: float = Player.approach(8.0, 0.0, 8.0, 0.25)
	if absf(stopped - 6.0) > 0.001:
		ok = false
		print("FAIL brake ", stopped)
	print("SELF_CHECK ", "OK" if ok else "FAILED")
	quit(0 if ok else 1)
