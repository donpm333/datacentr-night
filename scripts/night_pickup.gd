class_name NightPickup
extends Interactable

signal used()


func interact() -> void:
	used.emit()
