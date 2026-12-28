class_name Building3D
extends Node3D

## True 3D composite medieval/Bharat building with:
## - AUTO-CONNECTING seamless castle walls (cardinal N/E/S/W bitmask!)
## - Empire-specific architecture (Gupta golden dome, Chola gopuram, Himeji pagoda, Maratha hill fort)
## - Drop-in .glb/.gltf model override from res://assets/models/
## - Rotating cannon barrels, blazing Agni braziers, waving 3D banners, billboard HP bar, range ring & rubble VFX!

signal destroyed(building: Building3D)

var building_id: String = "wall"
var empire_id: String = "gupta"
var def: Dictionary = {}
var gx: int = 0
var gy: int = 0
var size: int = 1
var level: int = 1
var max_hp: float = 400.0
var hp: float = 400.0
var is_raid_target: bool = false
var is_selected: bool = false
var wall_mask: int = 0  # 1=N(-z), 2=E(+x), 4=S(+z), 8=W(-x)

var _visual_root: Node3D
var _turret_pivot: Node3D = null
var _flag_node: MeshInstance3D = null
var _flame_node: MeshInstance3D = null
var _hp_bar_root: Node3D = null
var _hp_fill: MeshInstance3D = null
var _range_ring: MeshInstance3D = null

var _attack_timer: float = 0.0
var _anim_time: float = 0.0
var _alive: bool = true

var unit_provider: Callable
var projectile_spawner: Callable
var vfx_parent: Node3D = null


func setup(p_id: String, p_gx: int, p_gy: int, p_empire_id: String, p_level: int = 1, p_raid_target: bool = false) -> void:
	building_id = p_id
	empire_id = p_empire_id
	gx = p_gx
	gy = p_gy
	level = p_level
	is_raid_target = p_raid_target
	def = GameData.get_building(p_id)
	size = int(def.get("size", 1))
	max_hp = float(def.get("hp", 400.0)) * (1.0 + 0.25 * float(level - 1))
	if empire_id == "maurya" and (building_id == "wall" or building_id == "keep"):
		max_hp *= 1.15
	hp = max_hp
	global_position = TerrainBuilder3D.grid_to_world(float(gx) + float(size) * 0.5, float(gy) + float(size) * 0.5)
	_rebuild_visuals()


func get_grid_center() -> Vector2:
	return Vector2(float(gx) + float(size) * 0.5, float(gy) + float(size) * 0.5)


func is_alive() -> bool:
	return _alive and hp > 0.0


func set_selected(sel: bool) -> void:
	is_selected = sel
	if is_instance_valid(_range_ring):
		_range_ring.visible = sel


func refresh_wall_connections(mask: int) -> void:
	if building_id != "wall" or wall_mask == mask:
		return
	wall_mask = mask
	_rebuild_visuals()


func take_damage(amount: float) -> void:
	if not _alive:
		return
	hp = maxf(0.0, hp - amount)
	_update_hp_bar()
	if hp <= 0.0:
		_alive = false
		var stone_c: Color = GameData.get_empire_color(empire_id, "wall", Color("#C9B28B"))
		if is_instance_valid(vfx_parent):
			Vfx3D.spawn_rubble_burst(vfx_parent, global_position, stone_c, building_id == "keep")
			if building_id == "keep" or building_id == "cannon_tower" or building_id == "fire_tower":
				Vfx3D.spawn_fire_burst(vfx_parent, global_position + Vector3(0.0, 1.0, 0.0), 1.7 if building_id == "keep" else 1.0)
		emit_signal("destroyed", self)
		queue_free()


