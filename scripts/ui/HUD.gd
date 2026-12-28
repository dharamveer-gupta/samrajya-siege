class_name GameHUD
extends CanvasLayer

## Clean, spacious Castle Siege-inspired Android Landscape HUD:
## - Maximizes the live 3D battlefield (90%+ open view in Base & Raid!)
## - Base: floating empire crest pill, 4 individual icon+number resource pills, crimson BATTLE shield, collapsible categorized BUILD drawer
## - Raid: slim centered Destruction % bar + 3 Gold Stars + clock, role-coded troop cards, large circular glowing Hero Ability button
## - Default muted SFX toggle until user enables audio later

signal play_empire_pressed(empire_id: String)
signal build_item_pressed(building_id: String)
signal move_pressed
signal cancel_build_pressed
signal upgrade_pressed
signal remove_pressed
signal collect_all_pressed
signal open_campaigns_pressed
signal open_editor_pressed
signal editor_empire_changed(empire_id: String)
signal editor_save_pressed(fort_name: String)
signal editor_test_raid_pressed(fort_name: String)
signal editor_reset_pressed
signal switch_empire_pressed
signal start_campaign_pressed(campaign_id: String)
signal deploy_unit_pressed(unit_id: String)
signal hero_ability_pressed
signal retreat_pressed
signal return_to_base_pressed
signal rotate_left_pressed
signal rotate_right_pressed
signal mute_toggled(muted: bool)

var _menu_overlay: PanelContainer
var _base_root: Control
var _base_crest: PanelContainer
var _base_top_right: HBoxContainer
var _base_battle_btn: Button
var _editor_bar: PanelContainer
var _editor_name_edit: LineEdit
var _editor_emp_btn: Button
var _editor_emp_ids: Array = ["mughal", "british", "rajput", "gupta", "maratha", "byzantine", "roman", "japanese"]
var _editor_emp_idx: int = 0
var _raid_root: Control
var _campaign_modal: PanelContainer
var _campaign_list_vb: VBoxContainer
var _result_modal: PanelContainer

var _crest_swatch: ColorRect
var _empire_label: Label
var _keep_label: Label
var _res_labels: Dictionary = {}
var _build_drawer: PanelContainer
var _build_grid_box: HBoxContainer
var _build_cat: String = "defense"
var _cat_btns: Dictionary = {}

var _selected_panel: PanelContainer
var _selected_label: Label
var _build_mode_panel: PanelContainer
var _build_mode_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _raid_name_label: Label
var _raid_time_label: Label
var _raid_pct_bar: ProgressBar
var _raid_pct_label: Label
var _raid_stars_label: Label
var _raid_deploy_box: HBoxContainer
var _hero_btn: Button
var _result_title: Label
var _result_body: Label

var _muted: bool = true
var _mute_btns: Array = []
var _campaign_from_menu: bool = false
var _last_deploy_sig: String = ""


func _ready() -> void:
	_build_menu_ui()
	_build_base_ui()
	_build_raid_ui()
	_build_campaign_modal()
	_build_result_modal()
	_build_toast()
	show_menu()


func _make_panel_style(bg: Color, border: Color, radius: int = 10, border_w: int = 2, pad_x: int = 10, pad_y: int = 7) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	s.shadow_size = 4
	return s


func _make_button(text: String, bg: Color = Color("#342417"), border: Color = Color("#D4AF37"), min_w: float = 0.0, min_h: float = 38.0, radius: int = 8) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_stylebox_override("normal", _make_panel_style(bg, border, radius, 2, 10, 6))
	b.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.14), Color("#FACC15"), radius, 2, 10, 6))
	b.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.18), Color("#FDE047"), radius, 2, 10, 6))
	b.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.15, 0.12, 0.10, 0.72), Color("#57534E"), radius, 2, 10, 6))
	b.add_theme_color_override("font_color", Color("#FEF3C7"))
	b.add_theme_color_override("font_disabled_color", Color("#A8A29E"))
	b.add_theme_font_size_override("font_size", 13)
	return b


