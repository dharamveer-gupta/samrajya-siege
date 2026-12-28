class_name GameHUD
extends CanvasLayer

## Programmatic Landscape Android HUD styled in royal gold, dark walnut, and crimson.
## Includes: Empire Selector Menu, Castle Base Resource & Build Bars, Campaign Picker,
## Tactical Raid Deploy Bar + Hero Ability Button, and 3-Star Victory Summary.

signal play_empire_pressed(empire_id: String)
signal build_item_pressed(building_id: String)
signal move_pressed
signal cancel_build_pressed
signal upgrade_pressed
signal remove_pressed
signal open_campaigns_pressed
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
var _raid_root: Control
var _campaign_modal: PanelContainer
var _result_modal: PanelContainer

var _res_label: Label
var _empire_label: Label
var _selected_panel: PanelContainer
var _selected_label: Label
var _build_mode_panel: PanelContainer
var _build_mode_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _raid_top_label: Label
var _raid_stars_label: Label
var _raid_deploy_box: HBoxContainer
var _hero_btn: Button
var _result_title: Label
var _result_body: Label
var _muted: bool = false
var _mute_btns: Array = []
var _campaign_from_menu: bool = false


func _ready() -> void:
	_build_menu_ui()
	_build_base_ui()
	_build_raid_ui()
	_build_campaign_modal()
	_build_result_modal()
	_build_toast()
	show_menu()


func _make_panel_style(bg: Color, border: Color, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _make_button(text: String, bg: Color = Color("#3E2C1E"), border: Color = Color("#D4AF37"), min_w: float = 0.0, min_h: float = 40.0) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 8, 2))
	b.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.14), Color("#FACC15"), 8, 2))
	b.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.15), Color("#FDE047"), 8, 2))
	b.add_theme_color_override("font_color", Color("#FEF3C7"))
	b.add_theme_font_size_override("font_size", 14)
	return b


func _build_menu_ui() -> void:
	# Unobstructed sunlit title overlay so the live orbiting 3D castle shines right at launch!
	_menu_overlay = PanelContainer.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_overlay.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_menu_overlay)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_overlay.add_child(root_vb)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_theme_constant_override("separation", 2)
	root_vb.add_child(title_box)

	var title: Label = Label.new()
	title.text = "SAMRAJYA SIEGE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color("#FACC15"))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title_box.add_child(title)

	var sub: Label = Label.new()
	sub.text = "3D Castle Siege • Bharat & World Empires"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color("#FEF3C7"))
	sub.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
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
	empire_drawer.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.06, 0.04, 0.92), Color("#D4AF37"), 12, 2))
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
		card.custom_minimum_size = Vector2(290, 120)
		var accent: Color = GameData.get_empire_color(emp_id, "banner", Color("#D4AF37"))
		card.add_theme_stylebox_override("panel", _make_panel_style(Color("#231911"), accent, 10, 2))
		grid.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var ename: Label = Label.new()
		ename.text = "%s [%s]" % [str(emp["name"]), str(emp["region"])]
		ename.add_theme_font_size_override("font_size", 14)
		ename.add_theme_color_override("font_color", Color("#FACC15"))
		cv.add_child(ename)

		var bonus: Label = Label.new()
		bonus.text = str(emp["economy_bonus"])
		bonus.add_theme_font_size_override("font_size", 11)
		bonus.add_theme_color_override("font_color", Color("#86EFAC"))
		cv.add_child(bonus)

		var play_b: Button = _make_button("Command", accent.darkened(0.45), accent, 0, 34)
		play_b.pressed.connect(func():
			empire_drawer.visible = false
			emit_signal("play_empire_pressed", emp_id)
		)
		cv.add_child(play_b)

	var cta_row: HBoxContainer = HBoxContainer.new()
	cta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cta_row.add_theme_constant_override("separation", 16)
	root_vb.add_child(cta_row)

	var build_btn: Button = _make_button("PLAY MY CASTLE", Color("#166534"), Color("#FACC15"), 200, 50)
	build_btn.add_theme_font_size_override("font_size", 16)
	build_btn.pressed.connect(func(): emit_signal("play_empire_pressed", GameState.selected_empire_id))
	cta_row.add_child(build_btn)

	var raid_btn: Button = _make_button("SIEGE RAID", Color("#8C1D18"), Color("#FACC15"), 180, 50)
	raid_btn.add_theme_font_size_override("font_size", 16)
	raid_btn.pressed.connect(func(): emit_signal("open_campaigns_pressed"))
	cta_row.add_child(raid_btn)

	var emp_pick_btn: Button = _make_button("EMPIRES (14)", Color("#3E2C1E"), Color("#D4AF37"), 160, 50)
	emp_pick_btn.add_theme_font_size_override("font_size", 15)
	emp_pick_btn.pressed.connect(func(): empire_drawer.visible = not empire_drawer.visible)
	cta_row.add_child(emp_pick_btn)

	var pad_bot: Control = Control.new()
	pad_bot.custom_minimum_size = Vector2(0, 18)
	pad_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.add_child(pad_bot)


