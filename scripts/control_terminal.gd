class_name ControlTerminal
extends Node3D

const COL_BG: Color = Color("#121312")
const COL_PANEL: Color = Color("#111722")
const COL_STEEL: Color = Color("#262624")
const COL_WALL: Color = Color("#5A6C82")
const COL_CYAN: Color = Color("#4FA494")
const COL_ORANGE: Color = Color("#C83214")
const COL_RED: Color = Color("#B81D24")
const COL_LIGHT: Color = Color("#EBE6DF")
const COL_MUTED: Color = Color("#8F8B84")

@onready var viewport: SubViewport = $SubViewport
@onready var screen_mesh: MeshInstance3D = $ScreenMesh
@onready var screen_light: OmniLight3D = $ScreenLight

var _status_badge: Label = null
var _timer_value: Label = null
var _stability_value: Label = null
var _stability_bar: ProgressBar = null
var _stability_fill: StyleBoxFlat = null
var _row_status_labels: Dictionary = {}
var _row_styles: Dictionary = {}
var _directive_label: Label = null
var _directive_style: StyleBoxFlat = null
var _floor_plan: TacticalFloorPlan = null

var _alarm_active: bool = false
var _pulse_time: float = 0.0


class TacticalFloorPlan extends Control:
	const WORLD_MIN_X: float = -16.0
	const WORLD_MAX_X: float = 16.0
	const WORLD_MIN_Z: float = -23.0
	const WORLD_MAX_Z: float = 6.0

	var active_states: Dictionary = {}
	var pulse_time: float = 0.0

	func set_state(states: Dictionary) -> void:
		active_states = states.duplicate(true)
		queue_redraw()

	func set_pulse(t: float) -> void:
		pulse_time = t
		queue_redraw()

	func _world_to_map(wx: float, wz: float, origin: Vector2, scale_px: float) -> Vector2:
		return Vector2(
			origin.x + (wx - WORLD_MIN_X) * scale_px,
			origin.y + (wz - WORLD_MIN_Z) * scale_px
		)

	func _world_rect(x0: float, z0: float, x1: float, z1: float, origin: Vector2, scale_px: float) -> Rect2:
		var p0: Vector2 = _world_to_map(x0, z0, origin, scale_px)
		var p1: Vector2 = _world_to_map(x1, z1, origin, scale_px)
		return Rect2(p0, p1 - p0)

	func _draw_dashed_polyline(points: PackedVector2Array, color: Color, width: float, dash_len: float, gap_len: float, phase: float) -> void:
		if points.size() < 2:
			return
		var cycle: float = dash_len + gap_len
		var offset: float = fposmod(phase, cycle)
		for i: int in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var seg_vec: Vector2 = b - a
			var seg_len: float = seg_vec.length()
			if seg_len < 0.01:
				continue
			var dir: Vector2 = seg_vec / seg_len
			var dist: float = -offset
			while dist < seg_len:
				var s0: float = maxf(0.0, dist)
				var s1: float = minf(seg_len, dist + dash_len)
				if s1 > s0:
					draw_line(a + dir * s0, a + dir * s1, color, width, false)
				dist += cycle
			offset = fposmod(offset + seg_len, cycle)

	func _draw() -> void:
		var rect_size: Vector2 = size
		if rect_size.x < 10.0 or rect_size.y < 10.0:
			return

		var font: Font = ThemeDB.fallback_font
		var pad: float = 20.0
		var avail_w: float = maxf(10.0, rect_size.x - pad * 2.0)
		var avail_h: float = maxf(10.0, rect_size.y - pad * 2.0)
		var world_w: float = WORLD_MAX_X - WORLD_MIN_X
		var world_h: float = WORLD_MAX_Z - WORLD_MIN_Z
		var scale_px: float = minf(avail_w / world_w, avail_h / world_h)
		var map_w: float = world_w * scale_px
		var map_h: float = world_h * scale_px
		var origin: Vector2 = Vector2(
			(rect_size.x - map_w) * 0.5,
			(rect_size.y - map_h) * 0.5
		)

		# Subtle technical background grid
		var grid_col: Color = Color(0.106, 0.137, 0.188, 0.45)
		var gx: float = WORLD_MIN_X
		while gx <= WORLD_MAX_X + 0.01:
			var p_top: Vector2 = _world_to_map(gx, WORLD_MIN_Z, origin, scale_px)
			var p_bot: Vector2 = _world_to_map(gx, WORLD_MAX_Z, origin, scale_px)
			draw_line(p_top, p_bot, grid_col, 1.0)
			gx += 2.0
		var gz: float = WORLD_MIN_Z
		while gz <= WORLD_MAX_Z + 0.01:
			var p_left: Vector2 = _world_to_map(WORLD_MIN_X, gz, origin, scale_px)
			var p_right: Vector2 = _world_to_map(WORLD_MAX_X, gz, origin, scale_px)
			draw_line(p_left, p_right, grid_col, 1.0)
			gz += 2.0

		var pulse: float = 0.5 + 0.5 * sin(pulse_time)
		var room_fill: Color = Color("#121923")

		# Room rects
		var r_ctrl: Rect2 = _world_rect(-5.0, -4.0, 5.0, 5.0, origin, scale_px)
		var r_srv: Rect2 = _world_rect(-9.0, -22.0, 9.0, -4.0, origin, scale_px)
		var r_west: Rect2 = _world_rect(-15.0, -3.0, -5.0, 3.0, origin, scale_px)
		var r_east: Rect2 = _world_rect(5.0, -3.0, 15.0, 3.0, origin, scale_px)

		draw_rect(r_ctrl, room_fill, true)
		draw_rect(r_srv, room_fill, true)
		draw_rect(r_west, room_fill, true)
		draw_rect(r_east, room_fill, true)

		# Highlight affected rooms
		var door_type: int = int(GameState.SabotageType.DOOR)
		var power_type: int = int(GameState.SabotageType.POWER)
		var cool_type: int = int(GameState.SabotageType.COOLING)

		if active_states.has(door_type):
			var c_door: Color = COL_RED
			draw_rect(r_west, Color(c_door.r, c_door.g, c_door.b, 0.10 + 0.12 * pulse), true)
		if active_states.has(power_type):
			var st_p: Dictionary = active_states[power_type] as Dictionary
			var c_pow: Color = COL_RED if float(st_p.get("time_left", 0.0)) <= 0.0 else COL_ORANGE
			draw_rect(r_east, Color(c_pow.r, c_pow.g, c_pow.b, 0.10 + 0.12 * pulse), true)
		if active_states.has(cool_type):
			var st_c: Dictionary = active_states[cool_type] as Dictionary
			var c_cool: Color = COL_RED if float(st_c.get("time_left", 0.0)) <= 0.0 else COL_ORANGE
			draw_rect(r_srv, Color(c_cool.r, c_cool.g, c_cool.b, 0.08 + 0.10 * pulse), true)

		# 4 rows of server racks at x = -6.5, -2.5, +2.5, +6.5, z = -7..-17
		var rack_xs: Array[float] = [-6.5, -2.5, 2.5, 6.5]
		var rack_fill: Color = Color("#262624")
		var rack_edge: Color = Color("#2F3E52")
		for rx: float in rack_xs:
			var r_rack: Rect2 = _world_rect(rx - 0.65, -17.0, rx + 0.65, -7.0, origin, scale_px)
			draw_rect(r_rack, rack_fill, true)
			draw_rect(r_rack, rack_edge, false, 1.0)
			# Segmented rack units
			var rz: float = -15.0
			while rz <= -8.9:
				var p_a: Vector2 = _world_to_map(rx - 0.65, rz, origin, scale_px)
				var p_b: Vector2 = _world_to_map(rx + 0.65, rz, origin, scale_px)
				draw_line(p_a, p_b, Color("#121312"), 1.0)
				rz += 2.0

		# Control room desk at (0, -0.8)
		var desk_rect: Rect2 = _world_rect(-2.2, -1.5, 2.2, -0.1, origin, scale_px)
		draw_rect(desk_rect, Color("#262624"), true)
		draw_rect(desk_rect, COL_CYAN * Color(1.0, 1.0, 1.0, 0.55), false, 1.0)

		# Architectural walls with doorway openings
		var wall_col: Color = COL_WALL
		var wall_w: float = 2.0

		# Server Hall outer walls
		draw_line(_world_to_map(-9.0, -22.0, origin, scale_px), _world_to_map(9.0, -22.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(-9.0, -22.0, origin, scale_px), _world_to_map(-9.0, -4.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(9.0, -22.0, origin, scale_px), _world_to_map(9.0, -4.0, origin, scale_px), wall_col, wall_w)
		# Server Hall south wall with doorway into Control Room (x in [-2.0, 2.0] open)
		draw_line(_world_to_map(-9.0, -4.0, origin, scale_px), _world_to_map(-2.0, -4.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(2.0, -4.0, origin, scale_px), _world_to_map(9.0, -4.0, origin, scale_px), wall_col, wall_w)

		# Control Room south wall
		draw_line(_world_to_map(-5.0, 5.0, origin, scale_px), _world_to_map(5.0, 5.0, origin, scale_px), wall_col, wall_w)
		# Control Room west wall with doorway into West Corridor (z in [-1.8, 1.8] open)
		draw_line(_world_to_map(-5.0, -4.0, origin, scale_px), _world_to_map(-5.0, -1.8, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(-5.0, 1.8, origin, scale_px), _world_to_map(-5.0, 5.0, origin, scale_px), wall_col, wall_w)
		# Control Room east wall with doorway into East Corridor (z in [-1.8, 1.8] open)
		draw_line(_world_to_map(5.0, -4.0, origin, scale_px), _world_to_map(5.0, -1.8, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(5.0, 1.8, origin, scale_px), _world_to_map(5.0, 5.0, origin, scale_px), wall_col, wall_w)

		# West Corridor walls
		draw_line(_world_to_map(-15.0, -3.0, origin, scale_px), _world_to_map(-5.0, -3.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(-15.0, 3.0, origin, scale_px), _world_to_map(-5.0, 3.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(-15.0, -3.0, origin, scale_px), _world_to_map(-15.0, 3.0, origin, scale_px), wall_col, wall_w)

		# East Corridor walls
		draw_line(_world_to_map(5.0, -3.0, origin, scale_px), _world_to_map(15.0, -3.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(5.0, 3.0, origin, scale_px), _world_to_map(15.0, 3.0, origin, scale_px), wall_col, wall_w)
		draw_line(_world_to_map(15.0, -3.0, origin, scale_px), _world_to_map(15.0, 3.0, origin, scale_px), wall_col, wall_w)

		# Room labels
		draw_string(font, _world_to_map(-2.3, -18.5, origin, scale_px), "СЕРВЕРЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_MUTED)
		draw_string(font, _world_to_map(-1.6, 4.4, origin, scale_px), "ПУЛЬТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_MUTED)
		draw_string(font, _world_to_map(-11.8, -1.6, origin, scale_px), "ВХОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_MUTED)
		draw_string(font, _world_to_map(7.6, -1.6, origin, scale_px), "ЩИТОВАЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_MUTED)

		# Dashed routes for active sabotages (from Control Room center to target node)
		var route_start: Vector2 = _world_to_map(0.0, 2.0, origin, scale_px)
		if active_states.has(door_type):
			var pts_d: PackedVector2Array = PackedVector2Array([
				route_start,
				_world_to_map(0.0, 0.0, origin, scale_px),
				_world_to_map(-14.2, 0.0, origin, scale_px),
			])
			_draw_dashed_polyline(pts_d, COL_RED, 2.5, 8.0, 6.0, -pulse_time * 18.0)

		if active_states.has(power_type):
			var st_p2: Dictionary = active_states[power_type] as Dictionary
			var c_pow2: Color = COL_RED if float(st_p2.get("time_left", 0.0)) <= 0.0 else COL_ORANGE
			var pts_p: PackedVector2Array = PackedVector2Array([
				route_start,
				_world_to_map(0.0, 0.0, origin, scale_px),
				_world_to_map(14.3, 0.0, origin, scale_px),
			])
			_draw_dashed_polyline(pts_p, c_pow2, 2.5, 8.0, 6.0, -pulse_time * 18.0)

		if active_states.has(cool_type):
			var st_c2: Dictionary = active_states[cool_type] as Dictionary
			var c_cool2: Color = COL_RED if float(st_c2.get("time_left", 0.0)) <= 0.0 else COL_ORANGE
			var pts_c: PackedVector2Array = PackedVector2Array([
				route_start,
				_world_to_map(0.0, -20.2, origin, scale_px),
			])
			_draw_dashed_polyline(pts_c, c_cool2, 2.5, 8.0, 6.0, -pulse_time * 18.0)

		# "ВЫ ЗДЕСЬ" marker in Control Room
		var you_pos: Vector2 = _world_to_map(0.0, 2.1, origin, scale_px)
		var tri: PackedVector2Array = PackedVector2Array([
			you_pos + Vector2(0.0, -7.0),
			you_pos + Vector2(6.0, 5.0),
			you_pos + Vector2(-6.0, 5.0),
		])
		draw_colored_polygon(tri, COL_CYAN)
		draw_string(font, you_pos + Vector2(-34.0, 18.0), "ВЫ ЗДЕСЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_CYAN)

		# 3 target equipment nodes
		_draw_equipment_node(
			font,
			_world_to_map(-14.7, 0.0, origin, scale_px),
			"ВХОД",
			door_type,
			Vector2(14.0, 18.0),
			pulse
		)
		_draw_equipment_node(
			font,
			_world_to_map(14.8, 0.0, origin, scale_px),
			"ЩИТОВАЯ",
			power_type,
			Vector2(-72.0, 18.0),
			pulse
		)
		_draw_equipment_node(
			font,
			_world_to_map(0.0, -20.8, origin, scale_px),
			"ОХЛАЖДЕНИЕ",
			cool_type,
			Vector2(16.0, 4.0),
			pulse
		)

	func _draw_equipment_node(font: Font, pos: Vector2, label: String, sab_type: int, tag_offset: Vector2, pulse: float) -> void:
		var is_active: bool = active_states.has(sab_type)
		var node_col: Color = COL_CYAN
		var time_left: float = 0.0

		if is_active:
			var st: Dictionary = active_states[sab_type] as Dictionary
			time_left = float(st.get("time_left", 0.0))
			if sab_type == int(GameState.SabotageType.DOOR) or time_left <= 0.0:
				node_col = COL_RED
			else:
				node_col = COL_ORANGE

			# Pulsing alert rings
			var ring_r: float = 10.0 + pulse * 12.0
			draw_arc(pos, ring_r, 0.0, TAU, 28, Color(node_col.r, node_col.g, node_col.b, 0.9 - pulse * 0.65), 2.0, true)
			draw_arc(pos, 9.0, 0.0, TAU, 24, node_col, 1.5, true)

		# Sharp diamond / square equipment marker
		var sq: Rect2 = Rect2(pos - Vector2(5.0, 5.0), Vector2(10.0, 10.0))
		draw_rect(sq, node_col if is_active else COL_BG, true)
		draw_rect(sq, node_col, false, 2.0)

		if is_active:
			var sec_txt: String = "КРИТ!" if time_left <= 0.0 else ("%dс" % int(ceilf(time_left)))
			var badge_txt: String = "%s %s" % [label, sec_txt]
			var box_pos: Vector2 = pos + tag_offset
			var txt_size: Vector2 = font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			var box_rect: Rect2 = Rect2(box_pos - Vector2(4.0, 13.0), Vector2(txt_size.x + 8.0, 18.0))
			# Keep badge inside control bounds
			box_rect.position.x = clampf(box_rect.position.x, 4.0, maxf(4.0, size.x - box_rect.size.x - 4.0))
			box_rect.position.y = clampf(box_rect.position.y, 4.0, maxf(4.0, size.y - box_rect.size.y - 4.0))
			draw_rect(box_rect, Color(0.047, 0.063, 0.09, 0.95), true)
			draw_rect(box_rect, node_col, false, 1.5)
			draw_string(font, box_rect.position + Vector2(4.0, 13.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, node_col)
		else:
			var lbl_pos: Vector2 = pos + tag_offset
			var lbl_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			lbl_pos.x = clampf(lbl_pos.x, 4.0, maxf(4.0, size.x - lbl_size.x - 4.0))
			lbl_pos.y = clampf(lbl_pos.y, 14.0, maxf(14.0, size.y - 4.0))
			draw_string(font, lbl_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_LIGHT)


func _ready() -> void:
	viewport.size = Vector2i(1024, 540)
	_build_monitor_ui()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.roughness = 0.2
	screen_mesh.material_override = mat


func _process(delta: float) -> void:
	if _alarm_active:
		_pulse_time += delta * 5.0
		var pulse: float = 0.55 + 0.45 * sin(_pulse_time)
		screen_light.light_color = COL_RED
		screen_light.light_energy = 1.2 + pulse * 1.4
		if _floor_plan != null:
			_floor_plan.set_pulse(_pulse_time)
	else:
		screen_light.light_color = COL_CYAN
		screen_light.light_energy = 1.4


func update_display(shift_manager: ShiftManager) -> void:
	if _status_badge == null:
		return

	_alarm_active = shift_manager.has_any_alarm()

	var elapsed_sec: int = clampi(int(floorf(ShiftManager.SHIFT_DURATION - shift_manager.time_remaining)), 0, int(ShiftManager.SHIFT_DURATION))
	var night_hours: int = elapsed_sec / 60
	var night_mins: int = elapsed_sec % 60
	var stab: float = clampf(shift_manager.stability, 0.0, 100.0)

	_timer_value.text = "%02d:%02d" % [night_hours, night_mins]
	_stability_value.text = "%d%%" % int(roundf(stab))
	_stability_bar.value = stab

	var stab_col: Color = COL_CYAN
	if stab < 30.0:
		stab_col = COL_RED
	elif stab <= 60.0:
		stab_col = COL_ORANGE
	_stability_value.add_theme_color_override("font_color", stab_col)
	if _stability_fill != null:
		_stability_fill.bg_color = stab_col

	if _alarm_active:
		_status_badge.text = "ТРЕВОГА: ДИВЕРСИЯ"
		_status_badge.add_theme_color_override("font_color", COL_RED)
	else:
		_status_badge.text = "СИСТЕМЫ: НОРМА"
		_status_badge.add_theme_color_override("font_color", COL_CYAN)

	var types: Array[int] = [
		int(GameState.SabotageType.DOOR),
		int(GameState.SabotageType.POWER),
		int(GameState.SabotageType.COOLING),
	]

	var active_states: Dictionary = {}
	var directives: PackedStringArray = PackedStringArray()
	var worst_color: Color = COL_CYAN

	for t: int in types:
		var status_lbl: Label = _row_status_labels[t] as Label
		var row_style: StyleBoxFlat = _row_styles[t] as StyleBoxFlat

		if shift_manager.is_sabotage_active(t):
			var left: float = shift_manager.get_sabotage_time_left(t)
			active_states[t] = {"time_left": left}
			var alert_col: Color = COL_RED if (t == int(GameState.SabotageType.DOOR) or left <= 0.0) else COL_ORANGE
			if alert_col == COL_RED:
				worst_color = COL_RED
			elif worst_color != COL_RED:
				worst_color = COL_ORANGE

			if left <= 0.0:
				status_lbl.text = "КРИТИЧНО"
			else:
				status_lbl.text = "ТРЕВОГА %dс" % int(ceilf(left))
			status_lbl.add_theme_color_override("font_color", alert_col)
			if row_style != null:
				row_style.border_color = alert_col

			var node_name: String = GameState.get_sabotage_name(t as GameState.SabotageType).to_upper()
			var instr: String = GameState.get_sabotage_instruction(t as GameState.SabotageType)
			directives.append("[%s] %s" % [node_name, instr])
		else:
			status_lbl.text = "НОРМА"
			status_lbl.add_theme_color_override("font_color", COL_CYAN)
			if row_style != null:
				row_style.border_color = COL_STEEL

	if _floor_plan != null:
		_floor_plan.set_state(active_states)

	if directives.is_empty():
		_directive_label.text = "Отклонений нет. Контролируйте схему объекта и показатели смены."
		_directive_label.add_theme_color_override("font_color", COL_MUTED)
		if _directive_style != null:
			_directive_style.border_color = COL_CYAN
	else:
		_directive_label.text = "\n\n".join(directives)
		_directive_label.add_theme_color_override("font_color", COL_LIGHT)
		if _directive_style != null:
			_directive_style.border_color = worst_color


func _make_sharp_box(bg: Color, border_col: Color, left_w: int, other_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.border_width_left = left_w
	sb.border_width_top = other_w
	sb.border_width_right = other_w
	sb.border_width_bottom = other_w
	sb.set_corner_radius_all(0)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _build_monitor_ui() -> void:
	var root: ColorRect = ColorRect.new()
	root.color = COL_BG
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(root)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.add_theme_constant_override("separation", 0)
	root.add_child(main_vbox)

	# Top bar
	var header_panel: PanelContainer = PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _make_sharp_box(COL_PANEL, COL_STEEL, 0, 1, 18, 10))
	main_vbox.add_child(header_panel)

	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_panel.add_child(header_hbox)

	var title: Label = Label.new()
	title.text = "ДАТА-ЦЕНТР // ТАКТИЧЕСКАЯ СХЕМА"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", COL_LIGHT)
	header_hbox.add_child(title)

	_status_badge = Label.new()
	_status_badge.text = "СИСТЕМЫ: НОРМА"
	_status_badge.add_theme_font_size_override("font_size", 18)
	_status_badge.add_theme_color_override("font_color", COL_CYAN)
	header_hbox.add_child(_status_badge)

	# Body split: Left 62% floor plan, Right 38% telemetry
	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 0)
	main_vbox.add_child(body_hbox)

	# Left: Tactical floor plan (62%)
	var map_container: PanelContainer = PanelContainer.new()
	map_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_container.size_flags_stretch_ratio = 0.62
	map_container.add_theme_stylebox_override("panel", _make_sharp_box(COL_BG, COL_STEEL, 0, 1, 4, 4))
	body_hbox.add_child(map_container)

	_floor_plan = TacticalFloorPlan.new()
	_floor_plan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor_plan.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_container.add_child(_floor_plan)

	# Right: Telemetry & directives (38%)
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.38
	right_panel.add_theme_stylebox_override("panel", _make_sharp_box(COL_PANEL, COL_STEEL, 1, 0, 16, 14))
	body_hbox.add_child(right_panel)

	var right_vbox: VBoxContainer = VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 12)
	right_panel.add_child(right_vbox)

	# Shift + Stability telemetry block
	var metrics_hbox: HBoxContainer = HBoxContainer.new()
	metrics_hbox.add_theme_constant_override("separation", 16)
	right_vbox.add_child(metrics_hbox)

	var timer_box: VBoxContainer = VBoxContainer.new()
	timer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_box.add_theme_constant_override("separation", 2)
	metrics_hbox.add_child(timer_box)

	var timer_cap: Label = Label.new()
	timer_cap.text = "ВРЕМЯ"
	timer_cap.add_theme_font_size_override("font_size", 12)
	timer_cap.add_theme_color_override("font_color", COL_MUTED)
	timer_box.add_child(timer_cap)

	_timer_value = Label.new()
	_timer_value.text = "00:00"
	_timer_value.add_theme_font_size_override("font_size", 30)
	_timer_value.add_theme_color_override("font_color", COL_LIGHT)
	timer_box.add_child(_timer_value)

	var stab_box: VBoxContainer = VBoxContainer.new()
	stab_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stab_box.add_theme_constant_override("separation", 2)
	metrics_hbox.add_child(stab_box)

	var stab_cap: Label = Label.new()
	stab_cap.text = "СТАБИЛЬНОСТЬ"
	stab_cap.add_theme_font_size_override("font_size", 12)
	stab_cap.add_theme_color_override("font_color", COL_MUTED)
	stab_box.add_child(stab_cap)

	_stability_value = Label.new()
	_stability_value.text = "100%"
	_stability_value.add_theme_font_size_override("font_size", 30)
	_stability_value.add_theme_color_override("font_color", COL_CYAN)
	stab_box.add_child(_stability_value)

	# Sharp stability bar
	_stability_bar = ProgressBar.new()
	_stability_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_stability_bar.max_value = 100.0
	_stability_bar.value = 100.0
	_stability_bar.show_percentage = false
	var bar_bg: StyleBoxFlat = _make_sharp_box(COL_BG, COL_STEEL, 1, 1, 0, 0)
	_stability_fill = _make_sharp_box(COL_CYAN, COL_CYAN, 0, 0, 0, 0)
	_stability_bar.add_theme_stylebox_override("background", bar_bg)
	_stability_bar.add_theme_stylebox_override("fill", _stability_fill)
	right_vbox.add_child(_stability_bar)

	# Divider
	var div1: ColorRect = ColorRect.new()
	div1.custom_minimum_size = Vector2(0.0, 1.0)
	div1.color = COL_STEEL
	right_vbox.add_child(div1)

	# Nodes section header
	var nodes_hdr: Label = Label.new()
	nodes_hdr.text = "СОСТОЯНИЕ УЗЛОВ"
	nodes_hdr.add_theme_font_size_override("font_size", 12)
	nodes_hdr.add_theme_color_override("font_color", COL_MUTED)
	right_vbox.add_child(nodes_hdr)

	var rows: Array[Array] = [
		[int(GameState.SabotageType.DOOR), "01 ВХОД (ЗАПАД)"],
		[int(GameState.SabotageType.POWER), "02 ЩИТОВАЯ (ВОСТОК)"],
		[int(GameState.SabotageType.COOLING), "03 ОХЛАЖДЕНИЕ (СЕВЕР)"],
	]

	for row_data: Array in rows:
		var t: int = int(row_data[0])
		var row_name: String = str(row_data[1])

		var row_panel: PanelContainer = PanelContainer.new()
		var row_style: StyleBoxFlat = _make_sharp_box(COL_BG, COL_STEEL, 3, 1, 10, 8)
		row_panel.add_theme_stylebox_override("panel", row_style)
		right_vbox.add_child(row_panel)
		_row_styles[t] = row_style

		var row_hbox: HBoxContainer = HBoxContainer.new()
		row_panel.add_child(row_hbox)

		var name_lbl: Label = Label.new()
		name_lbl.text = row_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", COL_LIGHT)
		row_hbox.add_child(name_lbl)

		var status_lbl: Label = Label.new()
		status_lbl.text = "НОРМА"
		status_lbl.add_theme_font_size_override("font_size", 15)
		status_lbl.add_theme_color_override("font_color", COL_CYAN)
		row_hbox.add_child(status_lbl)
		_row_status_labels[t] = status_lbl

	# Divider
	var div2: ColorRect = ColorRect.new()
	div2.custom_minimum_size = Vector2(0.0, 1.0)
	div2.color = COL_STEEL
	right_vbox.add_child(div2)

	# Bottom directive panel
	var dir_hdr: Label = Label.new()
	dir_hdr.text = "ДИРЕКТИВА"
	dir_hdr.add_theme_font_size_override("font_size", 12)
	dir_hdr.add_theme_color_override("font_color", COL_MUTED)
	right_vbox.add_child(dir_hdr)

	var dir_panel: PanelContainer = PanelContainer.new()
	dir_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_directive_style = _make_sharp_box(COL_BG, COL_CYAN, 3, 1, 12, 10)
	dir_panel.add_theme_stylebox_override("panel", _directive_style)
	right_vbox.add_child(dir_panel)

	_directive_label = Label.new()
	_directive_label.text = "Отклонений нет. Контролируйте схему объекта и показатели смены."
	_directive_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_directive_label.add_theme_font_size_override("font_size", 15)
	_directive_label.add_theme_color_override("font_color", COL_MUTED)
	dir_panel.add_child(_directive_label)
