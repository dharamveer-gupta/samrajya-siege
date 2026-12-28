extends Node3D

## Root 3D coordinator tuned for smooth 60 FPS Android mobile rendering:
## - Single-split SHADOW_ORTHOGONAL sun shadows (2x faster than 2-split!)
## - Zero heavy full-screen mip-blur glow/adjustment post-process passes
## - Seamless transitions between Menu / Castle Base / Admin Stronghold Editor / Raid Quest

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

	# Wire Base / Editor signals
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
	_hud.open_editor_pressed.connect(_open_editor)
	_hud.editor_empire_changed.connect(func(eid): _base_world.set_editor_empire(eid))
	_hud.editor_save_pressed.connect(func(nm): _base_world.save_editor_stronghold(nm); _hud.refresh_campaign_list())
	_hud.editor_test_raid_pressed.connect(func(nm):
		var cid: String = _base_world.save_editor_stronghold(nm)
		_hud.refresh_campaign_list()
		_start_raid(cid)
	)
	_hud.editor_reset_pressed.connect(_base_world.reset_editor_layout)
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
	# Clean sunlit golden-hour look tuned specifically for Godot 4.3 Mobile Vulkan (NO heavy glow blur!)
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
	env.ambient_light_color = Color("#D0DCF0")
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color("#E4E2D0")
	env.fog_density = 0.0038
	env.glow_enabled = false
	env.adjustment_enabled = false

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Single-split orthogonal shadow map = 2x faster mobile shadow pass!
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color("#FFEBBA")
	sun.light_energy = 1.78
	sun.rotation_degrees = Vector3(-40.0, -32.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 68.0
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


func _open_editor() -> void:
	GameState.mode = "EDITOR"
	_orbit_menu = false
	_raid_world.visible = false
	_base_world.visible = true
	_base_world.start_editor("mughal")
	_camera.fly_to(Vector3.ZERO, 35.0, 42.0)
	_hud.show_editor(_base_world.editor_empire_id, _base_world.editor_name)


func _start_raid(campaign_id: String) -> void:
	GameState.mode = "RAID"
	_orbit_menu = false
	GameState.current_campaign_id = campaign_id
	_base_world.visible = false
	_raid_world.visible = true
	_raid_world.start_campaign(campaign_id)
	_camera.fly_to(Vector3.ZERO, 38.0, 40.0)
	_hud.show_raid()
	var cdef: Dictionary = GameData.get_campaign(campaign_id)
	var brief: String = str(cdef.get("briefing", "Tap border to deploy • Drag troops onto buildings to target-lock!"))
	_hud.show_toast(brief)