func _build_menu_ui() -> void:
	_menu_overlay = PanelContainer.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_overlay.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_menu_overlay)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_overlay.add_child(root_vb)

	var top_pad: Control = Control.new()
	top_pad.custom_minimum_size = Vector2(0, 14)
	top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.add_child(top_pad)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_theme_constant_override("separation", 2)
	root_vb.add_child(title_box)

	var title: Label = Label.new()
	title.text = "SAMRAJYA SIEGE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#FACC15"))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title_box.add_child(title)

	var sub: Label = Label.new()
	sub.text = "3D Castle Siege  |  Bharat & World Empires"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color("#FEF3C7"))
	sub.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	sub.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(sub)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.add_child(spacer)

	var empire_drawer: PanelContainer = PanelContainer.new()
	empire_drawer.visible = false
	empire_drawer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	empire_drawer.custom_minimum_size = Vector2(960, 290)
	empire_drawer.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.06, 0.04, 0.93), Color("#D4AF37"), 14, 2))
	root_vb.add_child(empire_drawer)

	var dscroll: ScrollContainer = ScrollContainer.new()
	empire_drawer.add_child(dscroll)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	dscroll.add_child(grid)

	for emp in GameData.empires:
		var emp_id: String = str(emp["id"])
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(292, 128)
		var accent: Color = GameData.get_empire_color(emp_id, "banner", Color("#D4AF37"))
		card.add_theme_stylebox_override("panel", _make_panel_style(Color("#231911"), accent, 10, 2))
		grid.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)

		var ename: Label = Label.new()
		ename.text = "%s  [%s]" % [str(emp["name"]), str(emp["region"])]
		ename.add_theme_font_size_override("font_size", 14)
		ename.add_theme_color_override("font_color", Color("#FACC15"))
		cv.add_child(ename)

		var udef: Dictionary = GameData.get_unit(str(emp.get("unique_unit_id", "")))
		var hdef: Dictionary = GameData.get_unit(str(emp.get("hero_id", "")))
		var detail: Label = Label.new()
		detail.text = "%s  |  Hero: %s" % [str(udef.get("name", "")), str(hdef.get("name", ""))]
		detail.add_theme_font_size_override("font_size", 11)
		detail.add_theme_color_override("font_color", Color("#FDE68A"))
		cv.add_child(detail)

		var bonus: Label = Label.new()
		bonus.text = str(emp["economy_bonus"])
		bonus.add_theme_font_size_override("font_size", 11)
		bonus.add_theme_color_override("font_color", Color("#86EFAC"))
		cv.add_child(bonus)

		var play_b: Button = _make_button("Command", accent.darkened(0.42), accent, 0, 32)
		play_b.pressed.connect(func():
			empire_drawer.visible = false
			emit_signal("play_empire_pressed", emp_id)
		)
		cv.add_child(play_b)

	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.add_child(gap)

	var cta_row: HBoxContainer = HBoxContainer.new()
	cta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cta_row.add_theme_constant_override("separation", 16)
	root_vb.add_child(cta_row)

	var build_btn: Button = _make_button("PLAY CASTLE", Color("#166534"), Color("#FACC15"), 186, 52, 12)
	build_btn.add_theme_font_size_override("font_size", 15)
	build_btn.pressed.connect(func(): emit_signal("play_empire_pressed", GameState.selected_empire_id))
	cta_row.add_child(build_btn)

	var raid_btn: Button = _make_button("QUESTS & RAID", Color("#991B1B"), Color("#FACC15"), 192, 52, 12)
	raid_btn.add_theme_font_size_override("font_size", 15)
	raid_btn.pressed.connect(func(): emit_signal("open_campaigns_pressed"))
	cta_row.add_child(raid_btn)

	var emp_pick_btn: Button = _make_button("EMPIRES (16)", Color("#3E2C1E"), Color("#D4AF37"), 154, 52, 12)
	emp_pick_btn.add_theme_font_size_override("font_size", 14)
	emp_pick_btn.pressed.connect(func(): empire_drawer.visible = not empire_drawer.visible)
	cta_row.add_child(emp_pick_btn)

	var ed_btn: Button = _make_button("ADMIN EDITOR", Color("#312E81"), Color("#93C5FD"), 166, 52, 12)
	ed_btn.add_theme_font_size_override("font_size", 14)
	ed_btn.pressed.connect(func(): emit_signal("open_editor_pressed"))
	cta_row.add_child(ed_btn)

	var pad_bot: Control = Control.new()
	pad_bot.custom_minimum_size = Vector2(0, 20)
	pad_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.add_child(pad_bot)


func _make_res_pill(code: String, badge_col: Color) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.custom_minimum_size = Vector2(96, 38)
	pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.08, 0.05, 0.88), Color("#B8860B"), 18, 2, 6, 4))
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	pill.add_child(h)

	var icon: PanelContainer = PanelContainer.new()
	icon.custom_minimum_size = Vector2(24, 24)
	icon.add_theme_stylebox_override("panel", _make_panel_style(badge_col, Color("#FEF3C7"), 12, 1, 2, 0))
	var ilbl: Label = Label.new()
	ilbl.text = code
	ilbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ilbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ilbl.add_theme_font_size_override("font_size", 12)
	ilbl.add_theme_color_override("font_color", Color("#1C1917"))
	icon.add_child(ilbl)
	h.add_child(icon)

	var val: Label = Label.new()
	val.text = "0"
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_font_size_override("font_size", 14)
	val.add_theme_color_override("font_color", Color("#FEF3C7"))
	h.add_child(val)

	_res_labels[code] = val
	return pill