func _process(delta: float) -> void:
	_anim_time += delta
	if is_instance_valid(_flag_node):
		_flag_node.rotation.y = sin(_anim_time * 3.8 + float(gx + gy)) * 0.22
	if is_instance_valid(_flame_node):
		var s: float = 0.92 + sin(_anim_time * 13.0) * 0.14
		_flame_node.scale = Vector3(s, 0.9 + cos(_anim_time * 16.0) * 0.22, s)

	if is_raid_target and bool(def.get("can_attack", false)) and unit_provider.is_valid():
		_attack_timer = maxf(0.0, _attack_timer - delta)
		var target: Node3D = _find_nearest_unit()
		if is_instance_valid(target):
			if is_instance_valid(_turret_pivot):
				var look_p: Vector3 = target.global_position
				look_p.y = _turret_pivot.global_position.y
				if look_p.distance_squared_to(_turret_pivot.global_position) > 0.01:
					_turret_pivot.look_at(look_p, Vector3.UP)
			if _attack_timer <= 0.0:
				_attack_timer = float(def.get("attack_cooldown", 1.1))
				var dmg: float = float(def.get("attack_damage", 25.0)) * (1.0 + 0.2 * float(level - 1))
				if empire_id == "byzantine":
					dmg *= 1.15
				var kind: String = str(def.get("projectile", "arrow"))
				var splash: float = float(def.get("splash_radius", 0.0))
				var h_off: float = 4.5 if building_id == "keep" else (3.6 if building_id == "archer_tower" or building_id == "fire_tower" else 2.2)
				var origin: Vector3 = global_position + Vector3(0.0, h_off, 0.0)
				if projectile_spawner.is_valid():
					projectile_spawner.call(origin, target, dmg, kind, splash, 1.0, unit_provider)
				if kind == "cannonball" and is_instance_valid(vfx_parent):
					Vfx3D.spawn_fire_burst(vfx_parent, origin, 0.5)


func _find_nearest_unit() -> Node3D:
	var units: Array = unit_provider.call()
	var rng: float = float(def.get("attack_range", 4.5))
	var my_g: Vector2 = get_grid_center()
	var best: Node3D = null
	var best_d: float = rng
	for u in units:
		if not is_instance_valid(u):
			continue
		if u.has_method("is_alive") and not u.is_alive():
			continue
		var d: float = my_g.distance_to(u.get_grid_center())
		if d <= best_d:
			best_d = d
			best = u
	return best


func _mat(col: Color, rough: float = 0.82, metal: float = 0.05, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_energy
	return m


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 12) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _rebuild_visuals() -> void:
	for c in get_children():
		c.queue_free()
	_turret_pivot = null
	_flag_node = null
	_flame_node = null

	_visual_root = Node3D.new()
	add_child(_visual_root)

	# 1. Check for drop-in GLB/GLTF override!
	var specific_key: String = "%s_%s" % [building_id, empire_id]
	var glb: PackedScene = GameData.get_model_scene(specific_key)
	if glb == null:
		glb = GameData.get_model_scene(building_id)
	if glb != null:
		var inst: Node = glb.instantiate()
		_visual_root.add_child(inst)
	else:
		var wall_c: Color = GameData.get_empire_color(empire_id, "wall", Color("#D9B97A"))
		var shade_c: Color = GameData.get_empire_color(empire_id, "wall_shade", Color("#A68448"))
		var roof_c: Color = GameData.get_empire_color(empire_id, "roof", Color("#E6AE25"))
		var accent_c: Color = GameData.get_empire_color(empire_id, "accent", Color("#8C1D18"))
		var banner_c: Color = GameData.get_empire_color(empire_id, "banner", Color("#F4C430"))

		var m_wall: StandardMaterial3D = _mat(wall_c, 0.85, 0.04)
		var m_dark: StandardMaterial3D = _mat(shade_c, 0.9, 0.04)
		var m_roof: StandardMaterial3D = _mat(roof_c, 0.35 if empire_id == "gupta" else 0.55, 0.65 if empire_id == "gupta" else 0.2)
		var m_accent: StandardMaterial3D = _mat(accent_c, 0.55, 0.3)
		var m_banner: StandardMaterial3D = _mat(banner_c, 0.72, 0.0)
		var m_gold: StandardMaterial3D = _mat(Color("#EAB308"), 0.26, 0.82)
		var m_wood: StandardMaterial3D = _mat(Color("#7C4D2B"), 0.9, 0.0)

		match building_id:
			"keep": _build_keep(m_wall, m_dark, m_roof, m_accent, m_banner, m_gold)
			"wall": _build_wall(m_wall, m_dark)
			"archer_tower": _build_archer_tower(m_wall, m_dark, m_wood, m_roof, m_banner)
			"cannon_tower": _build_cannon_tower(m_wall, m_dark, m_accent)
			"fire_tower": _build_fire_tower(m_wall, m_dark, m_accent, m_banner)
			"gold_mint": _build_gold_mint(m_wall, m_dark, m_gold)
			"farm": _build_farm(m_wall, m_roof, m_wood)
			"lumber_mill": _build_lumber_mill(m_wall, m_roof, m_wood)
			"quarry": _build_quarry(m_wall, m_dark, m_wood)
			_: _add_box(_visual_root, Vector3(1.6, 1.8, 1.6), Vector3(0.0, 0.9, 0.0), m_wall)

	_build_range_ring()
	_build_hp_bar()


