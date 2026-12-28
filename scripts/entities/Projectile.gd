class_name Projectile
extends Node2D

## Arcing arrow, cannonball, or Agni fire-pot projectile with optional splash damage.

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var target_node: Node2D = null
var progress: float = 0.0
var duration: float = 0.45
var arc_height: float = 42.0
var damage: float = 20.0
var splash_radius_tiles: float = 0.0
var projectile_kind: String = "arrow"  # arrow, cannonball, fire
var from_player_unit: bool = false
var wall_multiplier: float = 1.0
var targets_provider: Callable

var _impacted: bool = false
var _burst_timer: float = 0.0


func setup(
	p_start: Vector2,
	p_target: Node2D,
	p_damage: float,
	p_kind: String,
	p_from_player: bool,
	p_splash: float = 0.0,
	p_wall_mult: float = 1.0,
	p_targets_provider: Callable = Callable()
) -> void:
	start_pos = p_start
	target_node = p_target
	target_pos = p_target.global_position if is_instance_valid(p_target) else p_start
	damage = p_damage
	projectile_kind = p_kind
	from_player_unit = p_from_player
	splash_radius_tiles = p_splash
	wall_multiplier = p_wall_mult
	targets_provider = p_targets_provider

	var dist: float = start_pos.distance_to(target_pos)
	var speed: float = 360.0 if projectile_kind == "arrow" else (270.0 if projectile_kind == "fire" else 240.0)
	duration = clampf(dist / speed, 0.18, 1.15)
	arc_height = clampf(dist * 0.22, 18.0, 95.0)
	position = start_pos
	z_index = 2500


func _process(delta: float) -> void:
	if _impacted:
		_burst_timer += delta
		queue_redraw()
		if _burst_timer >= 0.28:
			queue_free()
		return

	if is_instance_valid(target_node):
		target_pos = target_node.global_position

	progress = minf(1.0, progress + delta / maxf(0.05, duration))
	var base: Vector2 = start_pos.lerp(target_pos, progress)
	var height: float = sin(progress * PI) * arc_height
	position = Vector2(base.x, base.y - height)
	queue_redraw()

	if progress >= 1.0:
		_on_impact()


func _on_impact() -> void:
	_impacted = true
	position = target_pos
	if splash_radius_tiles > 0.0 and targets_provider.is_valid():
		var impact_grid: Vector2 = IsoMath.world_to_grid(target_pos)
		var list: Array = targets_provider.call()
		for candidate in list:
			if not is_instance_valid(candidate):
				continue
			var cg: Vector2 = candidate.get_grid_center() if candidate.has_method("get_grid_center") else IsoMath.world_to_grid(candidate.global_position)
			if cg.distance_to(impact_grid) <= splash_radius_tiles:
				_apply_damage(candidate, damage)
	elif is_instance_valid(target_node):
		_apply_damage(target_node, damage)
	queue_redraw()


func _apply_damage(node: Node2D, amount: float) -> void:
	if not is_instance_valid(node):
		return
	if node.has_method("take_damage"):
		var mult: float = 1.0
		if node is IsoBuilding and (node as IsoBuilding).building_id == "wall":
			mult = wall_multiplier
		node.take_damage(amount * mult)


func _draw() -> void:
	if _impacted:
		var t: float = _burst_timer / 0.28
		var r: float = (16.0 + splash_radius_tiles * 34.0) * t
		var col: Color = Color(1.0, 0.55, 0.1, 1.0 - t) if projectile_kind != "arrow" else Color(1.0, 0.95, 0.7, 0.8 - t * 0.8)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, col, 3.0)
		if projectile_kind == "fire" or projectile_kind == "cannonball":
			draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.4, 0.05, 0.55 * (1.0 - t)))
		return

	if projectile_kind == "arrow":
		var dir: Vector2 = (target_pos - start_pos).normalized()
		draw_line(-dir * 8.0, dir * 8.0, Color("#FDE68A"), 2.5)
		draw_circle(dir * 8.0, 2.2, Color("#FFFFFF"))
	elif projectile_kind == "fire":
		draw_circle(Vector2.ZERO, 6.5, Color("#F97316"))
		draw_circle(Vector2(-1, -2), 4.0, Color("#FEF08A"))
	else:
		draw_circle(Vector2.ZERO, 5.5, Color("#1F2937"))
		draw_circle(Vector2(-1.5, -1.5), 2.0, Color("#9CA3AF"))
