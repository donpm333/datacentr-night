class_name CoolingConsole
extends Interactable

signal minigame_requested()

@onready var fan_left: Node3D = $FanLeft
@onready var fan_right: Node3D = $FanRight
@onready var status_light: OmniLight3D = $StatusLight
@onready var status_strip: MeshInstance3D = $StatusStrip

var is_overheating: bool = false
var _strip_mat: StandardMaterial3D = null
var _pulse: float = 0.0


func _ready() -> void:
	hold_duration = 0.0
	prompt_text = "[E] Перезапустить систему охлаждения"
	_strip_mat = StandardMaterial3D.new()
	_strip_mat.emission_enabled = true
	status_strip.material_override = _strip_mat
	set_overheat_active(false)


func _process(delta: float) -> void:
	var spin_speed: float = 0.6 if is_overheating else 6.5
	fan_left.rotate_z(spin_speed * delta)
	fan_right.rotate_z(-spin_speed * delta)

	if is_overheating:
		_pulse += delta * 5.5
		var p: float = 0.5 + 0.5 * sin(_pulse)
		status_light.light_color = GameState.COLOR_ORANGE
		status_light.light_energy = 1.4 + p * 2.2
		_strip_mat.albedo_color = GameState.COLOR_ORANGE
		_strip_mat.emission = GameState.COLOR_ORANGE
		_strip_mat.emission_energy_multiplier = 1.8 + p * 2.5
	else:
		status_light.light_color = GameState.COLOR_CYAN
		status_light.light_energy = 1.3
		_strip_mat.albedo_color = GameState.COLOR_CYAN
		_strip_mat.emission = GameState.COLOR_CYAN
		_strip_mat.emission_energy_multiplier = 1.6


func set_overheat_active(active: bool) -> void:
	is_overheating = active


func can_interact() -> bool:
	return is_overheating


func get_prompt() -> String:
	return "[E] Перезапустить систему охлаждения"


func interact() -> void:
	if is_overheating:
		minigame_requested.emit()
