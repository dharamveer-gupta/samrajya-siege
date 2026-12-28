class_name NavGrid3D
extends RefCounted

## High-speed zero-Dictionary weighted 20x20 A* pathfinding & wall-breach grid.
## Uses flat 400-element PackedArrays + a per-frame search budget so rapid troop
## deployment stays silky smooth at 60 FPS on mobile CPUs!

const GRID_SIZE: int = 20
const TOTAL_CELLS: int = 400
const DIRS_X = [1, -1, 0, 0, 1, 1, -1, -1]
const DIRS_Y = [0, 0, 1, -1, 1, -1, 1, -1]

var _cells: Array = []  # 400 entries -> Building3D or null
var _came_from: PackedInt32Array = PackedInt32Array()
var _g_score: PackedFloat32Array = PackedFloat32Array()
var _f_score: PackedFloat32Array = PackedFloat32Array()
var _state: PackedByteArray = PackedByteArray()  # 0=unseen, 1=open, 2=closed
var _open_buf: Array[int] = []
var _search_budget: int = 2


func _init() -> void:
	_cells.resize(TOTAL_CELLS)
	_came_from.resize(TOTAL_CELLS)
	_g_score.resize(TOTAL_CELLS)
	_f_score.resize(TOTAL_CELLS)
	_state.resize(TOTAL_CELLS)


func reset_frame_budget(budget: int = 2) -> void:
	_search_budget = budget


func consume_budget() -> bool:
	if _search_budget <= 0:
		return false
	_search_budget -= 1
	return true


func rebuild(buildings: Array) -> void:
	for i in range(TOTAL_CELLS):
		_cells[i] = null
	for b in buildings:
		if not is_instance_valid(b) or not b.is_alive() or b.is_trap():
			continue
		var sz: int = b.size
		for dx in range(sz):
			for dy in range(sz):
				var cx: int = b.gx + dx
				var cy: int = b.gy + dy
				if cx >= 0 and cy >= 0 and cx < GRID_SIZE and cy < GRID_SIZE:
					_cells[cy * GRID_SIZE + cx] = b


func get_blocker_at(gx: int, gy: int) -> Building3D:
	if gx < 0 or gy < 0 or gx >= GRID_SIZE or gy >= GRID_SIZE:
		return null
	var idx: int = gy * GRID_SIZE + gx
	var raw = _cells[idx]
	if raw == null:
		return null
	var b: Building3D = raw as Building3D
	if not is_instance_valid(b) or not b.is_alive():
		_cells[idx] = null
		return null
	return b


func is_walkable_for(gx: int, gy: int, is_defender: bool) -> bool:
	if gx < 0 or gy < 0 or gx >= GRID_SIZE or gy >= GRID_SIZE:
		return false
	var b: Building3D = get_blocker_at(gx, gy)
	if b == null:
		return true
	return is_defender and b.building_id == "gate"


