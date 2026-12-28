class_name Unit3D
extends Node3D

## True Castle Siege Unit Physics & AI:
## - Weighted A* pathfinding via NavGrid3D (NO walking through intact walls or buildings!)
## - Automatic wall/gate breaching when blocked, then re-pathing straight through the hole
## - Crowd separation steering so squads spread naturally instead of stacking into blobs
## - Unit-vs-unit combat & Guard House defender patrol/intercept AI (routed through Gates!)
## - Forced Animation.LOOP_LINEAR on KayKit GLB Idle/Running clips so models NEVER freeze
## - Floating 3D damage/heal numbers & synthesized combat SFX

signal died(unit: Unit3D)

var unit_id: String = "swordsman"
var team: String = "attacker"  # "attacker" or "defender"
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
var home_grid_pos: Vector2 = Vector2.ZERO
var rally_path: Array = []
var speed_buff_timer: float = 0.0
var slow_timer: float = 0.0
var ability_cooldown_remaining: float = 0.0

var _visual: Node3D
var _model_holder: Node3D
var _rally_ring: MeshInstance3D = null
var _hp_fill: MeshInstance3D = null
var _hp_root: Node3D = null
var _anim_player: AnimationPlayer = null

var _path: Array = []
var _repath_timer: float = 0.0
var _attack_timer: float = 0.0
var _action_lock_timer: float = 0.0
var _patrol_target: Vector2 = Vector2.ZERO
var _alive: bool = true
var _dying: bool = false

var nav_grid: NavGrid3D = null
var building_provider: Callable
var unit_provider: Callable
var enemy_unit_provider: Callable
var projectile_spawner: Callable
var on_shake: Callable
var vfx_parent: Node3D = null


func setup(p_unit_id: String, p_grid_pos: Vector2, p_empire_id: String, p_team: String = "attacker") -> void:
	unit_id = p_unit_id
	team = p_team
	def = GameData.get_unit(p_unit_id)
	is_hero = bool(def.get("is_hero", false)) and team == "attacker"
	max_hp = float(def.get("hp", 120.0)) * (0.72 if team == "defender" else 1.0)
	hp = max_hp
	speed = float(def.get("speed", 2.0))
	attack_damage = float(def.get("damage", 20.0)) * (0.68 if team == "defender" else 1.0)
	if team == "attacker" and p_empire_id == "kuru_indraprastha" and str(def.get("role", "")) == "ranged":
		attack_damage *= 1.15
	attack_range = float(def.get("attack_range", 0.95))
	attack_cooldown = float(def.get("attack_cooldown", 0.9))
	wall_multiplier = float(def.get("wall_multiplier", 1.0))
	splash_radius = float(def.get("splash_radius", 0.0))
	projectile_kind = str(def.get("projectile", ""))

	if team == "attacker":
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
	home_grid_pos = p_grid_pos
	_patrol_target = p_grid_pos
	global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
	_build_visual()

	_visual.scale = Vector3(0.2, 0.2, 0.2)
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_grid_center() -> Vector2:
	return grid_pos


func is_alive() -> bool:
	return _alive and not _dying and hp > 0.0


func set_rally_path(waypoints: Array) -> void:
	rally_path = waypoints.duplicate()
	_path.clear()
	_repath_timer = 0.0
	if is_instance_valid(_rally_ring):
		_rally_ring.visible = true


func invalidate_path() -> void:
	_path.clear()
	_repath_timer = 0.0


func apply_slow(duration: float) -> void:
	slow_timer = maxf(slow_timer, duration)


func take_damage(amount: float) -> void:
	if not _alive or _dying:
		return
	var dmg: float = amount
	if team == "attacker" and GameState.selected_empire_id == "rajput" and str(def.get("role", "")) == "melee":
		dmg *= 0.85
	hp = maxf(0.0, hp - dmg)
	_update_hp_bar()
	if dmg >= 38.0:
		_spawn_float_text("-%d" % int(roundf(dmg)), Color("#FCA5A5"))
	if hp <= 0.0:
		_die_with_animation()
	elif _action_lock_timer <= 0.0:
		_play_clip("Hit_A", 0.22)


func _die_with_animation() -> void:
	_alive = false
	_dying = true
	if is_instance_valid(_hp_root):
		_hp_root.visible = false
	if is_instance_valid(_rally_ring):
		_rally_ring.visible = false
	emit_signal("died", self)
	_play_clip("Death_A" if randf() > 0.5 else "Death_B", 1.8)
	var tw: Tween = create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(self, "global_position:y", -1.4, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func():
		if is_instance_valid(self):
			queue_free()
	)