func _build_base_ui() -> void:
	_base_root = Control.new()
	_base_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_base_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_base_root)

	# Top Bar
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 58
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.08, 0.05, 0.9), Color("#D4AF37"), 0, 2))
	_base_root.add_child(top_bar)

	var th: HBoxContainer = HBoxContainer.new()
	th.add_theme_constant_override("separation", 14)
	top_bar.add_child(th)

	_empire_label = Label.new()
	_empire_label.add_theme_font_size_override("font_size", 16)
	_empire_label.add_theme_color_override("font_color", Color("#FACC15"))
	th.add_child(_empire_label)

	_res_label = Label.new()
	_res_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_res_label.add_theme_font_size_override("font_size", 15)
	_res_label.add_theme_color_override("font_color", Color("#FEF3C7"))
	th.add_child(_res_label)

	var mute_b: Button = _make_button("SFX", Color("#2F2217"), Color("#D4AF37"), 52, 36)
	mute_b.pressed.connect(_toggle_mute)
	_mute_btns.append(mute_b)
	th.add_child(mute_b)

	var rot_l: Button = _make_button("⟲", Color("#2F2217"), Color("#D4AF37"), 42, 36)
	rot_l.pressed.connect(func(): emit_signal("rotate_left_pressed"))
	th.add_child(rot_l)

	var rot_r: Button = _make_button("⟳", Color("#2F2217"), Color("#D4AF37"), 42, 36)
	rot_r.pressed.connect(func(): emit_signal("rotate_right_pressed"))
	th.add_child(rot_r)

	var emp_btn: Button = _make_button("Empires", Color("#3E2C1E"), Color("#D4AF37"), 96, 36)
	emp_btn.pressed.connect(func(): emit_signal("switch_empire_pressed"))
	th.add_child(emp_btn)

	var raid_btn: Button = _make_button("RAID CASTLE", Color("#8C1D18"), Color("#FACC15"), 148, 36)
	raid_btn.pressed.connect(func(): emit_signal("open_campaigns_pressed"))
	th.add_child(raid_btn)

	# Build / Move Mode Cancel Banner (top-center below top bar)
	_build_mode_panel = PanelContainer.new()
	_build_mode_panel.anchor_left = 0.5
	_build_mode_panel.anchor_right = 0.5
	_build_mode_panel.offset_left = -220
	_build_mode_panel.offset_right = 220
	_build_mode_panel.offset_top = 66
	_build_mode_panel.offset_bottom = 114
	_build_mode_panel.visible = false
	_build_mode_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.22, 0.12, 0.94), Color("#86EFAC"), 8, 2))
	_base_root.add_child(_build_mode_panel)

	var bmh: HBoxContainer = HBoxContainer.new()
	bmh.add_theme_constant_override("separation", 10)
	_build_mode_panel.add_child(bmh)

	_build_mode_label = Label.new()
	_build_mode_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_mode_label.add_theme_font_size_override("font_size", 13)
	_build_mode_label.add_theme_color_override("font_color", Color("#DCFCE7"))
	bmh.add_child(_build_mode_label)

	var cancel_b: Button = _make_button("Cancel", Color("#7F1D1D"), Color("#FCA5A5"), 78, 32)
	cancel_b.pressed.connect(func(): emit_signal("cancel_build_pressed"))
	bmh.add_child(cancel_b)

	# Selected Building Action Panel (bottom-left above build bar)
	_selected_panel = PanelContainer.new()
	_selected_panel.anchor_left = 0.0
	_selected_panel.anchor_top = 1.0
	_selected_panel.anchor_bottom = 1.0
	_selected_panel.offset_left = 14
	_selected_panel.offset_top = -152
	_selected_panel.offset_right = 456
	_selected_panel.offset_bottom = -86
	_selected_panel.visible = false
	_selected_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.1, 0.06, 0.94), Color("#FACC15"), 8, 2))
	_base_root.add_child(_selected_panel)

	var sh: HBoxContainer = HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	_selected_panel.add_child(sh)

	_selected_label = Label.new()
	_selected_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selected_label.add_theme_font_size_override("font_size", 13)
	_selected_label.add_theme_color_override("font_color", Color("#FEF3C7"))
	sh.add_child(_selected_label)

	var mv_btn: Button = _make_button("Move", Color("#1D4ED8"), Color("#93C5FD"), 68, 36)
	mv_btn.pressed.connect(func(): emit_signal("move_pressed"))
	sh.add_child(mv_btn)

	var up_btn: Button = _make_button("Upgrade", Color("#166534"), Color("#86EFAC"), 86, 36)
	up_btn.pressed.connect(func(): emit_signal("upgrade_pressed"))
	sh.add_child(up_btn)

	var rm_btn: Button = _make_button("Remove", Color("#7F1D1D"), Color("#FCA5A5"), 80, 36)
	rm_btn.pressed.connect(func(): emit_signal("remove_pressed"))
	sh.add_child(rm_btn)

	# Bottom Build Bar
	var bot_bar: PanelContainer = PanelContainer.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.offset_top = -76
	bot_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.08, 0.05, 0.92), Color("#D4AF37"), 0, 2))
	_base_root.add_child(bot_bar)

	var bscroll: ScrollContainer = ScrollContainer.new()
	bscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bot_bar.add_child(bscroll)

	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	bscroll.add_child(bh)

	for bdef in GameData.buildings:
		var bid: String = str(bdef["id"])
		if bid == "keep":
			continue
		var label_txt: String = "%s\n(%dW %dS %dG)" % [
			str(bdef["name"]),
			int(bdef.get("cost_wood", 0)),
			int(bdef.get("cost_stone", 0)),
			int(bdef.get("cost_gold", 0))
		]
		var bb: Button = _make_button(label_txt, Color("#2F2217"), Color("#B8860B"), 126, 52)
		bb.add_theme_font_size_override("font_size", 11)
		bb.pressed.connect(func(): emit_signal("build_item_pressed", bid))
		bh.add_child(bb)


