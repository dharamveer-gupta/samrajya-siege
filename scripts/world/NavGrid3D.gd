class_name NavGrid3D
extends RefCounted

## Weighted 20x20 A* pathfinding & wall-breach grid (core Age of Empires: Castle Siege physics).
## - Open ground & destroyed rubble = weight 1.0
## - Gates = passable for DEFENDERS (1.0), breakable high-cost obstacle for ATTACKERS
## - Intact Walls = breakable high-cost obstacle for ATTACKERS (lower cost for siege wall-breakers!),
##   solid for DEFENDERS so defenders route properly through Gates!
## - Other solid buildings = impassable until breached/destroyed, so troops walk AROUND buildings
##   instead of ghosting straight through them.

const GRID_SIZE: int = 20

var _cells: Dictionary = {}  # Vector2i -> Building3D (alive solid building/wall/gate)
var _all_buildings: Array = []


func rebuild(buildings: Array) -> void:
	_cells.clear()
	_all_buildings = buildings
	for b in buildings:
		if not is_instance_valid(b) or not b.is_alive():
			continue
		if b.is_trap():
			continue
		var sz: int = b.size
		for dx in range(sz):
			for dy in range(sz):
				_cells[Vector2i(b.gx + dx, b.gy + dy)] = b


func get_blocker_at(gx: int, gy: int) -> Building3D:
	var key: Vector2i = Vector2i(gx, gy)
	if not _cells.has(key):
		return null
	var b: Building3D = _cells[key] as Building3D
	if not is_instance_valid(b) or not b.is_alive():
		_cells.erase(key)
		return null
	return b


func is_walkable_for(gx: int, gy: int, is_defender: bool) -> bool:
	if gx < 0 or gy < 0 or gx >= GRID_SIZE or gy >= GRID_SIZE:
		return false
	var b: Building3D = get_blocker_at(gx, gy)
	if b == null:
		return true
	if is_defender and b.building_id == "gate":
		return true
	return false


func find_path(start_g: Vector2, goal_g: Vector2, is_defender: bool, wall_breaker: bool, ignore_target: Building3D = null) -> Array:
	var sx: int = clampi(int(floorf(start_g.x)), 0, GRID_SIZE - 1)
	var sy: int = clampi(int(floorf(start_g.y)), 0, GRID_SIZE - 1)
	var tx: int = clampi(int(floorf(goal_g.x)), 0, GRID_SIZE - 1)
	var ty: int = clampi(int(floorf(goal_g.y)), 0, GRID_SIZE - 1)
	var start: Vector2i = Vector2i(sx, sy)
	var goal: Vector2i = Vector2i(tx, ty)
	if start == goal:
		return [goal_g]

	var open_list: Array = [start]
	var in_open: Dictionary = { start: true }
	var came_from: Dictionary = {}
	var g_score: Dictionary = { start: 0.0 }
	var f_score: Dictionary = { start: _heur(start, goal) }
	var closed: Dictionary = {}

	var dirs: Array = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)
	]

	var iters: int = 0
	var max_iters: int = 420
	var best_fallback: Vector2i = start
	var best_fb_h: float = _heur(start, goal)

	while not open_list.is_empty() and iters < max_iters:
		iters += 1
		var best_idx: int = 0
		var best_f: float = float(f_score.get(open_list[0], INF))
		for i in range(1, open_list.size()):
			var nf: float = float(f_score.get(open_list[i], INF))
			if nf < best_f:
				best_f = nf
				best_idx = i
		var current: Vector2i = open_list[best_idx]
		open_list.remove_at(best_idx)
		in_open.erase(current)

		if current == goal:
			return _reconstruct(came_from, current, goal_g)

		closed[current] = true
		var ch: float = _heur(current, goal)
		if ch < best_fb_h:
			best_fb_h = ch
			best_fallback = current

		for d in dirs:
			var dv: Vector2i = d
			var nxt: Vector2i = current + dv
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= GRID_SIZE or nxt.y >= GRID_SIZE:
				continue
			if closed.has(nxt):
				continue

			# Prevent diagonal corner-cutting through intact walls/buildings
			var is_diag: bool = (dv.x != 0 and dv.y != 0)
			if is_diag:
				if not _can_step_diag(current, dv, is_defender, ignore_target):
					continue

			var step_cost: float = _cell_step_cost(nxt, is_defender, wall_breaker, ignore_target)
			if step_cost >= 999.0:
				continue
			var move_len: float = 1.414 if is_diag else 1.0
			var tent_g: float = float(g_score.get(current, INF)) + move_len * step_cost
			if tent_g < float(g_score.get(nxt, INF)):
				came_from[nxt] = current
				g_score[nxt] = tent_g
				f_score[nxt] = tent_g + _heur(nxt, goal)
				if not in_open.has(nxt):
					open_list.append(nxt)
					in_open[nxt] = true

	if best_fallback != start:
		return _reconstruct(came_from, best_fallback, Vector2(float(best_fallback.x) + 0.5, float(best_fallback.y) + 0.5))
	return [goal_g]


func _can_step_diag(cur: Vector2i, dv: Vector2i, is_defender: bool, ignore_target: Building3D) -> bool:
	var b1: Building3D = get_blocker_at(cur.x + dv.x, cur.y)
	var b2: Building3D = get_blocker_at(cur.x, cur.y + dv.y)
	var ok1: bool = (b1 == null) or (b1 == ignore_target) or (is_defender and b1.building_id == "gate")
	var ok2: bool = (b2 == null) or (b2 == ignore_target) or (is_defender and b2.building_id == "gate")
	return ok1 and ok2


func _cell_step_cost(cell: Vector2i, is_defender: bool, wall_breaker: bool, ignore_target: Building3D) -> float:
	var b: Building3D = get_blocker_at(cell.x, cell.y)
	if b == null:
		return 1.0
	if b == ignore_target:
		return 1.0
	if is_defender:
		return 1.0 if b.building_id == "gate" else 999.0
	# Attackers: gates & walls are breakable! Prefer open gaps or gates if close,
	# otherwise break through the nearest wall segment instead of ghosting through it.
	if b.building_id == "gate":
		return 3.5 if wall_breaker else 7.5
	if b.building_id == "wall":
		return 4.5 if wall_breaker else 11.0
	return 999.0


func _heur(a: Vector2i, b: Vector2i) -> float:
	var dx: float = absf(float(a.x - b.x))
	var dy: float = absf(float(a.y - b.y))
	return dx + dy + (1.414 - 2.0) * minf(dx, dy)


func _reconstruct(came_from: Dictionary, current: Vector2i, exact_goal: Vector2) -> Array:
	var rev: Array = [exact_goal]
	var cur: Vector2i = current
	while came_from.has(cur):
		rev.append(Vector2(float(cur.x) + 0.5, float(cur.y) + 0.5))
		cur = came_from[cur] as Vector2i
	rev.reverse()
	if rev.size() > 1:
		rev.pop_front()  # drop start tile center
	return rev
