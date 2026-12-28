class_name TerrainBuilder3D
extends Node3D

## Builds a lush, living 3D Castle Siege valley using REAL sculpted CC0 KayKit models:
## - Sunlit emerald/sandstone meadow plateau with paved royal courtyard & dirt siege roads
## - Animated rippling turquoise river/moat with lily pads & stone approach bridge
## - Sculpted mountains, rolling tree-covered hills, dense forest borders, boulders
## - Medieval siege props (tents, flags, crates, barrels, weapon racks) & drifting 3D clouds!

const GRID_SIZE: int = 20
const TILE_SIZE: float = 2.0

var _water_mat: StandardMaterial3D = null
var _grid_lines: Node3D = null
var _clouds: Array = []
var _time: float = 0.0


static func grid_to_world(gx: float, gy: float) -> Vector3:
	return Vector3((gx - float(GRID_SIZE) * 0.5) * TILE_SIZE, 0.0, (gy - float(GRID_SIZE) * 0.5) * TILE_SIZE)


static func world_to_grid(pos: Vector3) -> Vector2:
	return Vector2(pos.x / TILE_SIZE + float(GRID_SIZE) * 0.5, pos.z / TILE_SIZE + float(GRID_SIZE) * 0.5)


static func is_inside(gx: int, gy: int, size: int = 1) -> bool:
	return gx >= 0 and gy >= 0 and (gx + size) <= GRID_SIZE and (gy + size) <= GRID_SIZE


func _process(delta: float) -> void:
	_time += delta
	if _water_mat != null:
		_water_mat.uv1_offset = Vector3(_time * 0.04, sin(_time * 0.4) * 0.02, 0.0)
	for cl in _clouds:
		if is_instance_valid(cl):
			var node: Node3D = cl as Node3D
			node.position.x += delta * 0.85
			if node.position.x > 66.0:
				node.position.x = -66.0


