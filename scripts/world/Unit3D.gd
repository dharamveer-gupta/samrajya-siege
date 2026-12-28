class_name Unit3D
extends Node3D

## Articulated animated 3D warrior, archer, mounted royal warhorse cavalry/Hero,
## Gaja War Elephant (with tusks, crimson caparison, wooden howdah!), and Ratha Chariot.
## Automatically loads any drop-in .glb/.gltf model placed in res://assets/models/!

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
var _rally_ring: MeshInstance3D = null
var _hp_fill: MeshInstance3D = null
var _hp_root: Node3D = null
var _limb_l: Node3D = null
var _limb_r: Node3D = null
var _weapon_pivot: Node3D = null
var _anim_player: AnimationPlayer = null

var _attack_timer: float = 0.0
var _anim_time: float = 0.0
var _swing_timer: float = 0.0
var _alive: bool = true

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


func get_grid_center() -> Vector2:
	return grid_pos


func is_alive() -> bool:
	return _alive and hp > 0.0


func set_rally_path(waypoints: Array) -> void:
	rally_path = waypoints.duplicate()
	if is_instance_valid(_rally_ring):
		_rally_ring.visible = true


func take_damage(amount: float) -> void:
	if not _alive:
		return
	var dmg: float = amount
	if GameState.selected_empire_id == "rajput" and str(def.get("role", "")) == "melee":
		dmg *= 0.85
	hp = maxf(0.0, hp - dmg)
	_update_hp_bar()
	if hp <= 0.0:
		_alive = false
		if is_instance_valid(vfx_parent):
			Vfx3D.spawn_rubble_burst(vfx_parent, global_position, Color("#B0A08A"), false)
		emit_signal("died", self)
		queue_free()


func heal(amount: float) -> void:
	if not _alive:
		return
	hp = minf(max_hp, hp + amount)
	_update_hp_bar()


func trigger_hero_ability() -> bool:
	if not is_hero or not _alive or ability_cooldown_remaining > 0.0:
		return false
	ability_cooldown_remaining = float(def.get("ability_cooldown", 13.0))
	var radius: float = float(def.get("ability_radius", 3.6))
	var power: float = float(def.get("ability_power", 200.0))
	var ab_type: String = str(def.get("ability_type", "shockwave"))
	var acol: Color = Color("#FACC15") if ab_type == "heal_rally" else Color("#FF7A18")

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
	if not _alive:
		return
	_anim_time += delta
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_swing_timer = maxf(0.0, _swing_timer - delta)
	speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
	ability_cooldown_remaining = maxf(0.0, ability_cooldown_remaining - delta)

	var moving: bool = false
	var eff_speed: float = speed * (1.35 if speed_buff_timer > 0.0 else 1.0)

	if rally_path.size() > 0:
		var wp: Vector2 = rally_path[0]
		var to_wp: Vector2 = wp - grid_pos
		if to_wp.length() <= 0.34:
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
					_swing_timer = 0.28
					_perform_attack(target)
			else:
				grid_pos += (tg - grid_pos).normalized() * eff_speed * delta
				global_position = TerrainBuilder3D.grid_to_world(grid_pos.x, grid_pos.y)
				moving = true

	_animate(moving)


func _face_toward(world_pt: Vector3) -> void:
	var p: Vector3 = world_pt
	p.y = global_position.y
	if p.distance_squared_to(global_position) > 0.001:
		_visual.look_at(p, Vector3.UP)


func _animate(moving: bool) -> void:
	if is_instance_valid(_anim_player):
		var target_anim: String = "walk" if moving else ("attack" if _swing_timer > 0.0 else "idle")
		if _anim_player.has_animation(target_anim) and _anim_player.current_animation != target_anim:
			_anim_player.play(target_anim)
		return
	var swing: float = sin(_anim_time * 12.0) * 0.42 if moving else 0.0
	if is_instance_valid(_limb_l):
		_limb_l.rotation.x = swing
	if is_instance_valid(_limb_r):
		_limb_r.rotation.x = -swing
	if is_instance_valid(_weapon_pivot):
		_weapon_pivot.rotation.x = -1.1 * (_swing_timer / 0.28) if _swing_timer > 0.0 else 0.0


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
			global_position + Vector3(0.0, 1.35, 0.0),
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


