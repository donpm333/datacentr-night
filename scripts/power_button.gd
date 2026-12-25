class_name PowerButton
extends Interactable

signal pressed()

@onready var button_mesh: MeshInstance3D = $ButtonMesh

var is_power_out: bool = false
var is_ready_to_press: bool = false

var _mat: StandardMaterial3D = null
var _pulse: float = 0.0


func _ready() -> void:
	hold_duration = 0.0
	_mat = StandardMaterial3D.new()
	_mat.emission_enabled = true
	button_mesh.material_override = _mat
	set_state(false, false)


func _process(delta: float) -> void:
	if is_power_out and is_ready_to_press and _mat != null:
		_pulse += delta * 6.0
		_mat.emission_energy_multiplier = 2.0 + 2.0 * absf(sin(_pulse))


func set_state(power_out: bool, ready_to_press: bool) -> void:
	is_power_out = power_out
	is_ready_to_press = ready_to_press
	if _mat == null:
		return

	if not power_out:
		_mat.albedo_color = GameState.COLOR_CYAN
		_mat.emission = GameState.COLOR_CYAN
		_mat.emission_energy_multiplier = 1.4
	elif ready_to_press:
		_mat.albedo_color = GameState.COLOR_ORANGE
		_mat.emission = GameState.COLOR_ORANGE
		_mat.emission_energy_multiplier = 3.2
	else:
		_mat.albedo_color = GameState.COLOR_RED
		_mat.emission = GameState.COLOR_RED
		_mat.emission_energy_multiplier = 1.1


func can_interact() -> bool:
	return is_power_out


func get_prompt() -> String:
	if is_ready_to_press:
		return "[E] ПУСК - подать питание"
	return "Сначала поднимите все 3 рубильника"


func interact() -> void:
	if is_power_out and is_ready_to_press:
		pressed.emit()
