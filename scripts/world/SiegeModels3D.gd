class_name SiegeModels3D
extends RefCounted

## Builds high-detail composite 3D troop & siege weapon rigs using verified CC0 1.0 assets:
## - Cavalry & Mounted Heroes: Quaternius animated Horse/Horse_White + empire barding + lance + rigged KayKit rider
## - War Elephant: Realistic PBR armored war_elephant.glb (built-in howdah) + rigged KayKit archer + waving pennant
## - Ratha War Chariot: war_chariot.glb hitched to 2 animated Quaternius horses + wooden yoke + rigged KayKit archer
## - Battering Ram: Realistic PBR roofed timber battering_ram.glb + empire pennant
## - Rocket Cart / Artillery: iron_cannon.glb + glowing rocket rack + rigged KayKit gunner
## Returns a Dictionary containing:
##   "rider_anim": AnimationPlayer (or null)
##   "mount_anims": Array[AnimationPlayer]
##   "style": String ("foot" | "cavalry" | "elephant" | "chariot" | "ram" | "cannon")
##   "bar_height": float

const MOUNTED_HERO_IDS: Array = ["hero_sikh", "hero_rajput", "hero_maratha", "hero_roman", "hero_gupta", "hero_vijayanagara"]
const WHITE_HORSE_IDS: Array = ["gupta_lancer", "hero_gupta", "hero_roman", "hero_sikh"]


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

	var banner_c: Color = Color("#DC2626") if team == "defender" else GameData.get_empire_color(empire_id, "banner", Color("#EAB308"))
	var trim_c: Color = Color("#FCA5A5") if team == "defender" else GameData.get_empire_color(empire_id, "trim", Color("#FEF08A"))
	var role: String = str(def.get("role", "melee"))

	# Custom user drop-in GLB override always wins
	var custom_ps: PackedScene = GameData.get_model_scene(unit_id)
	if custom_ps != null:
		var cinst: Node = custom_ps.instantiate()
		parent.add_child(cinst)
		var caps: Array = cinst.find_children("*", "AnimationPlayer", true, false)
		if caps.size() > 0:
			result["rider_anim"] = caps[0] as AnimationPlayer
		result["bar_height"] = 3.2 if (is_hero or unit_id == "war_elephant" or unit_id == "ram") else 2.4
		return result

	# 1. War Elephant (Gaja) — armored PBR elephant + built-in howdah + KayKit archer on top!
	if unit_id == "war_elephant":
		result["style"] = "elephant"
		result["bar_height"] = 4.35
		var eps: PackedScene = GameData.get_cc0_extra("war_elephant.glb")
		if eps != null:
			var sc_e: float = 1.68
			var eh: Node3D = Node3D.new()
			eh.scale = Vector3(sc_e, sc_e, sc_e)
			eh.position = Vector3(0.0, 0.927 * sc_e, 0.0)
			eh.add_child(eps.instantiate())
			parent.add_child(eh)
		# Archer standing inside the wooden howdah tower
		var aps: PackedScene = GameData.get_kaykit("characters/Rogue_Hooded.glb")
		if aps != null:
			var ah: Node3D = Node3D.new()
			ah.position = Vector3(0.0, 2.22, -0.35)
			ah.scale = Vector3(0.54, 0.54, 0.54)
			var ainst: Node = aps.instantiate()
			ah.add_child(ainst)
			parent.add_child(ah)
			var aaps: Array = ainst.find_children("*", "AnimationPlayer", true, false)
			if aaps.size() > 0:
				result["rider_anim"] = aaps[0] as AnimationPlayer
		_add_pennant(parent, Vector3(0.46, 2.15, -0.62), 1.65, banner_c, trim_c)
		return result

	# 2. Battering Ram — roofed timber siege engine (4x wall/gate damage!)
	if unit_id == "ram":
		result["style"] = "ram"
		result["bar_height"] = 3.1
		var rps: PackedScene = GameData.get_cc0_extra("battering_ram.glb")
		if rps != null:
			var sc_r: float = 1.32
			var rh: Node3D = Node3D.new()
			rh.scale = Vector3(sc_r, sc_r, sc_r)
			rh.position = Vector3(0.0, 0.915 * sc_r, 0.0)
			rh.add_child(rps.instantiate())
			parent.add_child(rh)
		_add_pennant(parent, Vector3(0.0, 1.85, -0.45), 1.35, banner_c, trim_c)
		return result

	# 3. Ratha War Chariot — war_chariot.glb hitched to 2 animated Quaternius horses + KayKit archer!
	if unit_id == "ratha_chariot":
		result["style"] = "chariot"
		result["bar_height"] = 3.1
		var cps: PackedScene = GameData.get_cc0_extra("war_chariot.glb")
		if cps != null:
			var sc_c: float = 1.25
			var ch: Node3D = Node3D.new()
			ch.scale = Vector3(sc_c, sc_c, sc_c)
			ch.position = Vector3(0.0, 0.336 * sc_c, -0.65)
			ch.add_child(cps.instantiate())
			parent.add_child(ch)
		# Hitch 2 animated horses on left & right ahead of the chariot yoke
		for hx in [-0.46, 0.46]:
			var h_ap: AnimationPlayer = _spawn_horse(parent, Vector3(hx, -0.02, 0.85), 0.38, hx < 0.0)
			if h_ap != null:
				(result["mount_anims"] as Array).append(h_ap)
		# Archer standing in chariot cab
		var crps: PackedScene = GameData.get_kaykit("characters/Rogue_Hooded.glb")
		if crps != null:
			var crh: Node3D = Node3D.new()
			crh.position = Vector3(0.0, 0.42, -1.05)
			crh.scale = Vector3(0.58, 0.58, 0.58)
			var crinst: Node = crps.instantiate()
			crh.add_child(crinst)
			parent.add_child(crh)
			var craps: Array = crinst.find_children("*", "AnimationPlayer", true, false)
			if craps.size() > 0:
				result["rider_anim"] = craps[0] as AnimationPlayer
		_add_pennant(parent, Vector3(0.32, 0.58, -1.35), 1.85, banner_c, trim_c)
		return result

	# 4. Rocket Cart / Field Artillery — iron cannon + glowing fire-rocket rack + gunner
	if unit_id == "rocket_cart":
		result["style"] = "cannon"
		result["bar_height"] = 2.65
		var kps: PackedScene = GameData.get_cc0_extra("iron_cannon.glb")
		if kps != null:
			var sc_k: float = 1.15
			var kh: Node3D = Node3D.new()
			kh.scale = Vector3(sc_k, sc_k, sc_k)
			kh.position = Vector3(0.0, 0.588 * sc_k, 0.0)
			kh.add_child(kps.instantiate())
			parent.add_child(kh)
		# Glowing rocket tube rack resting atop the carriage
		var rack: MeshInstance3D = MeshInstance3D.new()
		var rbm: BoxMesh = BoxMesh.new()
		rbm.size = Vector3(0.52, 0.24, 0.72)
		rack.mesh = rbm
		rack.position = Vector3(0.0, 1.32, -0.05)
		rack.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		var rmat: StandardMaterial3D = StandardMaterial3D.new()
		rmat.albedo_color = Color("#7C2D12")
		rack.material_override = rmat
		parent.add_child(rack)
		for ox in [-0.15, 0.0, 0.15]:
			var tip: MeshInstance3D = MeshInstance3D.new()
			var tsm: SphereMesh = SphereMesh.new()
			tsm.radius = 0.075
			tsm.height = 0.15
			tip.mesh = tsm
			tip.position = Vector3(ox, 1.42, 0.34)
			var tmat: StandardMaterial3D = StandardMaterial3D.new()
			tmat.albedo_color = Color("#FB923C")
			tmat.emission_enabled = true
			tmat.emission = Color("#FF6A00")
			tmat.emission_energy_multiplier = 3.2
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tip.material_override = tmat
			parent.add_child(tip)
		# Gunner beside cannon
		var gps: PackedScene = GameData.get_kaykit("characters/Rogue_Hooded.glb")
		if gps != null:
			var gh: Node3D = Node3D.new()
			gh.position = Vector3(0.76, 0.0, -0.35)
			gh.scale = Vector3(0.58, 0.58, 0.58)
			var ginst: Node = gps.instantiate()
			gh.add_child(ginst)
			parent.add_child(gh)
			var gaps: Array = ginst.find_children("*", "AnimationPlayer", true, false)
			if gaps.size() > 0:
				result["rider_anim"] = gaps[0] as AnimationPlayer
		return result

	# 5. Cavalry & Mounted Heroes — real animated Quaternius Horse + barding cloth + lance + KayKit rider!
	if is_mounted_unit(unit_id, role) and team == "attacker":
		result["style"] = "cavalry"
		var sc_h: float = 0.50 if is_hero else 0.44
		result["bar_height"] = 3.55 if is_hero else 3.15
		var use_white: bool = WHITE_HORSE_IDS.has(unit_id)
		var h_anim: AnimationPlayer = _spawn_horse(parent, Vector3(0.0, -0.03, 0.0), sc_h, use_white)
		if h_anim != null:
			(result["mount_anims"] as Array).append(h_anim)

		# Draped empire-colored barding saddlecloth over horse's back
		var cloth: MeshInstance3D = MeshInstance3D.new()
		var cbm: BoxMesh = BoxMesh.new()
		cbm.size = Vector3(0.78 * (sc_h / 0.44), 0.36 * (sc_h / 0.44), 1.05 * (sc_h / 0.44))
		cloth.mesh = cbm
		cloth.position = Vector3(0.0, 2.52 * sc_h, 0.0)
		var cmat: StandardMaterial3D = StandardMaterial3D.new()
		cmat.albedo_color = banner_c
		cmat.roughness = 0.72
		cloth.material_override = cmat
		parent.add_child(cloth)

		var trim: MeshInstance3D = MeshInstance3D.new()
		var tbm: BoxMesh = BoxMesh.new()
		tbm.size = Vector3(0.82 * (sc_h / 0.44), 0.08 * (sc_h / 0.44), 1.08 * (sc_h / 0.44))
		trim.mesh = tbm
		trim.position = Vector3(0.0, 2.36 * sc_h, 0.0)
		var trm: StandardMaterial3D = StandardMaterial3D.new()
		trm.albedo_color = trim_c
		trm.metallic = 0.65
		trm.roughness = 0.35
		trim.material_override = trm
		parent.add_child(trim)

		# Armored KayKit rider seated firmly in the saddle
		var r_rel: String = "characters/Mage.glb" if unit_id == "hero_gupta" else "characters/Knight.glb"
		var rdps: PackedScene = GameData.get_kaykit(r_rel)
		if rdps != null:
			var rdh: Node3D = Node3D.new()
			var rsc: float = 0.66 if is_hero else 0.58
			rdh.scale = Vector3(rsc, rsc, rsc)
			rdh.position = Vector3(0.0, 2.15 * sc_h, -0.02)
			var rdinst: Node = rdps.instantiate()
			rdh.add_child(rdinst)
			parent.add_child(rdh)
			var rdaps: Array = rdinst.find_children("*", "AnimationPlayer", true, false)
			if rdaps.size() > 0:
				result["rider_anim"] = rdaps[0] as AnimationPlayer

		# Steel-tipped jousting lance with empire pennant on right side!
		_add_lance(parent, Vector3(0.42, 1.48 * (sc_h / 0.44), 0.25), banner_c, is_hero)
		return result

	# 6. Infantry, Archers, Unique Foot Units & Non-Mounted Heroes (rigged KayKit characters)
	var rel: String = "characters/Knight.glb"
	var sc: float = 0.78
	if team == "defender":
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

	var ps: PackedScene = GameData.get_kaykit(rel)
	if ps != null:
		var inst: Node = ps.instantiate()
		var mh: Node3D = Node3D.new()
		mh.scale = Vector3(sc, sc, sc)
		mh.add_child(inst)
		parent.add_child(mh)
		var aps: Array = inst.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			result["rider_anim"] = aps[0] as AnimationPlayer
	return result


