class_name MainMenu
extends Node3D

@onready var menu_camera: Camera3D = $MenuCamera
@onready var best_result_label: Label = $UI/LeftColumn/BottomInfo/BestResultLabel
@onready var start_button: Button = $UI/LeftColumn/ButtonsBox/StartButton
@onready var quit_button: Button = $UI/LeftColumn/ButtonsBox/QuitButton

var _cam_time: float = 0.0
var _base_cam_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_base_cam_pos = menu_camera.position
	best_result_label.text = GameState.get_best_summary()

	start_button.pressed.connect(_on_start_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	start_button.grab_focus()


func _process(delta: float) -> void:
	_cam_time += delta * 0.35
	menu_camera.position.x = _base_cam_pos.x + sin(_cam_time) * 0.22
	menu_camera.position.y = _base_cam_pos.y + cos(_cam_time * 0.7) * 0.06
	menu_camera.look_at(Vector3(0.0, 1.3, -18.5), Vector3.UP)


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
