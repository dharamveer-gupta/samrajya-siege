class_name SiegeModels3D
extends RefCounted

## Builds high-FPS composite 3D troop & siege weapon rigs using verified CC0 1.0 assets:
## - Disables real-time shadow casting on ALL unit/siege submeshes (grounded contact blob shadows replace them!)
## - Uses GPU vertex-wave ShaderMaterial flags (zero CPU cost!)
## - Adds distinct historical faction silhouettes (Redcoat musket/scarlet sash, Mughal Sowar emerald barding,
##   Sikh royal blue crest, Rajput saffron-gold crest, Maratha bhagwa pennant, Gupta white royal horse)

const MOUNTED_HERO_IDS: Array = ["hero_sikh", "hero_rajput", "hero_maratha", "hero_roman", "hero_gupta", "hero_vijayanagara", "hero_mughal"]
const WHITE_HORSE_IDS: Array = ["gupta_lancer", "hero_gupta", "hero_roman", "hero_sikh"]

static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _flag_plane_mesh: PlaneMesh = null
static var _lance_flag_mesh: PlaneMesh = null


static func _get_mat(key: String, col: Color, metallic: float = 0.0, roughness: float = 0.78, emit_e: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_e
	_mat_cache[key] = m
	return m


static func _get_box(key: String, sz: Vector3) -> BoxMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as BoxMesh
	var b: BoxMesh = BoxMesh.new()
	b.size = sz
	_mesh_cache[key] = b
	return b


static func _get_cyl(key: String, r_top: float, r_bot: float, h: float) -> CylinderMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as CylinderMesh
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 6
	_mesh_cache[key] = c
	return c


static func _get_sphere(key: String, r: float) -> SphereMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as SphereMesh
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 6
	s.rings = 3
	_mesh_cache[key] = s
	return s


static func _get_flag_plane(small: bool = false) -> PlaneMesh:
	if small:
		if _lance_flag_mesh == null:
			_lance_flag_mesh = PlaneMesh.new()
			_lance_flag_mesh.size = Vector2(0.46, 0.24)
			_lance_flag_mesh.subdivide_width = 3
			_lance_flag_mesh.orientation = PlaneMesh.FACE_Z
		return _lance_flag_mesh
	if _flag_plane_mesh == null:
		_flag_plane_mesh = PlaneMesh.new()
		_flag_plane_mesh.size = Vector2(0.68, 0.36)
		_flag_plane_mesh.subdivide_width = 4
		_flag_plane_mesh.orientation = PlaneMesh.FACE_Z
	return _flag_plane_mesh


static func _add_contact_shadow(parent: Node3D, sx: float, sz: float, offset_z: float = 0.0) -> void:
	var sh: MeshInstance3D = MeshInstance3D.new()
	sh.mesh = GameData.get_contact_shadow_mesh()
	sh.material_override = GameData.get_contact_shadow_material()
	sh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sh.position = Vector3(0.0, 0.04, offset_z)
	sh.scale = Vector3(sx, sz, 1.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sh)


static func is_mounted_unit(unit_id: String, role: String) -> bool:
	return role == "cavalry" or MOUNTED_HERO_IDS.has(unit_id)


static func build_unit_rig(
	parent: Node3D,
	unit_id: String,
	def: Dictionary,
	empire_id: String,
	team: String,
	is_hero: bool
) -> Dictionary:
	var result: Dictionary = {
		"rider_anim": null,
		"mount_anims": [],
		"style": "foot",
		"bar_height": 2.35,
	}

	var banner_c: Color = GameData.get_empire_color(empire_id, "banner", Color("#DC2626") if team == "defender" else Color("#EAB308"))
	if team == "defender" and empire_id != "mughal" and empire_id != "british":
		banner_c = Color("#DC2626")
	var trim_c: Color = Color("#FCA5A5") if team == "defender" else GameData.get_empire_color(empire_id, "trim", Color("#FEF08A"))
	var role: String = str(def.get("role", "melee"))

	var custom_ps: PackedScene = GameData.get_model_scene(unit_id)
	if custom_ps != null:
		var cinst: Node = custom_ps.instantiate()
		GameData.disable_shadows_recursive(cinst)
		parent.add_child(cinst)
		_add_contact_shadow(parent, 1.6, 1.6)
		var caps: Array = cinst.find_children("*", "AnimationPlayer", true, false)
		if caps.size() > 0:
			result["rider_anim"] = caps[0] as AnimationPlayer
		result["bar_height"] = 3.2 if (is_hero or unit_id == "war_elephant" or unit_id == "ram") else 2.4
		return result

	# 1. War Elephant (Gaja) — simplified 5.8k-tri PBR mesh, NO heavy shadow-map cast!
	if unit_id == "war_elephant":
		result["style"] = "elephant"
		result["bar_height"] = 4.35
		_add_contact_shadow(parent, 2.35, 3.35)
		var eps: PackedScene = GameData.get_cc0_extra("war_elephant.glb")
		if eps != null:
			var sc_e: float = 1.68
			var eh: Node3D = Node3D.new()
			eh.scale = Vector3(sc_e, sc_e, sc_e)
			eh.position = Vector3(0.0, 0.927 * sc_e, 0.0)
			var ein: Node = eps.instantiate()
			GameData.disable_shadows_recursive(ein)
			eh.add_child(ein)
			parent.add_child(eh)
		var aps: PackedScene = GameData.get_kaykit("characters/Rogue_Hooded.glb")
		if aps != null:
			var ah: Node3D = Node3D.new()
			ah.position = Vector3(0.0, 2.22, -0.35)
			ah.scale = Vector3(0.54, 0.54, 0.54)
			var ainst: Node = aps.instantiate()
			GameData.disable_shadows_recursive(ainst)
			ah.add_child(ainst)
			parent.add_child(ah)
			var aaps: Array = ainst.find_children("*", "AnimationPlayer", true, false)
			if aaps.size() > 0:
				result["rider_anim"] = aaps[0] as AnimationPlayer
		_add_pennant(parent, Vector3(0.46, 2.15, -0.62), 1.65, banner_c, trim_c)
		return result

	# 2. Battering Ram
	if unit_id == "ram":
		result["style"] = "ram"
		result["bar_height"] = 3.1
		_add_contact_shadow(parent, 2.2, 2.95)
		var rps: PackedScene = GameData.get_cc0_extra("battering_ram.glb")
		if rps != null:
			var sc_r: float = 1.32
			var rh: Node3D = Node3D.new()
			rh.scale = Vector3(sc_r, sc_r, sc_r)
			rh.position = Vector3(0.0, 0.915 * sc_r, 0.0)
			var rin: Node = rps.instantiate()
			GameData.disable_shadows_recursive(rin)
			rh.add_child(rin)
			parent.add_child(rh)
		_add_pennant(parent, Vector3(0.0, 1.85, -0.45), 1.35, banner_c, trim_c)
		return result

	# 3. Ratha War Chariot
	if unit_id == "ratha_chariot":
		result["style"] = "chariot"
		result["bar_height"] = 3.1
		_add_contact_shadow(parent, 1.85, 3.8, -0.1)
		var cps: PackedScene = GameData.get_cc0_extra("war_chariot.glb")
		if cps != null:
			var sc_c: float = 1.25
			var ch: Node3D = Node3D.new()
			ch.scale = Vector3(sc_c, sc_c, sc_c)
			ch.position = Vector3(0.0, 0.336 * sc_c, -0.65)
			var cin: Node = cps.instantiate()
			GameData.disable_shadows_recursive(cin)
			ch.add_child(cin)
			parent.add_child(ch)
		for hx in [-0.46, 0.46]:
			var h_ap: AnimationPlayer = _spawn_horse(parent, Vector3(hx, -0.02, 0.85), 0.38, hx < 0.0)
			if h_ap != null:
				(result["mount_anims"] as Array).append(h_ap)
		var crps: PackedScene = GameData.get_kaykit("characters/Rogue_Hooded.glb")
		if crps != null:
			var crh: Node3D = Node3D.new()
			crh.position = Vector3(0.0, 0.42, -1.05)
			crh.scale = Vector3(0.58, 0.58, 0.58)
			var crinst: Node = crps.instantiate()
			GameData.disable_shadows_recursive(crinst)
			crh.add_child(crinst)
			parent.add_child(crh)
			var craps: Array = crinst.find_children("*", "AnimationPlayer", true, false)
			if craps.size() > 0:
				result["rider_anim"] = craps[0] as AnimationPlayer
		_add_pennant(parent, Vector3(0.32, 0.58, -1.35), 1.85, banner_c, trim_c)
		return result

	# 4. Rocket Cart / Field Artillery
	if unit_id == "rocket_cart":
		result["style"] = "cannon"
		result["bar_height"] = 2.65
		_add_contact_shadow(parent, 2.2, 2.4, -0.05)
		var kps: PackedScene = GameData.get_cc0_extra("iron_cannon.glb")
		if kps != null:
			var sc_k: float = 1.15
			var kh: Node3D = Node3D.new()
			kh.scale = Vector3(sc_k, sc_k, sc_k)
			kh.position = Vector3(0.0, 0.588 * sc_k, 0.0)
			var kin: Node = kps.instantiate()
			GameData.disable_shadows_recursive(kin)
			kh.add_child(kin)
			parent.add_child(kh)
		var rack: MeshInstance3D = MeshInstance3D.new()
		rack.mesh = _get_box("rkt_rack", Vector3(0.52, 0.24, 0.72))
		rack.position = Vector3(0.0, 1.32, -0.05)
		rack.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		rack.material_override = _get_mat("rkt_wood", Color("#7C2D12"), 0.0, 0.85)
		rack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(rack)
		var ember_mesh: SphereMesh = _get_sphere("rkt_tip", 0.075)
		var ember_mat: StandardMaterial3D = _get_mat("rkt_ember", Color("#FB923C"), 0.0, 0.5, 2.6, true)
		for ox in [-0.15, 0.0, 0.15]:
			var tip: MeshInstance3D = MeshInstance3D.new()
			tip.mesh = ember_mesh
			tip.position = Vector3(ox, 1.42, 0.34)
			tip.material_override = ember_mat
			tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(tip)
		var gps: PackedScene = GameData.get_kaykit("characters/Rogue_Hooded.glb")
		if gps != null:
			var gh: Node3D = Node3D.new()
			gh.position = Vector3(0.76, 0.0, -0.35)
			gh.scale = Vector3(0.58, 0.58, 0.58)
			var ginst: Node = gps.instantiate()
			GameData.disable_shadows_recursive(ginst)
			gh.add_child(ginst)
			parent.add_child(gh)
			var gaps: Array = ginst.find_children("*", "AnimationPlayer", true, false)
			if gaps.size() > 0:
				result["rider_anim"] = gaps[0] as AnimationPlayer
		return result

	# 5. Cavalry & Mounted Heroes (including Mughal Sowar defenders!)
	if is_mounted_unit(unit_id, role):
		result["style"] = "cavalry"
		var sc_h: float = 0.50 if is_hero else 0.44
		result["bar_height"] = 3.55 if is_hero else 3.15
		_add_contact_shadow(parent, 1.45 * (sc_h / 0.44), 2.5 * (sc_h / 0.44))
		var use_white: bool = WHITE_HORSE_IDS.has(unit_id)
		var h_anim: AnimationPlayer = _spawn_horse(parent, Vector3(0.0, -0.03, 0.0), sc_h, use_white)
		if h_anim != null:
			(result["mount_anims"] as Array).append(h_anim)

		var k_sc: float = sc_h / 0.44
		var b_col: Color = Color("#15803D") if unit_id == "mughal_sowar" or unit_id == "hero_mughal" else banner_c
		var cloth: MeshInstance3D = MeshInstance3D.new()
		cloth.mesh = _get_box("cav_cloth", Vector3(0.78, 0.36, 1.05))
		cloth.scale = Vector3(k_sc, k_sc, k_sc)
		cloth.position = Vector3(0.0, 2.52 * sc_h, 0.0)
		cloth.material_override = _get_mat("b_" + b_col.to_html(false), b_col, 0.0, 0.72)
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(cloth)

		var trim: MeshInstance3D = MeshInstance3D.new()
		trim.mesh = _get_box("cav_trim", Vector3(0.82, 0.08, 1.08))
		trim.scale = Vector3(k_sc, k_sc, k_sc)
		trim.position = Vector3(0.0, 2.36 * sc_h, 0.0)
		trim.material_override = _get_mat("t_" + trim_c.to_html(false), trim_c, 0.65, 0.35)
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(trim)

		var r_rel: String = "characters/Mage.glb" if unit_id == "hero_gupta" else "characters/Knight.glb"
		var rdps: PackedScene = GameData.get_kaykit(r_rel)
		if rdps != null:
			var rdh: Node3D = Node3D.new()
			var rsc: float = 0.66 if is_hero else 0.58
			rdh.scale = Vector3(rsc, rsc, rsc)
			rdh.position = Vector3(0.0, 2.15 * sc_h, -0.02)
			var rdinst: Node = rdps.instantiate()
			GameData.disable_shadows_recursive(rdinst)
			rdh.add_child(rdinst)
			parent.add_child(rdh)
			_add_faction_crest(parent, unit_id, Vector3(0.0, 2.35 * sc_h + 1.15 * rsc, -0.02))
			var rdaps: Array = rdinst.find_children("*", "AnimationPlayer", true, false)
			if rdaps.size() > 0:
				result["rider_anim"] = rdaps[0] as AnimationPlayer

		_add_lance(parent, Vector3(0.42, 1.48 * k_sc, 0.25), b_col, is_hero)
		return result

	# 6. Infantry, Archers, British Redcoats, Historical Foot Warriors & Heroes
	var rel: String = "characters/Knight.glb"
	var sc: float = 0.78
	if unit_id == "redcoat" or unit_id == "hero_british":
		rel = "characters/Rogue_Hooded.glb" if unit_id == "redcoat" else "characters/Knight.glb"
		sc = 0.96 if is_hero else 0.80
		_add_redcoat_gear(parent, sc, is_hero)
	elif team == "defender":
		rel = "characters/Knight.glb"
		sc = 0.74
	elif is_hero:
		rel = "characters/Mage.glb" if (unit_id == "hero_byzantine" or unit_id == "hero_persian") else "characters/Knight.glb"
		sc = 1.06
		result["bar_height"] = 3.1
	elif role == "ranged":
		rel = "characters/Rogue_Hooded.glb"
		sc = 0.78
	elif unit_id == "mysore_rocketeer":
		rel = "characters/Rogue_Hooded.glb"
		sc = 0.82
		_add_pennant(parent, Vector3(0.32, 0.5, -0.2), 1.4, Color("#DC2626"), Color("#FACC15"))
	elif unit_id == "mavala" or unit_id == "khanda_warrior" or unit_id == "twin_blade":
		rel = "characters/Barbarian.glb"
		sc = 0.84
	elif unit_id == "samurai":
		rel = "characters/Knight.glb"
		sc = 0.86
		_add_pennant(parent, Vector3(0.0, 0.9, -0.35), 1.65, Color("#DC2626"), Color("#1E293B"))

	_add_contact_shadow(parent, 1.15 * (sc / 0.78), 1.15 * (sc / 0.78))
	var ps: PackedScene = GameData.get_kaykit(rel)
	if ps != null:
		var inst: Node = ps.instantiate()
		GameData.disable_shadows_recursive(inst)
		var mh: Node3D = Node3D.new()
		mh.scale = Vector3(sc, sc, sc)
		mh.add_child(inst)
		parent.add_child(mh)
		_add_faction_crest(parent, unit_id, Vector3(0.0, 1.42 * sc, 0.0))
		var aps: Array = inst.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			result["rider_anim"] = aps[0] as AnimationPlayer
	return result


static func _add_redcoat_gear(parent: Node3D, sc: float, is_hero: bool) -> void:
	# Iconic scarlet coat chest sash + tall dark shako hat + steel musket barrel pointing forward (+Z)
	var coat: MeshInstance3D = MeshInstance3D.new()
	coat.mesh = _get_box("rc_coat", Vector3(0.56, 0.58, 0.36))
	coat.position = Vector3(0.0, 0.88 * sc, 0.0)
	coat.scale = Vector3(sc, sc, sc)
	coat.material_override = _get_mat("rc_red", Color("#B91C1C"), 0.0, 0.75)
	coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(coat)

	var shako: MeshInstance3D = MeshInstance3D.new()
	shako.mesh = _get_cyl("rc_shako", 0.22, 0.19, 0.44 if is_hero else 0.36)
	shako.position = Vector3(0.0, 1.62 * sc, 0.0)
	shako.scale = Vector3(sc, sc, sc)
	shako.material_override = _get_mat("rc_dark", Color("#111827"), 0.0, 0.72)
	shako.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shako)

	var musket: MeshInstance3D = MeshInstance3D.new()
	musket.mesh = _get_cyl("rc_musket", 0.028, 0.036, 1.45)
	musket.position = Vector3(0.28 * sc, 0.92 * sc, 0.58 * sc)
	musket.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	musket.material_override = _get_mat("lance_steel", Color("#D1D5DB"), 0.85, 0.25)
	musket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(musket)