func _build_base_ui() -> void:
	_base_root = Control.new()
	_base_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_base_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_base_root)

	# TOP-LEFT: Compact Floating Empire Crest Pill (leaves center sky completely open!)
	_base_crest = PanelContainer.new()
	_base_crest.anchor_left = 0.0
	_base_crest.anchor_top = 0.0
	_base_crest.offset_left = 18
	_base_crest.offset_top = 12
	_base_crest.custom_minimum_size = Vector2(215, 50)
	_base_crest.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.08, 0.05, 0.88), Color("#D4AF37"), 12, 2, 8, 6))
	_base_root.add_child(_base_crest)

	var ch: HBoxContainer = HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	_base_crest.add_child(ch)

	_crest_swatch = ColorRect.new()
	_crest_swatch.custom_minimum_size = Vector2(30, 34)
	_crest_swatch.color = Color("#EAB308")
	ch.add_child(_crest_swatch)

	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 0)
	ch.add_child(cvb)

	_empire_label = Label.new()
	_empire_label.add_theme_font_size_override("font_size", 14)
	_empire_label.add_theme_color_override("font_color", Color("#FACC15"))
	cvb.add_child(_empire_label)

	_keep_label = Label.new()
	_keep_label.text = "Keep Lv 1"
	_keep_label.add_theme_font_size_override("font_size", 11)
	_keep_label.add_theme_color_override("font_color", Color("#D6D3D1"))
	cvb.add_child(_keep_label)

	# TOP-RIGHT: 4 sleek Resource Pills + Collect + mini utility buttons
	_base_top_right = HBoxContainer.new()
	_base_top_right.anchor_left = 1.0
	_base_top_right.anchor_right = 1.0
	_base_top_right.offset_left = -780
	_base_top_right.offset_right = -18
	_base_top_right.offset_top = 12
	_base_top_right.alignment = BoxContainer.ALIGNMENT_END
	_base_top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_top_right.add_theme_constant_override("separation", 7)
	_base_root.add_child(_base_top_right)

	_base_top_right.add_child(_make_res_pill("F", Color("#4ADE80")))
	_base_top_right.add_child(_make_res_pill("W", Color("#FB923C")))
	_base_top_right.add_child(_make_res_pill("S", Color("#CBD5E1")))
	_base_top_right.add_child(_make_res_pill("G", Color("#FACC15")))

	var collect_b: Button = _make_button("Collect", Color("#854D0E"), Color("#FACC15"), 74, 38, 18)
	collect_b.add_theme_font_size_override("font_size", 12)
	collect_b.pressed.connect(func(): emit_signal("collect_all_pressed"))
	_base_top_right.add_child(collect_b)

	var rot_l: Button = _make_button("<", Color("#261B12"), Color("#B8860B"), 34, 38, 10)
	rot_l.pressed.connect(func(): emit_signal("rotate_left_pressed"))
	_base_top_right.add_child(rot_l)

	var rot_r: Button = _make_button(">", Color("#261B12"), Color("#B8860B"), 34, 38, 10)
	rot_r.pressed.connect(func(): emit_signal("rotate_right_pressed"))
	_base_top_right.add_child(rot_r)

	var mute_b: Button = _make_button("SFX OFF", Color("#261B12"), Color("#78716C"), 72, 38, 10)
	mute_b.add_theme_font_size_override("font_size", 11)
	mute_b.pressed.connect(_toggle_mute)
	_mute_btns.append(mute_b)
	_base_top_right.add_child(mute_b)

	var emp_btn: Button = _make_button("Menu", Color("#3E2C1E"), Color("#D4AF37"), 62, 38, 10)
	emp_btn.add_theme_font_size_override("font_size", 12)
	emp_btn.pressed.connect(func(): emit_signal("switch_empire_pressed"))
	_base_top_right.add_child(emp_btn)

	# ADMIN / CREATIVE STRONGHOLD EDITOR TOP TOOLBAR (shown only in EDITOR mode!)
	_editor_bar = PanelContainer.new()
	_editor_bar.anchor_left = 0.0
	_editor_bar.anchor_right = 1.0
	_editor_bar.offset_left = 18
	_editor_bar.offset_right = -18
	_editor_bar.offset_top = 10
	_editor_bar.offset_bottom = 62
	_editor_bar.visible = false
	_editor_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.09, 0.24, 0.94), Color("#93C5FD"), 12, 2, 10, 6))
	_base_root.add_child(_editor_bar)

	var eh: HBoxContainer = HBoxContainer.new()
	eh.add_theme_constant_override("separation", 8)
	_editor_bar.add_child(eh)

	var ed_tag: Label = Label.new()
	ed_tag.text = "ADMIN EDITOR"
	ed_tag.add_theme_font_size_override("font_size", 13)
	ed_tag.add_theme_color_override("font_color", Color("#93C5FD"))
	eh.add_child(ed_tag)

	_editor_emp_btn = _make_button("Mughal", Color("#14532D"), Color("#86EFAC"), 128, 36, 8)
	_editor_emp_btn.pressed.connect(func():
		_editor_emp_idx = (_editor_emp_idx + 1) % _editor_emp_ids.size()
		var eid: String = str(_editor_emp_ids[_editor_emp_idx])
		_editor_emp_btn.text = str(GameData.get_empire(eid).get("name", eid))
		emit_signal("editor_empire_changed", eid)
	)
	eh.add_child(_editor_emp_btn)

	_editor_name_edit = LineEdit.new()
	_editor_name_edit.text = "Custom Mughal Fort"
	_editor_name_edit.placeholder_text = "Stronghold name..."
	_editor_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_name_edit.custom_minimum_size = Vector2(180, 36)
	eh.add_child(_editor_name_edit)

	var e_save: Button = _make_button("Save Fort", Color("#166534"), Color("#86EFAC"), 96, 36, 8)
	e_save.pressed.connect(func(): emit_signal("editor_save_pressed", _editor_name_edit.text))
	eh.add_child(e_save)

	var e_test: Button = _make_button("Test Raid", Color("#991B1B"), Color("#FACC15"), 96, 36, 8)
	e_test.pressed.connect(func(): emit_signal("editor_test_raid_pressed", _editor_name_edit.text))
	eh.add_child(e_test)

	var e_reset: Button = _make_button("Reset", Color("#4B5563"), Color("#D1D5DB"), 66, 36, 8)
	e_reset.pressed.connect(func(): emit_signal("editor_reset_pressed"))
	eh.add_child(e_reset)

	var e_exit: Button = _make_button("Exit", Color("#3E2C1E"), Color("#D4AF37"), 60, 36, 8)
	e_exit.pressed.connect(func(): emit_signal("switch_empire_pressed"))
	eh.add_child(e_exit)

	# TOP-CENTER: Build / Move Mode Active Pill (only visible while placing or moving)
	_build_mode_panel = PanelContainer.new()
	_build_mode_panel.anchor_left = 0.5
	_build_mode_panel.anchor_right = 0.5
	_build_mode_panel.offset_left = -230
	_build_mode_panel.offset_right = 230
	_build_mode_panel.offset_top = 68
	_build_mode_panel.offset_bottom = 114
	_build_mode_panel.visible = false
	_build_mode_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.24, 0.12, 0.94), Color("#86EFAC"), 18, 2))
	_base_root.add_child(_build_mode_panel)

	var bmh: HBoxContainer = HBoxContainer.new()
	bmh.add_theme_constant_override("separation", 10)
	_build_mode_panel.add_child(bmh)

	_build_mode_label = Label.new()
	_build_mode_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_mode_label.add_theme_font_size_override("font_size", 13)
	_build_mode_label.add_theme_color_override("font_color", Color("#DCFCE7"))
	bmh.add_child(_build_mode_label)

	var cancel_b: Button = _make_button("Done", Color("#7F1D1D"), Color("#FCA5A5"), 72, 30, 14)
	cancel_b.pressed.connect(func(): emit_signal("cancel_build_pressed"))
	bmh.add_child(cancel_b)

	# BOTTOM-LEFT: Iconic Crimson Shield BATTLE / SIEGE CTA
	_base_battle_btn = _make_button("QUESTS\n& SIEGE", Color("#991B1B"), Color("#FACC15"), 154, 64, 14)
	_base_battle_btn.anchor_left = 0.0
	_base_battle_btn.anchor_top = 1.0
	_base_battle_btn.anchor_bottom = 1.0
	_base_battle_btn.offset_left = 18
	_base_battle_btn.offset_top = -82
	_base_battle_btn.offset_right = 172
	_base_battle_btn.offset_bottom = -18
	_base_battle_btn.add_theme_font_size_override("font_size", 16)
	_base_battle_btn.pressed.connect(func(): emit_signal("open_campaigns_pressed"))
	_base_root.add_child(_base_battle_btn)

	# BOTTOM-CENTER: Selected Building Floating Bar (Move / Upgrade / Remove)
	_selected_panel = PanelContainer.new()
	_selected_panel.anchor_left = 0.5
	_selected_panel.anchor_right = 0.5
	_selected_panel.anchor_top = 1.0
	_selected_panel.anchor_bottom = 1.0
	_selected_panel.offset_left = -225
	_selected_panel.offset_right = 225
	_selected_panel.offset_top = -80
	_selected_panel.offset_bottom = -18
	_selected_panel.visible = false
	_selected_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.08, 0.05, 0.94), Color("#FACC15"), 12, 2))
	_base_root.add_child(_selected_panel)

	var sh: HBoxContainer = HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	_selected_panel.add_child(sh)

	_selected_label = Label.new()
	_selected_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selected_label.add_theme_font_size_override("font_size", 12)
	_selected_label.add_theme_color_override("font_color", Color("#FEF3C7"))
	sh.add_child(_selected_label)

	var mv_btn: Button = _make_button("Move", Color("#1D4ED8"), Color("#93C5FD"), 66, 38)
	mv_btn.pressed.connect(func(): emit_signal("move_pressed"))
	sh.add_child(mv_btn)

	var up_btn: Button = _make_button("Upgrade", Color("#166534"), Color("#86EFAC"), 80, 38)
	up_btn.pressed.connect(func(): emit_signal("upgrade_pressed"))
	sh.add_child(up_btn)

	var rm_btn: Button = _make_button("Remove", Color("#7F1D1D"), Color("#FCA5A5"), 74, 38)
	rm_btn.pressed.connect(func(): emit_signal("remove_pressed"))
	sh.add_child(rm_btn)

	# BOTTOM-RIGHT: Compact BUILD Toggle Button + Collapsible Categorized Drawer!
	var build_toggle: Button = _make_button("BUILD", Color("#78350F"), Color("#FACC15"), 138, 60, 14)
	build_toggle.anchor_left = 1.0
	build_toggle.anchor_right = 1.0
	build_toggle.anchor_top = 1.0
	build_toggle.anchor_bottom = 1.0
	build_toggle.offset_left = -156
	build_toggle.offset_right = -18
	build_toggle.offset_top = -78
	build_toggle.offset_bottom = -18
	build_toggle.add_theme_font_size_override("font_size", 16)
	build_toggle.pressed.connect(func():
		_build_drawer.visible = not _build_drawer.visible
		if _build_drawer.visible:
			_populate_build_drawer(_build_cat)
	)
	_base_root.add_child(build_toggle)

	_build_drawer = PanelContainer.new()
	_build_drawer.anchor_left = 1.0
	_build_drawer.anchor_right = 1.0
	_build_drawer.anchor_top = 1.0
	_build_drawer.anchor_bottom = 1.0
	_build_drawer.offset_left = -730
	_build_drawer.offset_right = -18
	_build_drawer.offset_top = -202
	_build_drawer.offset_bottom = -88
	_build_drawer.visible = false
	_build_drawer.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.07, 0.04, 0.94), Color("#D4AF37"), 12, 2))
	_base_root.add_child(_build_drawer)

	var dvb: VBoxContainer = VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	_build_drawer.add_child(dvb)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	dvb.add_child(tab_row)

	for cat_pair in [["defense", "Defense & Walls"], ["economy", "Economy"], ["traps", "Traps & Guards"]]:
		var ck: String = str(cat_pair[0])
		var cl: String = str(cat_pair[1])
		var cb: Button = _make_button(cl, Color("#2E1F14"), Color("#B8860B"), 132, 28, 8)
		cb.add_theme_font_size_override("font_size", 11)
		cb.pressed.connect(func(): _populate_build_drawer(ck))
		_cat_btns[ck] = cb
		tab_row.add_child(cb)

	var tab_spacer: Control = Control.new()
	tab_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(tab_spacer)

	var close_drawer: Button = _make_button("X", Color("#57534E"), Color("#D6D3D1"), 36, 28, 8)
	close_drawer.pressed.connect(func(): _build_drawer.visible = false)
	tab_row.add_child(close_drawer)

	var bscroll: ScrollContainer = ScrollContainer.new()
	bscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_child(bscroll)

	_build_grid_box = HBoxContainer.new()
	_build_grid_box.add_theme_constant_override("separation", 8)
	bscroll.add_child(_build_grid_box)


