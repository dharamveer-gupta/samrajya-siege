class_name Building3D
extends Node3D

## Sculpted 3D medieval/Bharat buildings using REAL KayKit CC0 GLTF models!
## Features:
## - Continuous auto-connecting castle walls with corner bastion towers
## - Wooden scaffolding construction transition + squash-and-stretch pop-in bounce
## - Hit-recoil physics shake on impact
## - Real crumbling rubble ruin mesh (building_destroyed.gltf) left behind on destruction
## - Warm flickering OmniLight3D firelight on Agni/Fire towers
## - Custom user drop-in override support from res://assets/models/<id>.glb!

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
var _flame_node: MeshInstance3D = null
var _fire_light: OmniLight3D = null
var _hp_bar_root: Node3D = null
var _hp_fill: MeshInstance3D = null
var _range_ring: MeshInstance3D = null

var _attack_timer: float = 0.0
var _anim_time: float = 0.0
var _recoil_timer: float = 0.0
var _alive: bool = true

var unit_provider: Callable
var projectile_spawner: Callable
var vfx_parent: Node3D = null


func setup(p_id: String, p_gx: int, p_gy: int, p_empire_id: String, p_level: int = 1, p_raid_target: bool = false, animate_build: bool = false) -> void:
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
	_rebuild_visuals(animate_build)


func get_grid_center() -> Vector2:
	return Vector2(float(gx) + float(size) * 0.5, float(gy) + float(size) * 0.5)


func is_alive() -> bool:
	return _alive and hp > 0.0


func set_selected(sel: bool) -> void:
	is_selected = sel
	if is_instance_valid(_range_ring):
		_range_ring.visible = sel
	if sel and is_instance_valid(_visual_root):
		_bounce_visual()


func refresh_wall_connections(mask: int) -> void:
	if building_id != "wall" or wall_mask == mask:
		return
	wall_mask = mask
	_rebuild_visuals(false)


func take_damage(amount: float) -> void:
	if not _alive:
		return
	hp = maxf(0.0, hp - amount)
	_recoil_timer = 0.14
	_update_hp_bar()
	if hp <= 0.0:
		_alive = false
		var stone_c: Color = GameData.get_empire_color(empire_id, "wall", Color("#C9B28B"))
		if is_instance_valid(vfx_parent):
			Vfx3D.spawn_rubble_burst(vfx_parent, global_position, stone_c, building_id == "keep")
			if building_id == "keep" or building_id == "cannon_tower" or building_id == "fire_tower":
				Vfx3D.spawn_fire_burst(vfx_parent, global_position + Vector3(0.0, 1.0, 0.0), 1.8 if building_id == "keep" else 1.0)
			if building_id != "wall":
				_spawn_ruin()
		emit_signal("destroyed", self)
		queue_free()


func _spawn_ruin() -> void:
	var ruin_ps: PackedScene = GameData.get_kaykit("buildings/building_destroyed.gltf")
	if ruin_ps == null:
		return
	var ruin_root: Node3D = Node3D.new()
	ruin_root.global_position = global_position
	var sc: float = float(size) * 1.15
	ruin_root.scale = Vector3(sc, sc * 0.72, sc)
	ruin_root.rotation_degrees = Vector3(0.0, randf_range(0.0, 360.0), 0.0)
	ruin_root.add_child(ruin_ps.instantiate())
	vfx_parent.add_child(ruin_root)


