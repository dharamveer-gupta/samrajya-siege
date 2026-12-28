class_name BaseWorld
extends Node2D

## Castle Base mode: 20x20 isometric terrain, place/upgrade/delete buildings, resource production ticks.

signal selection_changed(building: IsoBuilding)
signal toast_message(text: String)

var pending_build_id: String = ""
var selected_building: IsoBuilding = null

var _entities: Node2D
var _buildings: Array = []
var _hover_grid: Vector2i = Vector2i(-1, -1)
var _dragging: bool = false
var _drag_moved: bool = false
var _press_screen_pos: Vector2 = Vector2.ZERO
var _prod_timer: float = 0.0
var _camera: TouchCamera


func setup(p_camera: TouchCamera) -> void:
	_camera = p_camera


func _ready() -> void:
	_entities = Node2D.new()
	_entities.name = "Entities"
	_entities.y_sort_enabled = true
	add_child(_entities)
	reload_from_state()


func reload_from_state() -> void:
	for b in _buildings:
		if is_instance_valid(b):
			b.queue_free()
	_buildings.clear()
	selected_building = null
	emit_signal("selection_changed", null)

	for entry in GameState.base_buildings:
		var b: IsoBuilding = IsoBuilding.new()
		_entities.add_child(b)
		b.setup(str(entry["id"]), int(entry["gx"]), int(entry["gy"]), GameState.selected_empire_id, int(entry.get("level", 1)), false)
		_buildings.append(b)
	queue_redraw()


func set_pending_build(building_id: String) -> void:
	pending_build_id = building_id
	if building_id != "" and is_instance_valid(selected_building):
		selected_building.is_selected = false
		selected_building.queue_redraw()
		selected_building = null
		emit_signal("selection_changed", null)
	queue_redraw()


func upgrade_selected() -> void:
	if not is_instance_valid(selected_building):
		return
	var lvl: int = selected_building.level
	var cost_w: int = 50 * lvl
	var cost_s: int = 60 * lvl
	var cost_g: int = 40 * lvl
	if not GameState.can_afford(cost_w, cost_s, cost_g):
		emit_signal("toast_message", "Need %dW / %dS / %dG to upgrade" % [cost_w, cost_s, cost_g])
		return
	GameState.spend(cost_w, cost_s, cost_g)
	selected_building.level += 1
	selected_building.setup(selected_building.building_id, selected_building.gx, selected_building.gy, GameState.selected_empire_id, selected_building.level, false)
	for entry in GameState.base_buildings:
		if int(entry["gx"]) == selected_building.gx and int(entry["gy"]) == selected_building.gy:
			entry["level"] = selected_building.level
			break
	GameState.save_game()
	emit_signal("selection_changed", selected_building)
	emit_signal("toast_message", "%s upgraded to Lv %d!" % [str(selected_building.def.get("name", "Building")), selected_building.level])


func remove_selected() -> void:
	if not is_instance_valid(selected_building):
		return
	if not bool(selected_building.def.get("deletable", true)):
		emit_signal("toast_message", "The Royal Keep cannot be removed!")
		return
	var gx_rm: int = selected_building.gx
	var gy_rm: int = selected_building.gy
	var refund_w: float = floorf(float(selected_building.def.get("cost_wood", 0)) * 0.5)
	var refund_s: float = floorf(float(selected_building.def.get("cost_stone", 0)) * 0.5)
	var refund_g: float = floorf(float(selected_building.def.get("cost_gold", 0)) * 0.5)
	GameState.add_resources(0, refund_w, refund_s, refund_g, false)
	_buildings.erase(selected_building)
	selected_building.queue_free()
	selected_building = null
	for i in range(GameState.base_buildings.size() - 1, -1, -1):
		var e: Dictionary = GameState.base_buildings[i]
		if int(e["gx"]) == gx_rm and int(e["gy"]) == gy_rm:
			GameState.base_buildings.remove_at(i)
			break
	GameState.save_game()
	emit_signal("selection_changed", null)
	emit_signal("toast_message", "Removed & refunded 50% resources")


func _process(delta: float) -> void:
	_prod_timer += delta
	if _prod_timer >= 3.0:
		_prod_timer = 0.0
		var rates: Dictionary = GameState.get_production_rates()
		GameState.add_resources(
			float(rates["food"]) * 0.25,
			float(rates["wood"]) * 0.25,
			float(rates["stone"]) * 0.25,
			float(rates["gold"]) * 0.25,
			false
		)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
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
				_press_screen_pos = mb.position
			else:
				if _dragging and not _drag_moved:
					_handle_tap(_screen_to_world(mb.position))
				_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			set_pending_build("")
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		var g: Vector2 = IsoMath.world_to_grid(_screen_to_world(mm.position))
		_hover_grid = Vector2i(int(floorf(g.x)), int(floorf(g.y)))
		if _dragging:
			if mm.position.distance_to(_press_screen_pos) > 10.0:
				_drag_moved = true
			if _drag_moved and is_instance_valid(_camera):
				_camera.pan_by_screen_delta(mm.relative)
		queue_redraw()


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


