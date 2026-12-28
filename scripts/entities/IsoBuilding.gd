class_name IsoBuilding
extends Node2D

## Procedural 2.5D isometric building with empire-specific architecture, defense tower AI,
## HP bar, hit-flash, and selection range ring. Can later be swapped with PNG sprites!

signal destroyed(building: IsoBuilding)

var building_id: String = "wall"
var empire_id: String = "gupta"
var def: Dictionary = {}
var gx: int = 0
var gy: int = 0
var size: int = 1
var level: int = 1
var max_hp: float = 400.0
var hp: float = 400.0
var is_raid_target: bool = false
var is_selected: bool = false

var _attack_timer: float = 0.0
var _flash_timer: float = 0.0
var _anim_time: float = 0.0
var _alive: bool = true
var _turret_angle: float = 0.0

var unit_provider: Callable
var projectile_spawner: Callable


func setup(p_id: String, p_gx: int, p_gy: int, p_empire_id: String, p_level: int = 1, p_raid_target: bool = false) -> void:
	building_id = p_id
	empire_id = p_empire_id
	gx = p_gx
	gy = p_gy
	level = p_level
	is_raid_target = p_raid_target
	def = GameData.get_building(p_id)
	size = int(def.get("size", 1))
	max_hp = float(def.get("hp", 400.0)) * (1.0 + 0.25 * float(level - 1))
	if empire_id == "maurya" and (building_id == "wall" or building_id == "keep"):
		max_hp *= 1.15
	hp = max_hp
	position = IsoMath.footprint_center_world(gx, gy, size)
	queue_redraw()


func get_grid_center() -> Vector2:
	return Vector2(float(gx) + float(size) * 0.5, float(gy) + float(size) * 0.5)


func is_alive() -> bool:
	return _alive and hp > 0.0


func take_damage(amount: float) -> void:
	if not _alive:
		return
	hp = maxf(0.0, hp - amount)
	_flash_timer = 0.12
	queue_redraw()
	if hp <= 0.0:
		_alive = false
		emit_signal("destroyed", self)
		queue_free()


func _process(delta: float) -> void:
	_anim_time += delta
	var needs_redraw: bool = false

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		needs_redraw = true

	if building_id == "fire_tower" or building_id == "keep":
		needs_redraw = true

	if is_raid_target and bool(def.get("can_attack", false)) and unit_provider.is_valid():
		_attack_timer = maxf(0.0, _attack_timer - delta)
		var target: Node2D = _find_nearest_unit()
		if is_instance_valid(target):
			_turret_angle = (target.global_position - global_position).angle()
			if _attack_timer <= 0.0:
				var cd: float = float(def.get("attack_cooldown", 1.1))
				_attack_timer = cd
				var dmg: float = float(def.get("attack_damage", 25.0)) * (1.0 + 0.2 * float(level - 1))
				if empire_id == "byzantine":
					dmg *= 1.15
				var kind: String = str(def.get("projectile", "arrow"))
				var splash: float = float(def.get("splash_radius", 0.0))
				var origin: Vector2 = global_position + Vector2(0, -float(def.get("height", 40)) * 0.85)
				if projectile_spawner.is_valid():
					projectile_spawner.call(origin, target, dmg, kind, false, splash, 1.0, unit_provider)
				needs_redraw = true

	if needs_redraw:
		queue_redraw()


func _find_nearest_unit() -> Node2D:
	var units: Array = unit_provider.call()
	var rng: float = float(def.get("attack_range", 4.5))
	var my_g: Vector2 = get_grid_center()
	var best: Node2D = null
	var best_d: float = rng
	for u in units:
		if not is_instance_valid(u):
			continue
		if u.has_method("is_alive") and not u.is_alive():
			continue
		var ug: Vector2 = u.get_grid_center()
		var d: float = my_g.distance_to(ug)
		if d <= best_d:
			best_d = d
			best = u
	return best


func _local_diamond(s: float, y_offset: float = 0.0) -> PackedVector2Array:
	var hw: float = IsoMath.TILE_W * 0.5 * s
	var hh: float = IsoMath.TILE_H * 0.5 * s
	return PackedVector2Array([
		Vector2(0, -hh + y_offset),
		Vector2(hw, y_offset),
		Vector2(0, hh + y_offset),
		Vector2(-hw, y_offset)
	])


