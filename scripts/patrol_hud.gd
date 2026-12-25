class_name PatrolHUD
extends CanvasLayer

const TEXT := Color("#dce8df")
const ACCENT := Color("#9de4bf")
const MUTED := Color("#9baaa1")

var _status: Label
var _hint: Label
var _banner: PanelContainer
var _headline: Label
var _detail: Label
var _banner_time := 0.0


func _ready() -> void:
	layer = 2
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var kit := PanelContainer.new()
	kit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	kit.offset_left = 22
	kit.offset_top = -95
	kit.offset_right = 325
	kit.offset_bottom = -22
	kit.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(kit)

	var kit_rows := VBoxContainer.new()
	kit_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kit.add_child(kit_rows)
	_status = _make_label(17, TEXT)
	_hint = _make_label(13, MUTED)
	kit_rows.add_child(_status)
	kit_rows.add_child(_hint)

	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -256
	_banner.offset_right = 256
	_banner.offset_top = 30
	_banner.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_banner)

	var banner_rows := VBoxContainer.new()
	banner_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(banner_rows)
	_headline = _make_label(24, ACCENT)
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail = _make_label(15, TEXT)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_rows.add_child(_headline)
	banner_rows.add_child(_detail)
	_banner.hide()


func update_tools(tank: int, capacity: int, flash_remaining: float, caught: int, first_bug: bool) -> void:
	var flash_status := "Вспышка готова"
	if flash_remaining > 0.0:
		flash_status = "Перезарядка вспышки: %d с" % ceili(flash_remaining)
	_status.text = "БАК %d/%d   /   ПОЙМАНО %d   /   %s" % [tank, capacity, caught, flash_status]
	_status.add_theme_color_override("font_color", Color("#f0af72") if tank == capacity else TEXT)
	if tank == capacity:
		_hint.text = "Бак полон"
	elif first_bug:
		_hint.text = "Жук в серверной. Наведитесь и удерживайте ЛКМ."
	else:
		_hint.text = "ЛКМ — пылесос   /   F — вспышка"


func announce(headline: String, detail: String, seconds: float) -> void:
	_headline.text = headline
	_detail.text = detail
	_detail.visible = not detail.is_empty()
	_banner_time = seconds
	_banner.show()


func advance(delta: float) -> void:
	if _banner_time > 0.0:
		_banner_time -= delta
		if _banner_time <= 0.0:
			_banner.hide()


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.080, 0.076, 0.94)
	style.border_color = Color("#477566")
	style.border_width_left = 3
	style.border_width_bottom = 1
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style
