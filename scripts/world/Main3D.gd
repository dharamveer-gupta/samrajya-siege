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
	_base_world.build_mode_changed.connect(_hud.update_build_mode_bar)
	_base_world.toast_message.connect(_hud.show_toast)
	GameState.resources_changed.connect(_hud.refresh_base_resources)

	# Wire Raid signals
	_raid_world.raid_hud_updated.connect(_hud.update_raid_hud)
	_raid_world.raid_finished.connect(_hud.show_raid_result)
	_raid_world.toast_message.connect(_hud.show_toast)

	# Wire HUD actions
	_hud.play_empire_pressed.connect(_on_play_empire)
	_hud.build_item_pressed.connect(func(bid): _base_world.set_pending_build(bid))
	_hud.move_pressed.connect(_base_world.start_move_selected)
	_hud.cancel_build_pressed.connect(_base_world.cancel_action)
	_hud.upgrade_pressed.connect(_base_world.upgrade_selected)
	_hud.remove_pressed.connect(_base_world.remove_selected)
	_hud.collect_all_pressed.connect(_base_world.collect_all_resources)
	_hud.open_campaigns_pressed.connect(_hud.show_campaign_modal)
	_hud.switch_empire_pressed.connect(_show_menu)
	_hud.start_campaign_pressed.connect(_start_raid)
	_hud.deploy_unit_pressed.connect(_raid_world.select_deploy_unit)
	_hud.hero_ability_pressed.connect(_raid_world.trigger_hero_ability)
	_hud.retreat_pressed.connect(_raid_world.retreat_raid)
	_hud.return_to_base_pressed.connect(_show_base)
	_hud.rotate_left_pressed.connect(func(): _camera.rotate_step(-45.0))
	_hud.rotate_right_pressed.connect(func(): _camera.rotate_step(45.0))
	_hud.mute_toggled.connect(func(muted): Sfx.set_muted(muted))

	_base_world.reload_from_state()
	_show_menu()


func _setup_lighting_and_sky() -> void:
	# Unified sunlit golden-hour atmosphere with film color grading & subtle bloom
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var smat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	smat.sky_top_color = Color("#2D73C9")
	smat.sky_horizon_color = Color("#F5DFB5")
	smat.ground_bottom_color = Color("#1B5A70")
	smat.ground_horizon_color = Color("#C8D9C7")
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#C9D9F0")
	env.ambient_light_energy = 0.56
	env.fog_enabled = true
	env.fog_light_color = Color("#E4E2D0")
	env.fog_density = 0.0040
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm golden afternoon sun with crisp 1024px mobile-optimized soft shadows
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color("#FFECC0")
	sun.light_energy = 1.72
	sun.rotation_degrees = Vector3(-39.0, -32.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 92.0
	add_child(sun)


func _process(delta: float) -> void:
	if _orbit_menu and is_instance_valid(_camera):
		_camera.rotate_step(delta * 6.5)


func _show_menu() -> void:
	GameState.mode = "MENU"
	_orbit_menu = true
	_base_world.visible = true
	_raid_world.visible = false
	_camera.fly_to(Vector3.ZERO, 29.0, 42.0)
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
	_camera.fly_to(Vector3.ZERO, 33.0, 40.0)
	_hud.show_base()


func _start_raid(campaign_id: String) -> void:
	GameState.mode = "RAID"
	_orbit_menu = false
	GameState.current_campaign_id = campaign_id
	_base_world.visible = false
	_raid_world.visible = true
	_raid_world.start_campaign(campaign_id)
	_camera.fly_to(Vector3.ZERO, 38.0, 40.0)
	_hud.show_raid()
	_hud.show_toast("Tap border to deploy • Drag troops onto buildings to target-lock!")