func _can_place(building_id: String, gx: int, gy: int) -> bool:
	var def: Dictionary = GameData.get_building(building_id)
	if def.is_empty():
		return false
	var s: int = int(def.get("size", 1))
	if not IsoMath.is_inside_grid(gx, gy, s):
		return false
	var existing_count: int = 0
	for b in _buildings:
		if not is_instance_valid(b):
			continue
		if b.building_id == building_id:
			existing_count += 1
		var overlap_x: bool = gx < (b.gx + b.size) and (gx + s) > b.gx
		var overlap_y: bool = gy < (b.gy + b.size) and (gy + s) > b.gy
		if overlap_x and overlap_y:
			return false
	if existing_count >= int(def.get("max_count", 99)):
		return false
	return true


func _handle_tap(world_pos: Vector2) -> void:
	var g: Vector2 = IsoMath.world_to_grid(world_pos)
	var gx: int = int(floorf(g.x))
	var gy: int = int(floorf(g.y))

	if pending_build_id != "":
		var def: Dictionary = GameData.get_building(pending_build_id)
		if not _can_place(pending_build_id, gx, gy):
			emit_signal("toast_message", "Cannot build there (blocked or limit reached)")
			return
		var cw: int = int(def.get("cost_wood", 0))
		var cs: int = int(def.get("cost_stone", 0))
		var cg: int = int(def.get("cost_gold", 0))
		if not GameState.can_afford(cw, cs, cg):
			emit_signal("toast_message", "Need %dW / %dS / %dG" % [cw, cs, cg])
			return
		GameState.spend(cw, cs, cg)
		var b: IsoBuilding = IsoBuilding.new()
		_entities.add_child(b)
		b.setup(pending_build_id, gx, gy, GameState.selected_empire_id, 1, false)
		_buildings.append(b)
		GameState.base_buildings.append({ "id": pending_build_id, "gx": gx, "gy": gy, "level": 1 })
		GameState.save_game()
		emit_signal("toast_message", "Built %s!" % str(def.get("name", "Building")))
		if pending_build_id != "wall":
			set_pending_build("")
		queue_redraw()
		return

	# Select existing building
	var found: IsoBuilding = null
	for b in _buildings:
		if not is_instance_valid(b):
			continue
		if gx >= b.gx and gx < b.gx + b.size and gy >= b.gy and gy < b.gy + b.size:
			found = b
			break
	if is_instance_valid(selected_building):
		selected_building.is_selected = false
		selected_building.queue_redraw()
	selected_building = found
	if is_instance_valid(selected_building):
		selected_building.is_selected = true
		selected_building.queue_redraw()
	emit_signal("selection_changed", selected_building)


func _draw() -> void:
	var c_light: Color = GameData.get_empire_color(GameState.selected_empire_id, "ground_light", Color("#79A852"))
	var c_dark: Color = GameData.get_empire_color(GameState.selected_empire_id, "ground_dark", Color("#6B9847"))

	var map_tex: Texture2D = GameData.get_sprite("map_terrain")
	if map_tex != null:
		var map_rect: Rect2 = Rect2(IsoMath.map_center_world() - Vector2(1080, 610), Vector2(2160, 1220))
		draw_texture_rect(map_tex, map_rect, false, Color.WHITE)
		for gy in range(IsoMath.GRID_SIZE):
			for gx in range(IsoMath.GRID_SIZE):
				var p0: Vector2 = IsoMath.grid_to_world(gx, gy)
				var p1: Vector2 = IsoMath.grid_to_world(gx + 1, gy)
				var p2: Vector2 = IsoMath.grid_to_world(gx + 1, gy + 1)
				draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1, 1, 1, 0.08), 1.0)
	else:
		# Outer natural cliff skirt around the isometric island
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
				draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1, 1, 1, 0.08), 1.0)

	# Placement ghost preview
	if pending_build_id != "" and _hover_grid.x >= 0:
		var def: Dictionary = GameData.get_building(pending_build_id)
		var s: int = int(def.get("size", 1))
		var valid: bool = _can_place(pending_build_id, _hover_grid.x, _hover_grid.y)
		var p0: Vector2 = IsoMath.grid_to_world(_hover_grid.x, _hover_grid.y)
		var p1: Vector2 = IsoMath.grid_to_world(_hover_grid.x + s, _hover_grid.y)
		var p2: Vector2 = IsoMath.grid_to_world(_hover_grid.x + s, _hover_grid.y + s)
		var p3: Vector2 = IsoMath.grid_to_world(_hover_grid.x, _hover_grid.y + s)
		var gcol: Color = Color(0.2, 0.95, 0.35, 0.48) if valid else Color(0.95, 0.25, 0.2, 0.5)
		draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), gcol)
		draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), gcol.lightened(0.4), 2.5)
