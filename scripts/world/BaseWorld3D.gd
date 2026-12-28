class_name BaseWorld3D
extends Node3D

## Dual-purpose 3D Castle Builder & Admin/Creative Enemy Stronghold Editor:
## - Player Base mode: sunlit valley, resource collect bubbles, upgrades, wall drag-painting
## - Editor / Creative mode: design custom Mughal, British, or Empire enemy strongholds with
##   unlimited free buildings, save persistently, and Test-Raid immediately!

signal selection_changed(building: Building3D)
signal build_mode_changed(active: bool, label: String)
signal toast_message(text: String)

var is_editor: bool = false
var editor_empire_id: String = "mughal"
var editor_name: String = "Custom Mughal Qila"
var editor_buildings: Array = []

var pending_build_id: String = ""
var moving_building: Building3D = null
var selected_building: Building3D = null

var _terrain: TerrainBuilder3D
var _buildings_root: Node3D
var _ghost: MeshInstance3D
var _buildings: Array = []
var _camera: SiegeCamera3D

var _dragging: bool = false
var _drag_moved: bool = false
var _press_screen: Vector2 = Vector2.ZERO
var _last_painted_cell: Vector2i = Vector2i(-999, -999)
var _prod_timer: float = 0.0


func setup(p_camera: SiegeCamera3D) -> void:
	_camera = p_camera


func _ready() -> void:
	_terrain = TerrainBuilder3D.new()
	add_child(_terrain)

	_buildings_root = Node3D.new()
	add_child(_buildings_root)

	_ghost = MeshInstance3D.new()
	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(1.9, 1.4, 1.9)
	_ghost.mesh = gm
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.2, 0.95, 0.35, 0.45)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.material_override = gmat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)


func _active_list() -> Array:
	return editor_buildings if is_editor else GameState.base_buildings


func _active_empire() -> String:
	return editor_empire_id if is_editor else GameState.selected_empire_id


func reload_from_state() -> void:
	is_editor = false
	cancel_action()
	_rebuild_scene_from_list(GameState.selected_empire_id, GameState.base_buildings, false)


func start_editor(empire_id: String = "mughal") -> void:
	is_editor = true
	editor_empire_id = empire_id
	editor_name = "Custom %s Fort" % str(GameData.get_empire(empire_id).get("name", "Enemy"))
	if editor_buildings.is_empty():
		editor_buildings = GameState.get_editor_starter_layout()
	cancel_action()
	_rebuild_scene_from_list(editor_empire_id, editor_buildings, true)


func set_editor_empire(empire_id: String) -> void:
	editor_empire_id = empire_id
	if is_editor:
		_rebuild_scene_from_list(editor_empire_id, editor_buildings, true)


func reset_editor_layout() -> void:
	editor_buildings = GameState.get_editor_starter_layout()
	cancel_action()
	_rebuild_scene_from_list(editor_empire_id, editor_buildings, true)
	emit_signal("toast_message", "Editor reset to starter stronghold")


func save_editor_stronghold(custom_name: String) -> String:
	var clean_name: String = custom_name.strip_edges()
	if clean_name == "":
		clean_name = "Custom %s Fort" % str(GameData.get_empire(editor_empire_id).get("name", "Enemy"))
	editor_name = clean_name
	var cid: String = GameState.save_custom_stronghold(clean_name, editor_empire_id, editor_buildings)
	emit_signal("toast_message", "Saved stronghold: %s" % clean_name)
	return cid


func _rebuild_scene_from_list(emp_id: String, entries: Array, show_enemy_style: bool) -> void:
	_terrain.build_valley(emp_id, show_enemy_style)
	_terrain.set_grid_visible(show_enemy_style)
	for b in _buildings:
		if is_instance_valid(b):
			b.queue_free()
	_buildings.clear()
	selected_building = null
	emit_signal("selection_changed", null)

	for entry in entries:
		var b: Building3D = Building3D.new()
		_buildings_root.add_child(b)
		b.vfx_parent = self
		b.setup(str(entry["id"]), int(entry["gx"]), int(entry["gy"]), emp_id, int(entry.get("level", 1)), show_enemy_style, false)
		b.is_editor_preview = show_enemy_style
		if not show_enemy_style and b.produces_kind != "":
			b.add_pending_resource(12.0 * float(b.level))
		_buildings.append(b)
	_refresh_all_walls()


