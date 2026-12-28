class_name Projectile3D
extends Node3D

## Parabolic 3D arrows, fast British musket tracers with muzzle smoke, tumbling boulders, and firepots.
## Uses statically cached meshes/materials so volleys stay allocation-free at 60 FPS!

static var _arrow_mesh: CylinderMesh = null
static var _arrow_mat: StandardMaterial3D = null
static var _musket_mesh: CylinderMesh = null
static var _musket_mat: StandardMaterial3D = null
static var _fire_mesh: SphereMesh = null
static var _fire_mat: StandardMaterial3D = null
static var _ball_mesh: SphereMesh = null
static var _ball_mat: StandardMaterial3D = null

var start_pos: Vector3 = Vector3.ZERO
var target_pos: Vector3 = Vector3.ZERO
var target_node: Node3D = null
var progress: float = 0.0
var duration: float = 0.45
var arc_height: float = 2.6
var damage: float = 20.0
var splash_radius_tiles: float = 0.0
var projectile_kind: String = "arrow"
var wall_multiplier: float = 1.0
var targets_provider: Callable


static func _ensure_cache() -> void:
	if _arrow_mesh == null:
		_arrow_mesh = CylinderMesh.new()
		_arrow_mesh.top_radius = 0.035
		_arrow_mesh.bottom_radius = 0.035
		_arrow_mesh.height = 1.0
		_arrow_mesh.radial_segments = 5
		_arrow_mat = StandardMaterial3D.new()
		_arrow_mat.albedo_color = Color("#FEF08A")
		_arrow_mat.emission_enabled = true
		_arrow_mat.emission = Color("#F59E0B")
		_arrow_mat.emission_energy_multiplier = 1.6
		_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		_musket_mesh = CylinderMesh.new()
		_musket_mesh.top_radius = 0.045
		_musket_mesh.bottom_radius = 0.045
		_musket_mesh.height = 1.25
		_musket_mesh.radial_segments = 5
		_musket_mat = StandardMaterial3D.new()
		_musket_mat.albedo_color = Color("#FFFBEB")
		_musket_mat.emission_enabled = true
		_musket_mat.emission = Color("#FDBA74")
		_musket_mat.emission_energy_multiplier = 2.8
		_musket_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		_fire_mesh = SphereMesh.new()
		_fire_mesh.radius = 0.30
		_fire_mesh.height = 0.60
		_fire_mesh.radial_segments = 7
		_fire_mesh.rings = 4
		_fire_mat = StandardMaterial3D.new()
		_fire_mat.albedo_color = Color("#FF6A00")
		_fire_mat.emission_enabled = true
		_fire_mat.emission = Color("#FF7A18")
		_fire_mat.emission_energy_multiplier = 3.2
		_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = 0.28
		_ball_mesh.height = 0.56
		_ball_mesh.radial_segments = 7
		_ball_mesh.rings = 4
		_ball_mat = StandardMaterial3D.new()
		_ball_mat.albedo_color = Color("#374151")
		_ball_mat.roughness = 0.65


func setup(
	p_start: Vector3,
	p_target: Node3D,
	p_damage: float,
	p_kind: String,
	p_splash: float = 0.0,
	p_wall_mult: float = 1.0,
	p_targets_provider: Callable = Callable()
) -> void:
	start_pos = p_start
	target_node = p_target
	target_pos = p_target.global_position if is_instance_valid(p_target) else p_start
	damage = p_damage
	projectile_kind = p_kind
	splash_radius_tiles = p_splash
	wall_multiplier = p_wall_mult
	targets_provider = p_targets_provider

	var dist: float = start_pos.distance_to(target_pos)
	var spd: float = 28.0 if projectile_kind == "musket" else (19.0 if projectile_kind == "arrow" else (12.5 if projectile_kind == "fire" else 11.5))
	duration = clampf(dist / spd, 0.12, 1.25)
	arc_height = 0.35 if projectile_kind == "musket" else clampf(dist * 0.3, 1.2, 6.8)
	global_position = start_pos
	_build_mesh()
	if projectile_kind == "musket" and get_parent() is Node3D:
		Vfx3D.spawn_fire_burst(get_parent() as Node3D, start_pos, 0.38)


func _build_mesh() -> void:
	if projectile_kind == "cannonball":
		var boulder: PackedScene = GameData.get_kaykit("buildings/projectile_catapult.gltf")
		if boulder != null:
			var bn: Node3D = Node3D.new()
			bn.scale = Vector3(1.15, 1.15, 1.15)
			var bi: Node = boulder.instantiate()
			GameData.disable_shadows_recursive(bi)
			bn.add_child(bi)
			add_child(bn)
			return

	_ensure_cache()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if projectile_kind == "arrow":
		mi.mesh = _arrow_mesh
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mi.material_override = _arrow_mat
	elif projectile_kind == "musket":
		mi.mesh = _musket_mesh
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mi.material_override = _musket_mat
	elif projectile_kind == "fire":
		mi.mesh = _fire_mesh
		mi.material_override = _fire_mat
	else:
		mi.mesh = _ball_mesh
		mi.material_override = _ball_mat
	add_child(mi)


func _process(delta: float) -> void:
	if is_instance_valid(target_node):
		target_pos = target_node.global_position + Vector3(0.0, 0.9, 0.0)

	var prev: Vector3 = global_position
	progress = minf(1.0, progress + delta / maxf(0.05, duration))
	var base: Vector3 = start_pos.lerp(target_pos, progress)
	var h: float = sin(progress * PI) * arc_height
	global_position = Vector3(base.x, base.y + h, base.z)
	if projectile_kind == "cannonball":
		rotate_x(delta * 9.0)
		rotate_z(delta * 6.0)
	elif global_position.distance_squared_to(prev) > 0.0001 and (projectile_kind == "arrow" or projectile_kind == "musket"):
		look_at(global_position + (global_position - prev), Vector3.UP)

	if progress >= 1.0:
		_impact()


func _impact() -> void:
	if splash_radius_tiles > 0.0 and targets_provider.is_valid():
		var impact_g: Vector2 = TerrainBuilder3D.world_to_grid(target_pos)
		var list: Array = (targets_provider.call() as Array).duplicate()
		for cand in list:
			if not is_instance_valid(cand):
				continue
			var cg: Vector2 = cand.get_grid_center() if cand.has_method("get_grid_center") else TerrainBuilder3D.world_to_grid(cand.global_position)
			if cg.distance_to(impact_g) <= splash_radius_tiles:
				_deal(cand, damage)
		if get_parent() is Node3D:
			Vfx3D.spawn_fire_burst(get_parent() as Node3D, target_pos, 1.1)
	else:
		if is_instance_valid(target_node):
			_deal(target_node, damage)
		if projectile_kind != "arrow" and get_parent() is Node3D:
			Vfx3D.spawn_fire_burst(get_parent() as Node3D, target_pos, 0.42 if projectile_kind == "musket" else 0.85)
	queue_free()


func _deal(node: Node3D, amt: float) -> void:
	if node.has_method("take_damage"):
		var mult: float = 1.0
		if node is Building3D and (node as Building3D).building_id == "wall":
			mult = wall_multiplier
		node.take_damage(amt * mult)
