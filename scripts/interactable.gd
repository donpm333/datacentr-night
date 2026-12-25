class_name Interactable
extends StaticBody3D

@export var prompt_text: String = "Взаимодействовать"
@export var hold_duration: float = 0.0


func can_interact() -> bool:
	return true


func get_prompt() -> String:
	return prompt_text


func is_hold_interaction() -> bool:
	return hold_duration > 0.0


func get_hold_duration() -> float:
	return hold_duration


func interact() -> void:
	pass


func on_hold_progress(_progress: float) -> void:
	pass


func on_hold_complete() -> void:
	pass


func on_hold_cancel() -> void:
	pass
