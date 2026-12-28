class_name IsoUnit
extends Node2D

## Isometric soldier, cavalry, Ratha chariot, Gaja war elephant, Rocket Cart, or Hero.
## Supports Castle Siege's signature rally path (player-drawn blue waypoints!).

signal died(unit: IsoUnit)

var unit_id: String = "swordsman"
var def: Dictionary = {}
var is_hero: bool = false
var hp: float = 100.0
var max_hp: float = 100.0
var speed: float = 2.0
var attack_damage: float = 20.0
var attack_range: float = 0.9
var attack_cooldown: float = 0.9
var wall_multiplier: float = 1.0
var splash_radius: float = 0.0
var projectile_kind: String = ""

var grid_pos: Vector2 = Vector2.ZERO
var rally_path: Array = []  # Array of Vector2 grid points drawn by player
var is_rally_highlighted: bool = false
var speed_buff_timer: float = 0.0

var ability_cooldown_remaining: float = 0.0
var _attack_timer: float = 0.0
var _flash_timer: float = 0.0
var _anim_time: float = 0.0
var _alive: bool = true
var _facing_right: bool = true
var _aura_timer: float = 0.0

var building_provider: Callable
var unit_provider: Callable
var projectile_spawner: Callable
var on_shake: Callable


func setup(p_unit_id: String, p_grid_pos: Vector2, p_empire_id: String) -> void:
	unit_id = p_unit_id
	def = GameData.get_unit(p_unit_id)
	is_hero = bool(def.get("is_hero", false))
	max_hp = float(def.get("hp", 120.0))
	hp = max_hp
	speed = float(def.get("speed", 2.0))
	attack_damage = float(def.get("damage", 20.0))
	if p_empire_id == "kuru_indraprastha" and str(def.get("role", "")) == "ranged":
		attack_damage *= 1.15
	attack_range = float(def.get("attack_range", 0.95))
	attack_cooldown = float(def.get("attack_cooldown", 0.9))
	wall_multiplier = float(def.get("wall_multiplier", 1.0))
	splash_radius = float(def.get("splash_radius", 0.0))
	projectile_kind = str(def.get("projectile", ""))

	# Apply expanded empire combat perks
	var role: String = str(def.get("role", ""))
	if p_empire_id == "vijayanagara":
		attack_damage *= 1.15
	elif p_empire_id == "ahom":
		speed *= 1.15
	elif p_empire_id == "mysore" and splash_radius > 0.0:
		splash_radius *= 1.2
		attack_damage *= 1.12
	elif p_empire_id == "sikh" and (role == "cavalry" or is_hero):
		max_hp *= 1.15
		hp = max_hp
	elif p_empire_id == "roman" and role == "melee":
		max_hp *= 1.15
		hp = max_hp
	elif p_empire_id == "japanese" and role == "melee":
		attack_cooldown *= 0.85

	grid_pos = p_grid_pos
	position = IsoMath.grid_to_world(grid_pos.x, grid_pos.y)
	queue_redraw()


func get_grid_center() -> Vector2:
	return grid_pos


func is_alive() -> bool:
	return _alive and hp > 0.0


func set_rally_path(waypoints: Array) -> void:
	rally_path = waypoints.duplicate()
	is_rally_highlighted = true


func take_damage(amount: float) -> void:
	if not _alive:
		return
	var dmg: float = amount
	if GameState.selected_empire_id == "rajput" and str(def.get("role", "")) == "melee":
		dmg *= 0.85
	hp = maxf(0.0, hp - dmg)
	_flash_timer = 0.1
	queue_redraw()
	if hp <= 0.0:
		_alive = false
		emit_signal("died", self)
		queue_free()


func heal(amount: float) -> void:
	if not _alive:
		return
	hp = minf(max_hp, hp + amount)
	_aura_timer = 0.55
	queue_redraw()


