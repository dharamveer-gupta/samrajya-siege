extends Node

## Loads empires, buildings, units, heroes, and campaigns from res://data/*.json.
## Also caches KayKit CC0 3D GLTF/GLB models from res://assets/kaykit/ and supports
## user drop-in overrides in res://assets/models/<id>.glb!

var empires: Array = []
var empires_by_id: Dictionary = {}

var buildings: Array = []
var buildings_by_id: Dictionary = {}

var units: Array = []
var units_by_id: Dictionary = {}

var campaigns: Array = []
var campaigns_by_id: Dictionary = {}

var _model_cache: Dictionary = {}


func _ready() -> void:
	_load_all()


func _load_all() -> void:
	var emp_data: Dictionary = _load_json("res://data/empires.json")
	empires = emp_data.get("empires", [])
	for e in empires:
		empires_by_id[str(e["id"])] = e

	var bld_data: Dictionary = _load_json("res://data/buildings.json")
	buildings = bld_data.get("buildings", [])
	for b in buildings:
		buildings_by_id[str(b["id"])] = b

	var unit_data: Dictionary = _load_json("res://data/units.json")
	units = unit_data.get("units", [])
	for u in units:
		units_by_id[str(u["id"])] = u

	var camp_data: Dictionary = _load_json("res://data/campaigns.json")
	campaigns = camp_data.get("campaigns", [])
	for c in campaigns:
		campaigns_by_id[str(c["id"])] = c


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: " + path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_error("Invalid JSON dictionary in: " + path)
	return {}


func get_empire(empire_id: String) -> Dictionary:
	if empires_by_id.has(empire_id):
		return empires_by_id[empire_id]
	return empires[0] if empires.size() > 0 else {}


func get_building(building_id: String) -> Dictionary:
	return buildings_by_id.get(building_id, {})


func get_unit(unit_id: String) -> Dictionary:
	return units_by_id.get(unit_id, {})


func get_campaign(campaign_id: String) -> Dictionary:
	return campaigns_by_id.get(campaign_id, {})


func get_empire_color(empire_id: String, key: String, fallback: Color = Color.WHITE) -> Color:
	var emp: Dictionary = get_empire(empire_id)
	var colors: Dictionary = emp.get("colors", {})
	if colors.has(key):
		return Color.html(str(colors[key]))
	return fallback


func load_cached_scene(res_path: String) -> PackedScene:
	if _model_cache.has(res_path):
		return _model_cache[res_path] as PackedScene
	if ResourceLoader.exists(res_path):
		var res = load(res_path)
		if res is PackedScene:
			_model_cache[res_path] = res
			return res
	_model_cache[res_path] = null
	return null


func get_kaykit(rel_path: String) -> PackedScene:
	return load_cached_scene("res://assets/kaykit/" + rel_path)


var _contact_shadow_mat: StandardMaterial3D = null
var _contact_shadow_mesh: QuadMesh = null


func get_cc0_extra(rel_path: String) -> PackedScene:
	return load_cached_scene("res://assets/cc0_extra/" + rel_path)


## Preload all combat GLBs at raid start so deploying units never stalls on disk I/O!
func prewarm_raid_assets() -> Array:
	var list: Array = [
		"characters/Knight.glb",
		"characters/Barbarian.glb",
		"characters/Rogue_Hooded.glb",
		"characters/Mage.glb",
		"buildings/projectile_catapult.gltf",
		"buildings/building_destroyed.gltf",
	]
	var loaded: Array = []
	for p in list:
		var sc: PackedScene = get_kaykit(str(p))
		if sc != null:
			loaded.append(sc)
	for ep in ["Horse.glb", "Horse_White.glb", "war_elephant.glb", "battering_ram.glb", "war_chariot.glb", "iron_cannon.glb"]:
		var esc: PackedScene = get_cc0_extra(str(ep))
		if esc != null:
			loaded.append(esc)
	return loaded


func get_contact_shadow_mesh() -> QuadMesh:
	if _contact_shadow_mesh == null:
		_contact_shadow_mesh = QuadMesh.new()
		_contact_shadow_mesh.size = Vector2(1.0, 1.0)
	return _contact_shadow_mesh


func get_contact_shadow_material() -> StandardMaterial3D:
	if _contact_shadow_mat != null:
		return _contact_shadow_mat
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.85) * 0.54
			img.set_pixel(x, y, Color(0.05, 0.06, 0.04, a))
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contact_shadow_mat = mat
	return mat


## Custom user override loader: drop any GLB in res://assets/models/<id>.glb to override KayKit.
func get_model_scene(model_key: String) -> PackedScene:
	for ext in ["glb", "gltf"]:
		var sc: PackedScene = load_cached_scene("res://assets/models/%s.%s" % [model_key, ext])
		if sc != null:
			return sc
	return null