func _refresh_all_walls() -> void:
	var wall_cells: Dictionary = {}
	for b in _buildings:
		if is_instance_valid(b) and (b.building_id == "wall" or b.building_id == "gate"):
			wall_cells[Vector2i(b.gx, b.gy)] = b
	for cell in wall_cells.keys():
		var c: Vector2i = cell
		var mask: int = 0
		if wall_cells.has(c + Vector2i(0, -1)): mask |= 1
		if wall_cells.has(c + Vector2i(1, 0)): mask |= 2
		if wall_cells.has(c + Vector2i(0, 1)): mask |= 4
		if wall_cells.has(c + Vector2i(-1, 0)): mask |= 8
		(wall_cells[c] as Building3D).refresh_wall_connections(mask)


func set_pending_build(building_id: String) -> void:
	moving_building = null
	pending_build_id = building_id
	_last_painted_cell = Vector2i(-999, -999)
	if building_id != "" and is_instance_valid(selected_building):
		selected_building.set_selected(false)
		selected_building = null
		emit_signal("selection_changed", null)
	_ghost.visible = false
	_terrain.set_grid_visible(building_id != "" or is_editor)
	if building_id != "":
		var def: Dictionary = GameData.get_building(building_id)
		var hint: String = "Drag across tiles to paint Walls!" if building_id == "wall" else "Tap a green tile to place"
		emit_signal("build_mode_changed", true, "%s — %s" % [str(def.get("name", building_id)), hint])
	else:
		emit_signal("build_mode_changed", false, "")


func start_move_selected() -> void:
	if not is_instance_valid(selected_building):
		return
	pending_build_id = ""
	moving_building = selected_building
	_terrain.set_grid_visible(true)
	emit_signal("build_mode_changed", true, "Moving %s — Tap destination tile" % str(moving_building.def.get("name", "Building")))


func cancel_action() -> void:
	pending_build_id = ""
	moving_building = null
	_last_painted_cell = Vector2i(-999, -999)
	if is_instance_valid(_ghost):
		_ghost.visible = false
	if is_instance_valid(_terrain):
		_terrain.set_grid_visible(is_editor)
	emit_signal("build_mode_changed", false, "")


func collect_all_resources() -> void:
	if is_editor:
		return
	var totals: Dictionary = {"food": 0.0, "wood": 0.0, "stone": 0.0, "gold": 0.0}
	var any: bool = false
	for b in _buildings:
		if is_instance_valid(b) and b.can_collect():
			var got: Dictionary = b.collect_pending_resource()
			if not got.is_empty():
				var k: String = str(got["kind"])
				totals[k] = float(totals.get(k, 0.0)) + float(got["amount"])
				any = true
	if any:
		GameState.add_resources(float(totals["food"]), float(totals["wood"]), float(totals["stone"]), float(totals["gold"]), true)
		emit_signal("toast_message", "Collected +%dF +%dW +%dS +%dG" % [int(totals["food"]), int(totals["wood"]), int(totals["stone"]), int(totals["gold"])])


func upgrade_selected() -> void:
	if not is_instance_valid(selected_building):
		return
	if not is_editor:
		var lvl: int = selected_building.level
		var cw: int = 50 * lvl
		var cs: int = 60 * lvl
		var cg: int = 40 * lvl
		if not GameState.can_afford(cw, cs, cg):
			emit_signal("toast_message", "Need %dW / %dS / %dG to upgrade" % [cw, cs, cg])
			return
		GameState.spend(cw, cs, cg)
	selected_building.level += 1
	selected_building.setup(selected_building.building_id, selected_building.gx, selected_building.gy, _active_empire(), selected_building.level, is_editor, true)
	selected_building.is_editor_preview = is_editor
	for entry in _active_list():
		if int(entry["gx"]) == selected_building.gx and int(entry["gy"]) == selected_building.gy:
			entry["level"] = selected_building.level
			break
	_refresh_all_walls()
	if not is_editor:
		GameState.save_game()
	emit_signal("selection_changed", selected_building)
	emit_signal("toast_message", "%s Lv %d!" % [str(selected_building.def.get("name", "Building")), selected_building.level])


func remove_selected() -> void:
	if not is_instance_valid(selected_building):
		return
	if not bool(selected_building.def.get("deletable", true)):
		emit_signal("toast_message", "The Royal Keep cannot be removed!")
		return
	var gx_rm: int = selected_building.gx
	var gy_rm: int = selected_building.gy
	if not is_editor:
		var refund_w: float = floorf(float(selected_building.def.get("cost_wood", 0)) * 0.5)
		var refund_s: float = floorf(float(selected_building.def.get("cost_stone", 0)) * 0.5)
		var refund_g: float = floorf(float(selected_building.def.get("cost_gold", 0)) * 0.5)
		GameState.add_resources(0, refund_w, refund_s, refund_g, false)
	_buildings.erase(selected_building)
	selected_building.queue_free()
	selected_building = null
	var lst: Array = _active_list()
	for i in range(lst.size() - 1, -1, -1):
		var e: Dictionary = lst[i]
		if int(e["gx"]) == gx_rm and int(e["gy"]) == gy_rm:
			lst.remove_at(i)
			break
	cancel_action()
	_refresh_all_walls()
	if not is_editor:
		GameState.save_game()
	emit_signal("selection_changed", null)
	emit_signal("toast_message", "Removed building" if is_editor else "Removed & refunded 50% resources")


