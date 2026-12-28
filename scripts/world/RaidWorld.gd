class_name RaidWorld
extends Node2D

## Real-time tactical raid battle replicating Age of Empires: Castle Siege!
## Features outer-border deployment, signature DRAG-TO-RALLY blue command arrows,
## Hero active abilities, 3-minute timer, and 3-star victory/loot calculation.

signal raid_hud_updated(info: Dictionary)
signal raid_finished(result: Dictionary)
signal toast_message(text: String)

const RAID_DURATION: float = 180.0
const DEPLOY_BORDER: float = 2.6

var campaign_def: Dictionary = {}
var enemy_empire_id: String = "rajput"
var selected_deploy_id: String = ""
var remaining_deploys: Dictionary = {}
var deployed_hero: IsoUnit = null

var _entities: Node2D
var _fx_layer: Node2D
var _buildings: Array = []
var _units: Array = []
var _initial_building_count: int = 0
var _destroyed_count: int = 0
var _keep_destroyed: bool = false
var _time_left: float = RAID_DURATION
var _battle_active: bool = false
var _camera: TouchCamera

# Drag / Rally path state
var _dragging_pan: bool = false
var _drawing_rally: bool = false
var _rally_units: Array = []
var _rally_points_grid: Array = []
var _rally_visual_timer: float = 0.0
var _last_rally_world: PackedVector2Array = PackedVector2Array()
var _press_screen_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false


func setup(p_camera: TouchCamera) -> void:
	_camera = p_camera


func _ready() -> void:
	_entities = Node2D.new()
	_entities.name = "RaidEntities"
	_entities.y_sort_enabled = true
	add_child(_entities)

	_fx_layer = Node2D.new()
	_fx_layer.name = "Projectiles"
	add_child(_fx_layer)


func start_campaign(campaign_id: String) -> void:
	_clear_world()
	campaign_def = GameData.get_campaign(campaign_id)
	if campaign_def.is_empty() and GameData.campaigns.size() > 0:
		campaign_def = GameData.campaigns[0]
	enemy_empire_id = str(campaign_def.get("empire_id", "rajput"))
	_time_left = RAID_DURATION
	_destroyed_count = 0
	_keep_destroyed = false
	_battle_active = true
	deployed_hero = null
	_rally_points_grid.clear()
	_last_rally_world = PackedVector2Array()

	# Spawn AI castle buildings
	var list: Array = campaign_def.get("buildings", [])
	for entry in list:
		var b: IsoBuilding = IsoBuilding.new()
		_entities.add_child(b)
		b.setup(str(entry["id"]), int(entry["gx"]), int(entry["gy"]), enemy_empire_id, 1, true)
		b.unit_provider = Callable(self, "_get_live_units")
		b.projectile_spawner = Callable(self, "_spawn_projectile")
		b.destroyed.connect(_on_building_destroyed)
		_buildings.append(b)
	_initial_building_count = maxi(1, _buildings.size())

	# Build player's raid roster tailored to selected Empire!
	var emp: Dictionary = GameData.get_empire(GameState.selected_empire_id)
	var unique_id: String = str(emp.get("unique_unit_id", "gupta_lancer"))
	var hero_id: String = str(emp.get("hero_id", "hero_gupta"))
	remaining_deploys = {
		"swordsman": 4,
		"archer": 4,
		unique_id: 2,
		"war_elephant": 2,
		"rocket_cart": 2,
		hero_id: 1
	}
	selected_deploy_id = "swordsman"
	_emit_hud()
	queue_redraw()


func _clear_world() -> void:
	for b in _buildings:
		if is_instance_valid(b):
			b.queue_free()
	_buildings.clear()
	for u in _units:
		if is_instance_valid(u):
			u.queue_free()
	_units.clear()
	for c in _fx_layer.get_children():
		c.queue_free()


