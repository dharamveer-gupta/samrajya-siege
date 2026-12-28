class_name Unit3D
extends Node3D

## REAL RIGGED, SKELETAL-ANIMATED 3D characters powered by KayKit CC0 GLB models (76 clips!):
## - Knight.glb, Barbarian.glb, Rogue_Hooded.glb, Mage.glb
## - Plays Idle, Running_A, 1H/2H Melee Attacks, 1H_Ranged_Shoot, Spellcast_Raise, Death_A/B!
## - Supports knockback flinch, fallen death physics, glowing Hero gold ring & blue rally ring!
## - Also automatically loads any custom override in res://assets/models/<unit_id>.glb!

signal died(unit: Unit3D)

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
var rally_path: Array = []
var speed_buff_timer: float = 0.0
var ability_cooldown_remaining: float = 0.0

var _visual: Node3D
var _model_holder: Node3D
var _rally_ring: MeshInstance3D = null
var _hp_fill: MeshInstance3D = null
var _hp_root: Node3D = null
var _anim_player: AnimationPlayer = null

var _attack_timer: float = 0.0
var _action_lock_timer: float = 0.0
var _alive: bool = true
var _dying: bool = false

var building_provider: Callable
var unit_provider: Callable
var projectile_spawner: Callable
var on_shake: Callable
var vfx_parent: Node3D = null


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
	global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
	_build_visual()

	# Crisp spawn bounce!
	_visual.scale = Vector3(0.2, 0.2, 0.2)
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_grid_center() -> Vector2:
	return grid_pos


func is_alive() -> bool:
	return _alive and not _dying and hp > 0.0


func set_rally_path(waypoints: Array) -> void:
	rally_path = waypoints.duplicate()
	if is_instance_valid(_rally_ring):
		_rally_ring.visible = true


func take_damage(amount: float) -> void:
	if not _alive or _dying:
		return
	var dmg: float = amount
	if GameState.selected_empire_id == "rajput" and str(def.get("role", "")) == "melee":
		dmg *= 0.85
	hp = maxf(0.0, hp - dmg)
	_update_hp_bar()
	if hp <= 0.0:
		_die_with_animation()
	elif _action_lock_timer <= 0.0:
		_play_clip("Hit_A", 0.25)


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
	tw.tween_interval(1.3)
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


func trigger_hero_ability() -> bool:
	if not is_hero or not is_alive() or ability_cooldown_remaining > 0.0:
		return false
	ability_cooldown_remaining = float(def.get("ability_cooldown", 13.0))
	var radius: float = float(def.get("ability_radius", 3.6))
	var power: float = float(def.get("ability_power", 200.0))
	var ab_type: String = str(def.get("ability_type", "shockwave"))
	var acol: Color = Color("#FACC15") if ab_type == "heal_rally" else Color("#FF7A18")

	_play_clip("Spellcast_Raise", 0.85)
	if is_instance_valid(vfx_parent):
		Vfx3D.spawn_hero_shockwave(vfx_parent, global_position, radius * TerrainBuilder3D.TILE_SIZE * 0.55, acol)

	if ab_type == "heal_rally" and unit_provider.is_valid():
		for a in unit_provider.call():
			if is_instance_valid(a) and a.is_alive():
				if grid_pos.distance_to(a.grid_pos) <= radius:
					a.heal(power)
					a.speed_buff_timer = 5.0
	elif building_provider.is_valid():
		for b in building_provider.call():
			if is_instance_valid(b) and b.is_alive():
				if grid_pos.distance_to(b.get_grid_center()) <= radius:
					b.take_damage(power)
		if on_shake.is_valid():
			on_shake.call(0.85, 0.35)
	return true


