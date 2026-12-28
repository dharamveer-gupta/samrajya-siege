class_name Projectile3D
extends Node3D

## Parabolic 3D arrows, tumbling KayKit catapult boulders, and blazing firepots with VFX bursts!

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
	var spd: float = 19.0 if projectile_kind == "arrow" else (12.5 if projectile_kind == "fire" else 11.5)
	duration = clampf(dist / spd, 0.16, 1.25)
	arc_height = clampf(dist * 0.3, 1.2, 6.8)
	global_position = start_pos
	_build_mesh()


func _build_mesh() -> void:
	if projectile_kind == "cannonball":
		var boulder: PackedScene = GameData.get_kaykit("buildings/projectile_catapult.gltf")
		if boulder != null:
			var bn: Node3D = Node3D.new()
			bn.scale = Vector3(1.15, 1.15, 1.15)
			bn.add_child(boulder.instantiate())
			add_child(bn)
			return

	var mi: MeshInstance3D = MeshInstance3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	if projectile_kind == "arrow":
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = 1.0
		mi.mesh = cm
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mat.albedo_color = Color("#FEF08A")
		mat.emission_enabled = true
		mat.emission = Color("#F59E0B")
		mat.emission_energy_multiplier = 1.5
	elif projectile_kind == "fire":
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.64
		mi.mesh = sm
		mat.albedo_color = Color("#FF6A00")
		mat.emission_enabled = true
		mat.emission = Color("#FF7A18")
		mat.emission_energy_multiplier = 3.6
	else:
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		mi.mesh = sm
		mat.albedo_color = Color("#374151")
	mi.material_override = mat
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
	elif global_position.distance_squared_to(prev) > 0.0001 and projectile_kind == "arrow":
		look_at(global_position + (global_position - prev), Vector3.UP)

	if progress >= 1.0:
		_impact()


func _impact() -> void:
	if splash_radius_tiles > 0.0 and targets_provider.is_valid():
		var impact_g: Vector2 = TerrainBuilder3D.world_to_grid(target_pos)
		var list: Array = targets_provider.call()
		for cand in list:
			if not is_instance_valid(cand):
				continue
			var cg: Vector2 = cand.get_grid_center() if cand.has_method("get_grid_center") else TerrainBuilder3D.world_to_grid(cand.global_position)
			if cg.distance_to(impact_g) <= splash_radius_tiles:
				_deal(cand, damage)
		if get_parent() is Node3D:
			Vfx3D.spawn_fire_burst(get_parent() as Node3D, target_pos, 1.2)
	else:
		if is_instance_valid(target_node):
			_deal(target_node, damage)
		if projectile_kind != "arrow" and get_parent() is Node3D:
			Vfx3D.spawn_fire_burst(get_parent() as Node3D, target_pos, 0.9)
	queue_free()


func _deal(node: Node3D, amt: float) -> void:
	if node.has_method("take_damage"):
		var mult: float = 1.0
		if node is Building3D and (node as Building3D).building_id == "wall":
			mult = wall_multiplier
		node.take_damage(amt * mult)