func _build_raid_ui() -> void:
	_raid_root = Control.new()
	_raid_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raid_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raid_root)

	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 56
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.06, 0.05, 0.9), Color("#FACC15"), 0, 2))
	_raid_root.add_child(top_bar)

	var th: HBoxContainer = HBoxContainer.new()
	th.add_theme_constant_override("separation", 14)
	top_bar.add_child(th)

	_raid_top_label = Label.new()
	_raid_top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_raid_top_label.add_theme_font_size_override("font_size", 16)
	_raid_top_label.add_theme_color_override("font_color", Color("#FEF3C7"))
	th.add_child(_raid_top_label)

	_raid_stars_label = Label.new()
	_raid_stars_label.add_theme_font_size_override("font_size", 18)
	_raid_stars_label.add_theme_color_override("font_color", Color("#FACC15"))
	th.add_child(_raid_stars_label)

	var rmute_b: Button = _make_button("SFX", Color("#2F2217"), Color("#D4AF37"), 52, 36)
	rmute_b.pressed.connect(_toggle_mute)
	_mute_btns.append(rmute_b)
	th.add_child(rmute_b)

	var rrot_l: Button = _make_button("⟲", Color("#2F2217"), Color("#D4AF37"), 42, 36)
	rrot_l.pressed.connect(func(): emit_signal("rotate_left_pressed"))
	th.add_child(rrot_l)

	var rrot_r: Button = _make_button("⟳", Color("#2F2217"), Color("#D4AF37"), 42, 36)
	rrot_r.pressed.connect(func(): emit_signal("rotate_right_pressed"))
	th.add_child(rrot_r)

	var ret_btn: Button = _make_button("End Raid", Color("#7F1D1D"), Color("#FCA5A5"), 100, 36)
	ret_btn.pressed.connect(func(): emit_signal("retreat_pressed"))
	th.add_child(ret_btn)

	# Bottom troop deploy bar + Hero Ability button
	var bot_bar: PanelContainer = PanelContainer.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.offset_top = -82
	bot_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.08, 0.05, 0.92), Color("#38BDF8"), 0, 2))
	_raid_root.add_child(bot_bar)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bot_bar.add_child(row)

	var hint: Label = Label.new()
	hint.text = "Tap border\nto deploy.\nDrag troops\nto steer!"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#7DD3FC"))
	row.add_child(hint)

	var dscroll: ScrollContainer = ScrollContainer.new()
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(dscroll)

	_raid_deploy_box = HBoxContainer.new()
	_raid_deploy_box.add_theme_constant_override("separation", 8)
	dscroll.add_child(_raid_deploy_box)

	_hero_btn = _make_button("HERO\nABILITY", Color("#9A3412"), Color("#FACC15"), 134, 58)
	_hero_btn.pressed.connect(func(): emit_signal("hero_ability_pressed"))
	row.add_child(_hero_btn)