func _building_category(bdef: Dictionary) -> String:
	var bid: String = str(bdef.get("id", ""))
	if bool(bdef.get("is_trap", false)) or bid == "guard_house":
		return "traps"
	if bdef.has("produces"):
		return "economy"
	return "defense"


func _populate_build_drawer(cat: String) -> void:
	_build_cat = cat
	for ck in _cat_btns.keys():
		var bt: Button = _cat_btns[ck] as Button
		var active: bool = (str(ck) == cat)
		bt.add_theme_stylebox_override("normal", _make_panel_style(Color("#854D0E") if active else Color("#2E1F14"), Color("#FACC15") if active else Color("#B8860B"), 8, 2, 8, 4))
	for c in _build_grid_box.get_children():
		c.queue_free()
	for bdef in GameData.buildings:
		var bid: String = str(bdef["id"])
		if bid == "keep" or _building_category(bdef) != cat:
			continue
		var txt: String = "%s\n%dW  %dS  %dG" % [
			str(bdef["name"]),
			int(bdef.get("cost_wood", 0)),
			int(bdef.get("cost_stone", 0)),
			int(bdef.get("cost_gold", 0))
		]
		var bb: Button = _make_button(txt, Color("#2E2016"), Color("#D4AF37"), 126, 56, 10)
		bb.add_theme_font_size_override("font_size", 11)
		bb.pressed.connect(func():
			_build_drawer.visible = false
			emit_signal("build_item_pressed", bid)
		)
		_build_grid_box.add_child(bb)