func build_valley(empire_id: String = "gupta", show_siege_camp: bool = false) -> void:
	for c in get_children():
		c.queue_free()
	_clouds.clear()

	var is_desert: bool = (empire_id == "rajput" or empire_id == "persian")
	var grass_a: Color = Color("#C9B072") if is_desert else Color("#6CA044")
	var grass_b: Color = Color("#B59B5F") if is_desert else Color("#588A38")
	var cliff_col: Color = Color("#A87C55") if is_desert else Color("#7A6852")

	# 1. Lush painted grass/sand plateau (44x44)
	var ptex: ImageTexture = _make_ground_texture(grass_a, grass_b, is_desert)
	var plateau: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(44.0, 2.4, 44.0)
	plateau.mesh = pm
	plateau.position = Vector3(0.0, -1.2, 0.0)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_texture = ptex
	pmat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	pmat.roughness = 0.94
	plateau.material_override = pmat
	add_child(plateau)

	# 2. Central courtyard stone plaza beneath the Keep
	var plaza: MeshInstance3D = MeshInstance3D.new()
	var plm: BoxMesh = BoxMesh.new()
	plm.size = Vector3(13.5, 0.06, 13.5)
	plaza.mesh = plm
	plaza.position = Vector3(0.0, 0.015, 0.0)
	var plmat: StandardMaterial3D = StandardMaterial3D.new()
	plmat.albedo_texture = _make_cobble_texture(is_desert)
	plmat.uv1_scale = Vector3(4.0, 4.0, 4.0)
	plmat.roughness = 0.92
	plaza.material_override = plmat
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plaza)

	# 3. Cobblestone/dirt siege approach roads crossing the valley
	var road_mat: StandardMaterial3D = StandardMaterial3D.new()
	road_mat.albedo_color = Color("#BFA270") if not is_desert else Color("#A68A56")
	road_mat.roughness = 0.98
	for rot_y in [0.0, 90.0]:
		var road: MeshInstance3D = MeshInstance3D.new()
		var rm: BoxMesh = BoxMesh.new()
		rm.size = Vector3(3.6, 0.04, 44.2)
		road.mesh = rm
		road.position = Vector3(0.0, 0.008, 0.0)
		road.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		road.material_override = road_mat
		road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(road)

	# 4. Rocky cliff skirt + shimmering animated turquoise river moat
	var skirt: MeshInstance3D = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new()
	sm.size = Vector3(47.2, 3.6, 47.2)
	skirt.mesh = sm
	skirt.position = Vector3(0.0, -3.5, 0.0)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = cliff_col
	smat.roughness = 0.95
	skirt.material_override = smat
	add_child(skirt)

	var water: MeshInstance3D = MeshInstance3D.new()
	var wm: PlaneMesh = PlaneMesh.new()
	wm.size = Vector2(220.0, 220.0)
	water.mesh = wm
	water.position = Vector3(0.0, -2.15, 0.0)
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_texture = _make_water_texture()
	_water_mat.uv1_scale = Vector3(14.0, 14.0, 14.0)
	_water_mat.roughness = 0.16
	_water_mat.metallic = 0.25
	water.material_override = _water_mat
	add_child(water)

	# Stone bridge connecting the southern road across the moat!
	_place_model("buildings/building_bridge_A.gltf", Vector3(0.0, -1.95, 25.0), 3.4, 90.0)
	_place_model("buildings/building_bridge_A.gltf", Vector3(25.0, -1.95, 0.0), 3.4, 0.0)

	# 5. Scenic sculpted 3D mountains & forested hills encircling the valley!
	var mt_list: Array = [
		["nature/mountain_A_grass_trees.gltf", Vector3(-34, -2.2, -32), 11.5, 18.0],
		["nature/mountain_B_grass_trees.gltf", Vector3(-8, -2.2, -40), 13.0, -24.0],
		["nature/mountain_C_grass_trees.gltf", Vector3(24, -2.2, -36), 11.8, 35.0],
		["nature/mountain_A_grass_trees.gltf", Vector3(-42, -2.2, -4), 10.5, 72.0],
		["nature/mountain_B_grass_trees.gltf", Vector3(44, -2.2, -12), 10.8, -60.0],
		["nature/hills_A_trees.gltf", Vector3(-32, -2.1, 18), 8.2, 12.0],
		["nature/hills_B_trees.gltf", Vector3(34, -2.1, 20), 8.5, -18.0],
		["nature/hills_C_trees.gltf", Vector3(-24, -2.1, -24), 7.2, 48.0],
		["nature/hills_A_trees.gltf", Vector3(14, -2.1, -30), 7.5, -35.0],
		["nature/hills_B_trees.gltf", Vector3(-16, -2.1, 34), 7.8, 22.0],
		["nature/hills_C_trees.gltf", Vector3(18, -2.1, 35), 8.0, -40.0],
	]
	for mt in mt_list:
		_place_model(str(mt[0]), mt[1] as Vector3, float(mt[2]), float(mt[3]))

	# 6. Lush tree clusters & sculpted boulders hugging the plateau border (keeps 20x20 grid clear!)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var tree_models: Array = [
		"nature/trees_A_large.gltf", "nature/trees_A_medium.gltf",
		"nature/trees_B_large.gltf", "nature/trees_B_medium.gltf",
		"nature/tree_single_A.gltf", "nature/tree_single_B.gltf",
	]
	var rock_models: Array = ["nature/rock_single_A.gltf", "nature/rock_single_B.gltf", "nature/rock_single_C.gltf"]
	for i in range(44):
		var side: int = i % 4
		var t: float = rng.randf_range(-21.2, 21.2)
		var out: float = rng.randf_range(20.6, 21.7)
		if absf(t) < 2.8:
			continue
		var pos: Vector3 = Vector3.ZERO
		match side:
			0: pos = Vector3(t, 0.0, -out)
			1: pos = Vector3(t, 0.0, out)
			2: pos = Vector3(-out, 0.0, t)
			3: pos = Vector3(out, 0.0, t)
		if i % 4 == 0:
			_place_model(str(rock_models[i % rock_models.size()]), pos, rng.randf_range(1.6, 2.8), rng.randf_range(0.0, 360.0))
		else:
			_place_model(str(tree_models[i % tree_models.size()]), pos, rng.randf_range(2.2, 3.3), rng.randf_range(0.0, 360.0))

	# Floating water lilies in the moat
	for i in range(14):
		var ang: float = float(i) * TAU / 14.0
		var rr: float = rng.randf_range(26.0, 31.0)
		var lmodel: String = "nature/waterlily_A.gltf" if i % 2 == 0 else "nature/waterlily_B.gltf"
		_place_model(lmodel, Vector3(cos(ang) * rr, -2.12, sin(ang) * rr), rng.randf_range(2.2, 3.4), rng.randf_range(0.0, 360.0))

	# 7. Storytelling props: flags, supply crates, barrels, weapon racks & siege camp tents!
	var flag_p: String = "props/flag_yellow.gltf" if not show_siege_camp else "props/flag_red.gltf"
	_place_model(flag_p, Vector3(-2.6, 0.0, 19.6), 2.2, 0.0)
	_place_model(flag_p, Vector3(2.6, 0.0, 19.6), 2.2, 0.0)
	if show_siege_camp:
		_place_model("props/tent.gltf", Vector3(-16.5, 0.0, 17.5), 2.2, 40.0)
		_place_model("props/tent.gltf", Vector3(-13.8, 0.0, 18.8), 1.9, 15.0)
		_place_model("props/barrel.gltf", Vector3(-15.0, 0.0, 16.2), 1.8, 0.0)
		_place_model("props/crate_A_big.gltf", Vector3(16.0, 0.0, 17.2), 1.7, 25.0)
		_place_model("props/weaponrack.gltf", Vector3(14.2, 0.0, 18.0), 1.9, -20.0)
	else:
		_place_model("props/tent.gltf", Vector3(-17.8, 0.0, -16.8), 1.9, 30.0)
		_place_model("props/target.gltf", Vector3(17.5, 0.0, -16.2), 1.9, -45.0)
		_place_model("props/resource_lumber.gltf", Vector3(17.2, 0.0, 15.5), 1.7, 10.0)
		_place_model("props/resource_stone.gltf", Vector3(-17.0, 0.0, 16.0), 1.7, 25.0)

	# 8. Soft drifting 3D clouds high above the valley!
	for i in range(6):
		var cname: String = "nature/cloud_big.gltf" if i % 2 == 0 else "nature/cloud_small.gltf"
		var cnode: Node3D = _place_model(cname, Vector3(-48.0 + float(i) * 19.0, rng.randf_range(21.0, 27.0), rng.randf_range(-34.0, 12.0)), rng.randf_range(4.2, 6.2), rng.randf_range(0.0, 360.0))
		if cnode != null:
			_clouds.append(cnode)

	# Subtle placement grid overlay (hidden by default; shown only in Build/Move mode!)
	_grid_lines = _build_grid_lines()
	_grid_lines.visible = false
	add_child(_grid_lines)


