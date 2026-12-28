extends Node

## Persistent player progression, resources, empire selection, castle layout, and JSON save/load.

signal resources_changed
signal empire_changed(empire_id: String)
signal save_loaded

const SAVE_PATH: String = "user://samrajya_save.json"
const CUSTOM_PATH: String = "user://custom_strongholds.json"

var selected_empire_id: String = "gupta"
var resources: Dictionary = {
	"food": 320.0,
	"wood": 360.0,
	"stone": 380.0,
	"gold": 400.0
}
var base_buildings: Array = []
var custom_strongholds: Array = []
var completed_campaigns: Dictionary = {}
var current_campaign_id: String = "quest_haldighati"
var mode: String = "MENU"  # MENU, BASE, EDITOR, RAID
var last_save_unix: int = 0
var last_offline_bonus_text: String = ""


func _ready() -> void:
	load_custom_strongholds()
	if not load_game():
		_init_default_castle()
		save_game()


func _init_default_castle() -> void:
	base_buildings = [
		{ "id": "keep", "gx": 9, "gy": 9, "level": 1 },
		{ "id": "farm", "gx": 4, "gy": 9, "level": 1 },
		{ "id": "lumber_mill", "gx": 14, "gy": 9, "level": 1 },
		{ "id": "quarry", "gx": 9, "gy": 14, "level": 1 },
		{ "id": "gold_mint", "gx": 9, "gy": 4, "level": 1 },
		{ "id": "archer_tower", "gx": 7, "gy": 7, "level": 1 },
		{ "id": "archer_tower", "gx": 12, "gy": 7, "level": 1 },
		{ "id": "archer_tower", "gx": 7, "gy": 12, "level": 1 },
		{ "id": "archer_tower", "gx": 12, "gy": 12, "level": 1 },
		{ "id": "guard_house", "gx": 8, "gy": 13, "level": 1 },
		{ "id": "caltrop_trap", "gx": 9, "gy": 13, "level": 1 },
		{ "id": "fire_trap", "gx": 10, "gy": 13, "level": 1 },
		# North wall
		{ "id": "wall", "gx": 8, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 9, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 10, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 11, "gy": 7, "level": 1 },
		# South wall with central Fort Gate
		{ "id": "wall", "gx": 8, "gy": 12, "level": 1 },
		{ "id": "gate", "gx": 9, "gy": 12, "level": 1 },
		{ "id": "gate", "gx": 10, "gy": 12, "level": 1 },
		{ "id": "wall", "gx": 11, "gy": 12, "level": 1 },
		# West wall
		{ "id": "wall", "gx": 7, "gy": 8, "level": 1 },
		{ "id": "wall", "gx": 7, "gy": 9, "level": 1 },
		{ "id": "wall", "gx": 7, "gy": 10, "level": 1 },
		{ "id": "wall", "gx": 7, "gy": 11, "level": 1 },
		# East wall
		{ "id": "wall", "gx": 12, "gy": 8, "level": 1 },
		{ "id": "wall", "gx": 12, "gy": 9, "level": 1 },
		{ "id": "wall", "gx": 12, "gy": 10, "level": 1 },
		{ "id": "wall", "gx": 12, "gy": 11, "level": 1 }
	]


func set_empire(empire_id: String) -> void:
	if not GameData.empires_by_id.has(empire_id):
		return
	selected_empire_id = empire_id
	emit_signal("empire_changed", empire_id)
	save_game()


func can_afford(cost_wood: int, cost_stone: int, cost_gold: int) -> bool:
	return float(resources["wood"]) >= cost_wood \
		and float(resources["stone"]) >= cost_stone \
		and float(resources["gold"]) >= cost_gold


func spend(cost_wood: int, cost_stone: int, cost_gold: int) -> void:
	resources["wood"] = maxf(0.0, float(resources["wood"]) - cost_wood)
	resources["stone"] = maxf(0.0, float(resources["stone"]) - cost_stone)
	resources["gold"] = maxf(0.0, float(resources["gold"]) - cost_gold)
	emit_signal("resources_changed")
	save_game()


func add_resources(food: float, wood: float, stone: float, gold: float, persist: bool = false) -> void:
	resources["food"] = float(resources["food"]) + food
	resources["wood"] = float(resources["wood"]) + wood
	resources["stone"] = float(resources["stone"]) + stone
	resources["gold"] = float(resources["gold"]) + gold
	emit_signal("resources_changed")
	if persist:
		save_game()


func record_campaign_stars(campaign_id: String, stars: int) -> void:
	var prev: int = int(completed_campaigns.get(campaign_id, 0))
	if stars > prev:
		completed_campaigns[campaign_id] = stars
	save_game()


func get_production_rates() -> Dictionary:
	var rates: Dictionary = { "food": 0.0, "wood": 0.0, "stone": 0.0, "gold": 0.0 }
	for entry in base_buildings:
		var def: Dictionary = GameData.get_building(str(entry["id"]))
		if def.has("produces"):
			var res_key: String = str(def["produces"])
			var lvl: int = int(entry.get("level", 1))
			rates[res_key] = float(rates.get(res_key, 0.0)) + float(def.get("produce_rate", 0)) * (1.0 + 0.35 * float(lvl - 1))
	# Apply signature empire economy perks
	if selected_empire_id == "gupta":
		rates["gold"] = float(rates["gold"]) * 1.2
		rates["food"] = float(rates["food"]) * 1.2
	elif selected_empire_id == "chola":
		rates["stone"] = float(rates["stone"]) * 1.15
		rates["wood"] = float(rates["wood"]) * 1.15
	elif selected_empire_id == "persian":
		rates["gold"] = float(rates["gold"]) * 1.15
	return rates


