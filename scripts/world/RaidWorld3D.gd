class_name RaidWorld3D
extends Node3D

## True 3D Tactical Raid Battle replicating Age of Empires: Castle Siege:
## - Sunlit 3D valley with auto-connecting enemy fortress walls
## - Outer-border glowing deploy zone
## - Signature glowing SKY-BLUE 3D RIBBON & ARROWHEAD rally path draped over the terrain!
## - Hero active ability shockwave VFX, rubble destruction, 3-minute timer & 3-star loop!

signal raid_hud_updated(info: Dictionary)
signal raid_finished(result: Dictionary)
signal toast_message(text: String)

const RAID_DURATION: float = 180.0
const DEPLOY_BORDER: float = 2.6

var campaign_def: Dictionary = {}
var enemy_empire_id: String = "rajput"
var selected_deploy_id: String = ""
var remaining_deploys: Dictionary = {}
var deployed_hero: Unit3D = null

var _terrain: TerrainBuilder3D
var _entities: Node3D
var _fx_layer: Node3D
var _deploy_overlay: MeshInstance3D
var _rally_mesh: MeshInstance3D
var _rally_arrow_tip: MeshInstance3D

var _buildings: Array = []
var _units: Array = []
var _initial_building_count: int = 0
var _destroyed_count: int = 0
var _keep_destroyed: bool = false
var _time_left: float = RAID_DURATION
var _battle_active: bool = false
var _camera: SiegeCamera3D

var _dragging_pan: bool = false
var _drawing_rally: bool = false
var _rally_units: Array = []
var _rally_points_grid: Array = []
var _rally_visual_timer: float = 0.0
var _press_screen: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _last_hud_sec: int = -1
var _last_hero_cd_sec: int = -2


func setup(p_camera: SiegeCamera3D) -> void:
	_camera = p_camera


func _ready() -> void:
	_terrain = TerrainBuilder3D.new()
	add_child(_terrain)

	_entities = Node3D.new()
	add_child(_entities)

	_fx_layer = Node3D.new()
	add_child(_fx_layer)

	_build_deploy_overlay()
	_build_rally_visuals()


func _build_deploy_overlay() -> void:
	_deploy_overlay = MeshInstance3D.new()
	var im: ImmediateMesh = ImmediateMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.22, 0.92, 0.38, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for gy in range(TerrainBuilder3D.GRID_SIZE):
		for gx in range(TerrainBuilder3D.GRID_SIZE):
			if _is_deploy_zone(Vector2(float(gx) + 0.5, float(gy) + 0.5)):
				var p0: Vector3 = TerrainBuilder3D.grid_to_world(gx, gy) + Vector3(0.0, 0.06, 0.0)
				var p1: Vector3 = TerrainBuilder3D.grid_to_world(gx + 1, gy) + Vector3(0.0, 0.06, 0.0)
				var p2: Vector3 = TerrainBuilder3D.grid_to_world(gx + 1, gy + 1) + Vector3(0.0, 0.06, 0.0)
				var p3: Vector3 = TerrainBuilder3D.grid_to_world(gx, gy + 1) + Vector3(0.0, 0.06, 0.0)
				im.surface_add_vertex(p0)
				im.surface_add_vertex(p1)
				im.surface_add_vertex(p2)
				im.surface_add_vertex(p0)
				im.surface_add_vertex(p2)
				im.surface_add_vertex(p3)
	im.surface_end()
	_deploy_overlay.mesh = im
	_deploy_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_deploy_overlay)


func _build_rally_visuals() -> void:
	_rally_mesh = MeshInstance3D.new()
	_rally_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rally_mesh)

	_rally_arrow_tip = MeshInstance3D.new()
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.65
	cone.height = 1.35
	cone.radial_segments = 8
	_rally_arrow_tip.mesh = cone
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = Color("#38BDF8")
	rmat.emission_enabled = true
	rmat.emission = Color("#38BDF8")
	rmat.emission_energy_multiplier = 2.8
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rally_arrow_tip.material_override = rmat
	_rally_arrow_tip.visible = false
	_rally_arrow_tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rally_arrow_tip)


