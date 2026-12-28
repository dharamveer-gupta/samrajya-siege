class_name Unit3D
extends Node3D

## High-FPS Castle Siege Unit Physics, Mounted Rigs & Smart Role AI:
## - Static shared meshes/materials for rings, HP bars & dust puffs (near-zero allocation on deploy!)
## - Budgeted flat-array A* pathfinding + staggered repathing + half-rate crowd separation
## - Capped active floating damage texts & dust puffs to prevent rapid-deploy frame drops

signal died(unit: Unit3D)

const MAX_ACTIVE_FLOATS: int = 10
const MAX_ACTIVE_DUST: int = 10

static var _active_floats: int = 0
static var _active_dust: int = 0
static var _shared_cache_ready: bool = false
static var _hp_bg_mesh: BoxMesh
static var _hp_bg_mat: StandardMaterial3D
static var _hp_fill_mesh: BoxMesh
static var _hp_atk_mat: StandardMaterial3D
static var _hp_def_mat: StandardMaterial3D
static var _def_ring_mat: StandardMaterial3D
static var _hero_ring_mat: StandardMaterial3D
static var _rally_ring_mat: StandardMaterial3D
static var _dust_mesh: SphereMesh
static var _dust_mat: StandardMaterial3D
static var _ring_meshes: Dictionary = {}

var unit_id: String = "swordsman"
var team: String = "attacker"
var def: Dictionary = {}
var role: String = "melee"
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
var locked_target: Building3D = null
var speed_buff_timer: float = 0.0
var slow_timer: float = 0.0
var ability_cooldown_remaining: float = 0.0

var _visual: Node3D
var _model_holder: Node3D
var _rally_ring: MeshInstance3D = null
var _hp_fill: MeshInstance3D = null
var _hp_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _mount_anims: Array = []
var _rig_style: String = "foot"
var _empire_id: String = "gupta"
var _bar_height: float = 2.35

var _path: Array = []
var _repath_timer: float = 0.0
var _attack_timer: float = 0.0
var _action_lock_timer: float = 0.0
var _lunge_timer: float = 0.0
var _bob_phase: float = 0.0
var _dust_timer: float = 0.0
var _sep_flip: int = 0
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


static func _ensure_shared_cache() -> void:
	if _shared_cache_ready:
		return
	_shared_cache_ready = true

	_hp_bg_mesh = BoxMesh.new()
	_hp_bg_mesh.size = Vector3(0.95, 0.13, 0.06)
	_hp_bg_mat = StandardMaterial3D.new()
	_hp_bg_mat.albedo_color = Color(0.05, 0.05, 0.05)
	_hp_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_hp_fill_mesh = BoxMesh.new()
	_hp_fill_mesh.size = Vector3(0.9, 0.09, 0.08)
	_hp_atk_mat = StandardMaterial3D.new()
	_hp_atk_mat.albedo_color = Color("#38BDF8")
	_hp_atk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_def_mat = StandardMaterial3D.new()
	_hp_def_mat.albedo_color = Color("#EF4444")
	_hp_def_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_def_ring_mat = StandardMaterial3D.new()
	_def_ring_mat.albedo_color = Color("#EF4444")
	_def_ring_mat.emission_enabled = true
	_def_ring_mat.emission = Color("#EF4444")
	_def_ring_mat.emission_energy_multiplier = 1.9
	_def_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_hero_ring_mat = StandardMaterial3D.new()
	_hero_ring_mat.albedo_color = Color("#FACC15")
	_hero_ring_mat.emission_enabled = true
	_hero_ring_mat.emission = Color("#FACC15")
	_hero_ring_mat.emission_energy_multiplier = 2.2
	_hero_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_rally_ring_mat = StandardMaterial3D.new()
	_rally_ring_mat.albedo_color = Color("#38BDF8")
	_rally_ring_mat.emission_enabled = true
	_rally_ring_mat.emission = Color("#38BDF8")
	_rally_ring_mat.emission_energy_multiplier = 2.5
	_rally_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_dust_mesh = SphereMesh.new()
	_dust_mesh.radius = 0.18
	_dust_mesh.height = 0.25
	_dust_mesh.radial_segments = 5
	_dust_mesh.rings = 3
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.albedo_color = Color(0.84, 0.77, 0.62, 0.42)
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