func _process(delta: float) -> void:
	if not is_alive():
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_action_lock_timer = maxf(0.0, _action_lock_timer - delta)
	speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
	ability_cooldown_remaining = maxf(0.0, ability_cooldown_remaining - delta)

	var moving: bool = false
	var eff_speed: float = speed * (1.35 if speed_buff_timer > 0.0 else 1.0)

	if rally_path.size() > 0:
		var wp: Vector2 = rally_path[0]
		var to_wp: Vector2 = wp - grid_pos
		if to_wp.length() <= 0.36:
			rally_path.pop_front()
			if rally_path.is_empty() and is_instance_valid(_rally_ring):
				_rally_ring.visible = false
		else:
			grid_pos += to_wp.normalized() * eff_speed * delta
			grid_pos.x = clampf(grid_pos.x, 0.2, float(TerrainBuilder3D.GRID_SIZE) - 0.2)
			grid_pos.y = clampf(grid_pos.y, 0.2, float(TerrainBuilder3D.GRID_SIZE) - 0.2)
			var dest_w: Vector3 = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
			_face_toward(dest_w)
			global_position = dest_w
			moving = true
	elif building_provider.is_valid():
		var target: Building3D = _find_target()
		if is_instance_valid(target):
			var tg: Vector2 = target.get_grid_center()
			var dist: float = grid_pos.distance_to(tg) - float(target.size) * 0.42
			_face_toward(target.global_position)
			if dist <= attack_range:
				if _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					var atk_clip: String = "1H_Ranged_Shoot" if projectile_kind != "" else ("2H_Melee_Attack_Spin" if unit_id == "war_elephant" or unit_id == "khanda_warrior" else "1H_Melee_Attack_Slice_Diagonal")
					_play_clip(atk_clip, minf(0.65, attack_cooldown * 0.85))
					_perform_attack(target)
			else:
				grid_pos += (tg - grid_pos).normalized() * eff_speed * delta
				global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
				moving = true

	if _action_lock_timer <= 0.0:
		_play_loop("Running_A" if moving else "Idle")


func _play_loop(clip: String) -> void:
	if not is_instance_valid(_anim_player):
		return
	if _anim_player.has_animation(clip) and _anim_player.current_animation != clip:
		_anim_player.play(clip, 0.16)


func _play_clip(clip: String, lock_sec: float) -> void:
	if not is_instance_valid(_anim_player):
		return
	if _anim_player.has_animation(clip):
		_anim_player.play(clip, 0.08)
		_action_lock_timer = lock_sec


func _face_toward(world_pt: Vector3) -> void:
	var p: Vector3 = world_pt
	p.y = global_position.y
	if p.distance_squared_to(global_position) > 0.001:
		_visual.look_at(p, Vector3.UP)


func _find_target() -> Building3D:
	var best: Building3D = null
	var best_score: float = INF
	for b in building_provider.call():
		if not is_instance_valid(b) or not b.is_alive():
			continue
		var d: float = grid_pos.distance_to(b.get_grid_center())
		var pen: float = 0.0
		if b.building_id == "wall" and wall_multiplier <= 1.0:
			pen = 2.6
		elif b.building_id == "wall" and wall_multiplier > 1.0:
			pen = -1.2
		if d + pen < best_score:
			best_score = d + pen
			best = b
	return best


func _perform_attack(target: Building3D) -> void:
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
	else:
		var mult: float = wall_multiplier if target.building_id == "wall" else 1.0
		target.take_damage(attack_damage * mult)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	_model_holder = Node3D.new()
	# KayKit GLBs face +Z; rotate 180° Y so look_at(-Z) always faces enemies!
	_model_holder.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_visual.add_child(_model_holder)

	var ps: PackedScene = GameData.get_model_scene(unit_id)
	var sc: float = 0.78
	if ps == null:
		var rel: String = "characters/Knight.glb"
		var role: String = str(def.get("role", "melee"))
		if is_hero:
			rel = "characters/Mage.glb" if (unit_id == "hero_gupta" or unit_id == "hero_byzantine" or unit_id == "hero_persian") else "characters/Knight.glb"
			sc = 1.08
		elif unit_id == "war_elephant":
			rel = "characters/Barbarian.glb"
			sc = 1.24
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

	# Glowing gold ring for Heroes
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

	# Glowing sky-blue rally ring when steered by player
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

	# Compact HP bar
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
	fmat.albedo_color = Color("#38BDF8")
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