func _build_wall(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D) -> void:
	# Seamless auto-connecting 3D medieval fort wall!
	var ts: float = TerrainBuilder3D.TILE_SIZE
	var is_corner_or_end: bool = (wall_mask == 0) or (wall_mask == 1 or wall_mask == 2 or wall_mask == 4 or wall_mask == 8) or ((wall_mask & 3) == 3 or (wall_mask & 6) == 6 or (wall_mask & 12) == 12 or (wall_mask & 9) == 9)
	var pier_w: float = 1.24 if is_corner_or_end else 0.98
	_add_box(_visual_root, Vector3(pier_w + 0.14, 0.35, pier_w + 0.14), Vector3(0.0, 0.175, 0.0), m_dark)
	_add_box(_visual_root, Vector3(pier_w, 1.85, pier_w), Vector3(0.0, 0.925, 0.0), m_wall)
	# Overhanging merlons on pier
	for ox in [-0.38, 0.38]:
		for oz in [-0.38, 0.38]:
			_add_box(_visual_root, Vector3(0.28, 0.38, 0.28), Vector3(ox, 2.04, oz), m_wall)

	# Curtain walls stretching right to tile edge for every connected neighbor!
	var half: float = ts * 0.5
	var arm_len: float = half + 0.06
	if (wall_mask & 1) != 0:  # North (-z)
		_add_box(_visual_root, Vector3(0.76, 1.72, arm_len), Vector3(0.0, 0.86, -half * 0.5), m_wall)
		_add_box(_visual_root, Vector3(0.92, 0.28, arm_len), Vector3(0.0, 0.14, -half * 0.5), m_dark)
		_add_box(_visual_root, Vector3(0.22, 0.3, 0.32), Vector3(-0.28, 1.86, -half * 0.55), m_wall)
		_add_box(_visual_root, Vector3(0.22, 0.3, 0.32), Vector3(0.28, 1.86, -half * 0.55), m_wall)
	if (wall_mask & 4) != 0:  # South (+z)
		_add_box(_visual_root, Vector3(0.76, 1.72, arm_len), Vector3(0.0, 0.86, half * 0.5), m_wall)
		_add_box(_visual_root, Vector3(0.92, 0.28, arm_len), Vector3(0.0, 0.14, half * 0.5), m_dark)
		_add_box(_visual_root, Vector3(0.22, 0.3, 0.32), Vector3(-0.28, 1.86, half * 0.55), m_wall)
		_add_box(_visual_root, Vector3(0.22, 0.3, 0.32), Vector3(0.28, 1.86, half * 0.55), m_wall)
	if (wall_mask & 2) != 0:  # East (+x)
		_add_box(_visual_root, Vector3(arm_len, 1.72, 0.76), Vector3(half * 0.5, 0.86, 0.0), m_wall)
		_add_box(_visual_root, Vector3(arm_len, 0.28, 0.92), Vector3(half * 0.5, 0.14, 0.0), m_dark)
		_add_box(_visual_root, Vector3(0.32, 0.3, 0.22), Vector3(half * 0.55, 1.86, -0.28), m_wall)
		_add_box(_visual_root, Vector3(0.32, 0.3, 0.22), Vector3(half * 0.55, 1.86, 0.28), m_wall)
	if (wall_mask & 8) != 0:  # West (-x)
		_add_box(_visual_root, Vector3(arm_len, 1.72, 0.76), Vector3(-half * 0.5, 0.86, 0.0), m_wall)
		_add_box(_visual_root, Vector3(arm_len, 0.28, 0.92), Vector3(-half * 0.5, 0.14, 0.0), m_dark)
		_add_box(_visual_root, Vector3(0.32, 0.3, 0.22), Vector3(-half * 0.55, 1.86, -0.28), m_wall)
		_add_box(_visual_root, Vector3(0.32, 0.3, 0.22), Vector3(-half * 0.55, 1.86, 0.28), m_wall)