static func _get_ring_mesh(inner_r: float, outer_r: float) -> TorusMesh:
	var key: String = "%.2f_%.2f" % [inner_r, outer_r]
	if _ring_meshes.has(key):
		return _ring_meshes[key] as TorusMesh
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 18
	tm.ring_segments = 5
	_ring_meshes[key] = tm
	return tm


func setup(p_unit_id: String, p_grid_pos: Vector2, p_empire_id: String, p_team: String = "attacker") -> void:
	_ensure_shared_cache()
	unit_id = p_unit_id
	team = p_team
	_empire_id = p_empire_id
	def = GameData.get_unit(p_unit_id)
	role = str(def.get("role", "melee"))
	is_hero = bool(def.get("is_hero", false)) and team == "attacker"
	max_hp = float(def.get("hp", 120.0)) * (0.72 if team == "defender" else 1.0)
	hp = max_hp
	speed = float(def.get("speed", 2.0))
	attack_damage = float(def.get("damage", 20.0)) * (0.68 if team == "defender" else 1.0)
	if team == "attacker" and p_empire_id == "kuru_indraprastha" and role == "ranged":
		attack_damage *= 1.15
	attack_range = float(def.get("attack_range", 0.95))
	attack_cooldown = float(def.get("attack_cooldown", 0.9))
	wall_multiplier = float(def.get("wall_multiplier", 1.0))
	splash_radius = float(def.get("splash_radius", 0.0))
	projectile_kind = str(def.get("projectile", ""))

	if team == "attacker":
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
	_bob_phase = randf() * TAU
	_sep_flip = randi() & 1
	_repath_timer = randf_range(0.05, 0.30)  # stagger initial A* searches!
	global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
	_build_visual()

	_visual.scale = Vector3(0.32, 0.32, 0.32)
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_grid_center() -> Vector2:
	return grid_pos


func is_alive() -> bool:
	return _alive and not _dying and hp > 0.0


func set_rally_path(waypoints: Array, target_bld: Building3D = null) -> void:
	rally_path = waypoints.duplicate()
	locked_target = target_bld
	_path.clear()
	_repath_timer = randf_range(0.0, 0.18)
	if is_instance_valid(_rally_ring):
		_rally_ring.visible = true


func invalidate_path() -> void:
	_path.clear()
	_repath_timer = randf_range(0.02, 0.38)


func apply_slow(duration: float) -> void:
	slow_timer = maxf(slow_timer, duration)