func select_deploy_unit(unit_id: String) -> void:
	if int(remaining_deploys.get(unit_id, 0)) > 0:
		selected_deploy_id = unit_id
	else:
		selected_deploy_id = ""
	queue_redraw()
	_emit_hud()


func trigger_hero_ability() -> void:
	if not _battle_active:
		return
	if not is_instance_valid(deployed_hero) or not deployed_hero.is_alive():
		emit_signal("toast_message", "Deploy your Hero first!")
		return
	if deployed_hero.trigger_hero_ability():
		var ab_name: String = str(deployed_hero.def.get("ability_name", "Ability"))
		emit_signal("toast_message", "%s activated!" % ab_name)
	else:
		emit_signal("toast_message", "Ability recharging (%.0fs)" % deployed_hero.ability_cooldown_remaining)
	_emit_hud()


func retreat_raid() -> void:
	if not _battle_active:
		return
	_finish_raid()


func _get_live_units() -> Array:
	var out: Array = []
	for u in _units:
		if is_instance_valid(u) and u.is_alive():
			out.append(u)
	return out


func _get_live_buildings() -> Array:
	var out: Array = []
	for b in _buildings:
		if is_instance_valid(b) and b.is_alive():
			out.append(b)
	return out


func _spawn_projectile(
	start_pos: Vector2,
	target_node: Node2D,
	dmg: float,
	kind: String,
	from_player: bool,
	splash: float,
	wall_mult: float,
	targets_provider: Callable
) -> void:
	var p: Projectile = Projectile.new()
	_fx_layer.add_child(p)
	p.setup(start_pos, target_node, dmg, kind, from_player, splash, wall_mult, targets_provider)


func _on_building_destroyed(b: IsoBuilding) -> void:
	_destroyed_count += 1
	if b.building_id == "keep":
		_keep_destroyed = true
		if is_instance_valid(_camera):
			_camera.add_shake(14.0, 0.4)
		emit_signal("toast_message", "ROYAL KEEP DESTROYED! +1 Star")
	elif is_instance_valid(_camera):
		_camera.add_shake(4.0, 0.12)

	if _battle_active and _destroyed_count >= _initial_building_count:
		_finish_raid()
	_emit_hud()


func _on_unit_died(u: IsoUnit) -> void:
	_units.erase(u)
	if u == deployed_hero:
		deployed_hero = null
	_emit_hud()


func _get_destruction_pct() -> int:
	return int(roundf(clampf(float(_destroyed_count) / float(_initial_building_count), 0.0, 1.0) * 100.0))


func _get_stars() -> int:
	var stars: int = 0
	var pct: int = _get_destruction_pct()
	if pct >= 50:
		stars += 1
	if _keep_destroyed:
		stars += 1
	if pct >= 100:
		stars += 1
	return mini(3, stars)


func _total_deploys_left() -> int:
	var total: int = 0
	for k in remaining_deploys.keys():
		total += int(remaining_deploys[k])
	return total


func _finish_raid() -> void:
	_battle_active = false
	var stars: int = _get_stars()
	var pct: int = _get_destruction_pct()
	var base_loot: Dictionary = campaign_def.get("loot", { "food": 100, "wood": 100, "stone": 100, "gold": 120 })
	var mult: float = float(pct) / 100.0
	if stars > 0:
		mult = maxf(mult, 0.35 + 0.22 * float(stars))
	if GameState.selected_empire_id == "maratha":
		mult *= 1.15  # Ganimi Kava raid loot perk!

	var lf: float = floorf(float(base_loot.get("food", 100)) * mult)
	var lw: float = floorf(float(base_loot.get("wood", 100)) * mult)
	var ls: float = floorf(float(base_loot.get("stone", 100)) * mult)
	var lg: float = floorf(float(base_loot.get("gold", 120)) * mult)
	GameState.add_resources(lf, lw, ls, lg, false)
	GameState.record_campaign_stars(str(campaign_def.get("id", "")), stars)

	emit_signal("raid_finished", {
		"campaign_name": str(campaign_def.get("name", "Raid")),
		"stars": stars,
		"destruction_pct": pct,
		"food": int(lf),
		"wood": int(lw),
		"stone": int(ls),
		"gold": int(lg)
	})


