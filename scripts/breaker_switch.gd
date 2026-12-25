class_name BreakerSwitch
extends Interactable

signal toggled_up(switch_index: int)

@export var switch_index: int = 0

@onready var lever_pivot: Node3D = $LeverPivot
@onready var led_mesh: MeshInstance3D = $LedMesh

var is_tripped: bool = false
var _led_mat: StandardMaterial3D = null


func _ready() -> void:
	hold_duration = 0.0
	_led_mat = StandardMaterial3D.new()
	_led_mat.emission_enabled = true
	led_mesh.material_override = _led_mat
	set_tripped(false)


func set_tripped(tripped: bool) -> void:
	is_tripped = tripped
	if lever_pivot != null:
		lever_pivot.rotation_degrees.x = 38.0 if tripped else -38.0
	if _led_mat != null:
		var col: Color = GameState.COLOR_RED if tripped else GameState.COLOR_CYAN
		_led_mat.albedo_color = col
		_led_mat.emission = col
		_led_mat.emission_energy_multiplier = 2.6 if tripped else 1.5


func can_interact() -> bool:
	return is_tripped


func get_prompt() -> String:
	return "[E] Поднять рубильник %d" % (switch_index + 1)


func interact() -> void:
	if not is_tripped:
		return
	set_tripped(false)
	toggled_up.emit(switch_index)