func _build_keep(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D, m_roof: StandardMaterial3D, m_accent: StandardMaterial3D, m_banner: StandardMaterial3D, m_gold: StandardMaterial3D) -> void:
	# Grand 2x2 Royal Keep / Swarna Rajwada / Sahyadri Gad / Himeji Pagoda!
	_add_box(_visual_root, Vector3(3.85, 0.55, 3.85), Vector3(0.0, 0.275, 0.0), m_dark)
	_add_box(_visual_root, Vector3(3.55, 1.9, 3.55), Vector3(0.0, 1.45, 0.0), m_wall)
	# Ornate wooden-iron arched gate
	_add_box(_visual_root, Vector3(0.95, 1.25, 0.25), Vector3(0.0, 0.9, 1.76), _mat(Color("#4E342E")))
	_add_box(_visual_root, Vector3(1.18, 1.45, 0.18), Vector3(0.0, 0.95, 1.72), m_gold)
	# 4 corner watch turrets with domes/cones
	for ox in [-1.62, 1.62]:
		for oz in [-1.62, 1.62]:
			_add_cyl(_visual_root, 0.48, 0.54, 2.8, Vector3(ox, 1.65, oz), m_wall, 10)
			_add_cyl(_visual_root, 0.56, 0.5, 0.28, Vector3(ox, 3.1, oz), m_dark, 10)
			if empire_id == "japanese":
				_add_cyl(_visual_root, 0.06, 0.68, 0.75, Vector3(ox, 3.6, oz), m_roof, 4)
			else:
				_add_sphere(_visual_root, 0.46, Vector3(ox, 3.45, oz), m_roof)
	# Upper palace tier
	_add_box(_visual_root, Vector3(2.25, 1.45, 2.25), Vector3(0.0, 3.0, 0.0), m_wall)
	_add_box(_visual_root, Vector3(2.45, 0.22, 2.45), Vector3(0.0, 3.72, 0.0), m_accent)

	# Empire-specific crown silhouette!
	if empire_id == "japanese":
		_add_cyl(_visual_root, 0.75, 1.95, 0.65, Vector3(0.0, 4.15, 0.0), m_roof, 4)
		_add_box(_visual_root, Vector3(1.25, 0.85, 1.25), Vector3(0.0, 4.85, 0.0), m_wall)
		_add_cyl(_visual_root, 0.08, 1.35, 0.85, Vector3(0.0, 5.65, 0.0), m_roof, 4)
	elif empire_id == "chola" or empire_id == "maurya" or empire_id == "vijayanagara":
		_add_cyl(_visual_root, 0.82, 1.48, 0.9, Vector3(0.0, 4.25, 0.0), m_wall, 4)
		_add_cyl(_visual_root, 0.42, 0.95, 0.85, Vector3(0.0, 5.1, 0.0), m_roof, 4)
		_add_cyl(_visual_root, 0.04, 0.35, 0.7, Vector3(0.0, 5.85, 0.0), m_gold, 8)
	else:
		_add_sphere(_visual_root, 1.02, Vector3(0.0, 4.45, 0.0), m_roof)
		_add_cyl(_visual_root, 0.03, 0.16, 0.85, Vector3(0.0, 5.7, 0.0), m_gold, 8)

	# Tall fluttering royal banner
	_add_cyl(_visual_root, 0.035, 0.045, 1.8, Vector3(0.0, 6.2, 0.0), m_dark, 6)
	_flag_node = _add_box(_visual_root, Vector3(1.1, 0.56, 0.06), Vector3(0.55, 6.75, 0.0), m_banner)