func trigger_hero_ability() -> bool:
	if not is_hero or not _alive or ability_cooldown_remaining > 0.0:
		return false
	ability_cooldown_remaining = float(def.get("ability_cooldown", 13.0))
	var radius: float = float(def.get("ability_radius", 3.6))
	var power: float = float(def.get("ability_power", 200.0))
	var ab_type: String = str(def.get("ability_type", "shockwave"))
	_aura_timer = 0.75

	if ab_type == "heal_rally" and unit_provider.is_valid():
		var allies: Array = unit_provider.call()
		for a in allies:
			if is_instance_valid(a) and a.is_alive():
				if grid_pos.distance_to(a.grid_pos) <= radius:
					a.heal(power)
					a.speed_buff_timer = 5.0
	elif building_provider.is_valid():
		var blds: Array = building_provider.call()
		for b in blds:
			if is_instance_valid(b) and b.is_alive():
				if grid_pos.distance_to(b.get_grid_center()) <= radius:
					b.take_damage(power)
		if on_shake.is_valid():
			on_shake.call(10.0, 0.3)

	queue_redraw()
	return true


func _process(delta: float) -> void:
	if not _alive:
		return
	_anim_time += delta
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_flash_timer = maxf(0.0, _flash_timer - delta)
	speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
	ability_cooldown_remaining = maxf(0.0, ability_cooldown_remaining - delta)
	_aura_timer = maxf(0.0, _aura_timer - delta)

	var eff_speed: float = speed * (1.35 if speed_buff_timer > 0.0 else 1.0)

	# 1. Follow player-drawn rally path first (signature Castle Siege control!)
	if rally_path.size() > 0:
		var wp: Vector2 = rally_path[0]
		var to_wp: Vector2 = wp - grid_pos
		if to_wp.length() <= 0.32:
			rally_path.pop_front()
			if rally_path.is_empty():
				is_rally_highlighted = false
		else:
			var step: Vector2 = to_wp.normalized() * eff_speed * delta
			grid_pos += step
			grid_pos.x = clampf(grid_pos.x, 0.2, float(IsoMath.GRID_SIZE) - 0.2)
			grid_pos.y = clampf(grid_pos.y, 0.2, float(IsoMath.GRID_SIZE) - 0.2)
			_facing_right = IsoMath.grid_to_world(to_wp.x, to_wp.y).x >= 0.0
			position = IsoMath.grid_to_world(grid_pos.x, grid_pos.y)
			queue_redraw()
			return

	# 2. Otherwise acquire nearest enemy building and advance / attack
	if building_provider.is_valid():
		var target: IsoBuilding = _find_target_building()
		if is_instance_valid(target):
			var tg: Vector2 = target.get_grid_center()
			var edge_pad: float = float(target.size) * 0.42
			var dist: float = grid_pos.distance_to(tg) - edge_pad
			_facing_right = (target.global_position.x >= global_position.x)
			if dist <= attack_range:
				if _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					_perform_attack(target)
			else:
				var move_dir: Vector2 = (tg - grid_pos).normalized()
				grid_pos += move_dir * eff_speed * delta
				position = IsoMath.grid_to_world(grid_pos.x, grid_pos.y)

	queue_redraw()


func _find_target_building() -> IsoBuilding:
	var list: Array = building_provider.call()
	var best: IsoBuilding = null
	var best_score: float = INF
	for b in list:
		if not is_instance_valid(b) or not b.is_alive():
			continue
		var d: float = grid_pos.distance_to(b.get_grid_center())
		# Slight priority to non-wall buildings unless unit is siege/very close
		var penalty: float = 0.0
		if b.building_id == "wall" and wall_multiplier <= 1.0:
			penalty = 2.6
		elif b.building_id == "wall" and wall_multiplier > 1.0:
			penalty = -1.2
		var score: float = d + penalty
		if score < best_score:
			best_score = score
			best = b
	return best


func _perform_attack(target: IsoBuilding) -> void:
	if projectile_kind != "" and projectile_spawner.is_valid():
		projectile_spawner.call(
			global_position + Vector2(0, -14),
			target,
			attack_damage,
			projectile_kind,
			true,
			splash_radius,
			wall_multiplier,
			building_provider
		)
	else:
		var mult: float = wall_multiplier if target.building_id == "wall" else 1.0
		target.take_damage(attack_damage * mult)