func set_grid_visible(show_grid: bool) -> void:
	if is_instance_valid(_grid_lines):
		_grid_lines.visible = show_grid


func _place_model(rel: String, pos: Vector3, sc: float, rot_y_deg: float, cast_sh: bool = false) -> Node3D:
	var ps: PackedScene = GameData.get_kaykit(rel)
	if ps == null:
		return null
	var inst: Node = ps.instantiate()
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	root.scale = Vector3(sc, sc, sc)
	root.add_child(inst)
	if not cast_sh:
		GameData.disable_shadows_recursive(root)
	add_child(root)
	return root


func _make_ground_texture(c1: Color, c2: Color, is_desert: bool) -> ImageTexture:
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 44 if not is_desert else 88
	var c_dry: Color = Color("#D8C185") if is_desert else Color("#86AA4B")
	var c_soil: Color = Color("#9B7A4A") if is_desert else Color("#4F7633")
	for y in range(sz):
		var fy: float = float(y)
		for x in range(sz):
			var fx: float = float(x)
			var w1: float = sin(fx * 0.05) * cos(fy * 0.045) * 0.35
			var w2: float = sin((fx + fy) * 0.09) * 0.18 + cos((fx - fy * 1.2) * 0.14) * 0.12
			var n: float = rng.randf_range(-0.07, 0.07)
			var t: float = clampf(0.5 + w1 + w2 + n, 0.0, 1.0)
			var col: Color = c1.lerp(c2, t)
			if t > 0.72:
				col = col.lerp(c_soil, (t - 0.72) * 0.85)
			elif t < 0.28:
				col = col.lerp(c_dry, (0.28 - t) * 0.75)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_cobble_texture(is_desert: bool) -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 123
	var c_stone: Color = Color("#D2BC8E") if is_desert else Color("#C9BEA6")
	var c_mortar: Color = Color("#8E7850") if is_desert else Color("#7A7160")
	for y in range(sz):
		for x in range(sz):
			var row: int = y / 16
			var ox: int = (x + (row % 2) * 16) % 32
			var oy: int = y % 16
			var edge: bool = (ox <= 1 or oy <= 1)
			var bevel: bool = (ox == 2 or oy == 2)
			var tile_hash: int = (row * 7 + (x + (row % 2) * 16) / 32 * 13) % 7
			var shade: float = float(tile_hash) * 0.024 + rng.randf_range(-0.02, 0.02)
			var col: Color = c_mortar if edge else (c_stone.lightened(0.06) if bevel else c_stone.darkened(clampf(shade, 0.0, 0.22)))
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_water_texture() -> ImageTexture:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var deep: Color = Color("#1F7A94")
	var bright: Color = Color("#4CB4CC")
	for y in range(sz):
		for x in range(sz):
			var ripple: float = sin(float(x) * 0.3 + sin(float(y) * 0.25)) * 0.5 + 0.5
			var foam: float = 0.2 if ripple > 0.88 else 0.0
			img.set_pixel(x, y, deep.lerp(bright, ripple * 0.72 + foam))
	return ImageTexture.create_from_image(img)


func _build_grid_lines() -> Node3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var im: ImmediateMesh = ImmediateMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.11)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var half: float = float(GRID_SIZE) * 0.5 * TILE_SIZE
	for i in range(GRID_SIZE + 1):
		var c: float = (float(i) - float(GRID_SIZE) * 0.5) * TILE_SIZE
		im.surface_add_vertex(Vector3(c, 0.035, -half))
		im.surface_add_vertex(Vector3(c, 0.035, half))
		im.surface_add_vertex(Vector3(-half, 0.035, c))
		im.surface_add_vertex(Vector3(half, 0.035, c))
	im.surface_end()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