func heal(amount: float) -> void:
	if not is_alive():
		return
	hp = minf(max_hp, hp + amount)
	_update_hp_bar()
	_spawn_float_text("+%d" % int(roundf(amount)), Color("#86EFAC"))


func _spawn_float_text(txt: String, col: Color) -> void:
	if not is_instance_valid(vfx_parent):
		return
	var lbl: Label3D = Label3D.new()
	lbl.text = txt
	lbl.modulate = col
	lbl.font_size = 38
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 8
	lbl.global_position = global_position + Vector3(randf_range(-0.35, 0.35), 2.5, randf_range(-0.35, 0.35))
	vfx_parent.add_child(lbl)
	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.8, 0.72)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.72)
	tw.finished.connect(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func trigger_hero_ability() -> bool:
	if not is_hero or not is_alive() or ability_cooldown_remaining > 0.0:
		return false
	ability_cooldown_remaining = float(def.get("ability_cooldown", 13.0))
	var radius: float = float(def.get("ability_radius", 3.6))
	var power: float = float(def.get("ability_power", 200.0))
	var ab_type: String = str(def.get("ability_type", "shockwave"))
	var acol: Color = Color("#FACC15") if ab_type == "heal_rally" else Color("#FF7A18")

	Sfx.play("hero", 0.04, -4.0)
	_play_clip("Spellcast_Raise", 0.85)
	if is_instance_valid(vfx_parent):
		Vfx3D.spawn_hero_shockwave(vfx_parent, global_position, radius * TerrainBuilder3D.TILE_SIZE * 0.55, acol)

	if ab_type == "heal_rally" and unit_provider.is_valid():
		for a in unit_provider.call():
			if is_instance_valid(a) and a.is_alive() and grid_pos.distance_to(a.grid_pos) <= radius:
				a.heal(power)
				a.speed_buff_timer = 5.0
	else:
		if building_provider.is_valid():
			for b in building_provider.call():
				if is_instance_valid(b) and b.is_alive() and not b.is_trap() and grid_pos.distance_to(b.get_grid_center()) <= radius:
					b.take_damage(power)
		if enemy_unit_provider.is_valid():
			for eu in enemy_unit_provider.call():
				if is_instance_valid(eu) and eu.is_alive() and grid_pos.distance_to(eu.grid_pos) <= radius:
					eu.take_damage(power * 0.65)
		if on_shake.is_valid():
			on_shake.call(0.85, 0.35)
	return true


func _process(delta: float) -> void:
	if not is_alive():
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_action_lock_timer = maxf(0.0, _action_lock_timer - delta)
	_repath_timer = maxf(0.0, _repath_timer - delta)
	speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
	slow_timer = maxf(0.0, slow_timer - delta)
	ability_cooldown_remaining = maxf(0.0, ability_cooldown_remaining - delta)

	var eff_speed: float = speed * (1.35 if speed_buff_timer > 0.0 else 1.0) * (0.52 if slow_timer > 0.0 else 1.0)
	var moving: bool = false

	if team == "defender":
		moving = _tick_defender(delta, eff_speed)
	else:
		moving = _tick_attacker(delta, eff_speed)

	# Crowd separation so units spread naturally instead of overlapping inside one pixel!
	_apply_separation(delta)
	global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)

	if _action_lock_timer <= 0.0:
		_play_loop("Running_A" if moving else "Idle")


func _tick_defender(delta: float, eff_speed: float) -> bool:
	var foe: Unit3D = _find_nearest_enemy_unit(6.8)
	if is_instance_valid(foe):
		var d: float = grid_pos.distance_to(foe.grid_pos)
		_face_toward(foe.global_position)
		if d <= attack_range + 0.35:
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				_play_clip("1H_Melee_Attack_Slice_Diagonal", minf(0.6, attack_cooldown * 0.85))
				foe.take_damage(attack_damage)
				Sfx.play("sword", 0.14, -14.0)
			return false
		return _move_along_astar(foe.grid_pos, null, delta, eff_speed)

	# Idle patrol around Guard House / home post
	if grid_pos.distance_to(_patrol_target) <= 0.45:
		if randf() < delta * 0.45:
			_patrol_target = home_grid_pos + Vector2(randf_range(-1.8, 1.8), randf_range(-1.8, 1.8))
			_patrol_target.x = clampf(_patrol_target.x, 1.0, float(TerrainBuilder3D.GRID_SIZE) - 1.0)
			_patrol_target.y = clampf(_patrol_target.y, 1.0, float(TerrainBuilder3D.GRID_SIZE) - 1.0)
		return false
	return _move_along_astar(_patrol_target, null, delta, eff_speed * 0.55)


