extends Node

## Loads empires, buildings, units, heroes, and campaign castles from res://data/*.json.
## Adding a new historical kingdom is as easy as adding an entry in empires.json!

var empires: Array = []
var empires_by_id: Dictionary = {}

var buildings: Array = []
var buildings_by_id: Dictionary = {}

var units: Array = []
var units_by_id: Dictionary = {}

var campaigns: Array = []
var campaigns_by_id: Dictionary = {}

var sprites: Dictionary = {}


func _ready() -> void:
	_load_all()
	_load_sprites()


func _load_sprites() -> void:
	var paths: Dictionary = {
		"map_terrain": "res://assets/sprites/map_terrain.jpg",
		"keep_gupta": "res://assets/sprites/keep_gupta.png",
		"keep_maratha": "res://assets/sprites/keep_maratha.png",
		"tower_archer": "res://assets/sprites/tower_archer.png",
		"tower_cannon": "res://assets/sprites/tower_cannon.png",
		"tower_fire": "res://assets/sprites/tower_fire.png",
		"wall_fort": "res://assets/sprites/wall_fort.png",
		"gold_mint": "res://assets/sprites/gold_mint.png",
		"unit_elephant": "res://assets/sprites/unit_elephant.png"
	}
	for k in paths.keys():
		var p: String = str(paths[k])
		if ResourceLoader.exists(p):
			var tex = load(p)
			if tex is Texture2D:
				sprites[k] = tex


func get_sprite(key: String) -> Texture2D:
	if sprites.has(key):
		return sprites[key] as Texture2D
	return null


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