func _build_raid_ui() -> void:
	_raid_root = Control.new()
	_raid_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raid_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raid_root)

	# TOP-CENTER: Sleek Floating Castle Siege Progress Capsule (Destruction Bar + 3 Stars + Clock!)
	var top_cap: PanelContainer = PanelContainer.new()
	top_cap.anchor_left = 0.5
	top_cap.anchor_right = 0.5
	top_cap.offset_left = -255
	top_cap.offset_right = 255
	top_cap.offset_top = 10
	top_cap.offset_bottom = 68
	top_cap.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.06, 0.04, 0.90), Color("#FACC15"), 16, 2, 12, 6))
	_raid_root.add_child(top_cap)

	var rth: VBoxContainer = VBoxContainer.new()
	rth.add_theme_constant_override("separation", 3)
	top_cap.add_child(rth)

	var row_top: HBoxContainer = HBoxContainer.new()
	row_top.add_theme_constant_override("separation", 10)
	rth.add_child(row_top)

	_raid_name_label = Label.new()
	_raid_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_raid_name_label.add_theme_font_size_override("font_size", 13)
	_raid_name_label.add_theme_color_override("font_color", Color("#FEF3C7"))
	row_top.add_child(_raid_name_label)

	_raid_stars_label = Label.new()
	_raid_stars_label.add_theme_font_size_override("font_size", 16)
	_raid_stars_label.add_theme_color_override("font_color", Color("#FACC15"))
	row_top.add_child(_raid_stars_label)

	_raid_time_label = Label.new()
	_raid_time_label.add_theme_font_size_override("font_size", 15)
	_raid_time_label.add_theme_color_override("font_color", Color("#FCA5A5"))
	row_top.add_child(_raid_time_label)

	var pbar_row: HBoxContainer = HBoxContainer.new()
	pbar_row.add_theme_constant_override("separation", 8)
	rth.add_child(pbar_row)

	_raid_pct_bar = ProgressBar.new()
	_raid_pct_bar.min_value = 0
	_raid_pct_bar.max_value = 100
	_raid_pct_bar.show_percentage = false
	_raid_pct_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_raid_pct_bar.custom_minimum_size = Vector2(0, 12)
	var pbg: StyleBoxFlat = StyleBoxFlat.new()
	pbg.bg_color = Color("#292524")
	pbg.set_corner_radius_all(6)
	var pfg: StyleBoxFlat = StyleBoxFlat.new()
	pfg.bg_color = Color("#F59E0B")
	pfg.set_corner_radius_all(6)
	_raid_pct_bar.add_theme_stylebox_override("background", pbg)
	_raid_pct_bar.add_theme_stylebox_override("fill", pfg)
	pbar_row.add_child(_raid_pct_bar)

	_raid_pct_label = Label.new()
	_raid_pct_label.text = "0%"
	_raid_pct_label.custom_minimum_size = Vector2(40, 0)
	_raid_pct_label.add_theme_font_size_override("font_size", 12)
	_raid_pct_label.add_theme_color_override("font_color", Color("#FDE68A"))
	pbar_row.add_child(_raid_pct_label)

	# TOP-RIGHT: Compact camera / mute / End Raid controls
	var rr: HBoxContainer = HBoxContainer.new()
	rr.anchor_left = 1.0
	rr.anchor_right = 1.0
	rr.offset_left = -262
	rr.offset_right = -18
	rr.offset_top = 14
	rr.alignment = BoxContainer.ALIGNMENT_END
	rr.add_theme_constant_override("separation", 6)
	_raid_root.add_child(rr)

	var rrot_l: Button = _make_button("<", Color("#261B12"), Color("#B8860B"), 34, 36, 10)
	rrot_l.pressed.connect(func(): emit_signal("rotate_left_pressed"))
	rr.add_child(rrot_l)

	var rrot_r: Button = _make_button(">", Color("#261B12"), Color("#B8860B"), 34, 36, 10)
	rrot_r.pressed.connect(func(): emit_signal("rotate_right_pressed"))
	rr.add_child(rrot_r)

	var rmute_b: Button = _make_button("SFX OFF", Color("#261B12"), Color("#78716C"), 72, 36, 10)
	rmute_b.add_theme_font_size_override("font_size", 11)
	rmute_b.pressed.connect(_toggle_mute)
	_mute_btns.append(rmute_b)
	rr.add_child(rmute_b)

	var ret_btn: Button = _make_button("End", Color("#7F1D1D"), Color("#FCA5A5"), 62, 36, 10)
	ret_btn.pressed.connect(func(): emit_signal("retreat_pressed"))
	rr.add_child(ret_btn)

	# BOTTOM-LEFT: Floating Scrollable Role-Coded Troop Cards
	var dock: PanelContainer = PanelContainer.new()
	dock.anchor_left = 0.0
	dock.anchor_right = 1.0
	dock.anchor_top = 1.0
	dock.anchor_bottom = 1.0
	dock.offset_left = 18
	dock.offset_right = -152
	dock.offset_top = -90
	dock.offset_bottom = -12
	dock.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.06, 0.04, 0.80), Color("#B8860B"), 14, 2, 8, 6))
	_raid_root.add_child(dock)

	var dscroll: ScrollContainer = ScrollContainer.new()
	dscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dock.add_child(dscroll)

	_raid_deploy_box = HBoxContainer.new()
	_raid_deploy_box.add_theme_constant_override("separation", 8)
	dscroll.add_child(_raid_deploy_box)

	# BOTTOM-RIGHT: Large Glowing Circular Hero Ability Button!
	_hero_btn = _make_button("HERO", Color("#9A3412"), Color("#FACC15"), 110, 110, 55)
	_hero_btn.anchor_left = 1.0
	_hero_btn.anchor_right = 1.0
	_hero_btn.anchor_top = 1.0
	_hero_btn.anchor_bottom = 1.0
	_hero_btn.offset_left = -132
	_hero_btn.offset_right = -22
	_hero_btn.offset_top = -126
	_hero_btn.offset_bottom = -16
	_hero_btn.add_theme_font_size_override("font_size", 12)
	_hero_btn.pressed.connect(func(): emit_signal("hero_ability_pressed"))
	_raid_root.add_child(_hero_btn)