func _tick_attacker(delta: float, eff_speed: float) -> bool:
	# 1. Active player-drawn rally path takes top priority (bash walls blocking the arrow!)
	if rally_path.size() > 0:
		var wp: Vector2 = rally_path[0]
		if wp.distance_to(grid_pos) <= 0.42:
			rally_path.pop_front()
			if rally_path.is_empty() and is_instance_valid(_rally_ring):
				_rally_ring.visible = false
		else:
			return _try_step_or_breach(wp, delta, eff_speed)

	# 2. Fight nearby intercepting enemy defenders!
	var def_foe: Unit3D = _find_nearest_enemy_unit(2.8 if projectile_kind == "" else attack_range)
	if is_instance_valid(def_foe):
		var d: float = grid_pos.distance_to(def_foe.grid_pos)
		_face_toward(def_foe.global_position)
		if d <= attack_range + 0.35:
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				_play_clip("1H_Ranged_Shoot" if projectile_kind != "" else "1H_Melee_Attack_Slice_Diagonal", minf(0.6, attack_cooldown * 0.85))
				if projectile_kind != "" and projectile_spawner.is_valid():
					projectile_spawner.call(global_position + Vector3(0.0, 1.45, 0.0), def_foe, attack_damage, projectile_kind, 0.0, 1.0, enemy_unit_provider)
					Sfx.play("arrow", 0.12, -13.0)
				else:
					def_foe.take_damage(attack_damage)
					Sfx.play("sword", 0.14, -12.0)
			return false
		return _move_along_astar(def_foe.grid_pos, null, delta, eff_speed)

	# 3. Acquire nearest enemy building (wall-breakers prioritize walls/gates!)
	if not building_provider.is_valid():
		return false
	var target: Building3D = _find_target_building()
	if not is_instance_valid(target):
		return false
	var tg: Vector2 = target.get_grid_center()
	var dist: float = grid_pos.distance_to(tg) - float(target.size) * 0.45
	if dist <= attack_range:
		_face_toward(target.global_position)
		if _attack_timer <= 0.0:
			_attack_timer = attack_cooldown
			_attack_building(target)
		return false
	return _move_along_astar(tg, target, delta, eff_speed)


func _move_along_astar(goal_g: Vector2, ignore_bld: Building3D, delta: float, eff_speed: float) -> bool:
	if nav_grid == null:
		return _try_step_or_breach(goal_g, delta, eff_speed)
	if _path.is_empty() or _repath_timer <= 0.0:
		_path = nav_grid.find_path(grid_pos, goal_g, team == "defender", wall_multiplier > 1.0, ignore_bld)
		_repath_timer = 0.55
	if _path.is_empty():
		return false
	var nxt: Vector2 = _path[0] as Vector2
	if grid_pos.distance_to(nxt) <= 0.25:
		_path.pop_front()
		if _path.is_empty():
			return false
		nxt = _path[0] as Vector2
	return _try_step_or_breach(nxt, delta, eff_speed)


func _try_step_or_breach(dest_g: Vector2, delta: float, eff_speed: float) -> bool:
	var dir: Vector2 = (dest_g - grid_pos)
	if dir.length_squared() < 0.0001:
		return false
	var ndir: Vector2 = dir.normalized()
	var next_g: Vector2 = grid_pos + ndir * eff_speed * delta
	next_g.x = clampf(next_g.x, 0.25, float(TerrainBuilder3D.GRID_SIZE) - 0.25)
	next_g.y = clampf(next_g.y, 0.25, float(TerrainBuilder3D.GRID_SIZE) - 0.25)

	if nav_grid != null:
		var blocker: Building3D = nav_grid.get_blocker_at(int(floorf(next_g.x)), int(floorf(next_g.y)))
		if blocker != null and not (team == "defender" and blocker.building_id == "gate"):
			# STOP and smash the blocking wall/gate/building (true Castle Siege breach physics!)
			if team == "attacker":
				_face_toward(blocker.global_position)
				if _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					_attack_building(blocker)
				return false
			return false

	_face_toward(TerrainBuilder3D.grid_to_world(next_g.x, next_g.y))
	grid_pos = next_g
	return true