func _draw_iso_box(s: float, height: float, top_col: Color, left_col: Color, right_col: Color, base_y: float = 0.0) -> void:
	var hw: float = IsoMath.TILE_W * 0.5 * s
	var hh: float = IsoMath.TILE_H * 0.5 * s
	var b_top: Vector2 = Vector2(0, -hh + base_y)
	var b_right: Vector2 = Vector2(hw, base_y)
	var b_bottom: Vector2 = Vector2(0, hh + base_y)
	var b_left: Vector2 = Vector2(-hw, base_y)

	var t_top: Vector2 = b_top + Vector2(0, -height)
	var t_right: Vector2 = b_right + Vector2(0, -height)
	var t_bottom: Vector2 = b_bottom + Vector2(0, -height)
	var t_left: Vector2 = b_left + Vector2(0, -height)

	# Left face
	draw_colored_polygon(PackedVector2Array([t_left, t_bottom, b_bottom, b_left]), left_col)
	# Right face (slightly darker for 2.5D sun from upper-left)
	draw_colored_polygon(PackedVector2Array([t_bottom, t_right, b_right, b_bottom]), right_col)
	# Top face
	draw_colored_polygon(PackedVector2Array([t_top, t_right, t_bottom, t_left]), top_col)

	# Subtle crisp edge outline
	var outline: Color = Color(0.08, 0.06, 0.04, 0.35)
	draw_polyline(PackedVector2Array([t_top, t_right, b_right, b_bottom, b_left, t_left, t_top]), outline, 1.3)
	draw_line(t_left, t_bottom, outline, 1.1)
	draw_line(t_bottom, t_right, outline, 1.1)
	draw_line(t_bottom, b_bottom, outline, 1.1)


