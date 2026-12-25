class_name SecurityDoor
extends Interactable

signal door_locked()
signal lock_tick()

@onready var bolt_mesh: MeshInstance3D = $BoltMesh
@onready var alarm_light: OmniLight3D = $AlarmLight
@onready var lamp_mesh: MeshInstance3D = $LampMesh

var is_under_attack: bool = false

var _bolt_locked_y: float = 1.15
var _bolt_unlocked_y: float = 1.75
var _pulse_time: float = 0.0
var _last_tick_step: int = -1
var _lamp_mat: StandardMaterial3D = null


func _ready() -> void:
	hold_duration = 1.9
	prompt_text = "Удерживайте [E] - заблокировать дверь"
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = GameState.COLOR_CYAN
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = GameState.COLOR_CYAN
	_lamp_mat.emission_energy_multiplier = 2.0
	lamp_mesh.material_override = _lamp_mat
	set_attack_active(false)


func _process(delta: float) -> void:
	if is_under_attack:
		_pulse_time += delta * 7.0
		var pulse: float = 0.4 + 0.6 * absf(sin(_pulse_time))
		alarm_light.light_color = GameState.COLOR_RED
		alarm_light.light_energy = 1.0 + pulse * 2.5
		_lamp_mat.albedo_color = GameState.COLOR_RED
		_lamp_mat.emission = GameState.COLOR_RED
		_lamp_mat.emission_energy_multiplier = 1.5 + pulse * 3.0
	else:
		alarm_light.light_color = GameState.COLOR_CYAN
		alarm_light.light_energy = 0.9
		_lamp_mat.albedo_color = GameState.COLOR_CYAN
		_lamp_mat.emission = GameState.COLOR_CYAN
		_lamp_mat.emission_energy_multiplier = 1.6


func set_attack_active(active: bool) -> void:
	is_under_attack = active
	_last_tick_step = -1
	if active:
		bolt_mesh.position.y = _bolt_unlocked_y
	else:
		bolt_mesh.position.y = _bolt_locked_y


func can_interact() -> bool:
	return is_under_attack


func get_prompt() -> String:
	return "Удерживайте [E] - заблокировать дверь"


func on_hold_progress(progress: float) -> void:
	bolt_mesh.position.y = lerpf(_bolt_unlocked_y, _bolt_locked_y, progress)
	var step: int = int(floorf(progress * 6.0))
	if step != _last_tick_step and step < 6:
		_last_tick_step = step
		lock_tick.emit()


func on_hold_cancel() -> void:
	if is_under_attack:
		bolt_mesh.position.y = _bolt_unlocked_y
	_last_tick_step = -1


func on_hold_complete() -> void:
	set_attack_active(false)
	door_locked.emit()