func _mat(col: Color, rough: float = 0.72, metal: float = 0.15, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_energy
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _sph(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, tr: float, br: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = tr
	cm.bottom_radius = br
	cm.height = h
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	var glb: PackedScene = GameData.get_model_scene(unit_id)
	if glb != null:
		var inst: Node = glb.instantiate()
		_visual.add_child(inst)
		var aps: Array = inst.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			_anim_player = aps[0] as AnimationPlayer
	else:
		var c_main: Color = Color.html(str(def.get("color", "#3B82F6")))
		var c_trim: Color = Color.html(str(def.get("trim", "#FDE047")))
		var m_main: StandardMaterial3D = _mat(c_main, 0.55, 0.35)
		var m_trim: StandardMaterial3D = _mat(c_trim, 0.35, 0.65)
		var m_skin: StandardMaterial3D = _mat(Color("#D4A373"), 0.85, 0.0)
		var m_steel: StandardMaterial3D = _mat(Color("#CBD5E1"), 0.28, 0.82)
		var role: String = str(def.get("role", "melee"))

		if unit_id == "war_elephant":
			_build_elephant(m_main, m_trim, m_skin)
		elif unit_id == "ratha_chariot":
			_build_chariot(m_main, m_trim, m_skin)
		elif unit_id == "rocket_cart":
			_build_rocket_cart(m_main, m_trim)
		elif role == "cavalry" or (is_hero and unit_id != "hero_indraprastha"):
			_build_cavalry(m_main, m_trim, m_skin, m_steel)
		else:
			_build_infantry(m_main, m_trim, m_skin, m_steel, role == "ranged")

	# Glowing gold ring for Heroes
	if is_hero:
		var hr: MeshInstance3D = MeshInstance3D.new()
		var htm: TorusMesh = TorusMesh.new()
		htm.inner_radius = 0.72
		htm.outer_radius = 0.9
		hr.mesh = htm
		hr.position = Vector3(0.0, 0.08, 0.0)
		hr.material_override = _mat(Color("#FACC15"), 0.4, 0.0, 2.2)
		add_child(hr)

	# Glowing sky-blue rally ring when steered by player
	_rally_ring = MeshInstance3D.new()
	var rtm: TorusMesh = TorusMesh.new()
	rtm.inner_radius = 0.85 if unit_id == "war_elephant" else 0.58
	rtm.outer_radius = 1.05 if unit_id == "war_elephant" else 0.74
	_rally_ring.mesh = rtm
	_rally_ring.position = Vector3(0.0, 0.1, 0.0)
	_rally_ring.material_override = _mat(Color("#38BDF8"), 0.4, 0.0, 2.6)
	_rally_ring.visible = false
	add_child(_rally_ring)

	# Compact HP bar
	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0.0, 3.2 if unit_id == "war_elephant" else (2.5 if is_hero else 1.85), 0.0)
	_hp_root.visible = false
	add_child(_hp_root)
	_box(_hp_root, Vector3(0.95, 0.12, 0.06), Vector3.ZERO, _mat(Color(0.05, 0.05, 0.05))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_fill = _box(_hp_root, Vector3(0.9, 0.08, 0.08), Vector3(0.0, 0.0, 0.01), _mat(Color("#38BDF8"), 0.5, 0.0, 1.3))
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_elephant(m_main: StandardMaterial3D, m_trim: StandardMaterial3D, m_skin: StandardMaterial3D) -> void:
	var m_hide: StandardMaterial3D = _mat(Color("#6E737B"), 0.9, 0.05)
	var m_ivory: StandardMaterial3D = _mat(Color("#FEF3C7"), 0.45, 0.1)
	_box(_visual, Vector3(1.45, 1.18, 2.15), Vector3(0.0, 1.25, 0.0), m_hide)
	_box(_visual, Vector3(1.56, 0.72, 1.55), Vector3(0.0, 1.48, 0.1), _mat(Color("#991B1B"), 0.75))  # crimson caparison
	_sph(_visual, 0.62, Vector3(0.0, 1.62, -1.18), m_hide)  # head
	_cyl(_visual, 0.16, 0.24, 1.05, Vector3(0.0, 1.05, -1.65), m_hide)  # trunk
	for sx in [-0.36, 0.36]:
		var tusk: MeshInstance3D = _cyl(_visual, 0.03, 0.1, 0.85, Vector3(sx, 1.18, -1.68), m_ivory)
		tusk.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	_limb_l = Node3D.new()
	_limb_l.position = Vector3(-0.46, 0.75, 0.0)
	_visual.add_child(_limb_l)
	_cyl(_limb_l, 0.22, 0.24, 0.9, Vector3(0.0, -0.35, -0.6), m_hide)
	_cyl(_limb_l, 0.22, 0.24, 0.9, Vector3(0.0, -0.35, 0.6), m_hide)
	_limb_r = Node3D.new()
	_limb_r.position = Vector3(0.46, 0.75, 0.0)
	_visual.add_child(_limb_r)
	_cyl(_limb_r, 0.22, 0.24, 0.9, Vector3(0.0, -0.35, -0.6), m_hide)
	_cyl(_limb_r, 0.22, 0.24, 0.9, Vector3(0.0, -0.35, 0.6), m_hide)
	# Royal wooden howdah tower + bowman
	_box(_visual, Vector3(1.18, 0.68, 1.18), Vector3(0.0, 2.15, 0.15), _mat(Color("#7C4D2B")))
	_box(_visual, Vector3(1.24, 0.12, 1.24), Vector3(0.0, 2.48, 0.15), m_trim)
	_cyl(_visual, 0.18, 0.22, 0.55, Vector3(0.0, 2.75, 0.15), m_trim)
	_sph(_visual, 0.18, Vector3(0.0, 3.12, 0.15), m_skin)


func _build_cavalry(m_main: StandardMaterial3D, m_trim: StandardMaterial3D, m_skin: StandardMaterial3D, m_steel: StandardMaterial3D) -> void:
	var m_horse: StandardMaterial3D = _mat(Color("#F5F0E6") if is_hero else Color("#6D4C41"), 0.85)
	var sc: float = 1.18 if is_hero else 1.0
	_box(_visual, Vector3(0.56 * sc, 0.58 * sc, 1.38 * sc), Vector3(0.0, 0.95 * sc, 0.0), m_horse)
	_box(_visual, Vector3(0.62 * sc, 0.36 * sc, 0.85 * sc), Vector3(0.0, 1.08 * sc, 0.0), m_main)
	_box(_visual, Vector3(0.32 * sc, 0.52 * sc, 0.42 * sc), Vector3(0.0, 1.38 * sc, -0.68 * sc), m_horse)
	_limb_l = Node3D.new()
	_limb_l.position = Vector3(-0.2 * sc, 0.68 * sc, 0.0)
	_visual.add_child(_limb_l)
	_cyl(_limb_l, 0.07, 0.08, 0.72 * sc, Vector3(0.0, -0.34 * sc, -0.46 * sc), m_horse)
	_cyl(_limb_l, 0.07, 0.08, 0.72 * sc, Vector3(0.0, -0.34 * sc, 0.46 * sc), m_horse)
	_limb_r = Node3D.new()
	_limb_r.position = Vector3(0.2 * sc, 0.68 * sc, 0.0)
	_visual.add_child(_limb_r)
	_cyl(_limb_r, 0.07, 0.08, 0.72 * sc, Vector3(0.0, -0.34 * sc, -0.46 * sc), m_horse)
	_cyl(_limb_r, 0.07, 0.08, 0.72 * sc, Vector3(0.0, -0.34 * sc, 0.46 * sc), m_horse)
	# Armored rider + fluttering cape + raised sword
	_box(_visual, Vector3(0.46 * sc, 0.62 * sc, 0.34 * sc), Vector3(0.0, 1.54 * sc, 0.0), m_main)
	_box(_visual, Vector3(0.48 * sc, 0.72 * sc, 0.06 * sc), Vector3(0.0, 1.48 * sc, 0.34 * sc), m_trim)
	_sph(_visual, 0.22 * sc, Vector3(0.0, 2.02 * sc, 0.0), m_skin)
	_cyl(_visual, 0.04, 0.24 * sc, 0.28 * sc, Vector3(0.0, 2.24 * sc, 0.0), m_trim)
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.34 * sc, 1.68 * sc, -0.1 * sc)
	_visual.add_child(_weapon_pivot)
	_box(_weapon_pivot, Vector3(0.07, 0.88 * sc, 0.09), Vector3(0.0, 0.35 * sc, -0.18), m_steel)


func _build_infantry(m_main: StandardMaterial3D, m_trim: StandardMaterial3D, m_skin: StandardMaterial3D, m_steel: StandardMaterial3D, is_ranged: bool) -> void:
	_limb_l = Node3D.new()
	_limb_l.position = Vector3(-0.14, 0.48, 0.0)
	_visual.add_child(_limb_l)
	_box(_limb_l, Vector3(0.16, 0.5, 0.16), Vector3(0.0, -0.24, 0.0), _mat(Color("#3E2723")))
	_limb_r = Node3D.new()
	_limb_r.position = Vector3(0.14, 0.48, 0.0)
	_visual.add_child(_limb_r)
	_box(_limb_r, Vector3(0.16, 0.5, 0.16), Vector3(0.0, -0.24, 0.0), _mat(Color("#3E2723")))
	_box(_visual, Vector3(0.48, 0.62, 0.32), Vector3(0.0, 0.82, 0.0), m_main)
	_sph(_visual, 0.2, Vector3(0.0, 1.32, 0.0), m_skin)
	_cyl(_visual, 0.03, 0.22, 0.25, Vector3(0.0, 1.52, 0.0), m_trim if is_ranged else m_steel)
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.32, 0.92, -0.1)
	_visual.add_child(_weapon_pivot)
	if is_ranged:
		_box(_weapon_pivot, Vector3(0.06, 0.82, 0.08), Vector3(0.0, 0.05, -0.22), _mat(Color("#7C4D2B")))
	else:
		_box(_visual, Vector3(0.08, 0.48, 0.48), Vector3(-0.32, 0.86, -0.05), m_trim)  # shield
		_box(_weapon_pivot, Vector3(0.06, 0.78, 0.09), Vector3(0.0, 0.32, -0.15), m_steel)