func _role_color_and_tag(uid: String, udef: Dictionary) -> Array:
	var role: String = str(udef.get("role", "melee"))
	if bool(udef.get("is_hero", false)):
		return [Color("#FACC15"), "HERO"]
	if uid == "ram":
		return [Color("#D97706"), "WALL 4x"]
	if uid == "war_elephant":
		return [Color("#94A3B8"), "WALL 3x"]
	if uid == "rocket_cart" or uid == "mysore_rocketeer":
		return [Color("#EF4444"), "SPLASH"]
	if uid == "ratha_chariot":
		return [Color("#F59E0B"), "CHARIOT"]
	if uid == "redcoat":
		return [Color("#DC2626"), "MUSKET"]
	if uid == "mughal_sowar":
		return [Color("#15803D"), "SOWAR CAV"]
	if role == "cavalry":
		return [Color("#A855F7"), "CAVALRY"]
	if role == "ranged":
		return [Color("#22C55E"), "RANGED"]
	return [Color("#38BDF8"), "MELEE"]


func _build_campaign_modal() -> void:
	_campaign_modal = PanelContainer.new()
	_campaign_modal.anchor_left = 0.5
	_campaign_modal.anchor_right = 0.5
	_campaign_modal.anchor_top = 0.5
	_campaign_modal.anchor_bottom = 0.5
	_campaign_modal.offset_left = -370
	_campaign_modal.offset_right = 370
	_campaign_modal.offset_top = -235
	_campaign_modal.offset_bottom = 235
	_campaign_modal.visible = false
	_campaign_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.08, 0.05, 0.97), Color("#FACC15"), 14, 3, 14, 12))
	add_child(_campaign_modal)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_campaign_modal.add_child(vb)

	var t: Label = Label.new()
	t.text = "HISTORIC QUESTS & STRONGHOLDS"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 21)
	t.add_theme_color_override("font_color", Color("#FACC15"))
	vb.add_child(t)

	var cscroll: ScrollContainer = ScrollContainer.new()
	cscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(cscroll)

	_campaign_list_vb = VBoxContainer.new()
	_campaign_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campaign_list_vb.add_theme_constant_override("separation", 7)
	cscroll.add_child(_campaign_list_vb)

	refresh_campaign_list()

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	vb.add_child(foot)

	var design_b: Button = _make_button("+ Design Enemy Fort", Color("#312E81"), Color("#93C5FD"), 190, 38, 10)
	design_b.pressed.connect(func():
		_campaign_modal.visible = false
		emit_signal("open_editor_pressed")
	)
	foot.add_child(design_b)

	var close_b: Button = _make_button("Close", Color("#4B5563"), Color("#9CA3AF"), 116, 38, 10)
	close_b.pressed.connect(func():
		_campaign_modal.visible = false
		if _campaign_from_menu:
			_menu_overlay.visible = true
			_campaign_from_menu = false
	)
	foot.add_child(close_b)


