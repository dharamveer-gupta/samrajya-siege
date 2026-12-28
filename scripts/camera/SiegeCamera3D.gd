class_name SiegeCamera3D
extends Camera3D

## Silky Castle Siege RTS camera with damped pan inertia, smooth spring zoom,
## eased fly_to() transitions, pinch zoom, ground raycasting & impact screen shake!

@export var min_distance: float = 16.0
@export var max_distance: float = 54.0
@export var pitch_deg: float = 42.0

var target: Vector3 = Vector3.ZERO
var distance: float = 34.0
var yaw_deg: float = 38.0

var _target_goal: Vector3 = Vector3.ZERO
var _dist_goal: float = 34.0
var _yaw_goal: float = 38.0
var _pan_velocity: Vector3 = Vector3.ZERO

var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0


func _ready() -> void:
	fov = 38.0
	near = 0.5
	far = 260.0
	current = true
	_update_transform()


func fly_to(p_target: Vector3, dist: float, p_yaw_deg: float) -> void:
	_target_goal = p_target
	_dist_goal = clampf(dist, min_distance, max_distance)
	_yaw_goal = p_yaw_deg
	_pan_velocity = Vector3.ZERO


func reset_view(dist: float = 34.0, p_yaw_deg: float = 38.0) -> void:
	fly_to(Vector3.ZERO, dist, p_yaw_deg)


func rotate_step(delta_deg: float) -> void:
	_yaw_goal += delta_deg


func add_shake(strength: float = 0.55, duration: float = 0.28) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_timer = maxf(_shake_timer, duration)


func is_pinching() -> bool:
	return _touches.size() >= 2


func pan_by_screen_delta(screen_delta: Vector2) -> void:
	var scale_f: float = distance * 0.00148
	var right_v: Vector3 = global_transform.basis.x
	right_v.y = 0.0
	right_v = right_v.normalized()
	var fwd_v: Vector3 = -global_transform.basis.z
	fwd_v.y = 0.0
	fwd_v = fwd_v.normalized()
	var delta_w: Vector3 = -right_v * screen_delta.x * scale_f + fwd_v * screen_delta.y * scale_f
	_target_goal += delta_w
	_target_goal.x = clampf(_target_goal.x, -18.5, 18.5)
	_target_goal.z = clampf(_target_goal.z, -18.5, 18.5)
	_pan_velocity = delta_w * 12.0


func raycast_ground(screen_pos: Vector2) -> Vector3:
	var ro: Vector3 = project_ray_origin(screen_pos)
	var rd: Vector3 = project_ray_normal(screen_pos)
	if absf(rd.y) < 0.001:
		return Vector3.ZERO
	var t: float = -ro.y / rd.y
	if t < 0.0:
		return Vector3.ZERO
	return ro + rd * t


func _process(delta: float) -> void:
	# Smooth momentum glide after releasing drag (classic Castle Siege polish!)
	if _pan_velocity.length_squared() > 0.001:
		_target_goal += _pan_velocity * delta
		_target_goal.x = clampf(_target_goal.x, -18.5, 18.5)
		_target_goal.z = clampf(_target_goal.z, -18.5, 18.5)
		_pan_velocity = _pan_velocity.lerp(Vector3.ZERO, minf(1.0, delta * 7.5))

	var ease_t: float = minf(1.0, delta * 7.2)
	target = target.lerp(_target_goal, ease_t)
	distance = lerpf(distance, _dist_goal, ease_t)
	yaw_deg = lerpf(yaw_deg, _yaw_goal, ease_t)

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _shake_timer <= 0.0:
			_shake_strength = 0.0
	_update_transform()


func _update_transform() -> void:
	var yaw_r: float = deg_to_rad(yaw_deg)
	var pitch_r: float = deg_to_rad(pitch_deg)
	var offset: Vector3 = Vector3(
		sin(yaw_r) * cos(pitch_r),
		sin(pitch_r),
		cos(yaw_r) * cos(pitch_r)
	) * distance
	var shake_v: Vector3 = Vector3.ZERO
	if _shake_timer > 0.0:
		shake_v = Vector3(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength * 0.45, _shake_strength * 0.45),
			randf_range(-_shake_strength, _shake_strength)
		)
	global_position = target + offset + shake_v
	look_at(target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_prev_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		_touches[d.index] = d.position
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			var dist_px: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _prev_pinch_dist > 10.0 and dist_px > 10.0:
				_dist_goal = clampf(_dist_goal * (_prev_pinch_dist / dist_px), min_distance, max_distance)
			_prev_pinch_dist = dist_px
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_dist_goal = clampf(_dist_goal * 0.88, min_distance, max_distance)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_dist_goal = clampf(_dist_goal * 1.12, min_distance, max_distance)