func _build_archer_tower(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D, m_wood: StandardMaterial3D, m_roof: StandardMaterial3D, m_banner: StandardMaterial3D) -> void:
	_add_box(_visual_root, Vector3(1.45, 0.45, 1.45), Vector3(0.0, 0.225, 0.0), m_dark)
	_add_box(_visual_root, Vector3(1.18, 2.75, 1.18), Vector3(0.0, 1.7, 0.0), m_wall)
	_add_box(_visual_root, Vector3(1.62, 0.65, 1.62), Vector3(0.0, 3.25, 0.0), m_wood)
	_add_cyl(_visual_root, 0.08, 1.25, 1.15, Vector3(0.0, 4.25, 0.0), m_roof, 4)
	_flag_node = _add_box(_visual_root, Vector3(0.65, 0.34, 0.05), Vector3(0.32, 5.05, 0.0), m_banner)


func _build_cannon_tower(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D, m_accent: StandardMaterial3D) -> void:
	_add_cyl(_visual_root, 1.72, 1.88, 1.65, Vector3(0.0, 0.825, 0.0), m_wall, 8)
	_add_cyl(_visual_root, 1.86, 1.75, 0.32, Vector3(0.0, 1.76, 0.0), m_dark, 8)
	# Rotating bronze siege cannon turret!
	_turret_pivot = Node3D.new()
	_turret_pivot.position = Vector3(0.0, 2.22, 0.0)
	_visual_root.add_child(_turret_pivot)
	_add_box(_turret_pivot, Vector3(0.95, 0.42, 1.1), Vector3(0.0, -0.05, 0.0), _mat(Color("#6D4C41")))
	var barrel: MeshInstance3D = _add_cyl(_turret_pivot, 0.2, 0.28, 1.85, Vector3(0.0, 0.24, -0.45), _mat(Color("#B87333"), 0.28, 0.82), 12)
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_sphere(_turret_pivot, 0.26, Vector3(0.0, 0.24, 0.45), m_accent)


func _build_fire_tower(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D, m_accent: StandardMaterial3D, m_banner: StandardMaterial3D) -> void:
	_add_box(_visual_root, Vector3(1.38, 0.45, 1.38), Vector3(0.0, 0.225, 0.0), m_dark)
	_add_box(_visual_root, Vector3(1.12, 2.95, 1.12), Vector3(0.0, 1.75, 0.0), m_wall)
	_add_cyl(_visual_root, 0.68, 0.52, 0.55, Vector3(0.0, 3.45, 0.0), _mat(Color("#7C4D2B"), 0.4, 0.7), 10)
	_flame_node = _add_sphere(_visual_root, 0.48, Vector3(0.0, 4.05, 0.0), _mat(Color("#FF7A18"), 0.4, 0.0, 3.8))
	_flag_node = _add_box(_visual_root, Vector3(0.42, 0.72, 0.05), Vector3(0.62, 2.55, 0.0), m_accent)


func _build_gold_mint(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D, m_gold: StandardMaterial3D) -> void:
	_add_box(_visual_root, Vector3(3.4, 0.4, 3.4), Vector3(0.0, 0.2, 0.0), m_dark)
	_add_box(_visual_root, Vector3(2.95, 1.35, 2.95), Vector3(0.0, 1.05, 0.0), m_wall)
	_add_sphere(_visual_root, 0.92, Vector3(0.0, 2.15, 0.0), m_gold)
	for ox in [-1.05, 1.05]:
		_add_box(_visual_root, Vector3(0.55, 0.4, 0.4), Vector3(ox, 0.55, 1.5), m_gold)


func _build_farm(m_wall: StandardMaterial3D, m_roof: StandardMaterial3D, m_wood: StandardMaterial3D) -> void:
	_add_box(_visual_root, Vector3(3.6, 0.14, 3.6), Vector3(0.0, 0.07, 0.0), _mat(Color("#785233")))
	for i in range(-1, 2):
		_add_box(_visual_root, Vector3(3.1, 0.28, 0.72), Vector3(0.0, 0.24, float(i) * 1.05), _mat(Color("#D4A017")))
	_add_box(_visual_root, Vector3(1.15, 0.95, 1.05), Vector3(-1.05, 0.62, -1.05), m_wall)
	_add_cyl(_visual_root, 0.06, 0.92, 0.7, Vector3(-1.05, 1.4, -1.05), m_roof, 4)


