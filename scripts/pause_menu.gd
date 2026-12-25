class_name PauseMenu
extends CanvasLayer

signal resumed()
signal restart_requested()
signal main_menu_requested()

@onready var resume_button: Button = $Center/Panel/VBox/ResumeButton
@onready var restart_button: Button = $Center/Panel/VBox/RestartButton
@onready var main_menu_button: Button = $Center/Panel/VBox/MainMenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)


func open() -> void:
	visible = true
	resume_button.grab_focus()


func close() -> void:
	visible = false


func _on_resume_pressed() -> void:
	resumed.emit()


func _on_restart_pressed() -> void:
	restart_requested.emit()


func _on_main_menu_pressed() -> void:
	main_menu_requested.emit()