func _process(delta: float) -> void:
	if not visible or GameState.mode != "BASE":
		return
	_prod_timer += delta
	if _prod_timer >= 2.0:
		_prod_timer = 0.0
		var emp: String = GameState.selected_empire_id
		for b in _buildings:
			if is_instance_valid(b) and b.produces_kind != "":
				var rate: float = float(b.def.get("produce_rate", 0.0)) * (1.0 + 0.35 * float(b.level - 1)) * 0.16
				if emp == "gupta" and (b.produces_kind == "gold" or b.produces_kind == "food"):
					rate *= 1.2
				elif emp == "chola" and (b.produces_kind == "stone" or b.produces_kind == "wood"):
					rate *= 1.15
				elif emp == "persian" and b.produces_kind == "gold":
					rate *= 1.15
				b.add_pending_resource(rate)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or (GameState.mode != "BASE" and GameState.mode != "EDITOR"):
		_dragging = false
		return
	if is_instance_valid(_camera) and _camera.is_pinching():
		_dragging = false
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_press_screen = mb.position
				_last_painted_cell = Vector2i(-999, -999)
			else:
				if _dragging and not _drag_moved:
					_handle_tap(mb.position)
				_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			cancel_action()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if (pending_build_id != "" or is_instance_valid(moving_building)) and is_instance_valid(_camera):
			_update_ghost(mm.position)
		if _dragging:
			if mm.position.distance_to(_press_screen) > 18.0:
				_drag_moved = true
			if _drag_moved and is_instance_valid(_camera):
				if pending_build_id == "wall":
					_paint_wall_at(mm.position)
				else:
					_camera.pan_by_screen_delta(mm.relative)


func _paint_wall_at(screen_pos: Vector2) -> void:
	var wp: Vector3 = _camera.raycast_ground(screen_pos)
	var g: Vector2 = TerrainBuilder3D.world_to_grid(wp)
	var cell: Vector2i = Vector2i(int(floorf(g.x)), int(floorf(g.y)))
	if cell == _last_painted_cell:
		return
	_last_painted_cell = cell
	if not _can_place("wall", cell.x, cell.y):
		return
	if not is_editor:
		var def: Dictionary = GameData.get_building("wall")
		var cw: int = int(def.get("cost_wood", 0))
		var cs: int = int(def.get("cost_stone", 0))
		var cg: int = int(def.get("cost_gold", 0))
		if not GameState.can_afford(cw, cs, cg):
			return
		GameState.spend(cw, cs, cg)
	var b: Building3D = Building3D.new()
	_buildings_root.add_child(b)
	b.vfx_parent = self
	b.setup("wall", cell.x, cell.y, _active_empire(), 1, is_editor, false)
	b.is_editor_preview = is_editor
	_buildings.append(b)
	_active_list().append({ "id": "wall", "gx": cell.x, "gy": cell.y, "level": 1 })
	Sfx.play("build", 0.1, -10.0)
	_refresh_all_walls()
	if not is_editor:
		GameState.save_game()


func _update_ghost(screen_pos: Vector2) -> void:
	var wp: Vector3 = _camera.raycast_ground(screen_pos)
	var g: Vector2 = TerrainBuilder3D.world_to_grid(wp)
	var gx: int = int(floorf(g.x))
	var gy: int = int(floorf(g.y))
	var bid: String = moving_building.building_id if is_instance_valid(moving_building) else pending_build_id
	var def: Dictionary = GameData.get_building(bid)
	var s: int = int(def.get("size", 1))
	var valid: bool = _can_place(bid, gx, gy, moving_building)
	_ghost.visible = true
	_ghost.scale = Vector3(float(s), 1.0, float(s))
	_ghost.global_position = TerrainBuilder3D.grid_to_world(float(gx) + float(s) * 0.5, float(gy) + float(s) * 0.5) + Vector3(0.0, 0.7, 0.0)
	var mat: StandardMaterial3D = _ghost.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = Color(0.2, 0.95, 0.35, 0.45) if valid else Color(0.95, 0.25, 0.2, 0.5)