var _last_hud_sec: int = -1
var _last_hero_cd_sec: int = -2


func _process(delta: float) -> void:
	if not visible:
		return
	if _rally_visual_timer > 0.0:
		_rally_visual_timer = maxf(0.0, _rally_visual_timer - delta)
		queue_redraw()
	if not _battle_active:
		return
	_time_left = maxf(0.0, _time_left - delta)
	if _time_left <= 0.0 or (_get_live_units().is_empty() and _total_deploys_left() == 0):
		_finish_raid()
		return
	var cur_sec: int = int(ceilf(_time_left))
	var cur_hcd: int = int(ceilf(deployed_hero.ability_cooldown_remaining)) if is_instance_valid(deployed_hero) else -1
	if cur_sec != _last_hud_sec or cur_hcd != _last_hero_cd_sec:
		_last_hud_sec = cur_sec
		_last_hero_cd_sec = cur_hcd
		_emit_hud()


func _emit_hud() -> void:
	var hero_cd: float = deployed_hero.ability_cooldown_remaining if is_instance_valid(deployed_hero) else -1.0
	var hero_ab: String = str(deployed_hero.def.get("ability_name", "Hero Ability")) if is_instance_valid(deployed_hero) else ""
	emit_signal("raid_hud_updated", {
		"campaign_name": str(campaign_def.get("name", "Raid")),
		"time_left": _time_left,
		"destruction_pct": _get_destruction_pct(),
		"stars": _get_stars(),
		"remaining_deploys": remaining_deploys,
		"selected_deploy_id": selected_deploy_id,
		"hero_alive": is_instance_valid(deployed_hero),
		"hero_cd": hero_cd,
		"hero_ability_name": hero_ab
	})


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _battle_active:
		return
	if is_instance_valid(_camera) and _camera.is_pinching():
		_dragging_pan = false
		_drawing_rally = false
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_screen_pos = mb.position
				_drag_moved = false
				var world_pos: Vector2 = _screen_to_world(mb.position)
				var g: Vector2 = IsoMath.world_to_grid(world_pos)
				# If pressed on or near a deployed troop -> start drawing Castle Siege blue rally path!
				var nearby: Array = _find_nearby_units(g, 1.8)
				if not nearby.is_empty():
					_drawing_rally = true
					_rally_units = _find_nearby_units(g, 2.8)
					_rally_points_grid = [g]
					queue_redraw()
				else:
					_dragging_pan = true
			else:
				if _drawing_rally:
					if _rally_points_grid.size() >= 2:
						_commit_rally_path()
					_drawing_rally = false
					queue_redraw()
				elif _dragging_pan:
					if not _drag_moved:
						_try_deploy_at(_screen_to_world(mb.position))
					_dragging_pan = false
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _drawing_rally:
			var g: Vector2 = IsoMath.world_to_grid(_screen_to_world(mm.position))
			g.x = clampf(g.x, 0.2, float(IsoMath.GRID_SIZE) - 0.2)
			g.y = clampf(g.y, 0.2, float(IsoMath.GRID_SIZE) - 0.2)
			if _rally_points_grid.is_empty() or (_rally_points_grid[-1] as Vector2).distance_to(g) >= 0.45:
				_rally_points_grid.append(g)
			queue_redraw()
		elif _dragging_pan:
			if mm.position.distance_to(_press_screen_pos) > 10.0:
				_drag_moved = true
			if _drag_moved and is_instance_valid(_camera):
				_camera.pan_by_screen_delta(mm.relative)