func _draw() -> void:
	var wall_col: Color = GameData.get_empire_color(empire_id, "wall", Color("#C9B28B"))
	var shade_col: Color = GameData.get_empire_color(empire_id, "wall_shade", Color("#8D7652"))
	var roof_col: Color = GameData.get_empire_color(empire_id, "roof", Color("#D99B26"))
	var accent_col: Color = GameData.get_empire_color(empire_id, "accent", Color("#8C1D18"))
	var banner_col: Color = GameData.get_empire_color(empire_id, "banner", Color("#F59E0B"))

	if _flash_timer > 0.0:
		wall_col = wall_col.lerp(Color.WHITE, 0.65)
		shade_col = shade_col.lerp(Color.WHITE, 0.65)
		roof_col = roof_col.lerp(Color.WHITE, 0.65)

	var s: float = float(size)
	# Draw isometric attack range ring if selected
	if is_selected and bool(def.get("can_attack", false)):
		var r_tiles: float = float(def.get("attack_range", 4.5))
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(41):
			var a: float = float(i) * TAU / 40.0
			pts.append(Vector2(cos(a) * r_tiles * IsoMath.TILE_W * 0.72, sin(a) * r_tiles * IsoMath.TILE_H * 0.72))
		draw_polyline(pts, Color(0.35, 0.78, 1.0, 0.85), 2.2)

	# Ground footprint highlight when selected
	if is_selected:
		draw_colored_polygon(_local_diamond(s * 1.02, 1.0), Color(1.0, 0.9, 0.3, 0.35))

	# Drop shadow shifted down-right
	var shadow_poly: PackedVector2Array = _local_diamond(s * 0.96, 6.0)
	for i in range(shadow_poly.size()):
		shadow_poly[i] += Vector2(8.0, 4.0)
	draw_colored_polygon(shadow_poly, Color(0, 0, 0, 0.24))

	var sprite_key: String = ""
	var draw_w: float = IsoMath.TILE_W * s * 1.15
	var y_anchor: float = IsoMath.TILE_H * 0.45 * s
	var tint: Color = Color.WHITE
	match building_id:
		"keep":
			if empire_id == "maratha" or empire_id == "ahom" or empire_id == "mysore":
				sprite_key = "keep_maratha"
			else:
				sprite_key = "keep_gupta"
			draw_w = IsoMath.TILE_W * s * 1.24
			y_anchor = IsoMath.TILE_H * 0.52 * s
			if empire_id == "rajput":
				tint = Color(1.0, 0.84, 0.74)
			elif empire_id == "byzantine":
				tint = Color(0.95, 0.88, 1.0)
			elif empire_id == "chola" or empire_id == "vijayanagara":
				tint = Color(0.93, 0.92, 0.88)
			elif empire_id == "japanese":
				tint = Color(0.88, 0.93, 1.0)
			elif empire_id == "persian":
				tint = Color(0.86, 0.98, 1.0)
		"wall":
			sprite_key = "wall_fort"
			draw_w = IsoMath.TILE_W * 1.18
			y_anchor = IsoMath.TILE_H * 0.55
			if empire_id == "maratha":
				tint = Color(0.76, 0.74, 0.72)
			elif empire_id == "rajput":
				tint = Color(1.0, 0.82, 0.7)
		"archer_tower":
			sprite_key = "tower_archer"
			draw_w = IsoMath.TILE_W * 1.04
			y_anchor = IsoMath.TILE_H * 0.55
		"cannon_tower":
			sprite_key = "tower_cannon"
			draw_w = IsoMath.TILE_W * s * 1.02
			y_anchor = IsoMath.TILE_H * 0.48 * s
		"fire_tower":
			sprite_key = "tower_fire"
			draw_w = IsoMath.TILE_W * 1.08
			y_anchor = IsoMath.TILE_H * 0.55
		"gold_mint":
			sprite_key = "gold_mint"
			draw_w = IsoMath.TILE_W * s * 1.08
			y_anchor = IsoMath.TILE_H * 0.48 * s

	var tex: Texture2D = GameData.get_sprite(sprite_key) if sprite_key != "" else null
	if tex != null:
		if _flash_timer > 0.0:
			tint = tint.lerp(Color(1.4, 1.4, 1.4, 1.0), 0.75)
		var aspect: float = float(tex.get_height()) / maxf(1.0, float(tex.get_width()))
		var draw_h: float = draw_w * aspect
		draw_texture_rect(tex, Rect2(-draw_w * 0.5, y_anchor - draw_h, draw_w, draw_h), false, tint)
	else:
		match building_id:
			"keep":
				_draw_keep(wall_col, shade_col, roof_col, accent_col, banner_col)
			"wall":
				_draw_wall(wall_col, shade_col)
			"archer_tower":
				_draw_archer_tower(wall_col, shade_col, roof_col, banner_col)
			"cannon_tower":
				_draw_cannon_tower(wall_col, shade_col, accent_col)
			"fire_tower":
				_draw_fire_tower(wall_col, shade_col, accent_col)
			"farm":
				_draw_farm(wall_col, shade_col)
			"lumber_mill":
				_draw_lumber_mill(wall_col, shade_col, roof_col)
			"quarry":
				_draw_quarry(wall_col, shade_col)
			"gold_mint":
				_draw_gold_mint(wall_col, shade_col, roof_col)
			_:
				_draw_iso_box(s * 0.88, float(def.get("height", 30.0)), wall_col.lightened(0.15), wall_col, shade_col)

	# Level pips for upgraded Base buildings
	if level > 1:
		for i in range(mini(level, 5)):
			var px: float = -float(mini(level, 5) - 1) * 4.5 + float(i) * 9.0
			draw_circle(Vector2(px, IsoMath.TILE_H * 0.42 * s), 3.0, Color("#FACC15"))

	# Floating HP bar when damaged
	if hp < max_hp and is_alive():
		var bar_w: float = 42.0 * minf(s, 1.8)
		var bar_y: float = -float(def.get("height", 34.0)) - (56.0 if building_id == "keep" else 34.0)
		var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 6.0), Color(0, 0, 0, 0.72), true)
		var hp_col: Color = Color("#22C55E") if ratio > 0.5 else (Color("#F59E0B") if ratio > 0.25 else Color("#EF4444"))
		draw_rect(Rect2(-bar_w * 0.5 + 1.0, bar_y + 1.0, (bar_w - 2.0) * ratio, 4.0), hp_col, true)