func start_campaign(campaign_id: String) -> void:
	_clear_world()
	campaign_def = GameData.get_campaign(campaign_id)
	if campaign_def.is_empty() and GameData.campaigns.size() > 0:
		campaign_def = GameData.campaigns[0]
	enemy_empire_id = str(campaign_def.get("empire_id", "rajput"))
	_terrain.build_valley(enemy_empire_id, true)

	_time_left = RAID_DURATION
	_destroyed_count = 0
	_keep_destroyed = false
	_battle_active = true
	deployed_hero = null
	_rally_points_grid.clear()
	_rally_visual_timer = 0.0
	_last_hud_sec = -1
	_last_hero_cd_sec = -2

	for entry in campaign_def.get("buildings", []):
		var b: Building3D = Building3D.new()
		_entities.add_child(b)
		b.vfx_parent = _fx_layer
		b.setup(str(entry["id"]), int(entry["gx"]), int(entry["gy"]), enemy_empire_id, 1, true)
		b.unit_provider = Callable(self, "_get_live_units")
		b.projectile_spawner = Callable(self, "_spawn_projectile")
		b.destroyed.connect(_on_building_destroyed)
		_buildings.append(b)
	_initial_building_count = maxi(1, _buildings.size())
	_refresh_all_walls()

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
	_deploy_overlay.visible = true
	_emit_hud()


func _refresh_all_walls() -> void:
	var wall_cells: Dictionary = {}
	for b in _buildings:
		if is_instance_valid(b) and b.building_id == "wall":
			wall_cells[Vector2i(b.gx, b.gy)] = b
	for cell in wall_cells.keys():
		var c: Vector2i = cell
		var mask: int = 0
		if wall_cells.has(c + Vector2i(0, -1)): mask |= 1
		if wall_cells.has(c + Vector2i(1, 0)): mask |= 2
		if wall_cells.has(c + Vector2i(0, 1)): mask |= 4
		if wall_cells.has(c + Vector2i(-1, 0)): mask |= 8
		(wall_cells[c] as Building3D).refresh_wall_connections(mask)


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
	_rally_mesh.mesh = null
	_rally_arrow_tip.visible = false


func select_deploy_unit(unit_id: String) -> void:
	if int(remaining_deploys.get(unit_id, 0)) > 0:
		selected_deploy_id = unit_id
	else:
		selected_deploy_id = ""
	_deploy_overlay.visible = (_battle_active and selected_deploy_id != "")
	_emit_hud()


func trigger_hero_ability() -> void:
	if not _battle_active:
		return
	if not is_instance_valid(deployed_hero) or not deployed_hero.is_alive():
		emit_signal("toast_message", "Deploy your Hero first!")
		return
	if deployed_hero.trigger_hero_ability():
		emit_signal("toast_message", "%s activated!" % str(deployed_hero.def.get("ability_name", "Ability")))
	else:
		emit_signal("toast_message", "Ability recharging (%.0fs)" % deployed_hero.ability_cooldown_remaining)
	_emit_hud()


func retreat_raid() -> void:
	if _battle_active:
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


func _spawn_projectile(start_pos: Vector3, target: Node3D, dmg: float, kind: String, splash: float, wall_mult: float, provider: Callable) -> void:
	var p: Projectile3D = Projectile3D.new()
	_fx_layer.add_child(p)
	p.setup(start_pos, target, dmg, kind, splash, wall_mult, provider)


func _on_building_destroyed(b: Building3D) -> void:
	_destroyed_count += 1
	if b.building_id == "keep":
		_keep_destroyed = true
		if is_instance_valid(_camera):
			_camera.add_shake(1.1, 0.45)
		emit_signal("toast_message", "ROYAL KEEP DESTROYED! +1 Star")
	elif is_instance_valid(_camera):
		_camera.add_shake(0.32, 0.14)
	if _battle_active and _destroyed_count >= _initial_building_count:
		_finish_raid()
	_emit_hud()