func _apply_separation(delta: float) -> void:
	if not unit_provider.is_valid():
		return
	var push: Vector2 = Vector2.ZERO
	var min_sep: float = 0.62 if not is_hero else 0.78
	for other in unit_provider.call():
		if other == self or not is_instance_valid(other) or not other.is_alive():
			continue
		var diff: Vector2 = grid_pos - other.grid_pos
		var d: float = diff.length()
		if d > 0.001 and d < min_sep:
			push += (diff / d) * ((min_sep - d) / min_sep)
	if push.length_squared() > 0.001:
		var cand: Vector2 = grid_pos + push.limit_length(1.2) * delta * 1.45
		cand.x = clampf(cand.x, 0.25, float(TerrainBuilder3D.GRID_SIZE) - 0.25)
		cand.y = clampf(cand.y, 0.25, float(TerrainBuilder3D.GRID_SIZE) - 0.25)
		if nav_grid == null or nav_grid.is_walkable_for(int(floorf(cand.x)), int(floorf(cand.y)), team == "defender"):
			grid_pos = cand


func _attack_building(target: Building3D) -> void:
	var atk_clip: String = "1H_Ranged_Shoot" if projectile_kind != "" else ("2H_Melee_Attack_Spin" if unit_id == "war_elephant" or unit_id == "khanda_warrior" else "1H_Melee_Attack_Slice_Diagonal")
	_play_clip(atk_clip, minf(0.65, attack_cooldown * 0.85))
	if projectile_kind != "" and projectile_spawner.is_valid():
		projectile_spawner.call(
			global_position + Vector3(0.0, 1.45, 0.0),
			target,
			attack_damage,
			projectile_kind,
			splash_radius,
			wall_multiplier,
			building_provider
		)
		Sfx.play("cannon" if projectile_kind == "fire" else "arrow", 0.12, -11.0)
	else:
		var mult: float = wall_multiplier if (target.building_id == "wall" or target.building_id == "gate") else 1.0
		target.take_damage(attack_damage * mult)
		Sfx.play("sword", 0.14, -12.0)


func _find_nearest_enemy_unit(max_range: float) -> Unit3D:
	if not enemy_unit_provider.is_valid():
		return null
	var best: Unit3D = null
	var best_d: float = max_range
	for u in enemy_unit_provider.call():
		if not is_instance_valid(u) or not u.is_alive():
			continue
		var d: float = grid_pos.distance_to(u.grid_pos)
		if d <= best_d:
			best_d = d
			best = u
	return best


func _find_target_building() -> Building3D:
	var best: Building3D = null
	var best_score: float = INF
	for b in building_provider.call():
		if not is_instance_valid(b) or not b.is_alive() or b.is_trap():
			continue
		var d: float = grid_pos.distance_to(b.get_grid_center())
		var pen: float = 0.0
		if (b.building_id == "wall" or b.building_id == "gate") and wall_multiplier <= 1.0:
			pen = 3.2
		elif (b.building_id == "wall" or b.building_id == "gate") and wall_multiplier > 1.0:
			pen = -1.6
		if d + pen < best_score:
			best_score = d + pen
			best = b
	return best


func _play_loop(clip: String) -> void:
	if not is_instance_valid(_anim_player):
		return
	if _anim_player.has_animation(clip):
		var anim: Animation = _anim_player.get_animation(clip)
		if anim != null and anim.loop_mode != Animation.LOOP_LINEAR:
			anim.loop_mode = Animation.LOOP_LINEAR
		if _anim_player.current_animation != clip:
			_anim_player.play(clip, 0.16)


func _play_clip(clip: String, lock_sec: float) -> void:
	if not is_instance_valid(_anim_player):
		return
	if _anim_player.has_animation(clip):
		var anim: Animation = _anim_player.get_animation(clip)
		if anim != null:
			anim.loop_mode = Animation.LOOP_NONE
		_anim_player.play(clip, 0.08)
		_action_lock_timer = lock_sec