func _build_campaign_modal() -> void:
	_campaign_modal = PanelContainer.new()
	_campaign_modal.anchor_left = 0.5
	_campaign_modal.anchor_right = 0.5
	_campaign_modal.anchor_top = 0.5
	_campaign_modal.anchor_bottom = 0.5
	_campaign_modal.offset_left = -310
	_campaign_modal.offset_right = 310
	_campaign_modal.offset_top = -210
	_campaign_modal.offset_bottom = 210
	_campaign_modal.visible = false
	_campaign_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.08, 0.05, 0.97), Color("#FACC15"), 12, 3))
	add_child(_campaign_modal)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_campaign_modal.add_child(vb)

	var t: Label = Label.new()
	t.text = "SELECT CASTLE TO SIEGE"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", Color("#FACC15"))
	vb.add_child(t)

	var cscroll: ScrollContainer = ScrollContainer.new()
	cscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(cscroll)

	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.add_theme_constant_override("separation", 8)
	cscroll.add_child(cvb)

	for c in GameData.campaigns:
		var cid: String = str(c["id"])
		var stars: int = int(GameState.completed_campaigns.get(cid, 0))
		var loot: Dictionary = c.get("loot", {})
		var txt: String = "%s  (%s)  |  Best: %d/3 ★  |  Loot: %dG" % [
			str(c["name"]), str(c["difficulty"]), stars, int(loot.get("gold", 0))
		]
		var cb: Button = _make_button(txt, Color("#2E1F14"), Color("#D4AF37"), 0, 42)
		cb.pressed.connect(func():
			_campaign_modal.visible = false
			emit_signal("start_campaign_pressed", cid)
		)
		cvb.add_child(cb)

	var close_b: Button = _make_button("Close", Color("#4B5563"), Color("#9CA3AF"), 120, 38)
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_b.pressed.connect(func():
		_campaign_modal.visible = false
		if _campaign_from_menu:
			_menu_overlay.visible = true
			_campaign_from_menu = false
	)
	vb.add_child(close_b)


func _build_result_modal() -> void:
	_result_modal = PanelContainer.new()
	_result_modal.anchor_left = 0.5
	_result_modal.anchor_right = 0.5
	_result_modal.anchor_top = 0.5
	_result_modal.anchor_bottom = 0.5
	_result_modal.offset_left = -250
	_result_modal.offset_right = 250
	_result_modal.offset_top = -140
	_result_modal.offset_bottom = 140
	_result_modal.visible = false
	_result_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.08, 0.05, 0.97), Color("#FACC15"), 12, 3))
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

	var ok: Button = _make_button("Return to Castle", Color("#166534"), Color("#FACC15"), 200, 44)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		_result_modal.visible = false
		emit_signal("return_to_base_pressed")
	)
	vb.add_child(ok)


func _build_toast() -> void:
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.offset_left = -280
	_toast_label.offset_right = 280
	_toast_label.offset_top = 66
	_toast_label.offset_bottom = 96
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", Color("#FEF08A"))
	_toast_label.visible = false
	add_child(_toast_label)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			_toast_label.visible = false


func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.visible = true
	_toast_timer = 2.8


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
	_raid_root.visible = false
	_campaign_modal.visible = false
	_result_modal.visible = false
	refresh_base_resources()


func show_raid() -> void:
	_campaign_from_menu = false
	_menu_overlay.visible = false
	_base_root.visible = false
	_raid_root.visible = true
	_campaign_modal.visible = false
	_result_modal.visible = false