static func _spawn_horse(parent: Node3D, pos: Vector3, sc: float, white: bool) -> AnimationPlayer:
	var hps: PackedScene = GameData.get_cc0_extra("Horse_White.glb" if white else "Horse.glb")
	if hps == null:
		return null
	var hh: Node3D = Node3D.new()
	hh.position = pos
	hh.scale = Vector3(sc, sc, sc)
	var hinst: Node = hps.instantiate()
	hh.add_child(hinst)
	parent.add_child(hh)
	var aps: Array = hinst.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		return aps[0] as AnimationPlayer
	return null


static func _add_pennant(parent: Node3D, base_pos: Vector3, pole_h: float, flag_c: Color, trim_c: Color) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var pm: CylinderMesh = CylinderMesh.new()
	pm.top_radius = 0.025
	pm.bottom_radius = 0.032
	pm.height = pole_h
	pm.radial_segments = 6
	pole.mesh = pm
	pole.position = base_pos + Vector3(0.0, pole_h * 0.5, 0.0)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_color = trim_c
	pmat.metallic = 0.6
	pmat.roughness = 0.4
	pole.material_override = pmat
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole)

	var flag: MeshInstance3D = MeshInstance3D.new()
	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(0.05, 0.34, 0.62)
	flag.mesh = fm
	flag.position = base_pos + Vector3(0.0, pole_h - 0.18, -0.32)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.albedo_color = flag_c
	fmat.emission_enabled = true
	fmat.emission = flag_c
	fmat.emission_energy_multiplier = 0.25
	flag.material_override = fmat
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flag)


static func _add_lance(parent: Node3D, base_pos: Vector3, flag_c: Color, is_hero: bool) -> void:
	var shaft: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.042
	cm.height = 2.65 if is_hero else 2.25
	cm.radial_segments = 6
	shaft.mesh = cm
	# Point forward along +Z (since _model_holder is rotated 180Y to face -Z)
	shaft.position = base_pos + Vector3(0.0, 0.16, 0.72)
	shaft.rotation_degrees = Vector3(78.0, 0.0, 0.0)
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.albedo_color = Color("#E5E7EB")
	sm.metallic = 0.85
	sm.roughness = 0.25
	shaft.material_override = sm
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shaft)

	var flag: MeshInstance3D = MeshInstance3D.new()
	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(0.04, 0.22, 0.42)
	flag.mesh = fm
	flag.position = base_pos + Vector3(0.0, 0.34, 1.38)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.albedo_color = flag_c
	flag.material_override = fmat
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flag)