func _draw_wall(wall_col: Color, shade_col: Color) -> void:
	_draw_iso_box(0.92, 26.0, wall_col.lightened(0.18), wall_col, shade_col)
	# Crenellations on top
	_draw_iso_box(0.32, 6.0, wall_col.lightened(0.25), wall_col.lightened(0.05), shade_col, -26.0)
	var m_pos: Array = [Vector2(-16, -6), Vector2(16, -6), Vector2(0, 8)]
	for p in m_pos:
		draw_rect(Rect2(p.x - 3.5, p.y - 31.0, 7.0, 6.0), wall_col.lightened(0.2), true)


func _draw_keep(wall_col: Color, shade_col: Color, roof_col: Color, accent_col: Color, banner_col: Color) -> void:
	# Base stone plinth
	_draw_iso_box(1.88, 16.0, wall_col.lightened(0.1), wall_col.darkened(0.05), shade_col.darkened(0.1))
	# Main citadel body
	_draw_iso_box(1.48, 38.0, wall_col.lightened(0.22), wall_col, shade_col, -16.0)
	# Royal palace inner tier
	_draw_iso_box(0.95, 24.0, roof_col.lightened(0.1), wall_col.lightened(0.08), shade_col, -52.0)
	# Gate arch on right face
	draw_colored_polygon(PackedVector2Array([Vector2(14, -4), Vector2(28, -11), Vector2(28, -28), Vector2(14, -21)]), Color(0.18, 0.12, 0.08))
	# 4 corner mini turrets
	var offsets: Array = [Vector2(-52, 0), Vector2(52, 0), Vector2(0, -24), Vector2(0, 26)]
	for o in offsets:
		draw_rect(Rect2(o.x - 6, o.y - 46, 12, 24), shade_col if o.x > 0 else wall_col, true)
		draw_colored_polygon(PackedVector2Array([Vector2(o.x - 8, o.y - 46), Vector2(o.x, o.y - 59), Vector2(o.x + 8, o.y - 46)]), roof_col)
	# Golden dome / shikhara spire / pagoda roof
	if empire_id == "chola" or empire_id == "maurya" or empire_id == "vijayanagara":
		# Stepped Dravidian / imperial gopuram tower
		draw_colored_polygon(PackedVector2Array([Vector2(-22, -72), Vector2(0, -110), Vector2(22, -72)]), roof_col)
		draw_colored_polygon(PackedVector2Array([Vector2(-14, -88), Vector2(0, -110), Vector2(14, -88)]), roof_col.lightened(0.2))
	elif empire_id == "japanese":
		# Tiered Himeji pagoda eaves
		draw_colored_polygon(PackedVector2Array([Vector2(-32, -64), Vector2(0, -80), Vector2(32, -64)]), roof_col)
		draw_colored_polygon(PackedVector2Array([Vector2(-22, -80), Vector2(0, -96), Vector2(22, -80)]), roof_col.lightened(0.08))
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -96), Vector2(0, -114), Vector2(12, -96)]), roof_col.lightened(0.15))
	else:
		draw_circle(Vector2(0, -80), 19.0, roof_col)
		draw_circle(Vector2(-5, -85), 8.0, roof_col.lightened(0.32))
		draw_line(Vector2(0, -98), Vector2(0, -116), accent_col, 2.5)
	# Waving empire flag
	var wave: float = sin(_anim_time * 4.2) * 3.0
	draw_line(Vector2(0, -96), Vector2(0, -120), Color("#4A3520"), 2.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -120),
		Vector2(20, -115 + wave),
		Vector2(16, -108 + wave * 0.6),
		Vector2(0, -106)
	]), banner_col)


func _draw_archer_tower(wall_col: Color, shade_col: Color, roof_col: Color, banner_col: Color) -> void:
	_draw_iso_box(0.84, 48.0, wall_col.lightened(0.18), wall_col, shade_col)
	# Timber parapet top
	_draw_iso_box(0.96, 10.0, Color("#A47148"), Color("#8B5E34"), Color("#6F4518"), -46.0)
	# Roof cap
	draw_colored_polygon(PackedVector2Array([Vector2(-20, -56), Vector2(0, -74), Vector2(20, -56)]), roof_col)
	# Arrow slits
	draw_rect(Rect2(-14, -34, 3, 11), Color(0.1, 0.08, 0.06), true)
	draw_rect(Rect2(11, -34, 3, 11), Color(0.1, 0.08, 0.06), true)
	# Pennant
	draw_line(Vector2(0, -74), Vector2(0, -86), Color("#3E2723"), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -86), Vector2(12, -82), Vector2(0, -78)]), banner_col)


