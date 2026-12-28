class_name Vfx3D
extends RefCounted

## Android Mobile-safe 3D particle VFX factory with static mesh/material caching
## and burst caps so massive sieges stay smooth with zero frame spikes!

const MAX_ACTIVE_BURSTS: int = 6

static var _active_bursts: int = 0
static var _cache: Dictionary = {}
static var _torus_mesh: TorusMesh = null


static func _get_box_mesh(key: String, size: Vector3, color: Color) -> BoxMesh:
	if _cache.has(key):
		return _cache[key] as BoxMesh
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.88
	m.material = mat
	_cache[key] = m
	return m


static func _get_sphere_mesh(key: String, radius: float, color: Color, unshaded: bool = false, emit_energy: float = 0.0) -> SphereMesh:
	if _cache.has(key):
		return _cache[key] as SphereMesh
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit_energy
	m.material = mat
	_cache[key] = m
	return m


static func _auto_free(node: Node, delay: float, count_burst: bool = false) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		if count_burst:
			_active_bursts = maxi(0, _active_bursts - 1)
		return
	var timer: SceneTreeTimer = node.get_tree().create_timer(delay)
	timer.timeout.connect(func():
		if count_burst:
			_active_bursts = maxi(0, _active_bursts - 1)
		if is_instance_valid(node):
			node.queue_free()
	)


static func spawn_rubble_burst(parent: Node3D, pos: Vector3, stone_col: Color, big: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	if not big and _active_bursts >= MAX_ACTIVE_BURSTS:
		return
	_active_bursts += 1
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	root.position = pos + Vector3(0.0, 0.8, 0.0)

	var ckey: String = "box_%s_%s" % [str(big), stone_col.to_html(false)]
	var debris: CPUParticles3D = CPUParticles3D.new()
	debris.one_shot = true
	debris.explosiveness = 0.92
	debris.amount = 16 if big else 8
	debris.lifetime = 0.95
	debris.mesh = _get_box_mesh(ckey, Vector3(0.32, 0.24, 0.28), stone_col)
	debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	debris.direction = Vector3(0.0, 1.0, 0.0)
	debris.spread = 62.0
	debris.initial_velocity_min = 4.2 if big else 2.8
	debris.initial_velocity_max = 9.5 if big else 6.0
	debris.gravity = Vector3(0.0, -18.0, 0.0)
	debris.scale_amount_min = 0.65
	debris.scale_amount_max = 1.35 if big else 0.95
	debris.angular_velocity_min = -220.0
	debris.angular_velocity_max = 220.0
	root.add_child(debris)
	debris.emitting = true

	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.88
	dust.amount = 10 if big else 5
	dust.lifetime = 0.82
	dust.mesh = _get_sphere_mesh("dust_big" if big else "dust_sm", 0.52 if big else 0.34, Color(0.82, 0.76, 0.66, 0.72), true)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.direction = Vector3(0.0, 1.0, 0.0)
	dust.spread = 78.0
	dust.initial_velocity_min = 1.2
	dust.initial_velocity_max = 3.6
	dust.gravity = Vector3(0.0, 0.8, 0.0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.65 if big else 1.1
	root.add_child(dust)
	dust.emitting = true

	_auto_free(root, 1.3, true)


static func spawn_fire_burst(parent: Node3D, pos: Vector3, scale_mult: float = 1.0) -> void:
	if not is_instance_valid(parent) or _active_bursts >= MAX_ACTIVE_BURSTS:
		return
	_active_bursts += 1
	var root: Node3D = Node3D.new()
	parent.add_child(root)
	root.position = pos + Vector3(0.0, 0.4, 0.0)

	var flames: CPUParticles3D = CPUParticles3D.new()
	flames.one_shot = true
	flames.explosiveness = 0.95
	flames.amount = clampi(int(11.0 * scale_mult), 6, 16)
	flames.lifetime = 0.48
	flames.mesh = _get_sphere_mesh("flame", 0.34, Color("#FF7A18"), true, 2.5)
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.direction = Vector3(0.0, 1.0, 0.0)
	flames.spread = 72.0
	flames.initial_velocity_min = 2.0
	flames.initial_velocity_max = 6.0 * scale_mult
	flames.gravity = Vector3(0.0, 2.2, 0.0)
	flames.scale_amount_min = 0.45 * scale_mult
	flames.scale_amount_max = 1.35 * scale_mult
	root.add_child(flames)
	flames.emitting = true

	var smoke: CPUParticles3D = CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.82
	smoke.amount = clampi(int(6.0 * scale_mult), 4, 10)
	smoke.lifetime = 0.85
	smoke.mesh = _get_sphere_mesh("smoke", 0.38, Color(0.24, 0.21, 0.19, 0.72), true)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.direction = Vector3(0.0, 1.0, 0.0)
	smoke.spread = 48.0
	smoke.initial_velocity_min = 1.4
	smoke.initial_velocity_max = 3.0
	smoke.gravity = Vector3(0.0, 1.8, 0.0)
	smoke.scale_amount_min = 0.6 * scale_mult
	smoke.scale_amount_max = 1.2 * scale_mult
	root.add_child(smoke)
	smoke.emitting = true

	_auto_free(root, 1.2, true)


static func spawn_hero_shockwave(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	if not is_instance_valid(parent):
		return
	if _torus_mesh == null:
		_torus_mesh = TorusMesh.new()
		_torus_mesh.inner_radius = 0.72
		_torus_mesh.outer_radius = 1.0
		_torus_mesh.rings = 20
		_torus_mesh.ring_segments = 6

	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = _torus_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.scale = Vector3(0.4, 0.4, 0.4)
	parent.add_child(ring)
	ring.position = pos + Vector3(0.0, 0.35, 0.0)

	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius * 2.0, 0.8, radius * 2.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tw.finished.connect(func():
		if is_instance_valid(ring):
			ring.queue_free()
	)

	var sparks: CPUParticles3D = CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.amount = 16
	sparks.lifetime = 0.65
	sparks.mesh = _get_sphere_mesh("spark_%s" % color.to_html(false), 0.16, color, true, 3.0)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 80.0
	sparks.initial_velocity_min = 3.5
	sparks.initial_velocity_max = 8.0
	sparks.gravity = Vector3(0.0, -9.0, 0.0)
	parent.add_child(sparks)
	sparks.position = pos + Vector3(0.0, 0.6, 0.0)
	sparks.emitting = true
	_auto_free(sparks, 1.0, false)