func _commit_rally_path() -> void:
	_last_rally_world = PackedVector2Array()
	for gp in _rally_points_grid:
		_last_rally_world.append(IsoMath.grid_to_world((gp as Vector2).x, (gp as Vector2).y))
	_rally_visual_timer = 1.4
	for u in _rally_units:
		if is_instance_valid(u) and u.is_alive():
			u.set_rally_path(_rally_points_grid)
	emit_signal("toast_message", "Rallying %d troops!" % _rally_units.size())


func _find_nearby_units(g: Vector2, radius: float) -> Array:
	var out: Array = []
	for u in _units:
		if is_instance_valid(u) and u.is_alive():
			if u.grid_pos.distance_to(g) <= radius:
				out.append(u)
	return out


func _is_deploy_zone(g: Vector2) -> bool:
	if g.x < 0.0 or g.y < 0.0 or g.x > float(IsoMath.GRID_SIZE) or g.y > float(IsoMath.GRID_SIZE):
		return false
	return g.x <= DEPLOY_BORDER or g.y <= DEPLOY_BORDER or g.x >= (float(IsoMath.GRID_SIZE) - DEPLOY_BORDER) or g.y >= (float(IsoMath.GRID_SIZE) - DEPLOY_BORDER)


func _try_deploy_at(world_pos: Vector2) -> void:
	if selected_deploy_id == "" or int(remaining_deploys.get(selected_deploy_id, 0)) <= 0:
		return
	var g: Vector2 = IsoMath.world_to_grid(world_pos)
	if not _is_deploy_zone(g):
		emit_signal("toast_message", "Deploy inside the green outer border (then drag troops to steer!)")
		return
	var def: Dictionary = GameData.get_unit(selected_deploy_id)
	var squad_size: int = int(def.get("squad_size", 1))
	remaining_deploys[selected_deploy_id] = int(remaining_deploys[selected_deploy_id]) - 1
	for i in range(squad_size):
		var offset: Vector2 = Vector2(randf_range(-0.35, 0.35), randf_range(-0.35, 0.35)) if squad_size > 1 else Vector2.ZERO
		var spawn_g: Vector2 = Vector2(
			clampf(g.x + offset.x, 0.3, float(IsoMath.GRID_SIZE) - 0.3),
			clampf(g.y + offset.y, 0.3, float(IsoMath.GRID_SIZE) - 0.3)
		)
		var u: IsoUnit = IsoUnit.new()
		_entities.add_child(u)
		u.setup(selected_deploy_id, spawn_g, GameState.selected_empire_id)
		u.building_provider = Callable(self, "_get_live_buildings")
		u.unit_provider = Callable(self, "_get_live_units")
		u.projectile_spawner = Callable(self, "_spawn_projectile")
		if is_instance_valid(_camera):
			u.on_shake = Callable(_camera, "add_shake")
		u.died.connect(_on_unit_died)
		_units.append(u)
		if u.is_hero:
			deployed_hero = u

	if int(remaining_deploys[selected_deploy_id]) <= 0:
		# Auto-advance to next available squad
		selected_deploy_id = ""
		for k in remaining_deploys.keys():
			if int(remaining_deploys[k]) > 0:
				selected_deploy_id = str(k)
				break
	queue_redraw()
	_emit_hud()


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


