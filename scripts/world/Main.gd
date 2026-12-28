extends Node2D

## Root coordinator switching cleanly between Empire Select Menu, Castle Base, and Raid Battle.

var _camera: TouchCamera
var _base_world: BaseWorld
var _raid_world: RaidWorld
var _hud: GameHUD


func _ready() -> void:
	_camera = TouchCamera.new()
	_camera.name = "TouchCamera"
	add_child(_camera)

	_base_world = BaseWorld.new()
	_base_world.name = "BaseWorld"
	_base_world.setup(_camera)
	_base_world.visible = false
	add_child(_base_world)

	_raid_world = RaidWorld.new()
	_raid_world.name = "RaidWorld"
	_raid_world.setup(_camera)
	_raid_world.visible = false
	add_child(_raid_world)

	_hud = GameHUD.new()
	_hud.name = "HUD"
	add_child(_hud)

	# Wire Base signals
	_base_world.selection_changed.connect(_hud.update_selected_building)
	_base_world.toast_message.connect(_hud.show_toast)
	GameState.resources_changed.connect(_hud.refresh_base_resources)

	# Wire Raid signals
	_raid_world.raid_hud_updated.connect(_hud.update_raid_hud)
	_raid_world.raid_finished.connect(_hud.show_raid_result)
	_raid_world.toast_message.connect(_hud.show_toast)

	# Wire HUD actions
	_hud.play_empire_pressed.connect(_on_play_empire)
	_hud.build_item_pressed.connect(func(bid): _base_world.set_pending_build(bid); _hud.show_toast("Tap green isometric grid to place " + bid))
	_hud.upgrade_pressed.connect(_base_world.upgrade_selected)
	_hud.remove_pressed.connect(_base_world.remove_selected)
	_hud.open_campaigns_pressed.connect(_hud.show_campaign_modal)
	_hud.switch_empire_pressed.connect(_show_menu)
	_hud.start_campaign_pressed.connect(_start_raid)
	_hud.deploy_unit_pressed.connect(_raid_world.select_deploy_unit)
	_hud.hero_ability_pressed.connect(_raid_world.trigger_hero_ability)
	_hud.retreat_pressed.connect(_raid_world.retreat_raid)
	_hud.return_to_base_pressed.connect(_show_base)

	_show_menu()


func _show_menu() -> void:
	GameState.mode = "MENU"
	_base_world.visible = false
	_raid_world.visible = false
	_hud.show_menu()


func _on_play_empire(empire_id: String) -> void:
	GameState.set_empire(empire_id)
	_show_base()
	if GameState.last_offline_bonus_text != "":
		_hud.show_toast(GameState.last_offline_bonus_text)
		GameState.last_offline_bonus_text = ""


func _show_base() -> void:
	GameState.mode = "BASE"
	_raid_world.visible = false
	_base_world.visible = true
	_base_world.reload_from_state()
	_camera.reset_to_center(0.92)
	_hud.show_base()


func _start_raid(campaign_id: String) -> void:
	GameState.mode = "RAID"
	GameState.current_campaign_id = campaign_id
	_base_world.visible = false
	_raid_world.visible = true
	_raid_world.start_campaign(campaign_id)
	_camera.reset_to_center(0.86)
	_hud.show_raid()
	_hud.show_toast("Tap green border to deploy • Drag troops to draw rally path!")
