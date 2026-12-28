extends Node3D

## Root 3D coordinator setting up golden directional sunlight, soft shadows, sky/horizon haze,
## orbiting menu showcase, and transitions between Menu / Castle Base / Raid Battle.

var _camera: SiegeCamera3D
var _base_world: BaseWorld3D
var _raid_world: RaidWorld3D
var _hud: GameHUD
var _orbit_menu: bool = true


func _ready() -> void:
	_setup_lighting_and_sky()

	_camera = SiegeCamera3D.new()
	_camera.name = "SiegeCamera3D"
	add_child(_camera)

	_base_world = BaseWorld3D.new()
	_base_world.name = "BaseWorld3D"
	_base_world.setup(_camera)
	add_child(_base_world)

	_raid_world = RaidWorld3D.new()
	_raid_world.name = "RaidWorld3D"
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
	_hud.build_item_pressed.connect(func(bid): _base_world.set_pending_build(bid); _hud.show_toast("Tap green 3D valley tile to build " + bid))
	_hud.upgrade_pressed.connect(_base_world.upgrade_selected)
	_hud.remove_pressed.connect(_base_world.remove_selected)
	_hud.open_campaigns_pressed.connect(_hud.show_campaign_modal)
	_hud.switch_empire_pressed.connect(_show_menu)
	_hud.start_campaign_pressed.connect(_start_raid)
	_hud.deploy_unit_pressed.connect(_raid_world.select_deploy_unit)
	_hud.hero_ability_pressed.connect(_raid_world.trigger_hero_ability)
	_hud.retreat_pressed.connect(_raid_world.retreat_raid)
	_hud.return_to_base_pressed.connect(_show_base)
	_hud.rotate_left_pressed.connect(func(): _camera.rotate_step(-45.0))
	_hud.rotate_right_pressed.connect(func(): _camera.rotate_step(45.0))

	_base_world.reload_from_state()
	_show_menu()


func _setup_lighting_and_sky() -> void:
	# Golden afternoon medieval sky + subtle atmospheric horizon haze
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var smat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	smat.sky_top_color = Color("#4A90D9")
	smat.sky_horizon_color = Color("#E8D9B5")
	smat.ground_bottom_color = Color("#2A6F82")
	smat.ground_horizon_color = Color("#C9D6C5")
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E6DFC8")
	env.ambient_light_energy = 0.58
	env.fog_enabled = true
	env.fog_light_color = Color("#DCE4DA")
	env.fog_density = 0.0042

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm directional sun casting real soft shadows across the castle courtyard!
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color("#FFF4D6")
	sun.light_energy = 1.45
	sun.rotation_degrees = Vector3(-48.0, -36.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _process(delta: float) -> void:
	if _orbit_menu and is_instance_valid(_camera):
		_camera.rotate_step(delta * 8.0)


func _show_menu() -> void:
	GameState.mode = "MENU"
	_orbit_menu = true
	_base_world.visible = true
	_raid_world.visible = false
	_camera.reset_view(34.0, 45.0)
	_hud.show_menu()


func _on_play_empire(empire_id: String) -> void:
	GameState.set_empire(empire_id)
	_show_base()
	if GameState.last_offline_bonus_text != "":
		_hud.show_toast(GameState.last_offline_bonus_text)
		GameState.last_offline_bonus_text = ""


func _show_base() -> void:
	GameState.mode = "BASE"
	_orbit_menu = false
	_raid_world.visible = false
	_base_world.visible = true
	_base_world.reload_from_state()
	_camera.reset_view(36.0, 45.0)
	_hud.show_base()


func _start_raid(campaign_id: String) -> void:
	GameState.mode = "RAID"
	_orbit_menu = false
	GameState.current_campaign_id = campaign_id
	_base_world.visible = false
	_raid_world.visible = true
	_raid_world.start_campaign(campaign_id)
	_camera.reset_view(40.0, 45.0)
	_hud.show_raid()
	_hud.show_toast("Tap green border to deploy • Drag troops to draw glowing 3D rally arrow!")