func find_path(start_g: Vector2, goal_g: Vector2, is_defender: bool, wall_breaker: bool, ignore_target: Building3D = null) -> Array:
	var sx: int = clampi(int(floorf(start_g.x)), 0, GRID_SIZE - 1)
	var sy: int = clampi(int(floorf(start_g.y)), 0, GRID_SIZE - 1)
	var tx: int = clampi(int(floorf(goal_g.x)), 0, GRID_SIZE - 1)
	var ty: int = clampi(int(floorf(goal_g.y)), 0, GRID_SIZE - 1)
	var start: int = sy * GRID_SIZE + sx
	var goal: int = ty * GRID_SIZE + tx
	if start == goal:
		return [goal_g]

	for i in range(TOTAL_CELLS):
		_state[i] = 0
		_came_from[i] = -1
		_g_score[i] = 1e9
		_f_score[i] = 1e9
	_open_buf.clear()

	_g_score[start] = 0.0
	_f_score[start] = _heur_xy(sx, sy, tx, ty)
	_state[start] = 1
	_open_buf.append(start)

	var iters: int = 0
	var max_iters: int = 340
	var best_fb: int = start
	var best_fb_h: float = _f_score[start]

	while not _open_buf.is_empty() and iters < max_iters:
		iters += 1
		var best_pos: int = 0
		var cur: int = _open_buf[0]
		var best_f: float = _f_score[cur]
		for i in range(1, _open_buf.size()):
			var cand: int = _open_buf[i]
			var cf: float = _f_score[cand]
			if cf < best_f:
				best_f = cf
				cur = cand
				best_pos = i

		var last_idx: int = _open_buf.size() - 1
		_open_buf[best_pos] = _open_buf[last_idx]
		_open_buf.resize(last_idx)
		_state[cur] = 2

		if cur == goal:
			return _reconstruct(cur, start, goal_g)

		var cx: int = cur % GRID_SIZE
		var cy: int = cur / GRID_SIZE
		var ch: float = _heur_xy(cx, cy, tx, ty)
		if ch < best_fb_h:
			best_fb_h = ch
			best_fb = cur

		var cur_g: float = _g_score[cur]
		for d_i in range(8):
			var dx: int = DIRS_X[d_i]
			var dy: int = DIRS_Y[d_i]
			var nx: int = cx + dx
			var ny: int = cy + dy
			if nx < 0 or ny < 0 or nx >= GRID_SIZE or ny >= GRID_SIZE:
				continue
			var nxt: int = ny * GRID_SIZE + nx
			if _state[nxt] == 2:
				continue
			var is_diag: bool = d_i >= 4
			if is_diag:
				if not _can_step_diag(cx, cy, dx, dy, is_defender, ignore_target):
					continue
			var step_cost: float = _cell_step_cost(nx, ny, is_defender, wall_breaker, ignore_target)
			if step_cost >= 999.0:
				continue
			var tent_g: float = cur_g + (1.414 if is_diag else 1.0) * step_cost
			if tent_g < _g_score[nxt]:
				_came_from[nxt] = cur
				_g_score[nxt] = tent_g
				_f_score[nxt] = tent_g + _heur_xy(nx, ny, tx, ty)
				if _state[nxt] == 0:
					_state[nxt] = 1
					_open_buf.append(nxt)

	if best_fb != start:
		return _reconstruct(best_fb, start, Vector2(float(best_fb % GRID_SIZE) + 0.5, float(best_fb / GRID_SIZE) + 0.5))
	return [goal_g]


func _can_step_diag(cx: int, cy: int, dx: int, dy: int, is_defender: bool, ignore_target: Building3D) -> bool:
	var b1: Building3D = get_blocker_at(cx + dx, cy)
	var b2: Building3D = get_blocker_at(cx, cy + dy)
	var ok1: bool = (b1 == null) or (b1 == ignore_target) or (is_defender and b1.building_id == "gate")
	var ok2: bool = (b2 == null) or (b2 == ignore_target) or (is_defender and b2.building_id == "gate")
	return ok1 and ok2


func _cell_step_cost(gx: int, gy: int, is_defender: bool, wall_breaker: bool, ignore_target: Building3D) -> float:
	var b: Building3D = get_blocker_at(gx, gy)
	if b == null or b == ignore_target:
		return 1.0
	if is_defender:
		return 1.0 if b.building_id == "gate" else 999.0
	if b.building_id == "gate":
		return 3.5 if wall_breaker else 7.5
	if b.building_id == "wall":
		return 4.5 if wall_breaker else 11.0
	return 999.0


func _heur_xy(ax: int, ay: int, bx: int, by: int) -> float:
	var dx: float = absf(float(ax - bx))
	var dy: float = absf(float(ay - by))
	return dx + dy + (1.414 - 2.0) * minf(dx, dy)


func _reconstruct(cur_start: int, start_idx: int, exact_goal: Vector2) -> Array:
	var rev: Array = [exact_goal]
	var cur: int = cur_start
	var guard: int = 0
	while cur != -1 and cur != start_idx and guard < 200:
		guard += 1
		rev.append(Vector2(float(cur % GRID_SIZE) + 0.5, float(cur / GRID_SIZE) + 0.5))
		cur = _came_from[cur]
	rev.reverse()
	return rev
