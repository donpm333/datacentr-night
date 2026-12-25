class_name EndScreen
extends CanvasLayer

@onready var title_label: Label = $Center/Panel/VBox/TitleLabel
@onready var reason_label: Label = $Center/Panel/VBox/ReasonLabel
@onready var time_stat_label: Label = $Center/Panel/VBox/StatsPanel/StatsVBox/TimeStatLabel
@onready var stability_stat_label: Label = $Center/Panel/VBox/StatsPanel/StatsVBox/StabilityStatLabel
@onready var resolved_stat_label: Label = $Center/Panel/VBox/StatsPanel/StatsVBox/ResolvedStatLabel
@onready var best_result_label: Label = $Center/Panel/VBox/BestResultLabel
@onready var play_again_button: Button = $Center/Panel/VBox/ButtonsBox/PlayAgainButton
@onready var main_menu_button: Button = $Center/Panel/VBox/ButtonsBox/MainMenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	play_again_button.pressed.connect(_on_play_again_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)


func show_result(victory: bool, reason: String, stats: Dictionary) -> void:
	var rank := _rank(victory, stats)
	var all_secrets := int(stats.get("secrets", 0)) == 3
	if victory:
		title_label.text = "СМЕНА ЗАВЕРШЕНА  /  %s" % rank
		title_label.add_theme_color_override("font_color", GameState.COLOR_CYAN)
	else:
		title_label.text = "СМЕНА ПРОВАЛЕНА  /  %s" % rank
		title_label.add_theme_color_override("font_color", GameState.COLOR_RED)

	reason_label.text = reason
	if victory and all_secrets:
		reason_label.text = (
			"СЕКРЕТНАЯ КОНЦОВКА\n"
			+ "К утру на мониторе появляется запись: «Протокол КОТ выполнен».\n"
			+ "Кот ставит лапу на отчёт и уходит через люк."
		)

	var time_survived: int = int(floorf(float(stats.get("time_survived", 0.0))))
	var minutes: int = time_survived / 60
	var seconds: int = time_survived % 60
	var stability: int = int(roundf(float(stats.get("stability", 0.0))))
	var resolved: int = int(stats.get("resolved", 0))

	time_stat_label.text = "Время: %02d:%02d" % [minutes, seconds]
	stability_stat_label.text = "Стабильность: %d%%" % stability
	resolved_stat_label.text = (
		"Поймано жуков: %d   /   Пережито событий: %d   /   Секреты: %d/3\n"
		+ "Тревог устранено в этой смене: %d"
	) % [
		int(stats.get("bugs", 0)), int(stats.get("events", 0)),
		int(stats.get("secrets", 0)), resolved,
	]
	best_result_label.text = GameState.get_best_summary()

	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	play_again_button.grab_focus()


func _rank(victory: bool, stats: Dictionary) -> String:
	if not victory:
		return "C"
	var score := int(roundf(float(stats.get("stability", 0)))) / 2
	score += mini(int(stats.get("bugs", 0)), 30)
	score += int(stats.get("events", 0)) * 4
	score += 10 if bool(stats.get("gold_found", false)) else 0
	if score >= 86:
		return "S"
	if score >= 66:
		return "A"
	if score >= 42:
		return "B"
	return "C"


func _on_play_again_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