func _on_unit_died(u: Unit3D) -> void:
	_units.erase(u)
	if u == deployed_hero:
		deployed_hero = null
	_emit_hud()


func _get_destruction_pct() -> int:
	return int(roundf(clampf(float(_destroyed_count) / float(_initial_building_count), 0.0, 1.0) * 100.0))


func _get_stars() -> int:
	var pct: int = _get_destruction_pct()
	return mini(3, (1 if pct >= 50 else 0) + (1 if _keep_destroyed else 0) + (1 if pct >= 100 else 0))


func _total_deploys_left() -> int:
	var total: int = 0
	for k in remaining_deploys.keys():
		total += int(remaining_deploys[k])
	return total


func _finish_raid() -> void:
	_battle_active = false
	_deploy_overlay.visible = false
	var stars: int = _get_stars()
	var pct: int = _get_destruction_pct()
	var base_loot: Dictionary = campaign_def.get("loot", { "food": 100, "wood": 100, "stone": 100, "gold": 120 })
	var mult: float = float(pct) / 100.0
	if stars > 0:
		mult = maxf(mult, 0.35 + 0.22 * float(stars))
	if GameState.selected_empire_id == "maratha":
		mult *= 1.15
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


func _process(delta: float) -> void:
	if not visible:
		return
	if _rally_visual_timer > 0.0 and not _drawing_rally:
		_rally_visual_timer = maxf(0.0, _rally_visual_timer - delta)
		if _rally_visual_timer <= 0.0:
			_rally_mesh.mesh = null
			_rally_arrow_tip.visible = false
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
	if not visible or not _battle_active or not is_instance_valid(_camera):
		return
	if _camera.is_pinching():
		_dragging_pan = false
		_drawing_rally = false
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_screen = mb.position
				_drag_moved = false
				var g: Vector2 = TerrainBuilder3D.world_to_grid(_camera.raycast_ground(mb.position))
				var near: Array = _find_nearby_units(g, 1.9)
				if not near.is_empty():
					_drawing_rally = true
					_rally_units = _find_nearby_units(g, 2.9)
					_rally_points_grid = [g]
					_update_rally_ribbon()
				else:
					_dragging_pan = true
			else:
				if _drawing_rally:
					if _rally_points_grid.size() >= 2:
						for u in _rally_units:
							if is_instance_valid(u) and u.is_alive():
								u.set_rally_path(_rally_points_grid)
						_rally_visual_timer = 1.6
						emit_signal("toast_message", "Rallying %d troops!" % _rally_units.size())
					else:
						_rally_mesh.mesh = null
						_rally_arrow_tip.visible = false
					_drawing_rally = false
				elif _dragging_pan:
					if not _drag_moved:
						_try_deploy_at(_camera.raycast_ground(mb.position))
					_dragging_pan = false
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _drawing_rally:
			var g: Vector2 = TerrainBuilder3D.world_to_grid(_camera.raycast_ground(mm.position))
			g.x = clampf(g.x, 0.2, float(TerrainBuilder3D.GRID_SIZE) - 0.2)
			g.y = clampf(g.y, 0.2, float(TerrainBuilder3D.GRID_SIZE) - 0.2)
			if _rally_points_grid.is_empty() or (_rally_points_grid[-1] as Vector2).distance_to(g) >= 0.45:
				_rally_points_grid.append(g)
				_update_rally_ribbon()
		elif _dragging_pan:
			if mm.position.distance_to(_press_screen) > 10.0:
				_drag_moved = true
			if _drag_moved:
				_camera.pan_by_screen_delta(mm.relative)


