class_name GameHUD
extends CanvasLayer

const DAMAGE_FLASH_TIME := 0.3
const DAMAGE_COLOR := Color("#FF9576")

@onready var stability_label: Label = $Root/TopLeftPanel/VBox/StabilityLabel
@onready var stability_bar: ProgressBar = $Root/TopLeftPanel/VBox/StabilityBar
@onready var alarm_panel: PanelContainer = $Root/AlarmPanel
@onready var alarm_label: Label = $Root/AlarmPanel/AlarmLabel
@onready var attack_panel: PanelContainer = $Root/AttackPanel
@onready var prompt_panel: PanelContainer = $Root/PromptPanel
@onready var prompt_label: Label = $Root/PromptPanel/VBox/PromptLabel
@onready var hold_bar: ProgressBar = $Root/PromptPanel/VBox/HoldBar
@onready var minimap_panel: PanelContainer = $Root/MinimapPanel

var _stability_fill: StyleBoxFlat = null
var _stability_color := Color("#4FA494")
var _pulse_time: float = 0.0
var _damage_flash: float = 0.0
var _minimap: TacticalMinimap = null


class TacticalMinimap extends Control:
	const WORLD_MIN_X: float = -15.5
	const WORLD_MAX_X: float = 15.5
	const WORLD_MIN_Z: float = -22.5
	const WORLD_MAX_Z: float = 5.5

	const COL_ROOM: Color = Color("#131A24")
	const COL_RACK: Color = Color("#262624")
	const COL_WALL: Color = Color("#4B5D73")
	const COL_CYAN: Color = Color("#4FA494")
	const COL_MUTED: Color = Color("#8F8B84")
	const COL_ALARM: Color = Color("#E57772")
	const COL_ATTACK: Color = Color("#FFC066")

	var player_pos: Vector3 = Vector3(0.0, 0.0, 2.5)
	var player_yaw: float = 0.0
	var alarm_points := PackedVector3Array()
	var attack_points := PackedVector3Array()
	var first_bug := Vector3.INF
	var disposal := Vector3.INF

	func set_player_pose(pos: Vector3, yaw: float) -> void:
		player_pos = pos
		player_yaw = yaw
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

	func _draw() -> void:
		var rect_size: Vector2 = size
		if rect_size.x < 10.0 or rect_size.y < 10.0:
			return

		var font: Font = ThemeDB.fallback_font
		var pad: float = 8.0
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

		# 4 rooms fill
		draw_rect(_world_rect(-5.0, -4.0, 5.0, 5.0, origin, scale_px), COL_ROOM, true)
		draw_rect(_world_rect(-9.0, -22.0, 9.0, -4.0, origin, scale_px), COL_ROOM, true)
		draw_rect(_world_rect(-15.0, -3.0, -5.0, 3.0, origin, scale_px), COL_ROOM, true)
		draw_rect(_world_rect(5.0, -3.0, 15.0, 3.0, origin, scale_px), COL_ROOM, true)

		# 4 server rack rows
		var rack_xs: Array[float] = [-6.5, -2.5, 2.5, 6.5]
		for rx: float in rack_xs:
			var r_rack: Rect2 = _world_rect(rx - 0.65, -17.0, rx + 0.65, -7.0, origin, scale_px)
			draw_rect(r_rack, COL_RACK, true)
			draw_rect(r_rack, Color("#2E3D52"), false, 1.0)

		# Crisp 1px walls with doorways
		var ww: float = 1.0
		# Server Hall
		draw_line(_world_to_map(-9.0, -22.0, origin, scale_px), _world_to_map(9.0, -22.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(-9.0, -22.0, origin, scale_px), _world_to_map(-9.0, -4.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(9.0, -22.0, origin, scale_px), _world_to_map(9.0, -4.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(-9.0, -4.0, origin, scale_px), _world_to_map(-2.0, -4.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(2.0, -4.0, origin, scale_px), _world_to_map(9.0, -4.0, origin, scale_px), COL_WALL, ww)
		# Control Room
		draw_line(_world_to_map(-5.0, 5.0, origin, scale_px), _world_to_map(5.0, 5.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(-5.0, -4.0, origin, scale_px), _world_to_map(-5.0, -1.8, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(-5.0, 1.8, origin, scale_px), _world_to_map(-5.0, 5.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(5.0, -4.0, origin, scale_px), _world_to_map(5.0, -1.8, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(5.0, 1.8, origin, scale_px), _world_to_map(5.0, 5.0, origin, scale_px), COL_WALL, ww)
		# West Corridor
		draw_line(_world_to_map(-15.0, -3.0, origin, scale_px), _world_to_map(-5.0, -3.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(-15.0, 3.0, origin, scale_px), _world_to_map(-5.0, 3.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(-15.0, -3.0, origin, scale_px), _world_to_map(-15.0, 3.0, origin, scale_px), COL_WALL, ww)
		# East Corridor
		draw_line(_world_to_map(5.0, -3.0, origin, scale_px), _world_to_map(15.0, -3.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(5.0, 3.0, origin, scale_px), _world_to_map(15.0, 3.0, origin, scale_px), COL_WALL, ww)
		draw_line(_world_to_map(15.0, -3.0, origin, scale_px), _world_to_map(15.0, 3.0, origin, scale_px), COL_WALL, ww)

		# Tiny room labels
		draw_string(font, _world_to_map(-3.0, -18.3, origin, scale_px), "СЕРВ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_MUTED)
		draw_string(font, _world_to_map(-3.3, 4.1, origin, scale_px), "ПУЛЬТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_MUTED)
		draw_string(font, _world_to_map(-14.0, -0.5, origin, scale_px), "ВХОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_MUTED)
		draw_string(font, _world_to_map(7.2, -0.5, origin, scale_px), "ЩИТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_MUTED)
		for point: Vector3 in attack_points:
			var marker := _world_to_map(point.x, point.z, origin, scale_px)
			draw_arc(marker, 5.0, 0.0, TAU, 16, COL_ATTACK, 2.0, true)
		if first_bug.is_finite():
			var marker := _world_to_map(first_bug.x, first_bug.z, origin, scale_px)
			draw_circle(marker, 2.5, Color("#B3F5C9"))
		if disposal.is_finite():
			var marker := _world_to_map(disposal.x, disposal.z, origin, scale_px)
			draw_rect(Rect2(marker - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), COL_ATTACK)
		for index: int in range(alarm_points.size()):
			var point := alarm_points[index]
			var marker := _world_to_map(point.x, point.z, origin, scale_px)
			draw_circle(marker, 7.0, COL_ALARM)
			draw_string(font, marker + Vector2(-3.0, 4.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_ROOM)

		# Player marker + facing arrow (Godot forward = -Z -> map (0, -1))
		var px: float = clampf(player_pos.x, WORLD_MIN_X, WORLD_MAX_X)
		var pz: float = clampf(player_pos.z, WORLD_MIN_Z, WORLD_MAX_Z)
		var p_map: Vector2 = _world_to_map(px, pz, origin, scale_px)
		var forward: Vector2 = Vector2(-sin(player_yaw), -cos(player_yaw)).normalized()
		var right: Vector2 = Vector2(-forward.y, forward.x)

		# Directional facing triangle
		var tip: Vector2 = p_map + forward * 9.0
		var base_l: Vector2 = p_map - forward * 3.0 - right * 4.5
		var base_r: Vector2 = p_map - forward * 3.0 + right * 4.5
		var arrow: PackedVector2Array = PackedVector2Array([tip, base_r, base_l])
		draw_colored_polygon(arrow, COL_CYAN)
		draw_circle(p_map, 2.5, Color("#EBE6DF"))


func _ready() -> void:
	var fill_style: StyleBox = stability_bar.get_theme_stylebox("fill")
	if fill_style is StyleBoxFlat:
		_stability_fill = (fill_style as StyleBoxFlat).duplicate() as StyleBoxFlat
		stability_bar.add_theme_stylebox_override("fill", _stability_fill)

	alarm_panel.visible = false
	attack_panel.visible = false
	prompt_panel.visible = false
	hold_bar.visible = false

	_minimap = TacticalMinimap.new()
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	minimap_panel.add_child(_minimap)


func _process(delta: float) -> void:
	if _damage_flash > 0.0:
		_damage_flash = maxf(0.0, _damage_flash - delta)
		if _stability_fill != null:
			_stability_fill.bg_color = _stability_color.lerp(DAMAGE_COLOR, _damage_flash / DAMAGE_FLASH_TIME)

	if alarm_panel.visible:
		_pulse_time += delta * 5.0
		var alpha: float = 0.9 + 0.1 * (0.5 + 0.5 * sin(_pulse_time))
		alarm_panel.modulate = Color(1.0, 1.0, 1.0, alpha)


func update_shift(time_left: float, stability: float) -> void:
	var clamped_stability: float = clampf(stability, 0.0, 100.0)
	var remaining := ceili(time_left)
	stability_label.text = "%02d:%02d   /   СТАБИЛЬНОСТЬ %d%%" % [
		remaining / 60, remaining % 60, int(roundf(clamped_stability)),
	]
	stability_bar.value = clamped_stability

	_stability_color = Color("#4FA494")
	if clamped_stability < 30.0:
		_stability_color = Color("#B81D24")
	elif clamped_stability <= 60.0:
		_stability_color = Color("#C83214")

	if _stability_fill != null and _damage_flash <= 0.0:
		_stability_fill.bg_color = _stability_color


func update_alarms(shift: ShiftManager, targets: Dictionary[int, Node3D]) -> void:
	var types := shift.active_sabotages.keys()
	types.sort_custom(func(a: int, b: int) -> bool:
		return shift.get_sabotage_time_left(a) < shift.get_sabotage_time_left(b)
	)
	var markers := PackedVector3Array()
	var instructions := PackedStringArray()
	for type: int in types:
		markers.append(targets[type].global_position)
		var seconds := ceili(shift.get_sabotage_time_left(type))
		var remaining := "%d с" % seconds if seconds > 0 else "Критично"
		var title := "%d. %s — %s" % [markers.size(), GameState.get_sabotage_name(type), remaining]
		instructions.append(title + "\n" + GameState.get_sabotage_instruction(type))
	_minimap.alarm_points = markers
	alarm_label.text = "\n\n".join(instructions)
	alarm_panel.visible = not instructions.is_empty()
	if not alarm_panel.visible:
		_pulse_time = 0.0
		alarm_panel.modulate = Color.WHITE


func update_patrol_markers(attacks: PackedVector3Array, first_bug: Vector3, disposal: Vector3) -> void:
	_minimap.attack_points = attacks
	_minimap.first_bug = first_bug
	_minimap.disposal = disposal
	attack_panel.visible = not attacks.is_empty()


func flash_stability_damage() -> void:
	_damage_flash = DAMAGE_FLASH_TIME
	if _stability_fill != null:
		_stability_fill.bg_color = DAMAGE_COLOR


func update_prompt(text: String, hold_progress: float) -> void:
	if text.is_empty():
		prompt_panel.visible = false
		hold_bar.visible = false
		hold_bar.value = 0.0
		return

	prompt_panel.visible = true
	prompt_label.text = text

	var clamped_progress: float = clampf(hold_progress, 0.0, 1.0)
	hold_bar.visible = clamped_progress > 0.001
	hold_bar.value = clamped_progress


func update_player_map(player_pos: Vector3, player_yaw: float) -> void:
	if _minimap != null:
		_minimap.set_player_pose(player_pos, player_yaw)