func _face_toward(world_pt: Vector3) -> void:
	var p: Vector3 = world_pt
	p.y = global_position.y
	if p.distance_squared_to(global_position) > 0.001:
		_visual.look_at(p, Vector3.UP)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	_model_holder = Node3D.new()
	_model_holder.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_visual.add_child(_model_holder)

	var ps: PackedScene = GameData.get_model_scene(unit_id)
	var sc: float = 0.78
	if ps == null:
		var rel: String = "characters/Knight.glb"
		var role: String = str(def.get("role", "melee"))
		if team == "defender":
			rel = "characters/Knight.glb"
			sc = 0.72
		elif is_hero:
			rel = "characters/Mage.glb" if (unit_id == "hero_gupta" or unit_id == "hero_byzantine" or unit_id == "hero_persian") else "characters/Knight.glb"
			sc = 1.08
		elif unit_id == "war_elephant":
			rel = "characters/Barbarian.glb"
			sc = 1.2
		elif role == "ranged" or unit_id == "rocket_cart":
			rel = "characters/Rogue_Hooded.glb"
			sc = 0.76
		elif unit_id == "mavala" or unit_id == "khanda_warrior" or unit_id == "twin_blade":
			rel = "characters/Barbarian.glb"
			sc = 0.82
		ps = GameData.get_kaykit(rel)

	if ps != null:
		var inst: Node = ps.instantiate()
		_model_holder.scale = Vector3(sc, sc, sc)
		_model_holder.add_child(inst)
		var aps: Array = inst.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			_anim_player = aps[0] as AnimationPlayer
			_play_loop("Idle")

	# Crimson ring under enemy garrison defenders so players immediately distinguish teams!
	if team == "defender":
		var dr: MeshInstance3D = MeshInstance3D.new()
		var dtm: TorusMesh = TorusMesh.new()
		dtm.inner_radius = 0.56
		dtm.outer_radius = 0.72
		dr.mesh = dtm
		dr.position = Vector3(0.0, 0.08, 0.0)
		var dm: StandardMaterial3D = StandardMaterial3D.new()
		dm.albedo_color = Color("#EF4444")
		dm.emission_enabled = true
		dm.emission = Color("#EF4444")
		dm.emission_energy_multiplier = 2.0
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dr.material_override = dm
		add_child(dr)

	if is_hero:
		var hr: MeshInstance3D = MeshInstance3D.new()
		var htm: TorusMesh = TorusMesh.new()
		htm.inner_radius = 0.75
		htm.outer_radius = 0.94
		hr.mesh = htm
		hr.position = Vector3(0.0, 0.09, 0.0)
		var hm: StandardMaterial3D = StandardMaterial3D.new()
		hm.albedo_color = Color("#FACC15")
		hm.emission_enabled = true
		hm.emission = Color("#FACC15")
		hm.emission_energy_multiplier = 2.4
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hr.material_override = hm
		add_child(hr)

	_rally_ring = MeshInstance3D.new()
	var rtm: TorusMesh = TorusMesh.new()
	rtm.inner_radius = 0.62 if not is_hero else 0.98
	rtm.outer_radius = 0.78 if not is_hero else 1.15
	_rally_ring.mesh = rtm
	_rally_ring.position = Vector3(0.0, 0.1, 0.0)
	var rm: StandardMaterial3D = StandardMaterial3D.new()
	rm.albedo_color = Color("#38BDF8")
	rm.emission_enabled = true
	rm.emission = Color("#38BDF8")
	rm.emission_energy_multiplier = 2.8
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rally_ring.material_override = rm
	_rally_ring.visible = false
	add_child(_rally_ring)

	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0.0, 3.1 if is_hero or unit_id == "war_elephant" else 2.25, 0.0)
	_hp_root.visible = false
	add_child(_hp_root)

	var bg: MeshInstance3D = MeshInstance3D.new()
	var bgm: BoxMesh = BoxMesh.new()
	bgm.size = Vector3(0.95, 0.13, 0.06)
	bg.mesh = bgm
	var bgm_mat: StandardMaterial3D = StandardMaterial3D.new()
	bgm_mat.albedo_color = Color(0.05, 0.05, 0.05)
	bgm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgm_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_root.add_child(bg)

	_hp_fill = MeshInstance3D.new()
	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(0.9, 0.09, 0.08)
	_hp_fill.mesh = fm
	_hp_fill.position = Vector3(0.0, 0.0, 0.01)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.albedo_color = Color("#EF4444") if team == "defender" else Color("#38BDF8")
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill.material_override = fmat
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_root.add_child(_hp_fill)


func _update_hp_bar() -> void:
	if not is_instance_valid(_hp_root):
		return
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	_hp_root.visible = (ratio < 0.999 and _alive)
	if is_instance_valid(_hp_fill):
		_hp_fill.scale.x = maxf(0.01, ratio)
		_hp_fill.position.x = -(0.9 * (1.0 - ratio)) * 0.5