func _update_rally_ribbon() -> void:
	if _rally_points_grid.size() < 2:
		return
	var im: ImmediateMesh = ImmediateMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#38BDF8")
	mat.emission_enabled = true
	mat.emission = Color("#38BDF8")
	mat.emission_energy_multiplier = 2.6
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	var half_w: float = 0.28
	for i in range(_rally_points_grid.size() - 1):
		var a: Vector3 = TerrainBuilder3D.grid_to_world((_rally_points_grid[i] as Vector2).x, (_rally_points_grid[i] as Vector2).y) + Vector3(0.0, 0.26, 0.0)
		var b: Vector3 = TerrainBuilder3D.grid_to_world((_rally_points_grid[i + 1] as Vector2).x, (_rally_points_grid[i + 1] as Vector2).y) + Vector3(0.0, 0.26, 0.0)
		var dir: Vector3 = (b - a).normalized()
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * half_w
		im.surface_add_vertex(a - side)
		im.surface_add_vertex(a + side)
		im.surface_add_vertex(b + side)
		im.surface_add_vertex(a - side)
		im.surface_add_vertex(b + side)
		im.surface_add_vertex(b - side)
	im.surface_end()
	_rally_mesh.mesh = im

	var last: Vector2 = _rally_points_grid[-1] as Vector2
	var prev: Vector2 = _rally_points_grid[-2] as Vector2
	var lw: Vector3 = TerrainBuilder3D.grid_to_world(last.x, last.y) + Vector3(0.0, 0.34, 0.0)
	var pw: Vector3 = TerrainBuilder3D.grid_to_world(prev.x, prev.y) + Vector3(0.0, 0.34, 0.0)
	var diff: Vector3 = lw - pw
	if diff.length_squared() > 0.0001:
		var forward: Vector3 = diff.normalized()
		_rally_arrow_tip.global_position = lw
		_rally_arrow_tip.rotation = Vector3.ZERO
		_rally_arrow_tip.look_at(lw + forward, Vector3.UP)
		_rally_arrow_tip.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
		_rally_arrow_tip.visible = true


func _find_nearby_units(g: Vector2, rad: float) -> Array:
	var out: Array = []
	for u in _units:
		if is_instance_valid(u) and u.is_alive() and u.grid_pos.distance_to(g) <= rad:
			out.append(u)
	return out


func _is_deploy_zone(g: Vector2) -> bool:
	return g.x >= 0.0 and g.y >= 0.0 and g.x <= float(TerrainBuilder3D.GRID_SIZE) and g.y <= float(TerrainBuilder3D.GRID_SIZE) \
		and (g.x <= DEPLOY_BORDER or g.y <= DEPLOY_BORDER or g.x >= float(TerrainBuilder3D.GRID_SIZE) - DEPLOY_BORDER or g.y >= float(TerrainBuilder3D.GRID_SIZE) - DEPLOY_BORDER)


func _try_deploy_at(world_pos: Vector3) -> void:
	if selected_deploy_id == "" or int(remaining_deploys.get(selected_deploy_id, 0)) <= 0:
		return
	var g: Vector2 = TerrainBuilder3D.world_to_grid(world_pos)
	if not _is_deploy_zone(g):
		emit_signal("toast_message", "Deploy inside the green outer border (then drag troops to steer!)")
		return
	var def: Dictionary = GameData.get_unit(selected_deploy_id)
	var sq: int = int(def.get("squad_size", 1))
	remaining_deploys[selected_deploy_id] = int(remaining_deploys[selected_deploy_id]) - 1
	for i in range(sq):
		var off: Vector2 = Vector2(randf_range(-0.35, 0.35), randf_range(-0.35, 0.35)) if sq > 1 else Vector2.ZERO
		var sp: Vector2 = Vector2(clampf(g.x + off.x, 0.3, float(TerrainBuilder3D.GRID_SIZE) - 0.3), clampf(g.y + off.y, 0.3, float(TerrainBuilder3D.GRID_SIZE) - 0.3))
		var u: Unit3D = Unit3D.new()
		_entities.add_child(u)
		u.vfx_parent = _fx_layer
		u.setup(selected_deploy_id, sp, GameState.selected_empire_id)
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
		selected_deploy_id = ""
		for k in remaining_deploys.keys():
			if int(remaining_deploys[k]) > 0:
				selected_deploy_id = str(k)
				break
	_deploy_overlay.visible = (_battle_active and selected_deploy_id != "")
	_emit_hud()