static func _add_faction_crest(parent: Node3D, unit_id: String, pos: Vector3) -> void:
	# Compact turban/helmet plume identifying historic Indian & enemy regiments instantly
	var col: Color = Color.TRANSPARENT
	if unit_id == "nihang_lancer" or unit_id == "hero_sikh":
		col = Color("#1D4ED8")
	elif unit_id == "mavala" or unit_id == "hero_maratha":
		col = Color("#F97316")
	elif unit_id == "khanda_warrior" or unit_id == "hero_rajput":
		col = Color("#DC2626")
	elif unit_id == "mughal_sowar" or unit_id == "hero_mughal":
		col = Color("#15803D")
	elif unit_id == "gupta_lancer" or unit_id == "hero_gupta":
		col = Color("#FACC15")
	else:
		return
	var crest: MeshInstance3D = MeshInstance3D.new()
	crest.mesh = _get_sphere("crest_orb", 0.24)
	crest.position = pos
	crest.material_override = _get_mat("cr_" + col.to_html(false), col, 0.15, 0.55)
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(crest)


static func _spawn_horse(parent: Node3D, pos: Vector3, sc: float, white: bool) -> AnimationPlayer:
	var hps: PackedScene = GameData.get_cc0_extra("Horse_White.glb" if white else "Horse.glb")
	if hps == null:
		return null
	var hh: Node3D = Node3D.new()
	hh.position = pos
	hh.scale = Vector3(sc, sc, sc)
	var hinst: Node = hps.instantiate()
	GameData.disable_shadows_recursive(hinst)
	hh.add_child(hinst)
	parent.add_child(hh)
	var aps: Array = hinst.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		return aps[0] as AnimationPlayer
	return null