func save_game() -> void:
	last_save_unix = int(Time.get_unix_time_from_system())
	var payload: Dictionary = {
		"empire_id": selected_empire_id,
		"resources": resources,
		"base_buildings": base_buildings,
		"completed_campaigns": completed_campaigns,
		"last_save_unix": last_save_unix
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	selected_empire_id = str(parsed.get("empire_id", "gupta"))
	if parsed.has("resources") and typeof(parsed["resources"]) == TYPE_DICTIONARY:
		for k in ["food", "wood", "stone", "gold"]:
			resources[k] = float(parsed["resources"].get(k, resources[k]))
	if parsed.has("base_buildings") and typeof(parsed["base_buildings"]) == TYPE_ARRAY:
		base_buildings = parsed["base_buildings"]
	if base_buildings.is_empty():
		_init_default_castle()
	if parsed.has("completed_campaigns") and typeof(parsed["completed_campaigns"]) == TYPE_DICTIONARY:
		completed_campaigns = parsed["completed_campaigns"]
	last_save_unix = int(parsed.get("last_save_unix", 0))
	_apply_offline_income()
	emit_signal("save_loaded")
	return true


func _apply_offline_income() -> void:
	last_offline_bonus_text = ""
	if last_save_unix <= 0:
		return
	var now: int = int(Time.get_unix_time_from_system())
	var elapsed: int = clampi(now - last_save_unix, 0, 14400)  # cap at 4 hours
	if elapsed < 30:
		return
	var rates: Dictionary = get_production_rates()
	var factor: float = float(elapsed) / 60.0  # per-minute offline scale
	var gf: float = floorf(float(rates["food"]) * factor)
	var gw: float = floorf(float(rates["wood"]) * factor)
	var gs: float = floorf(float(rates["stone"]) * factor)
	var gg: float = floorf(float(rates["gold"]) * factor)
	if (gf + gw + gs + gg) > 0:
		add_resources(gf, gw, gs, gg, false)
		last_offline_bonus_text = "Treasury collected while away: +%d Food, +%d Wood, +%d Stone, +%d Gold" % [int(gf), int(gw), int(gs), int(gg)]


func get_editor_starter_layout() -> Array:
	return [
		{ "id": "keep", "gx": 9, "gy": 9, "level": 1 },
		{ "id": "cannon_tower", "gx": 6, "gy": 5, "level": 1 },
		{ "id": "cannon_tower", "gx": 12, "gy": 5, "level": 1 },
		{ "id": "guard_house", "gx": 8, "gy": 11, "level": 1 },
		{ "id": "wall", "gx": 8, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 9, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 10, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 11, "gy": 7, "level": 1 },
		{ "id": "wall", "gx": 7, "gy": 12, "level": 1 },
		{ "id": "wall", "gx": 8, "gy": 12, "level": 1 },
		{ "id": "gate", "gx": 9, "gy": 12, "level": 1 },
		{ "id": "gate", "gx": 10, "gy": 12, "level": 1 },
		{ "id": "wall", "gx": 11, "gy": 12, "level": 1 },
		{ "id": "wall", "gx": 12, "gy": 12, "level": 1 },
	]


func save_custom_stronghold(p_name: String, emp_id: String, blds: Array) -> String:
	var cid: String = "custom_%d" % int(Time.get_unix_time_from_system())
	var def_unit: String = "swordsman"
	if emp_id == "mughal":
		def_unit = "mughal_sowar"
	elif emp_id == "british":
		def_unit = "redcoat"
	var copied: Array = []
	for entry in blds:
		copied.append({
			"id": str(entry["id"]),
			"gx": int(entry["gx"]),
			"gy": int(entry["gy"]),
			"level": int(entry.get("level", 1))
		})
	var obj: Dictionary = {
		"id": cid,
		"name": "[CUSTOM] " + p_name,
		"empire_id": emp_id,
		"difficulty": "Custom",
		"is_custom": true,
		"defender_unit_id": def_unit,
		"briefing": "Player-designed %s stronghold" % str(GameData.get_empire(emp_id).get("name", emp_id)),
		"loot": { "food": 260, "wood": 260, "stone": 280, "gold": 480 },
		"buildings": copied
	}
	custom_strongholds.insert(0, obj)
	_persist_custom_strongholds()
	return cid


func delete_custom_stronghold(cid: String) -> void:
	for i in range(custom_strongholds.size() - 1, -1, -1):
		if str(custom_strongholds[i].get("id", "")) == cid:
			custom_strongholds.remove_at(i)
	_persist_custom_strongholds()


func _persist_custom_strongholds() -> void:
	var f: FileAccess = FileAccess.open(CUSTOM_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({ "custom_strongholds": custom_strongholds }, "\t"))
		f.close()


func load_custom_strongholds() -> void:
	if not FileAccess.file_exists(CUSTOM_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CUSTOM_PATH))
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("custom_strongholds") and typeof(parsed["custom_strongholds"]) == TYPE_ARRAY:
		custom_strongholds = parsed["custom_strongholds"]
