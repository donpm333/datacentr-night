class_name CoolingMinigame
extends CanvasLayer

const TARGET_HITS: int = 3
const ZONE_WIDTH_RATIO: float = 0.26

signal completed()
signal missed()
signal hit()
signal cancelled()

@onready var track: Control = $Center/Panel/VBox/Track
@onready var track_bg: ColorRect = $Center/Panel/VBox/Track/TrackBg
@onready var target_zone: ColorRect = $Center/Panel/VBox/Track/TargetZone
@onready var cursor: ColorRect = $Center/Panel/VBox/Track/Cursor
@onready var pip_1: ColorRect = $Center/Panel/VBox/PipsBox/Pip1
@onready var pip_2: ColorRect = $Center/Panel/VBox/PipsBox/Pip2
@onready var pip_3: ColorRect = $Center/Panel/VBox/PipsBox/Pip3
@onready var status_label: Label = $Center/Panel/VBox/StatusLabel

var _active: bool = false
var _hits: int = 0
var _cursor_pos: float = 0.1
var _cursor_dir: float = 1.0
var _zone_center: float = 0.5
var _flash_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	visible = false


func open() -> void:
	_active = true
	_hits = 0
	_cursor_pos = 0.1
	_cursor_dir = 1.0
	_flash_timer = 0.0
	_zone_center = _rng.randf_range(0.28, 0.72)
	visible = true
	_refresh_visuals()


func close() -> void:
	_active = false
	visible = false


func is_open() -> bool:
	return _active


func _process(delta: float) -> void:
	if not _active:
		return

	var speed: float = 0.72 + float(_hits) * 0.16
	_cursor_pos += _cursor_dir * speed * delta
	if _cursor_pos >= 1.0:
		_cursor_pos = 1.0
		_cursor_dir = -1.0
	elif _cursor_pos <= 0.0:
		_cursor_pos = 0.0
		_cursor_dir = 1.0

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		track_bg.color = GameState.COLOR_RED.lerp(GameState.COLOR_BG, 1.0 - (_flash_timer / 0.25))
	else:
		track_bg.color = GameState.COLOR_BG

	_update_track_rects()


func _input(event: InputEvent) -> void:
	if not _active:
		return

	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				close()
				cancelled.emit()
				return
			if key_event.keycode == KEY_SPACE:
				get_viewport().set_input_as_handled()
				_evaluate_attempt()
				return

	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_evaluate_attempt()


func _evaluate_attempt() -> void:
	var half_width: float = ZONE_WIDTH_RATIO * 0.5
	var in_zone: bool = absf(_cursor_pos - _zone_center) <= half_width

	if in_zone:
		_hits += 1
		hit.emit()
		if _hits >= TARGET_HITS:
			_refresh_visuals()
			close()
			completed.emit()
			return
		_shift_zone()
	else:
		_hits = maxi(0, _hits - 1)
		_flash_timer = 0.25
		missed.emit()

	_refresh_visuals()


func _shift_zone() -> void:
	var candidate: float = _rng.randf_range(0.22, 0.78)
	if absf(candidate - _zone_center) < 0.14:
		candidate = 0.72 if _zone_center < 0.5 else 0.28
	_zone_center = candidate


func _refresh_visuals() -> void:
	var pips: Array[ColorRect] = [pip_1, pip_2, pip_3]
	for i: int in range(pips.size()):
		if i < _hits:
			pips[i].color = GameState.COLOR_CYAN
		else:
			pips[i].color = Color("#2C3545")

	status_label.text = "СТАБИЛИЗАЦИЯ: %d / %d" % [_hits, TARGET_HITS]
	_update_track_rects()


func _update_track_rects() -> void:
	var track_width: float = track.size.x
	var track_height: float = track.size.y
	if track_width <= 0.0:
		return

	var zone_w: float = track_width * ZONE_WIDTH_RATIO
	var zone_x: float = clampf(_zone_center * track_width - zone_w * 0.5, 0.0, track_width - zone_w)
	target_zone.position = Vector2(zone_x, 0.0)
	target_zone.size = Vector2(zone_w, track_height)

	var cursor_w: float = 6.0
	var cursor_x: float = clampf(_cursor_pos * track_width - cursor_w * 0.5, 0.0, track_width - cursor_w)
	cursor.position = Vector2(cursor_x, 0.0)
	cursor.size = Vector2(cursor_w, track_height)