func _build_lumber_mill(m_wall: StandardMaterial3D, m_roof: StandardMaterial3D, m_wood: StandardMaterial3D) -> void:
	_add_box(_visual_root, Vector3(3.4, 0.16, 3.4), Vector3(0.0, 0.08, 0.0), _mat(Color("#6D553D")))
	_add_box(_visual_root, Vector3(1.9, 1.25, 1.7), Vector3(-0.4, 0.78, -0.35), m_wall)
	_add_cyl(_visual_root, 0.08, 1.55, 0.85, Vector3(-0.4, 1.82, -0.35), m_roof, 4)
	for i in range(3):
		var log_m: MeshInstance3D = _add_cyl(_visual_root, 0.18, 0.18, 1.65, Vector3(0.95, 0.28 + float(i) * 0.24, 0.75), m_wood, 8)
		log_m.rotation_degrees = Vector3(0.0, 0.0, 90.0)


func _build_quarry(m_wall: StandardMaterial3D, m_dark: StandardMaterial3D, m_wood: StandardMaterial3D) -> void:
	_add_box(_visual_root, Vector3(3.5, 0.25, 3.5), Vector3(0.0, 0.125, 0.0), m_dark)
	_add_box(_visual_root, Vector3(1.4, 0.9, 1.2), Vector3(0.55, 0.65, 0.45), m_wall)
	_add_box(_visual_root, Vector3(0.8, 0.6, 0.8), Vector3(-0.75, 0.52, -0.55), _mat(Color("#D1D5DB")))
	_add_cyl(_visual_root, 0.08, 0.1, 2.2, Vector3(-0.8, 1.2, 0.75), m_wood, 6)


func _build_range_ring() -> void:
	if not bool(def.get("can_attack", false)):
		return
	var r: float = float(def.get("attack_range", 4.5)) * TerrainBuilder3D.TILE_SIZE
	_range_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = r - 0.12
	tm.outer_radius = r + 0.12
	tm.rings = 40
	tm.ring_segments = 6
	_range_ring.mesh = tm
	_range_ring.material_override = _mat(Color(0.25, 0.78, 1.0, 0.75), 0.5, 0.0, 1.6)
	_range_ring.position = Vector3(0.0, 0.08, 0.0)
	_range_ring.visible = is_selected
	add_child(_range_ring)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	var h_top: float = 7.4 if building_id == "keep" else (5.5 if building_id == "archer_tower" or building_id == "fire_tower" else 3.2)
	_hp_bar_root.position = Vector3(0.0, h_top, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg: MeshInstance3D = _add_box(_hp_bar_root, Vector3(2.0 * float(size) * 0.65, 0.22, 0.08), Vector3.ZERO, _mat(Color(0.08, 0.06, 0.05)))
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_fill = _add_box(_hp_bar_root, Vector3(2.0 * float(size) * 0.62, 0.15, 0.1), Vector3(0.0, 0.0, 0.01), _mat(Color("#22C55E"), 0.5, 0.0, 1.2))
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _update_hp_bar() -> void:
	if not is_instance_valid(_hp_bar_root):
		return
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	_hp_bar_root.visible = (ratio < 0.999 and _alive)
	if is_instance_valid(_hp_fill):
		var full_w: float = 2.0 * float(size) * 0.62
		_hp_fill.scale.x = maxf(0.01, ratio)
		_hp_fill.position.x = -(full_w * (1.0 - ratio)) * 0.5
		var mat: StandardMaterial3D = _hp_fill.material_override as StandardMaterial3D
		if mat:
			var col: Color = Color("#22C55E") if ratio > 0.5 else (Color("#F59E0B") if ratio > 0.25 else Color("#EF4444"))
			mat.albedo_color = col
			mat.emission = col