func _can_place(building_id: String, gx: int, gy: int, ignore_bld: Building3D = null) -> bool:
	var def: Dictionary = GameData.get_building(building_id)
	if def.is_empty():
		return false
	var s: int = int(def.get("size", 1))
	if not TerrainBuilder3D.is_inside(gx, gy, s):
		return false
	var count: int = 0
	for b in _buildings:
		if not is_instance_valid(b) or b == ignore_bld:
			continue
		if b.building_id == building_id:
			count += 1
		if gx < (b.gx + b.size) and (gx + s) > b.gx and gy < (b.gy + b.size) and (gy + s) > b.gy:
			return false
	if ignore_bld != null or is_editor:
		return true
	return count < int(def.get("max_count", 99))


func _handle_tap(screen_pos: Vector2) -> void:
	if not is_instance_valid(_camera):
		return
	var wp: Vector3 = _camera.raycast_ground(screen_pos)
	var g: Vector2 = TerrainBuilder3D.world_to_grid(wp)
	var gx: int = int(floorf(g.x))
	var gy: int = int(floorf(g.y))

	if is_instance_valid(moving_building):
		if not _can_place(moving_building.building_id, gx, gy, moving_building):
			emit_signal("toast_message", "Blocked — pick an empty green tile")
			return
		var old_x: int = moving_building.gx
		var old_y: int = moving_building.gy
		moving_building.setup(moving_building.building_id, gx, gy, _active_empire(), moving_building.level, is_editor, false)
		moving_building.is_editor_preview = is_editor
		for entry in _active_list():
			if int(entry["gx"]) == old_x and int(entry["gy"]) == old_y:
				entry["gx"] = gx
				entry["gy"] = gy
				break
		Sfx.play("build", 0.08, -8.0)
		_refresh_all_walls()
		Vfx3D.spawn_rubble_burst(self, moving_building.global_position, Color("#E5D5B5"), false)
		if not is_editor:
			GameState.save_game()
		emit_signal("toast_message", "Moved %s!" % str(moving_building.def.get("name", "Building")))
		cancel_action()
		return

	if pending_build_id != "":
		var def: Dictionary = GameData.get_building(pending_build_id)
		if not _can_place(pending_build_id, gx, gy):
			emit_signal("toast_message", "Cannot build there (blocked or limit reached)")
			return
		if not is_editor:
			var cw: int = int(def.get("cost_wood", 0))
			var cs: int = int(def.get("cost_stone", 0))
			var cg: int = int(def.get("cost_gold", 0))
			if not GameState.can_afford(cw, cs, cg):
				emit_signal("toast_message", "Need %dW / %dS / %dG" % [cw, cs, cg])
				return
			GameState.spend(cw, cs, cg)
		var b: Building3D = Building3D.new()
		_buildings_root.add_child(b)
		b.vfx_parent = self
		b.setup(pending_build_id, gx, gy, _active_empire(), 1, is_editor, false)
		b.is_editor_preview = is_editor
		_buildings.append(b)
		_active_list().append({ "id": pending_build_id, "gx": gx, "gy": gy, "level": 1 })
		Sfx.play("build", 0.1, -8.0)
		_refresh_all_walls()
		Vfx3D.spawn_rubble_burst(self, b.global_position, Color("#E5D5B5"), false)
		if not is_editor:
			GameState.save_game()
		emit_signal("toast_message", "Placed %s!" % str(def.get("name", "Building")))
		if pending_build_id != "wall" and pending_build_id != "gate" and not is_editor:
			cancel_action()
		return

	var found: Building3D = null
	for b in _buildings:
		if not is_instance_valid(b):
			continue
		if gx >= b.gx and gx < b.gx + b.size and gy >= b.gy and gy < b.gy + b.size:
			found = b
			break
	if not is_editor and is_instance_valid(found) and found.can_collect():
		var got: Dictionary = found.collect_pending_resource()
		if not got.is_empty():
			var amt: float = float(got["amount"])
			match str(got["kind"]):
				"food": GameState.add_resources(amt, 0, 0, 0, true)
				"wood": GameState.add_resources(0, amt, 0, 0, true)
				"stone": GameState.add_resources(0, 0, amt, 0, true)
				"gold": GameState.add_resources(0, 0, 0, amt, true)
			emit_signal("toast_message", "Collected +%d %s!" % [int(amt), str(got["kind"]).capitalize()])
			return

	if is_instance_valid(selected_building):
		selected_building.set_selected(false)
	selected_building = found
	if is_instance_valid(selected_building):
		selected_building.set_selected(true)
	emit_signal("selection_changed", selected_building)
