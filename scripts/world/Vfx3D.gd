class_name Vfx3D
extends RefCounted

## Android Mobile-safe 3D particle VFX factory (uses CPUParticles3D for universal Adreno/Mali/PowerVR support).


static func _make_box_mesh(size: Vector3, color: Color, unshaded: bool = false, emit_energy: float = 0.0) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit_energy
	mat.roughness = 0.85
	m.material = mat
	return m


static func _make_sphere_mesh(radius: float, color: Color, unshaded: bool = false, emit_energy: float = 0.0) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 8
	m.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit_energy
	m.material = mat
	return m


static func _auto_free(node: Node, delay: float) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var timer: SceneTreeTimer = node.get_tree().create_timer(delay)
	timer.timeout.connect(func():
		if is_instance_valid(node):
			node.queue_free()
	)


static func spawn_rubble_burst(parent: Node3D, pos: Vector3, stone_col: Color, big: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	var root: Node3D = Node3D.new()
	root.position = pos + Vector3(0.0, 0.8, 0.0)
	parent.add_child(root)

	# Tumbling stone blocks
	var debris: CPUParticles3D = CPUParticles3D.new()
	debris.one_shot = true
	debris.explosiveness = 0.92
	debris.amount = 28 if big else 14
	debris.lifetime = 1.15
	debris.mesh = _make_box_mesh(Vector3(0.32, 0.24, 0.28), stone_col)
	debris.direction = Vector3(0.0, 1.0, 0.0)
	debris.spread = 62.0
	debris.initial_velocity_min = 4.5 if big else 3.0
	debris.initial_velocity_max = 10.5 if big else 6.8
	debris.gravity = Vector3(0.0, -18.0, 0.0)
	debris.scale_amount_min = 0.6
	debris.scale_amount_max = 1.45 if big else 1.0
	debris.angular_velocity_min = -260.0
	debris.angular_velocity_max = 260.0
	root.add_child(debris)
	debris.emitting = true

	# Billowing dust cloud
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.88
	dust.amount = 18 if big else 10
	dust.lifetime = 1.0
	dust.mesh = _make_sphere_mesh(0.55 if big else 0.35, Color(0.82, 0.76, 0.66, 0.82))
	dust.direction = Vector3(0.0, 1.0, 0.0)
	dust.spread = 80.0
	dust.initial_velocity_min = 1.2
	dust.initial_velocity_max = 3.8
	dust.gravity = Vector3(0.0, 0.8, 0.0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.8 if big else 1.2
	root.add_child(dust)
	dust.emitting = true

	_auto_free(root, 1.8)


static func spawn_fire_burst(parent: Node3D, pos: Vector3, scale_mult: float = 1.0) -> void:
	if not is_instance_valid(parent):
		return
	var root: Node3D = Node3D.new()
	root.position = pos + Vector3(0.0, 0.4, 0.0)
	parent.add_child(root)

	var flames: CPUParticles3D = CPUParticles3D.new()
	flames.one_shot = true
	flames.explosiveness = 0.95
	flames.amount = int(18.0 * scale_mult)
	flames.lifetime = 0.55
	flames.mesh = _make_sphere_mesh(0.32 * scale_mult, Color("#FF7A18"), true, 2.4)
	flames.direction = Vector3(0.0, 1.0, 0.0)
	flames.spread = 75.0
	flames.initial_velocity_min = 2.0
	flames.initial_velocity_max = 6.5 * scale_mult
	flames.gravity = Vector3(0.0, 2.5, 0.0)
	flames.scale_amount_min = 0.4
	flames.scale_amount_max = 1.4
	root.add_child(flames)
	flames.emitting = true

	var smoke: CPUParticles3D = CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.82
	smoke.amount = int(10.0 * scale_mult)
	smoke.lifetime = 1.1
	smoke.mesh = _make_sphere_mesh(0.38 * scale_mult, Color(0.22, 0.2, 0.19, 0.85))
	smoke.direction = Vector3(0.0, 1.0, 0.0)
	smoke.spread = 50.0
	smoke.initial_velocity_min = 1.4
	smoke.initial_velocity_max = 3.2
	smoke.gravity = Vector3(0.0, 1.8, 0.0)
	root.add_child(smoke)
	smoke.emitting = true

	_auto_free(root, 1.6)


static func spawn_hero_shockwave(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	if not is_instance_valid(parent):
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 8
	ring.mesh = tm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position = pos + Vector3(0.0, 0.35, 0.0)
	ring.scale = Vector3(0.4, 0.4, 0.4)
	parent.add_child(ring)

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
	sparks.amount = 26
	sparks.lifetime = 0.75
	sparks.position = pos + Vector3(0.0, 0.6, 0.0)
	sparks.mesh = _make_sphere_mesh(0.16, color, true, 3.2)
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 80.0
	sparks.initial_velocity_min = 3.5
	sparks.initial_velocity_max = 8.5
	sparks.gravity = Vector3(0.0, -9.0, 0.0)
	parent.add_child(sparks)
	sparks.emitting = true
	_auto_free(sparks, 1.2)