func _bounce_visual() -> void:
	if not is_instance_valid(_visual_root):
		return
	var tw: Tween = create_tween()
	_visual_root.scale = Vector3(1.12, 0.86, 1.12)
	tw.tween_property(_visual_root, "scale", Vector3.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_anim_time += delta
	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
		if is_instance_valid(_visual_root):
			var j: float = _recoil_timer * 0.85
			_visual_root.position = Vector3(randf_range(-j, j), 0.0, randf_range(-j, j))
			if _recoil_timer <= 0.0:
				_visual_root.position = Vector3.ZERO

	if is_instance_valid(_flame_node):
		var s: float = 0.9 + sin(_anim_time * 13.0) * 0.16
		_flame_node.scale = Vector3(s, 0.85 + cos(_anim_time * 16.0) * 0.25, s)
	if is_instance_valid(_fire_light):
		_fire_light.light_energy = 1.65 + sin(_anim_time * 11.0) * 0.35

	if is_raid_target and bool(def.get("can_attack", false)) and unit_provider.is_valid():
		_attack_timer = maxf(0.0, _attack_timer - delta)
		var target: Node3D = _find_nearest_unit()
		if is_instance_valid(target) and _attack_timer <= 0.0:
			_attack_timer = float(def.get("attack_cooldown", 1.1))
			var dmg: float = float(def.get("attack_damage", 25.0)) * (1.0 + 0.2 * float(level - 1))
			if empire_id == "byzantine":
				dmg *= 1.15
			var kind: String = str(def.get("projectile", "arrow"))
			var splash: float = float(def.get("splash_radius", 0.0))
			var h_off: float = 5.6 if building_id == "keep" else (4.2 if building_id == "archer_tower" or building_id == "fire_tower" else 3.1)
			var origin: Vector3 = global_position + Vector3(0.0, h_off, 0.0)
			if projectile_spawner.is_valid():
				projectile_spawner.call(origin, target, dmg, kind, splash, 1.0, unit_provider)
			if kind == "cannonball" and is_instance_valid(vfx_parent):
				Vfx3D.spawn_fire_burst(vfx_parent, origin, 0.55)
			_bounce_visual()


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


func _rebuild_visuals(animate_build: bool = false) -> void:
	for c in get_children():
		c.queue_free()
	_flame_node = null
	_fire_light = null

	_visual_root = Node3D.new()
	add_child(_visual_root)

	if animate_build and is_inside_tree():
		var scaff: PackedScene = GameData.get_kaykit("buildings/building_scaffolding.gltf")
		if scaff != null:
			var sn: Node3D = Node3D.new()
			var sc_f: float = float(size) * 1.1
			sn.scale = Vector3(sc_f, sc_f, sc_f)
			sn.add_child(scaff.instantiate())
			_visual_root.add_child(sn)
			var t: SceneTreeTimer = get_tree().create_timer(0.55)
			t.timeout.connect(func():
				if is_instance_valid(self) and _alive:
					_populate_model()
					_bounce_visual()
					if is_instance_valid(vfx_parent):
						Vfx3D.spawn_rubble_burst(vfx_parent, global_position, Color("#E5D5B5"), false)
			)
			_build_range_ring()
			_build_hp_bar()
			return

	_populate_model()
	if animate_build:
		_bounce_visual()
	_build_range_ring()
	_build_hp_bar()


func _populate_model() -> void:
	if not is_instance_valid(_visual_root):
		return
	for c in _visual_root.get_children():
		c.queue_free()
	_flame_node = null
	_fire_light = null

	# 1. Check custom user drop-in GLB override first!
	var custom: PackedScene = GameData.get_model_scene("%s_%s" % [building_id, empire_id])
	if custom == null:
		custom = GameData.get_model_scene(building_id)
	if custom != null:
		_visual_root.add_child(custom.instantiate())
		return

	# 2. Load real sculpted KayKit CC0 medieval model (yellow=player/golden, red=enemy!)
	var team: String = "red" if is_raid_target else "yellow"
	var rel: String = ""
	var sc: float = 1.0
	var rot_y: float = 0.0

	match building_id:
		"keep":
			rel = "buildings/building_castle_%s.gltf" % team
			sc = 2.02
		"wall":
			var ns: bool = (wall_mask & 1) != 0 or (wall_mask & 4) != 0
			var ew: bool = (wall_mask & 2) != 0 or (wall_mask & 8) != 0
			if ns and ew:
				# Iconic corner bastion watchtower at intersections!
				rel = "buildings/building_tower_A_%s.gltf" % team
				sc = 1.5
			elif ns and not ew:
				rel = "buildings/wall_straight.gltf"
				sc = 1.04
				rot_y = 90.0
			else:
				rel = "buildings/wall_straight.gltf"
				sc = 1.04
				rot_y = 0.0
		"archer_tower":
			rel = "buildings/building_tower_A_%s.gltf" % team
			sc = 1.98
		"cannon_tower":
			rel = "buildings/building_tower_catapult_%s.gltf" % team
			sc = 2.95
		"fire_tower":
			rel = "buildings/building_tower_B_%s.gltf" % team
			sc = 1.95
		"gold_mint":
			rel = "buildings/building_market_%s.gltf" % team
			sc = 2.05
		"farm":
			rel = "buildings/building_grain.gltf"
			sc = 1.92
		"lumber_mill":
			rel = "buildings/building_lumbermill_%s.gltf" % team
			sc = 2.2
		"quarry":
			rel = "buildings/building_mine_%s.gltf" % team
			sc = 2.05
		_:
			rel = "buildings/building_barracks_%s.gltf" % team
			sc = 1.85

	var ps: PackedScene = GameData.get_kaykit(rel)
	if ps != null:
		var holder: Node3D = Node3D.new()
		holder.scale = Vector3(sc, sc, sc)
		holder.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		holder.add_child(ps.instantiate())
		_visual_root.add_child(holder)

	# Extra charm: add a spinning windmill beside Farms!
	if building_id == "farm":
		var wm_ps: PackedScene = GameData.get_kaykit("buildings/building_windmill_yellow.gltf")
		if wm_ps != null:
			var wm: Node3D = Node3D.new()
			wm.position = Vector3(-1.1, 0.45, -1.0)
			wm.scale = Vector3(1.5, 1.5, 1.5)
			wm.add_child(wm_ps.instantiate())
			_visual_root.add_child(wm)

	# Extra charm: blazing Agni fire brazier + warm OmniLight3D on Fire Towers!
	if building_id == "fire_tower":
		_flame_node = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.52
		sm.height = 1.04
		_flame_node.mesh = sm
		var fm: StandardMaterial3D = StandardMaterial3D.new()
		fm.albedo_color = Color("#FF7A18")
		fm.emission_enabled = true
		fm.emission = Color("#FF6A00")
		fm.emission_energy_multiplier = 4.2
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flame_node.material_override = fm
		_flame_node.position = Vector3(0.0, 4.45, 0.0)
		_visual_root.add_child(_flame_node)

		_fire_light = OmniLight3D.new()
		_fire_light.light_color = Color("#FF9A3C")
		_fire_light.light_energy = 1.65
		_fire_light.omni_range = 8.0
		_fire_light.position = Vector3(0.0, 4.8, 0.0)
		_visual_root.add_child(_fire_light)


func _build_range_ring() -> void:
	if not bool(def.get("can_attack", false)):
		return
	var r: float = float(def.get("attack_range", 4.5)) * TerrainBuilder3D.TILE_SIZE
	_range_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = r - 0.14
	tm.outer_radius = r + 0.14
	tm.rings = 48
	tm.ring_segments = 6
	_range_ring.mesh = tm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.78, 1.0, 0.78)
	mat.emission_enabled = true
	mat.emission = Color("#38BDF8")
	mat.emission_energy_multiplier = 1.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_range_ring.material_override = mat
	_range_ring.position = Vector3(0.0, 0.09, 0.0)
	_range_ring.visible = is_selected
	add_child(_range_ring)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	var h_top: float = 8.6 if building_id == "keep" else (5.2 if building_id == "archer_tower" or building_id == "fire_tower" else 3.2)
	_hp_bar_root.position = Vector3(0.0, h_top, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg: MeshInstance3D = MeshInstance3D.new()
	var bgm: BoxMesh = BoxMesh.new()
	bgm.size = Vector3(2.0 * float(size) * 0.65, 0.24, 0.08)
	bg.mesh = bgm
	var bgmat: StandardMaterial3D = StandardMaterial3D.new()
	bgmat.albedo_color = Color(0.06, 0.05, 0.04)
	bgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgmat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(bg)

	_hp_fill = MeshInstance3D.new()
	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(2.0 * float(size) * 0.62, 0.16, 0.1)
	_hp_fill.mesh = fm
	_hp_fill.position = Vector3(0.0, 0.0, 0.01)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.albedo_color = Color("#22C55E")
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill.material_override = fmat
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(_hp_fill)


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
			mat.albedo_color = Color("#22C55E") if ratio > 0.5 else (Color("#F59E0B") if ratio > 0.25 else Color("#EF4444"))