func show_campaign_modal() -> void:
	_campaign_from_menu = _menu_overlay.visible
	if _campaign_from_menu:
		_menu_overlay.visible = false
	_campaign_modal.visible = true


func _toggle_mute() -> void:
	_muted = not _muted
	for mb in _mute_btns:
		if is_instance_valid(mb):
			(mb as Button).text = "MUTE" if _muted else "SFX"
	emit_signal("mute_toggled", _muted)


func update_build_mode_bar(active: bool, label_text: String) -> void:
	if is_instance_valid(_build_mode_panel):
		_build_mode_panel.visible = active
	if is_instance_valid(_build_mode_label):
		_build_mode_label.text = label_text


func show_raid_result(res: Dictionary) -> void:
	var stars: int = int(res.get("stars", 0))
	_result_title.text = "VICTORY!  " + "★".repeat(stars) + "☆".repeat(3 - stars) if stars > 0 else "DEFEAT"
	_result_body.text = "%s\nDestruction: %d%%\nLoot: +%d Food  +%d Wood  +%d Stone  +%d Gold" % [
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
	_empire_label.text = "%s  (%s)" % [str(emp.get("name", "Empire")), str(emp.get("keep_name", "Keep"))]
	_res_label.text = "Food: %d   |   Wood: %d   |   Stone: %d   |   Gold: %d" % [
		int(GameState.resources["food"]),
		int(GameState.resources["wood"]),
		int(GameState.resources["stone"]),
		int(GameState.resources["gold"])
	]


func update_selected_building(b: Node) -> void:
	if not is_instance_valid(b):
		_selected_panel.visible = false
		return
	_selected_panel.visible = true
	_selected_label.text = "%s (Lv %d)\nHP: %d" % [str(b.def.get("name", "Building")), int(b.level), int(b.max_hp)]


var _last_deploy_sig: String = ""


func update_raid_hud(info: Dictionary) -> void:
	var secs: int = maxi(0, int(ceilf(float(info.get("time_left", 0.0)))))
	var mm: int = secs / 60
	var ss: int = secs % 60
	_raid_top_label.text = "%s   |   %d:%02d   |   %d%% Destroyed" % [
		str(info.get("campaign_name", "Raid")), mm, ss, int(info.get("destruction_pct", 0))
	]
	var stars: int = int(info.get("stars", 0))
	_raid_stars_label.text = "★".repeat(stars) + "☆".repeat(3 - stars)

	# Only rebuild troop deploy buttons when counts or selection change (preserves responsive taps!)
	var deploys: Dictionary = info.get("remaining_deploys", {})
	var sel: String = str(info.get("selected_deploy_id", ""))
	var sig: String = sel + "|"
	for uid in deploys.keys():
		sig += "%s:%d," % [str(uid), int(deploys[uid])]
	if sig != _last_deploy_sig:
		_last_deploy_sig = sig
		for c in _raid_deploy_box.get_children():
			c.queue_free()
		for uid in deploys.keys():
			var count: int = int(deploys[uid])
			var udef: Dictionary = GameData.get_unit(str(uid))
			var is_sel: bool = (str(uid) == sel)
			var bg: Color = Color("#1D4ED8") if is_sel else Color("#2F2217")
			var border: Color = Color("#7DD3FC") if is_sel else Color("#B8860B")
			var bt: Button = _make_button("%s\nx%d" % [str(udef.get("name", uid)), count], bg, border, 118, 56)
			bt.disabled = count <= 0
			bt.add_theme_font_size_override("font_size", 11)
			var captured_id: String = str(uid)
			bt.pressed.connect(func(): emit_signal("deploy_unit_pressed", captured_id))
			_raid_deploy_box.add_child(bt)

	var hero_alive: bool = bool(info.get("hero_alive", false))
	var hero_cd: float = float(info.get("hero_cd", -1.0))
	var hero_ab: String = str(info.get("hero_ability_name", "Hero Ability"))
	if not hero_alive:
		_hero_btn.text = "Deploy\nHero"
		_hero_btn.disabled = true
	elif hero_cd > 0.0:
		_hero_btn.text = "%s\n(%.0fs)" % [hero_ab, ceilf(hero_cd)]
		_hero_btn.disabled = true
	else:
		_hero_btn.text = "READY:\n%s" % hero_ab
		_hero_btn.disabled = false