static func _add_pennant(parent: Node3D, base_pos: Vector3, pole_h: float, flag_c: Color, trim_c: Color) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.mesh = _get_cyl("pole_%.2f" % pole_h, 0.025, 0.032, pole_h)
	pole.position = base_pos + Vector3(0.0, pole_h * 0.5, 0.0)
	pole.material_override = _get_mat("t_" + trim_c.to_html(false), trim_c, 0.6, 0.4)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole)

	var flag: MeshInstance3D = MeshInstance3D.new()
	flag.mesh = _get_flag_plane(false)
	flag.position = base_pos + Vector3(0.0, pole_h - 0.18, -0.34)
	flag.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	flag.material_override = GameData.get_waving_flag_material(flag_c)
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flag)


static func _add_lance(parent: Node3D, base_pos: Vector3, flag_c: Color, is_hero: bool) -> void:
	var lh: float = 2.65 if is_hero else 2.25
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.mesh = _get_cyl("lance_%.2f" % lh, 0.018, 0.042, lh)
	shaft.position = base_pos + Vector3(0.0, 0.16, 0.72)
	shaft.rotation_degrees = Vector3(78.0, 0.0, 0.0)
	shaft.material_override = _get_mat("lance_steel", Color("#E5E7EB"), 0.85, 0.25)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shaft)

	var flag: MeshInstance3D = MeshInstance3D.new()
	flag.mesh = _get_flag_plane(true)
	flag.position = base_pos + Vector3(0.0, 0.34, 1.38)
	flag.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	flag.material_override = GameData.get_waving_flag_material(flag_c)
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flag)