func refresh_campaign_list() -> void:
	if not is_instance_valid(_campaign_list_vb):
		return
	for ch in _campaign_list_vb.get_children():
		ch.queue_free()

	var all_entries: Array = []
	for cs in GameState.custom_strongholds:
		all_entries.append(cs)
	for c in GameData.campaigns:
		all_entries.append(c)

	for c in all_entries:
		var cid: String = str(c["id"])
		var is_quest: bool = bool(c.get("is_quest", false))
		var is_custom: bool = bool(c.get("is_custom", false))
		var stars: int = int(GameState.completed_campaigns.get(cid, 0))
		var loot: Dictionary = c.get("loot", {})
		var bg_c: Color = Color("#1E1B4B") if is_custom else (Color("#3B1612") if is_quest else Color("#2E1F14"))
		var bd_c: Color = Color("#93C5FD") if is_custom else (Color("#FACC15") if is_quest else Color("#B8860B"))

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_campaign_list_vb.add_child(row)

		var brief: String = str(c.get("briefing", ""))
		var txt: String = "%s  (%s)  |  %d/3 ★  |  %dG" % [str(c["name"]), str(c["difficulty"]), stars, int(loot.get("gold", 0))]
		if brief != "":
			txt += "\n" + brief
		var cb: Button = _make_button(txt, bg_c, bd_c, 0, 50 if brief != "" else 42, 10)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_theme_font_size_override("font_size", 12)
		cb.pressed.connect(func():
			_campaign_modal.visible = false
			emit_signal("start_campaign_pressed", cid)
		)
		row.add_child(cb)

		if is_custom:
			var del_b: Button = _make_button("DEL", Color("#7F1D1D"), Color("#FCA5A5"), 56, 48, 8)
			del_b.pressed.connect(func():
				GameState.delete_custom_stronghold(cid)
				refresh_campaign_list()
			)
			row.add_child(del_b)


func _build_result_modal() -> void:
	_result_modal = PanelContainer.new()
	_result_modal.anchor_left = 0.5
	_result_modal.anchor_right = 0.5
	_result_modal.anchor_top = 0.5
	_result_modal.anchor_bottom = 0.5
	_result_modal.offset_left = -260
	_result_modal.offset_right = 260
	_result_modal.offset_top = -145
	_result_modal.offset_bottom = 145
	_result_modal.visible = false
	_result_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.08, 0.05, 0.97), Color("#FACC15"), 14, 3, 16, 14))
	add_child(_result_modal)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_result_modal.add_child(vb)

	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 28)
	_result_title.add_theme_color_override("font_color", Color("#FACC15"))
	vb.add_child(_result_title)

	_result_body = Label.new()
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.add_theme_font_size_override("font_size", 16)
	_result_body.add_theme_color_override("font_color", Color("#FEF3C7"))
	vb.add_child(_result_body)

	var ok: Button = _make_button("Return to Castle", Color("#166534"), Color("#FACC15"), 210, 46, 12)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		_result_modal.visible = false
		emit_signal("return_to_base_pressed")
	)
	vb.add_child(ok)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -290
	_toast_panel.offset_right = 290
	_toast_panel.offset_top = 78
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.06, 0.04, 0.85), Color("#FACC15"), 14, 1, 12, 4))
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.add_theme_color_override("font_color", Color("#FEF08A"))
	_toast_panel.add_child(_toast_label)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_panel.visible = true
	_toast_timer = 2.6


func show_menu() -> void:
	_campaign_from_menu = false
	_menu_overlay.visible = true
	_base_root.visible = false
	_raid_root.visible = false
	_campaign_modal.visible = false
	_result_modal.visible = false


func show_base() -> void:
	_campaign_from_menu = false
	_menu_overlay.visible = false
	_base_root.visible = true
	_base_crest.visible = true
	_base_top_right.visible = true
	_base_battle_btn.visible = true
	_editor_bar.visible = false
	_raid_root.visible = false
	_campaign_modal.visible = false
	_result_modal.visible = false
	_build_drawer.visible = false
	refresh_base_resources()


func show_editor(emp_id: String, fort_name: String) -> void:
	_campaign_from_menu = false
	_menu_overlay.visible = false
	_base_root.visible = true
	_base_crest.visible = false
	_base_top_right.visible = false
	_base_battle_btn.visible = false
	_editor_bar.visible = true
	_editor_emp_idx = maxi(0, _editor_emp_ids.find(emp_id))
	_editor_emp_btn.text = str(GameData.get_empire(emp_id).get("name", emp_id))
	_editor_name_edit.text = fort_name
	_raid_root.visible = false
	_campaign_modal.visible = false
	_result_modal.visible = false
	_build_drawer.visible = false


func show_raid() -> void:
	_campaign_from_menu = false
	_menu_overlay.visible = false
	_base_root.visible = false
	_raid_root.visible = true
	_campaign_modal.visible = false
	_result_modal.visible = false
	_last_deploy_sig = ""


func show_campaign_modal() -> void:
	refresh_campaign_list()
	_campaign_from_menu = _menu_overlay.visible
	if _campaign_from_menu:
		_menu_overlay.visible = false
	_campaign_modal.visible = true


func _toggle_mute() -> void:
	_muted = not _muted
	for mb in _mute_btns:
		if is_instance_valid(mb):
			(mb as Button).text = "SFX OFF" if _muted else "SFX ON"
	emit_signal("mute_toggled", _muted)