func _build_chariot(m_main: StandardMaterial3D, m_trim: StandardMaterial3D, m_skin: StandardMaterial3D) -> void:
	_box(_visual, Vector3(1.15, 0.52, 1.25), Vector3(0.0, 0.65, 0.2), m_main)
	for sx in [-0.66, 0.66]:
		var wh: MeshInstance3D = _cyl(_visual, 0.44, 0.44, 0.14, Vector3(sx, 0.44, 0.2), m_trim)
		wh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_box(_visual, Vector3(0.36, 0.42, 0.85), Vector3(-0.32, 0.55, -0.95), _mat(Color("#F5F0E6")))
	_box(_visual, Vector3(0.36, 0.42, 0.85), Vector3(0.32, 0.55, -0.95), _mat(Color("#F5F0E6")))
	_cyl(_visual, 0.18, 0.2, 0.55, Vector3(0.0, 1.15, 0.2), m_trim)
	_sph(_visual, 0.18, Vector3(0.0, 1.52, 0.2), m_skin)


func _build_rocket_cart(m_main: StandardMaterial3D, m_trim: StandardMaterial3D) -> void:
	_box(_visual, Vector3(1.15, 0.48, 1.35), Vector3(0.0, 0.58, 0.0), _mat(Color("#7F1D1D")))
	for sx in [-0.62, 0.62]:
		var wh: MeshInstance3D = _cyl(_visual, 0.36, 0.36, 0.14, Vector3(sx, 0.36, 0.0), _mat(Color("#5C4033")))
		wh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	for ox in [-0.26, 0.0, 0.26]:
		var rk: MeshInstance3D = _cyl(_visual, 0.08, 0.09, 1.1, Vector3(ox, 1.0, -0.25), m_trim)
		rk.rotation_degrees = Vector3(-62.0, 0.0, 0.0)


func _update_hp_bar() -> void:
	if not is_instance_valid(_hp_root):
		return
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	_hp_root.visible = (ratio < 0.999 and _alive)
	if is_instance_valid(_hp_fill):
		_hp_fill.scale.x = maxf(0.01, ratio)
		_hp_fill.position.x = -(0.9 * (1.0 - ratio)) * 0.5
