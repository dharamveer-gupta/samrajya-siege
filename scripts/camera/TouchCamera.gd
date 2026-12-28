class_name TouchCamera
extends Camera2D

## Smooth Android touch pan + 2-finger pinch zoom + PC mouse wheel / middle-right drag.
## BaseWorld and RaidWorld call pan_by_screen_delta() when the player drags empty ground.

@export var min_zoom: float = 0.52
@export var max_zoom: float = 1.95
@export var pan_margin: float = 280.0

var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _center: Vector2 = Vector2.ZERO
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0


func _ready() -> void:
	_center = IsoMath.map_center_world()
	position = _center
	zoom = Vector2(0.95, 0.95)
	enabled = true


func reset_to_center(zoom_level: float = 0.95) -> void:
	_center = IsoMath.map_center_world()
	position = _center
	zoom = Vector2(zoom_level, zoom_level)
	offset = Vector2.ZERO


func add_shake(strength: float = 8.0, duration: float = 0.25) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_timer = maxf(_shake_timer, duration)


func _process(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		offset = Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
		if _shake_timer <= 0.0:
			_shake_strength = 0.0
			offset = Vector2.ZERO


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
			var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _prev_pinch_dist > 10.0 and dist > 10.0:
				var factor: float = dist / _prev_pinch_dist
				set_zoom_clamped(zoom.x * factor)
			_prev_pinch_dist = dist
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				set_zoom_clamped(zoom.x * 1.1)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				set_zoom_clamped(zoom.x * 0.9)


func is_pinching() -> bool:
	return _touches.size() >= 2


func pan_by_screen_delta(screen_delta: Vector2) -> void:
	position -= screen_delta / maxf(0.1, zoom.x)
	_clamp_position()


func set_zoom_clamped(new_zoom: float) -> void:
	var z: float = clampf(new_zoom, min_zoom, max_zoom)
	zoom = Vector2(z, z)
	_clamp_position()


func _clamp_position() -> void:
	var max_dx: float = IsoMath.GRID_SIZE * IsoMath.TILE_W * 0.5 + pan_margin
	var min_y: float = -pan_margin
	var max_y: float = IsoMath.GRID_SIZE * IsoMath.TILE_H + pan_margin
	position.x = clampf(position.x, -max_dx, max_dx)
	position.y = clampf(position.y, min_y, max_y)