func update_build_mode_bar(active: bool, label_text: String) -> void:
	if is_instance_valid(_build_mode_panel):
		_build_mode_panel.visible = active
	if is_instance_valid(_build_mode_label):
		_build_mode_label.text = label_text


func show_raid_result(res: Dictionary) -> void:
	var stars: int = int(res.get("stars", 0))
	_result_title.text = "VICTORY  %s" % ("★".repeat(stars) + "☆".repeat(3 - stars)) if stars > 0 else "DEFEAT"
	_result_body.text = "%s\nDestruction: %d%%\nLoot:  +%dF   +%dW   +%dS   +%dG" % [
		str(res.get("campaign_name", "Raid")),
		int(res.get("destruction_pct", 0)),
		int(res.get("food", 0)),
		int(res.get("wood", 0)),
		int(res.get("stone", 0)),
		int(res.get("gold", 0))
	]
	_result_modal.visible = true


func refresh_base_resources() -> void:
	var emp: Dictionary = GameData.get_empire(GameState.selected_empire_id)
	_empire_label.text = str(emp.get("name", "Empire"))
	_crest_swatch.color = GameData.get_empire_color(GameState.selected_empire_id, "banner", Color("#EAB308"))
	var klvl: int = 1
	for entry in GameState.base_buildings:
		if str(entry.get("id", "")) == "keep":
			klvl = int(entry.get("level", 1))
			break
	_keep_label.text = "%s  Lv %d" % [str(emp.get("keep_name", "Keep")), klvl]
	(_res_labels["F"] as Label).text = str(int(GameState.resources["food"]))
	(_res_labels["W"] as Label).text = str(int(GameState.resources["wood"]))
	(_res_labels["S"] as Label).text = str(int(GameState.resources["stone"]))
	(_res_labels["G"] as Label).text = str(int(GameState.resources["gold"]))


func update_selected_building(b: Node) -> void:
	if not is_instance_valid(b):
		_selected_panel.visible = false
		return
	_selected_panel.visible = true
	_selected_label.text = "%s (Lv %d)\nHP %d" % [str(b.def.get("name", "Building")), int(b.level), int(b.max_hp)]


func update_raid_hud(info: Dictionary) -> void:
	var secs: int = maxi(0, int(ceilf(float(info.get("time_left", 0.0)))))
	var mm: int = secs / 60
	var ss: int = secs % 60
	var pct: int = int(info.get("destruction_pct", 0))
	_raid_name_label.text = str(info.get("campaign_name", "Raid"))
	_raid_time_label.text = "%d:%02d" % [mm, ss]
	_raid_pct_bar.value = pct
	_raid_pct_label.text = "%d%%" % pct
	var stars: int = int(info.get("stars", 0))
	_raid_stars_label.text = "★".repeat(stars) + "☆".repeat(3 - stars)

	var deploys: Dictionary = info.get("remaining_deploys", {})
	var order: Array = info.get("deploy_order", deploys.keys())
	var sel: String = str(info.get("selected_deploy_id", ""))
	var sig: String = sel + "|"
	for uid in order:
		sig += "%s:%d," % [str(uid), int(deploys.get(uid, 0))]
	if sig != _last_deploy_sig:
		_last_deploy_sig = sig
		for c in _raid_deploy_box.get_children():
			c.queue_free()
		for uid_v in order:
			var uid: String = str(uid_v)
			if not deploys.has(uid):
				continue
			var count: int = int(deploys[uid])
			var udef: Dictionary = GameData.get_unit(uid)
			var meta: Array = _role_color_and_tag(uid, udef)
			var accent: Color = meta[0] as Color
			var rtag: String = str(meta[1])
			var is_sel: bool = (uid == sel)

			var card: PanelContainer = PanelContainer.new()
			card.custom_minimum_size = Vector2(114, 62)
			card.add_theme_stylebox_override(
				"panel",
				_make_panel_style(
					Color("#1E3A5F") if is_sel else Color("#241911"),
					Color("#38BDF8") if is_sel else accent.darkened(0.15),
					10, 3 if is_sel else 2, 4, 3
				)
			)
			var cv: VBoxContainer = VBoxContainer.new()
			cv.add_theme_constant_override("separation", 2)
			card.add_child(cv)

			var stripe: ColorRect = ColorRect.new()
			stripe.color = accent
			stripe.custom_minimum_size = Vector2(0, 5)
			stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(stripe)

			var bt: Button = Button.new()
			bt.flat = true
			bt.disabled = count <= 0
			bt.size_flags_vertical = Control.SIZE_EXPAND_FILL
			bt.text = "%s\n%s  x%d" % [str(udef.get("name", uid)), rtag, count]
			bt.add_theme_font_size_override("font_size", 11)
			bt.add_theme_color_override("font_color", Color("#FEF3C7") if count > 0 else Color("#78716C"))
			var cap_id: String = uid
			bt.pressed.connect(func(): emit_signal("deploy_unit_pressed", cap_id))
			cv.add_child(bt)
			_raid_deploy_box.add_child(card)

	var hero_alive: bool = bool(info.get("hero_alive", false))
	var hero_cd: float = float(info.get("hero_cd", -1.0))
	var hero_ab: String = str(info.get("hero_ability_name", "Hero"))
	if not hero_alive:
		_hero_btn.text = "DEPLOY\nHERO"
		_hero_btn.disabled = true
	elif hero_cd > 0.0:
		_hero_btn.text = "%s\n%.0fs" % [hero_ab, ceilf(hero_cd)]
		_hero_btn.disabled = true
	else:
		_hero_btn.text = "READY\n%s" % hero_ab
		_hero_btn.disabled = false