func _draw_cannon_tower(wall_col: Color, shade_col: Color, accent_col: Color) -> void:
	_draw_iso_box(1.75, 22.0, wall_col.lightened(0.1), wall_col, shade_col)
	_draw_iso_box(1.25, 16.0, Color("#4A4E54"), Color("#373B40"), Color("#272A2E"), -22.0)
	# Rotating bronze cannon barrel
	var dir: Vector2 = Vector2.from_angle(_turret_angle)
	var center: Vector2 = Vector2(0, -40)
	draw_circle(center, 11.0, accent_col)
	draw_line(center, center + dir * 24.0, Color("#1F2937"), 8.0)
	draw_line(center, center + dir * 22.0, Color("#6B7280"), 4.0)


func _draw_fire_tower(wall_col: Color, shade_col: Color, accent_col: Color) -> void:
	_draw_iso_box(0.84, 50.0, shade_col.lightened(0.1), wall_col.darkened(0.08), shade_col)
	draw_circle(Vector2(0, -54), 12.0, Color("#3B2820"))
	var flick: float = sin(_anim_time * 12.0) * 3.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(-10, -54), Vector2(-3, -72 - flick), Vector2(2, -64),
		Vector2(6, -76 + flick), Vector2(10, -54)
	]), Color("#F97316"))
	draw_circle(Vector2(0, -60), 6.0, Color("#FEF08A"))
	draw_arc(Vector2(0, -54), 13.0, 0.0, TAU, 16, accent_col, 2.0)


func _draw_farm(wall_col: Color, shade_col: Color) -> void:
	_draw_iso_box(1.85, 6.0, Color("#A16207"), Color("#78350F"), Color("#572408"))
	# Golden wheat furrows
	for i in range(-2, 3):
		var y_off: float = float(i) * 9.0
		draw_line(Vector2(-32 + absf(i) * 5.0, y_off - 6), Vector2(32 - absf(i) * 5.0, y_off - 6), Color("#EAB308"), 4.0)
	# Small granary hut
	_draw_iso_box(0.55, 16.0, Color("#C2410C"), wall_col, shade_col, -8.0)


func _draw_lumber_mill(wall_col: Color, shade_col: Color, roof_col: Color) -> void:
	_draw_iso_box(1.75, 8.0, Color("#8D6E63"), Color("#6D4C41"), Color("#4E342E"))
	_draw_iso_box(0.95, 22.0, roof_col.darkened(0.1), wall_col, shade_col, -8.0)
	# Stacked logs
	for i in range(3):
		draw_circle(Vector2(24, -6 - i * 6), 5.0, Color("#78350F"))
		draw_circle(Vector2(24, -6 - i * 6), 3.0, Color("#D6A77A"))


func _draw_quarry(wall_col: Color, shade_col: Color) -> void:
	_draw_iso_box(1.78, 10.0, Color("#9CA3AF"), Color("#6B7280"), Color("#4B5563"))
	# Cut marble stone blocks
	_draw_iso_box(0.65, 14.0, Color("#E5E7EB"), wall_col.lightened(0.1), shade_col, -10.0)
	# Crane arm
	draw_line(Vector2(-18, -10), Vector2(-18, -42), Color("#78350F"), 4.0)
	draw_line(Vector2(-18, -42), Vector2(12, -32), Color("#92400E"), 3.0)


func _draw_gold_mint(wall_col: Color, shade_col: Color, roof_col: Color) -> void:
	# Swarna Mint (celebrating Gupta's Golden Bird economy!)
	_draw_iso_box(1.78, 18.0, wall_col.lightened(0.2), wall_col, shade_col)
	_draw_iso_box(1.1, 16.0, roof_col, wall_col.lightened(0.1), shade_col, -18.0)
	draw_circle(Vector2(0, -40), 14.0, Color("#FACC15"))
	draw_circle(Vector2(-4, -44), 6.0, Color("#FEF9C3"))
