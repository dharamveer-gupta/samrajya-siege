class_name TerrainBuilder3D
extends Node3D

## Builds a lush 3D sunlit medieval/Bharat diorama valley:
## textured grass plateau, dirt siege roads, stepped cliffs, turquoise river moat,
## banyan/pine trees, and boulders casting real shadows!

const GRID_SIZE: int = 20
const TILE_SIZE: float = 2.0


static func grid_to_world(gx: float, gy: float) -> Vector3:
	return Vector3((gx - float(GRID_SIZE) * 0.5) * TILE_SIZE, 0.0, (gy - float(GRID_SIZE) * 0.5) * TILE_SIZE)


static func world_to_grid(pos: Vector3) -> Vector2:
	return Vector2(pos.x / TILE_SIZE + float(GRID_SIZE) * 0.5, pos.z / TILE_SIZE + float(GRID_SIZE) * 0.5)


static func is_inside(gx: int, gy: int, size: int = 1) -> bool:
	return gx >= 0 and gy >= 0 and (gx + size) <= GRID_SIZE and (gy + size) <= GRID_SIZE


func build_valley(empire_id: String = "gupta") -> void:
	for c in get_children():
		c.queue_free()

	var is_desert: bool = (empire_id == "rajput" or empire_id == "persian")
	var grass_a: Color = Color("#C2A86C") if is_desert else Color("#5C8D3E")
	var grass_b: Color = Color("#AE9458") if is_desert else Color("#4C7A33")
	var cliff_col: Color = Color("#A87C55") if is_desert else Color("#7A6852")
	var water_col: Color = Color("#2C8DA6")

	# Procedural subtle painted grass/sand texture so terrain never looks plastic flat!
	var tex: ImageTexture = _make_ground_texture(grass_a, grass_b, is_desert)

	# Main buildable plateau (42x42 units)
	var plateau: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(44.0, 2.2, 44.0)
	plateau.mesh = pm
	plateau.position = Vector3(0.0, -1.1, 0.0)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_texture = tex
	pmat.uv1_scale = Vector3(6.0, 6.0, 6.0)
	pmat.roughness = 0.92
	plateau.material_override = pmat
	add_child(plateau)

	# Subtle dirt siege approach roads along cardinal axes
	var road_mat: StandardMaterial3D = StandardMaterial3D.new()
	road_mat.albedo_color = Color("#B79B6B") if not is_desert else Color("#9C8250")
	road_mat.roughness = 0.98
	for rot_y in [0.0, 90.0]:
		var road: MeshInstance3D = MeshInstance3D.new()
		var rm: BoxMesh = BoxMesh.new()
		rm.size = Vector3(3.4, 0.04, 43.2)
		road.mesh = rm
		road.position = Vector3(0.0, 0.01, 0.0)
		road.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		road.material_override = road_mat
		road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(road)

	# Lower rocky cliff skirt framing the valley island
	var skirt: MeshInstance3D = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new()
	sm.size = Vector3(48.0, 3.4, 48.0)
	skirt.mesh = sm
	skirt.position = Vector3(0.0, -3.6, 0.0)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = cliff_col
	smat.roughness = 0.95
	skirt.material_override = smat
	add_child(skirt)

	# Surrounding turquoise moat / valley river plane
	var water: MeshInstance3D = MeshInstance3D.new()
	var wm: PlaneMesh = PlaneMesh.new()
	wm.size = Vector2(180.0, 180.0)
	water.mesh = wm
	water.position = Vector3(0.0, -2.6, 0.0)
	var wmat: StandardMaterial3D = StandardMaterial3D.new()
	wmat.albedo_color = water_col
	wmat.roughness = 0.18
	wmat.metallic = 0.25
	water.material_override = wmat
	add_child(water)

	# Outer rim distant forested banks for scenic Castle Siege framing
	var bank_mat: StandardMaterial3D = StandardMaterial3D.new()
	bank_mat.albedo_color = grass_b.darkened(0.08)
	bank_mat.roughness = 0.95
	var bank_positions: Array = [
		Vector3(-42, -1.6, -24), Vector3(42, -1.6, -20),
		Vector3(-34, -1.6, 36), Vector3(36, -1.6, 34),
		Vector3(0, -1.4, -44)
	]
	for bp in bank_positions:
		var mound: MeshInstance3D = MeshInstance3D.new()
		var mm: CylinderMesh = CylinderMesh.new()
		mm.top_radius = 16.0
		mm.bottom_radius = 22.0
		mm.height = 4.2
		mm.radial_segments = 10
		mound.mesh = mm
		mound.position = bp
		mound.material_override = bank_mat
		add_child(mound)

	# Decorative trees & boulders along the outer plateau edge (leaving 20x20 grid clear!)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 10842
	for i in range(38):
		var side: int = i % 4
		var t: float = rng.randf_range(-21.2, 21.2)
		var out: float = rng.randf_range(20.6, 21.8)
		var pos: Vector3 = Vector3.ZERO
		match side:
			0: pos = Vector3(t, 0.0, -out)
			1: pos = Vector3(t, 0.0, out)
			2: pos = Vector3(-out, 0.0, t)
			3: pos = Vector3(out, 0.0, t)
		if absf(t) < 2.6:
			continue  # Keep dirt siege roads clear!
		if i % 4 == 0:
			_add_boulder(pos, cliff_col.lightened(rng.randf_range(-0.08, 0.12)), rng.randf_range(0.7, 1.35))
		elif is_desert or (i % 3 == 0):
			_add_banyan_tree(pos, rng.randf_range(0.85, 1.45), is_desert)
		else:
			_add_pine_tree(pos, rng.randf_range(0.9, 1.5))

	# Crisp faint build grid lines right above terrain
	var grid_root: Node3D = _build_grid_lines()
	add_child(grid_root)