func take_damage(amount: float) -> void:
	if not _alive or _dying:
		return
	var dmg: float = amount
	if team == "attacker" and GameState.selected_empire_id == "rajput" and role == "melee":
		dmg *= 0.85
	hp = maxf(0.0, hp - dmg)
	_update_hp_bar()
	if dmg >= 42.0:
		_spawn_float_text("-%d" % int(roundf(dmg)), Color("#FCA5A5"))
	if hp <= 0.0:
		_die_with_animation()
	elif _action_lock_timer <= 0.0 and _rig_style == "foot":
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
	_play_mount_clip("AnimalArmature|Death", false)
	if _rig_style == "elephant" or _rig_style == "ram" or _rig_style == "cannon":
		var rtw: Tween = create_tween()
		rtw.tween_property(_model_holder, "rotation:z", 0.48, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tw: Tween = create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(self, "global_position:y", -1.45, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
	if not is_instance_valid(vfx_parent) or _active_floats >= MAX_ACTIVE_FLOATS:
		return
	_active_floats += 1
	var lbl: Label3D = Label3D.new()
	lbl.text = txt
	lbl.modulate = col
	lbl.font_size = 38
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 8
	vfx_parent.add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.35, 0.35), _bar_height + 0.3, randf_range(-0.35, 0.35))
	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.65, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.finished.connect(func():
		_active_floats = maxi(0, _active_floats - 1)
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _spawn_dust_puff() -> void:
	if not is_instance_valid(vfx_parent) or _active_dust >= MAX_ACTIVE_DUST:
		return
	_active_dust += 1
	var p: MeshInstance3D = MeshInstance3D.new()
	p.mesh = _dust_mesh
	p.material_override = _dust_mat
	var sc0: float = 1.25 if (_rig_style == "elephant" or _rig_style == "ram") else 0.9
	p.scale = Vector3(sc0, sc0, sc0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var back: Vector3 = _visual.global_transform.basis.z * 0.55
	vfx_parent.add_child(p)
	p.global_position = global_position + back + Vector3(randf_range(-0.22, 0.22), 0.16, randf_range(-0.22, 0.22))
	var tw: Tween = p.create_tween()
	tw.set_parallel(true)
	tw.tween_property(p, "scale", Vector3(sc0 * 1.9, sc0 * 1.35, sc0 * 1.9), 0.38)
	tw.tween_property(p, "global_position:y", 0.62, 0.38)
	tw.finished.connect(func():
		_active_dust = maxi(0, _active_dust - 1)
		if is_instance_valid(p):
			p.queue_free()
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
			for b in (building_provider.call() as Array).duplicate():
				if is_instance_valid(b) and b.is_alive() and not b.is_trap() and grid_pos.distance_to(b.get_grid_center()) <= radius:
					b.take_damage(power)
		if enemy_unit_provider.is_valid():
			for eu in (enemy_unit_provider.call() as Array).duplicate():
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
	_lunge_timer = maxf(0.0, _lunge_timer - delta)
	_repath_timer = maxf(0.0, _repath_timer - delta)
	_dust_timer = maxf(0.0, _dust_timer - delta)
	speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
	slow_timer = maxf(0.0, slow_timer - delta)
	ability_cooldown_remaining = maxf(0.0, ability_cooldown_remaining - delta)

	if is_instance_valid(locked_target) and not locked_target.is_alive():
		locked_target = null
		if is_instance_valid(_rally_ring) and rally_path.is_empty():
			_rally_ring.visible = false

	var eff_speed: float = speed * (1.35 if speed_buff_timer > 0.0 else 1.0) * (0.52 if slow_timer > 0.0 else 1.0)
	var moving: bool = false

	if team == "defender":
		moving = _tick_defender(delta, eff_speed)
	else:
		moving = _tick_attacker(delta, eff_speed)

	# Compute crowd separation every other frame for smooth large-army FPS
	_sep_flip = 1 - _sep_flip
	if _sep_flip == 0:
		_apply_separation(delta * 2.0)
	global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
	_update_locomotion_visuals(delta, moving, eff_speed)


func _update_locomotion_visuals(delta: float, moving: bool, eff_speed: float) -> void:
	if moving and (_rig_style == "cavalry" or _rig_style == "elephant" or _rig_style == "chariot" or _rig_style == "ram"):
		if _dust_timer <= 0.0:
			_dust_timer = 0.36 if _rig_style == "cavalry" or _rig_style == "chariot" else 0.52
			_spawn_dust_puff()

	if _action_lock_timer <= 0.0:
		if _rig_style == "cavalry" or _rig_style == "chariot" or _rig_style == "elephant":
			_play_loop("Idle")
		else:
			_play_loop("Running_A" if moving else "Idle")

	if _mount_anims.size() > 0:
		var mclip: String = "AnimalArmature|Idle"
		if moving:
			mclip = "AnimalArmature|Gallop" if eff_speed >= 2.0 else "AnimalArmature|Walk"
		if _lunge_timer <= 0.0:
			_play_mount_clip(mclip, true)

	_model_holder.position = Vector3.ZERO
	_model_holder.rotation = Vector3(0.0, PI, 0.0)
	if moving:
		_bob_phase += delta * (6.2 if _rig_style == "elephant" else (9.0 if _rig_style == "ram" else 11.0))
		if _rig_style == "elephant":
			_model_holder.position.y = absf(sin(_bob_phase)) * 0.14
			_model_holder.rotation.z = sin(_bob_phase) * 0.045
		elif _rig_style == "ram" or _rig_style == "cannon":
			_model_holder.position.y = absf(sin(_bob_phase)) * 0.06
			_model_holder.rotation.z = sin(_bob_phase * 0.8) * 0.025
		elif _rig_style == "chariot":
			_model_holder.position.y = absf(sin(_bob_phase)) * 0.07
	if _lunge_timer > 0.0:
		var amt: float = sin((_lunge_timer / 0.28) * PI)
		if _rig_style == "ram":
			_model_holder.position.z = -amt * 0.58
		elif _rig_style == "elephant":
			_model_holder.rotation.x = amt * 0.16
		elif _rig_style == "cannon":
			_model_holder.position.z = amt * 0.36


func _tick_defender(delta: float, eff_speed: float) -> bool:
	var foe: Unit3D = _find_nearest_enemy_unit(6.8)
	if is_instance_valid(foe):
		var d: float = grid_pos.distance_to(foe.grid_pos)
		_face_toward(foe.global_position)
		if d <= attack_range + 0.35:
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				_play_clip("1H_Ranged_Shoot" if projectile_kind != "" else "1H_Melee_Attack_Slice_Diagonal", minf(0.6, attack_cooldown * 0.85))
				if projectile_kind != "" and projectile_spawner.is_valid():
					projectile_spawner.call(global_position + Vector3(0.0, 1.45, 0.0), foe, attack_damage, projectile_kind, 0.0, 1.0, enemy_unit_provider)
					Sfx.play("cannon" if projectile_kind == "musket" else "arrow", 0.25, -14.0)
				else:
					foe.take_damage(attack_damage)
					_lunge_timer = 0.24
					_play_mount_clip("AnimalArmature|Attack_Headbutt", false)
					Sfx.play("sword", 0.14, -14.0)
			return false
		return _move_along_astar(foe.grid_pos, null, delta, eff_speed)

	if grid_pos.distance_to(_patrol_target) <= 0.45:
		if randf() < delta * 0.45:
			_patrol_target = home_grid_pos + Vector2(randf_range(-1.8, 1.8), randf_range(-1.8, 1.8))
			_patrol_target.x = clampf(_patrol_target.x, 1.0, float(TerrainBuilder3D.GRID_SIZE) - 1.0)
			_patrol_target.y = clampf(_patrol_target.y, 1.0, float(TerrainBuilder3D.GRID_SIZE) - 1.0)
		return false
	return _move_along_astar(_patrol_target, null, delta, eff_speed * 0.55)


func _tick_attacker(delta: float, eff_speed: float) -> bool:
	if rally_path.size() > 0:
		var wp: Vector2 = rally_path[0]
		if wp.distance_to(grid_pos) <= 0.55 or (is_instance_valid(locked_target) and grid_pos.distance_to(locked_target.get_grid_center()) - float(locked_target.size) * 0.45 <= attack_range):
			rally_path.pop_front()
			if rally_path.is_empty() and not is_instance_valid(locked_target) and is_instance_valid(_rally_ring):
				_rally_ring.visible = false
		else:
			return _try_step_or_breach(wp, delta, eff_speed)

	if is_instance_valid(locked_target) and locked_target.is_alive():
		var ltg: Vector2 = locked_target.get_grid_center()
		var ldist: float = grid_pos.distance_to(ltg) - float(locked_target.size) * 0.45
		if ldist <= attack_range:
			_face_toward(locked_target.global_position)
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				_attack_building(locked_target)
			return false
		return _move_along_astar(ltg, locked_target, delta, eff_speed)

	if unit_id != "ram":
		var aggro: float = attack_range if projectile_kind != "" else (2.4 if role == "cavalry" else 3.0)
		var def_foe: Unit3D = _find_nearest_enemy_unit(aggro)
		if is_instance_valid(def_foe):
			var d: float = grid_pos.distance_to(def_foe.grid_pos)
			_face_toward(def_foe.global_position)
			if d <= attack_range + 0.35:
				if _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					_play_clip("1H_Ranged_Shoot" if projectile_kind != "" else "1H_Melee_Attack_Slice_Diagonal", minf(0.6, attack_cooldown * 0.85))
					if projectile_kind != "" and projectile_spawner.is_valid():
						var h_off: float = 2.6 if _rig_style == "elephant" else 1.5
						projectile_spawner.call(global_position + Vector3(0.0, h_off, 0.0), def_foe, attack_damage, projectile_kind, 0.0, 1.0, enemy_unit_provider)
						Sfx.play("arrow", 0.12, -13.0)
					else:
						def_foe.take_damage(attack_damage)
						_lunge_timer = 0.24
						_play_mount_clip("AnimalArmature|Attack_Headbutt", false)
						Sfx.play("sword", 0.14, -12.0)
				return false
			return _move_along_astar(def_foe.grid_pos, null, delta, eff_speed)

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
	if (_path.is_empty() or _repath_timer <= 0.0) and nav_grid.consume_budget():
		_path = nav_grid.find_path(grid_pos, goal_g, team == "defender", wall_multiplier > 1.0, ignore_bld)
		_repath_timer = randf_range(0.70, 1.15)
	if _path.is_empty():
		return _try_step_or_breach(goal_g, delta, eff_speed)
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
	var min_sep: float = 0.85 if (_rig_style == "elephant" or _rig_style == "ram" or _rig_style == "chariot") else (0.76 if is_hero or _rig_style == "cavalry" else 0.58)
	var min_sep_sq: float = min_sep * min_sep
	for other in unit_provider.call():
		if other == self or not is_instance_valid(other) or not other.is_alive():
			continue
		var diff: Vector2 = grid_pos - other.grid_pos
		var d2: float = diff.length_squared()
		if d2 > 0.0001 and d2 < min_sep_sq:
			var d: float = sqrt(d2)
			push += (diff / d) * ((min_sep - d) / min_sep)
	if push.length_squared() > 0.001:
		var cand: Vector2 = grid_pos + push.limit_length(1.2) * delta * 1.45
		cand.x = clampf(cand.x, 0.25, float(TerrainBuilder3D.GRID_SIZE) - 0.25)
		cand.y = clampf(cand.y, 0.25, float(TerrainBuilder3D.GRID_SIZE) - 0.25)
		if nav_grid == null or nav_grid.is_walkable_for(int(floorf(cand.x)), int(floorf(cand.y)), team == "defender"):
			grid_pos = cand


func _attack_building(target: Building3D) -> void:
	var atk_clip: String = "1H_Ranged_Shoot" if (projectile_kind != "" or _rig_style == "elephant" or _rig_style == "chariot") else ("2H_Melee_Attack_Spin" if unit_id == "khanda_warrior" else "1H_Melee_Attack_Slice_Diagonal")
	_play_clip(atk_clip, minf(0.62, attack_cooldown * 0.85))
	if _rig_style == "ram" or _rig_style == "elephant" or _rig_style == "cannon":
		_lunge_timer = 0.28
	if _rig_style == "cavalry":
		_play_mount_clip("AnimalArmature|Attack_Headbutt", false)

	if projectile_kind != "" and projectile_spawner.is_valid():
		var h_off: float = 1.65 if _rig_style == "cannon" else 1.45
		var origin: Vector3 = global_position + Vector3(0.0, h_off, 0.0)
		projectile_spawner.call(origin, target, attack_damage, projectile_kind, splash_radius, wall_multiplier, building_provider)
		if _rig_style == "cannon" and is_instance_valid(vfx_parent):
			Vfx3D.spawn_fire_burst(vfx_parent, origin + (-_visual.global_transform.basis.z * 0.7), 0.55)
		Sfx.play("cannon" if projectile_kind == "fire" else "arrow", 0.12, -11.0)
	else:
		var mult: float = wall_multiplier if (target.building_id == "wall" or target.building_id == "gate") else 1.0
		target.take_damage(attack_damage * mult)
		if _rig_style == "elephant" or _rig_style == "ram":
			if is_instance_valid(vfx_parent):
				Vfx3D.spawn_rubble_burst(vfx_parent, target.global_position + Vector3(0.0, 0.8, 0.0), Color("#D6C7A8"), false)
			if on_shake.is_valid():
				on_shake.call(0.24, 0.11)
		Sfx.play("collapse" if (_rig_style == "ram" or _rig_style == "elephant") else "sword", 0.14, -12.0)


func _find_nearest_enemy_unit(max_range: float) -> Unit3D:
	if not enemy_unit_provider.is_valid():
		return null
	var best: Unit3D = null
	var best_d2: float = max_range * max_range
	for u in enemy_unit_provider.call():
		if not is_instance_valid(u) or not u.is_alive():
			continue
		var d2: float = grid_pos.distance_squared_to(u.grid_pos)
		if d2 <= best_d2:
			best_d2 = d2
			best = u
	return best


func _find_target_building() -> Building3D:
	var best: Building3D = null
	var best_score: float = INF
	var is_wall_breaker: bool = (unit_id == "ram" or unit_id == "war_elephant")
	var is_raider: bool = (role == "cavalry")
	var is_ranged: bool = (projectile_kind != "")

	for b in building_provider.call():
		if not is_instance_valid(b) or not b.is_alive() or b.is_trap():
			continue
		var bid: String = b.building_id
		var is_wall: bool = (bid == "wall" or bid == "gate")
		var d: float = grid_pos.distance_to(b.get_grid_center())
		var bias: float = 0.0

		if is_wall_breaker:
			if bid == "gate":
				bias = -4.6
			elif bid == "wall":
				bias = -3.8
			elif bid == "archer_tower" or bid == "cannon_tower" or bid == "fire_tower":
				bias = -1.2
		elif is_raider:
			if bid == "archer_tower" or bid == "cannon_tower" or bid == "fire_tower" or bid == "gold_mint":
				bias = -3.4
			elif bid == "keep":
				bias = -1.5
			elif is_wall:
				bias = 5.0
		elif is_ranged:
			if is_wall:
				bias = 8.5
			elif bid == "archer_tower" or bid == "cannon_tower" or bid == "fire_tower":
				bias = -1.6
		else:
			if is_wall:
				bias = 3.8
			elif bid == "guard_house":
				bias = -0.8

		if d + bias < best_score:
			best_score = d + bias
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


func _play_mount_clip(clip: String, loop_clip: bool) -> void:
	for mp in _mount_anims:
		if not is_instance_valid(mp):
			continue
		var ap: AnimationPlayer = mp as AnimationPlayer
		if ap.has_animation(clip):
			var anim: Animation = ap.get_animation(clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR if loop_clip else Animation.LOOP_NONE
			if not loop_clip or ap.current_animation != clip:
				ap.play(clip, 0.14)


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

	var rig: Dictionary = SiegeModels3D.build_unit_rig(_model_holder, unit_id, def, _empire_id, team, is_hero)
	_anim_player = rig.get("rider_anim", null)
	_mount_anims = rig.get("mount_anims", [])
	_rig_style = str(rig.get("style", "foot"))
	_bar_height = float(rig.get("bar_height", 2.35))
	_play_loop("Idle")
	_play_mount_clip("AnimalArmature|Idle", true)

	if team == "defender":
		var dr: MeshInstance3D = MeshInstance3D.new()
		dr.mesh = _get_ring_mesh(0.56, 0.72)
		dr.position = Vector3(0.0, 0.07, 0.0)
		dr.material_override = _def_ring_mat
		dr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dr)

	if is_hero:
		var hr: MeshInstance3D = MeshInstance3D.new()
		var ir: float = 0.85 if _rig_style == "cavalry" else 0.72
		hr.mesh = _get_ring_mesh(ir, ir + 0.18)
		hr.position = Vector3(0.0, 0.08, 0.0)
		hr.material_override = _hero_ring_mat
		hr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hr)

	_rally_ring = MeshInstance3D.new()
	var base_r: float = 1.08 if (_rig_style == "elephant" or _rig_style == "ram" or _rig_style == "chariot") else (0.95 if is_hero or _rig_style == "cavalry" else 0.62)
	_rally_ring.mesh = _get_ring_mesh(base_r, base_r + 0.17)
	_rally_ring.position = Vector3(0.0, 0.09, 0.0)
	_rally_ring.material_override = _rally_ring_mat
	_rally_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rally_ring.visible = false
	add_child(_rally_ring)

	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0.0, _bar_height, 0.0)
	_hp_root.visible = false
	add_child(_hp_root)

	var bg: MeshInstance3D = MeshInstance3D.new()
	bg.mesh = _hp_bg_mesh
	bg.material_override = _hp_bg_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_root.add_child(bg)

	_hp_fill = MeshInstance3D.new()
	_hp_fill.mesh = _hp_fill_mesh
	_hp_fill.position = Vector3(0.0, 0.0, 0.01)
	_hp_fill.material_override = _hp_def_mat if team == "defender" else _hp_atk_mat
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