func _draw() -> void:
	var base_col: Color = Color.html(str(def.get("color", "#3B82F6")))
	var trim_col: Color = Color.html(str(def.get("trim", "#FDE047")))
	var r: float = float(def.get("radius", 8.0))
	if _flash_timer > 0.0:
		base_col = base_col.lerp(Color.WHITE, 0.7)

	# Expanding hero ability aura ring
	if _aura_timer > 0.0:
		var t: float = 1.0 - (_aura_timer / 0.75)
		var ar: float = 20.0 + t * float(def.get("ability_radius", 3.6)) * 34.0
		var acol: Color = Color("#FACC15", 1.0 - t) if str(def.get("ability_type", "")) == "heal_rally" else Color("#F97316", 1.0 - t)
		draw_arc(Vector2.ZERO, ar, 0.0, TAU, 32, acol, 4.0)

	# Glowing blue rally ring when steered by player
	if is_rally_highlighted:
		draw_arc(Vector2.ZERO, r + 6.0, 0.0, TAU, 20, Color("#38BDF8"), 2.4)

	# Gold hero ring under feet
	if is_hero:
		draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 24, Color("#FACC15", 0.9), 2.5)

	# Shadow
	draw_colored_polygon(PackedVector2Array([
		Vector2(-r, 2), Vector2(0, 2 + r * 0.45), Vector2(r, 2), Vector2(0, 2 - r * 0.35)
	]), Color(0, 0, 0, 0.28))

	var bob: float = absf(sin(_anim_time * 9.0)) * 2.5
	var dir_x: float = 1.0 if _facing_right else -1.0

	if unit_id == "war_elephant":
		var el_tex: Texture2D = GameData.get_sprite("unit_elephant")
		if el_tex != null:
			var ew: float = 68.0
			var eh: float = ew * float(el_tex.get_height()) / maxf(1.0, float(el_tex.get_width()))
			var tint: Color = Color(1.4, 1.4, 1.4, 1.0) if _flash_timer > 0.0 else Color.WHITE
			draw_set_transform(Vector2(0, -bob * 0.6), 0.0, Vector2(dir_x, 1.0))
			draw_texture_rect(el_tex, Rect2(-ew * 0.5, -eh + 10.0, ew, eh), false, tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(Vector2(0, -13 - bob * 0.5), 14.0, Color("#64748B"))
			draw_circle(Vector2(dir_x * 11, -16 - bob * 0.5), 8.5, Color("#475569"))
			draw_line(Vector2(dir_x * 15, -13), Vector2(dir_x * 23, -8), Color("#FEF9C3"), 3.2)
			draw_rect(Rect2(-8, -28 - bob * 0.5, 16, 10), trim_col, true)
			draw_circle(Vector2(0, -30 - bob * 0.5), 4.0, Color("#DC2626"))
	elif unit_id == "ratha_chariot":
		# Mahabharata Ratha war chariot
		draw_circle(Vector2(-8, -4), 5.5, Color("#78350F"))
		draw_circle(Vector2(8, -4), 5.5, Color("#78350F"))
		draw_rect(Rect2(-11, -17 - bob * 0.4, 22, 12), base_col, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -17), Vector2(0, -29), Vector2(10, -17)]), trim_col)
	elif unit_id == "rocket_cart":
		# Mysorean Rocket Cart
		draw_rect(Rect2(-11, -15 - bob * 0.4, 22, 11), Color("#7F1D1D"), true)
		draw_line(Vector2(-4, -15), Vector2(dir_x * 13, -24), Color("#FBBF24"), 4.0)
		draw_line(Vector2(0, -12), Vector2(dir_x * 15, -20), Color("#F97316"), 4.0)
	else:
		var leg_swing: float = sin(_anim_time * 12.0) * 3.0
		var role: String = str(def.get("role", "melee"))
		if role == "cavalry" or (is_hero and unit_id != "hero_indraprastha"):
			# Mounted royal warhorse + armored rider + flowing cape
			draw_line(Vector2(-7, -2 - leg_swing * 0.4), Vector2(-9, 3), Color("#4A3520"), 2.6)
			draw_line(Vector2(6, -2 + leg_swing * 0.4), Vector2(9, 3), Color("#4A3520"), 2.6)
			draw_line(Vector2(-3, -2 + leg_swing * 0.4), Vector2(-4, 3), Color("#3B2818"), 2.4)
			draw_line(Vector2(10, -2 - leg_swing * 0.4), Vector2(12, 3), Color("#3B2818"), 2.4)
			# Horse body & barding
			draw_colored_polygon(PackedVector2Array([Vector2(-12, -11), Vector2(11, -12), Vector2(13, -4), Vector2(-11, -4)]), Color("#6D4C41") if not is_hero else Color("#F5F0E6"))
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -11), Vector2(6, -11), Vector2(7, -3), Vector2(-9, -3)]), base_col)
			# Horse neck & head
			draw_colored_polygon(PackedVector2Array([Vector2(dir_x * 6, -11), Vector2(dir_x * 13, -21), Vector2(dir_x * 19, -15), Vector2(dir_x * 11, -7)]), Color("#5D4037") if not is_hero else Color("#E5DDD0"))
			# Rider cape fluttering behind
			draw_colored_polygon(PackedVector2Array([Vector2(-dir_x * 3, -22 - bob), Vector2(-dir_x * 15, -13 - bob), Vector2(-dir_x * 12, -8 - bob), Vector2(-dir_x * 2, -14 - bob)]), trim_col.darkened(0.1))
			# Rider torso + armored helmet + plume
			draw_rect(Rect2(-4.5, -24 - bob, 9, 12), base_col.lightened(0.08), true)
			draw_circle(Vector2(0, -27 - bob), 4.8, Color("#E5C29F"))
			draw_colored_polygon(PackedVector2Array([Vector2(-5.5, -28 - bob), Vector2(0, -35 - bob), Vector2(5.5, -28 - bob)]), trim_col)
			draw_line(Vector2(dir_x * 4, -18 - bob), Vector2(dir_x * 16, -29 - bob), Color("#E5E7EB"), 2.4)
			if is_hero:
				draw_circle(Vector2(0, -36 - bob), 2.5, Color("#DC2626"))
		else:
			# Layered foot warrior: animated boots, armored tunic, helmet, dhal shield / curved bow
			draw_line(Vector2(-3, -6 - bob * 0.3), Vector2(-3.5 - leg_swing * 0.4, 2), Color("#3E2723"), 2.6)
			draw_line(Vector2(3, -6 - bob * 0.3), Vector2(3.5 + leg_swing * 0.4, 2), Color("#3E2723"), 2.6)
			draw_colored_polygon(PackedVector2Array([Vector2(-6.5, -5 - bob), Vector2(6.5, -5 - bob), Vector2(5, -17 - bob), Vector2(-5, -17 - bob)]), base_col)
			draw_rect(Rect2(-5.5, -13 - bob, 11, 2.5), trim_col, true)
			draw_circle(Vector2(0, -20.5 - bob), 4.6, Color("#E5C29F"))
			draw_colored_polygon(PackedVector2Array([Vector2(-5, -21 - bob), Vector2(0, -27 - bob), Vector2(5, -21 - bob)]), Color("#CBD5E1") if role == "melee" else trim_col)
			if role == "ranged":
				draw_arc(Vector2(dir_x * 6, -13 - bob), 7.5, -1.1 if dir_x > 0 else PI - 1.1, 1.1 if dir_x > 0 else PI + 1.1, 10, Color("#92400E"), 2.2)
			else:
				draw_circle(Vector2(-dir_x * 6.5, -12 - bob), 5.2, trim_col.darkened(0.25))
				draw_arc(Vector2(-dir_x * 6.5, -12 - bob), 5.2, 0.0, TAU, 12, Color("#FEF08A"), 1.2)
				draw_line(Vector2(dir_x * 5, -12 - bob), Vector2(dir_x * 13, -24 - bob), Color("#E2E8F0"), 2.4)

	# HP bar when damaged
	if hp < max_hp:
		var bw: float = 24.0 if not is_hero else 34.0
		var by: float = -r * 3.2 - 8.0
		var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, by, bw, 4.0), Color(0, 0, 0, 0.7), true)
		draw_rect(Rect2(-bw * 0.5 + 0.5, by + 0.5, (bw - 1.0) * ratio, 3.0), Color("#38BDF8"), true)
