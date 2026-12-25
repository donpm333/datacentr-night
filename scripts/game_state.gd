extends Node

enum SabotageType {
	DOOR,
	POWER,
	COOLING,
}

const COLOR_BG: Color = Color("#141414")
const COLOR_PANEL: Color = Color("#20201E")
const COLOR_CYAN: Color = Color("#4FA494")
const COLOR_ORANGE: Color = Color("#C83214")
const COLOR_RED: Color = Color("#B81D24")
const COLOR_TEXT: Color = Color("#EBE6DF")
const COLOR_MUTED: Color = Color("#8F8B84")

const SAVE_PATH: String = "user://save_data.json"

var best_result: Dictionary = {
	"best_victory": false,
	"best_stability": 0.0,
	"best_resolved": 0,
	"best_time_survived": 0.0,
	"runs_played": 0,
}


func _ready() -> void:
	_ensure_input_actions()
	_load_save()


func _ensure_input_actions() -> void:
	var bindings: Dictionary = {
		"move_forward": [KEY_W, KEY_UP],
		"move_backward": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"interact": [KEY_E],
		"pause": [KEY_ESCAPE],
		"bug_flash": [KEY_F],
	}
	for action_name: String in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var keys: Array = bindings[action_name]
			for key_code: Variant in keys:
				var ev: InputEventKey = InputEventKey.new()
				ev.physical_keycode = int(key_code) as Key
				InputMap.action_add_event(action_name, ev)

	if not InputMap.has_action("bug_vacuum"):
		InputMap.add_action("bug_vacuum")
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("bug_vacuum", mouse)


func record_run(victory: bool, stability: float, resolved: int, time_survived: float) -> void:
	var runs_played: int = int(best_result.get("runs_played", 0)) + 1
	best_result["runs_played"] = runs_played

	var prev_victory: bool = bool(best_result.get("best_victory", false))
	var prev_stability: float = float(best_result.get("best_stability", 0.0))
	var prev_resolved: int = int(best_result.get("best_resolved", 0))
	var prev_time: float = float(best_result.get("best_time_survived", 0.0))

	var is_better: bool = false
	if runs_played == 1:
		is_better = true
	elif victory and not prev_victory:
		is_better = true
	elif victory and prev_victory:
		if stability > prev_stability:
			is_better = true
		elif is_equal_approx(stability, prev_stability) and resolved > prev_resolved:
			is_better = true
	elif not victory and not prev_victory:
		if time_survived > prev_time:
			is_better = true
		elif is_equal_approx(time_survived, prev_time) and resolved > prev_resolved:
			is_better = true

	if is_better:
		best_result["best_victory"] = victory
		best_result["best_stability"] = clampf(stability, 0.0, 100.0)
		best_result["best_resolved"] = maxi(0, resolved)
		best_result["best_time_survived"] = maxf(0.0, time_survived)

	_save_data()


func get_best_summary() -> String:
	var runs_played: int = int(best_result.get("runs_played", 0))
	if runs_played <= 0:
		return "Рекордов пока нет"

	var victory: bool = bool(best_result.get("best_victory", false))
	var stability: int = int(roundf(float(best_result.get("best_stability", 0.0))))
	var resolved: int = int(best_result.get("best_resolved", 0))

	if victory:
		return "Лучшая смена пройдена со стабильностью %d%%\nТревог устранено в лучшей смене: %d" % [stability, resolved]

	var survived: int = int(floorf(float(best_result.get("best_time_survived", 0.0))))
	var minutes: int = survived / 60
	var seconds: int = survived % 60
	return "Лучшая смена: %02d:%02d\nТревог устранено в лучшей смене: %d" % [minutes, seconds, resolved]


func get_sabotage_name(type: SabotageType) -> String:
	match type:
		SabotageType.DOOR:
			return "Технический вход"
		SabotageType.POWER:
			return "Электрощитовая"
		SabotageType.COOLING:
			return "Система охлаждения"
	return "Неизвестный узел"


func get_sabotage_instruction(type: SabotageType) -> String:
	match type:
		SabotageType.DOOR:
			return "Взлом двери. Подойдите к ней и удерживайте E."
		SabotageType.POWER:
			return "Сбой питания. Поднимите 3 рубильника и нажмите «Пуск»."
		SabotageType.COOLING:
			return "Перегрев. Нажмите E у консоли, затем пробел в зелёной зоне."
	return ""


func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return

	var content: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(content)
	if not (parsed is Dictionary):
		return

	var data: Dictionary = parsed
	best_result["best_victory"] = bool(data.get("best_victory", false))
	best_result["best_stability"] = float(data.get("best_stability", 0.0))
	best_result["best_resolved"] = int(data.get("best_resolved", 0))
	best_result["best_time_survived"] = float(data.get("best_time_survived", 0.0))
	best_result["runs_played"] = int(data.get("runs_played", 0))


func _save_data() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return

	file.store_string(JSON.stringify(best_result, "\t"))
	file.close()