func _make_ground_texture(c1: Color, c2: Color, is_desert: bool) -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77 if not is_desert else 99
	for y in range(sz):
		for x in range(sz):
			var checker: float = 0.25 if ((x / 16 + y / 16) % 2 == 0) else 0.0
			var grain: float = rng.randf_range(-0.08, 0.08)
			var wave: float = sin(float(x) * 0.18) * cos(float(y) * 0.16) * 0.08
			var t: float = clampf(0.45 + checker + grain + wave, 0.0, 1.0)
			img.set_pixel(x, y, c1.lerp(c2, t))
	return ImageTexture.create_from_image(img)


func _add_banyan_tree(pos: Vector3, sc: float, dry: bool) -> void:
	var tree: Node3D = Node3D.new()
	tree.position = pos
	add_child(tree)

	var trunk: MeshInstance3D = MeshInstance3D.new()
	var tm: CylinderMesh = CylinderMesh.new()
	tm.top_radius = 0.18 * sc
	tm.bottom_radius = 0.36 * sc
	tm.height = 1.9 * sc
	tm.radial_segments = 7
	trunk.mesh = tm
	trunk.position = Vector3(0.0, 0.95 * sc, 0.0)
	var tmat: StandardMaterial3D = StandardMaterial3D.new()
	tmat.albedo_color = Color("#5C4033")
	tmat.roughness = 0.95
	trunk.material_override = tmat
	tree.add_child(trunk)

	var lcol: Color = Color("#6C8E3E") if dry else Color("#2F7D32")
	var lmat: StandardMaterial3D = StandardMaterial3D.new()
	lmat.albedo_color = lcol
	lmat.roughness = 0.88
	var blobs: Array = [
		Vector3(0.0, 2.35 * sc, 0.0),
		Vector3(0.75 * sc, 2.0 * sc, 0.35 * sc),
		Vector3(-0.7 * sc, 2.05 * sc, -0.3 * sc),
		Vector3(0.15 * sc, 2.75 * sc, -0.2 * sc)
	]
	for b in blobs:
		var crown: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.92 * sc
		sm.height = 1.45 * sc
		sm.radial_segments = 8
		sm.rings = 5
		crown.mesh = sm
		crown.position = b
		crown.material_override = lmat
		tree.add_child(crown)


func _add_pine_tree(pos: Vector3, sc: float) -> void:
	var tree: Node3D = Node3D.new()
	tree.position = pos
	add_child(tree)

	var trunk: MeshInstance3D = MeshInstance3D.new()
	var tm: CylinderMesh = CylinderMesh.new()
	tm.top_radius = 0.14 * sc
	tm.bottom_radius = 0.24 * sc
	tm.height = 1.2 * sc
	tm.radial_segments = 6
	trunk.mesh = tm
	trunk.position = Vector3(0.0, 0.6 * sc, 0.0)
	var tmat: StandardMaterial3D = StandardMaterial3D.new()
	tmat.albedo_color = Color("#4E342E")
	trunk.material_override = tmat
	tree.add_child(trunk)

	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = Color("#245C36")
	cmat.roughness = 0.9
	for tier in range(3):
		var cone: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.06 * sc
		cm.bottom_radius = (1.15 - float(tier) * 0.24) * sc
		cm.height = 1.5 * sc
		cm.radial_segments = 7
		cone.mesh = cm
		cone.position = Vector3(0.0, (1.5 + float(tier) * 0.95) * sc, 0.0)
		cone.material_override = cmat
		tree.add_child(cone)


func _add_boulder(pos: Vector3, col: Color, sc: float) -> void:
	var rock: MeshInstance3D = MeshInstance3D.new()
	var rm: SphereMesh = SphereMesh.new()
	rm.radius = 0.65 * sc
	rm.height = 0.9 * sc
	rm.radial_segments = 6
	rm.rings = 3
	rock.mesh = rm
	rock.position = pos + Vector3(0.0, 0.28 * sc, 0.0)
	rock.scale = Vector3(1.15, 0.72, 0.92)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.96
	rock.material_override = mat
	add_child(rock)


func _build_grid_lines() -> Node3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var im: ImmediateMesh = ImmediateMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.14)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var half: float = float(GRID_SIZE) * 0.5 * TILE_SIZE
	for i in range(GRID_SIZE + 1):
		var c: float = (float(i) - float(GRID_SIZE) * 0.5) * TILE_SIZE
		im.surface_add_vertex(Vector3(c, 0.03, -half))
		im.surface_add_vertex(Vector3(c, 0.03, half))
		im.surface_add_vertex(Vector3(-half, 0.03, c))
		im.surface_add_vertex(Vector3(half, 0.03, c))
	im.surface_end()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