func _draw() -> void:
	var c_light: Color = GameData.get_empire_color(enemy_empire_id, "ground_light", Color("#C8B078"))
	var c_dark: Color = GameData.get_empire_color(enemy_empire_id, "ground_dark", Color("#B69C66"))

	var show_deploy: bool = _battle_active and selected_deploy_id != "" and int(remaining_deploys.get(selected_deploy_id, 0)) > 0
	var map_tex: Texture2D = GameData.get_sprite("map_terrain")
	if map_tex != null:
		var tint: Color = Color.WHITE
		if enemy_empire_id == "rajput" or enemy_empire_id == "persian":
			tint = Color(1.06, 0.96, 0.82)
		var map_rect: Rect2 = Rect2(IsoMath.map_center_world() - Vector2(1080, 610), Vector2(2160, 1220))
		draw_texture_rect(map_tex, map_rect, false, tint)
		for gy in range(IsoMath.GRID_SIZE):
			for gx in range(IsoMath.GRID_SIZE):
				var p0: Vector2 = IsoMath.grid_to_world(gx, gy)
				var p1: Vector2 = IsoMath.grid_to_world(gx + 1, gy)
				var p2: Vector2 = IsoMath.grid_to_world(gx + 1, gy + 1)
				var p3: Vector2 = IsoMath.grid_to_world(gx, gy + 1)
				if show_deploy and _is_deploy_zone(Vector2(gx + 0.5, gy + 0.5)):
					draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), Color(0.22, 0.92, 0.38, 0.16))
				draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1, 1, 1, 0.06), 1.0)
	else:
		var right: Vector2 = IsoMath.grid_to_world(IsoMath.GRID_SIZE, 0)
		var bottom: Vector2 = IsoMath.grid_to_world(IsoMath.GRID_SIZE, IsoMath.GRID_SIZE)
		var left: Vector2 = IsoMath.grid_to_world(0, IsoMath.GRID_SIZE)
		draw_colored_polygon(PackedVector2Array([left, bottom, bottom + Vector2(0, 32), left + Vector2(0, 32)]), Color("#6E543A"))
		draw_colored_polygon(PackedVector2Array([bottom, right, right + Vector2(0, 32), bottom + Vector2(0, 32)]), Color("#4F3B28"))
		for gy in range(IsoMath.GRID_SIZE):
			for gx in range(IsoMath.GRID_SIZE):
				var p0: Vector2 = IsoMath.grid_to_world(gx, gy)
				var p1: Vector2 = IsoMath.grid_to_world(gx + 1, gy)
				var p2: Vector2 = IsoMath.grid_to_world(gx + 1, gy + 1)
				var p3: Vector2 = IsoMath.grid_to_world(gx, gy + 1)
				var col: Color = c_light if (gx + gy) % 2 == 0 else c_dark
				draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), col)
				if show_deploy and _is_deploy_zone(Vector2(gx + 0.5, gy + 0.5)):
					draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), Color(0.22, 0.92, 0.38, 0.16))
				draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1, 1, 1, 0.06), 1.0)

	# Draw live glowing BLUE rally path while player drags (signature Castle Siege look!)
	if _drawing_rally and _rally_points_grid.size() >= 2:
		var pts: PackedVector2Array = PackedVector2Array()
		for gp in _rally_points_grid:
			pts.append(IsoMath.grid_to_world((gp as Vector2).x, (gp as Vector2).y))
		_draw_rally_arrow(pts, Color("#38BDF8"), 1.0)
	elif _rally_visual_timer > 0.0 and _last_rally_world.size() >= 2:
		_draw_rally_arrow(_last_rally_world, Color("#38BDF8"), clampf(_rally_visual_timer / 1.4, 0.0, 1.0))


func _draw_rally_arrow(pts: PackedVector2Array, color: Color, alpha: float) -> void:
	var c_glow: Color = Color(color.r, color.g, color.b, 0.38 * alpha)
	var c_core: Color = Color(0.85, 0.96, 1.0, 0.95 * alpha)
	draw_polyline(pts, c_glow, 12.0, true)
	draw_polyline(pts, Color(color.r, color.g, color.b, 0.95 * alpha), 6.0, true)
	draw_polyline(pts, c_core, 2.2, true)
	# Arrowhead at destination
	var tip: Vector2 = pts[pts.size() - 1]
	var prev: Vector2 = pts[pts.size() - 2]
	var dir: Vector2 = (tip - prev).normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([
		tip + dir * 10.0,
		tip - dir * 10.0 + perp * 11.0,
		tip - dir * 10.0 - perp * 11.0
	]), Color(color.r, color.g, color.b, alpha))
