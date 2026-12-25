class_name BreakerPanel
extends Node3D

signal switch_flipped()
signal power_restored()

@onready var switch_1: BreakerSwitch = $Switch1
@onready var switch_2: BreakerSwitch = $Switch2
@onready var switch_3: BreakerSwitch = $Switch3
@onready var power_button: PowerButton = $PowerButton
@onready var panel_light: OmniLight3D = $PanelLight

var is_power_out: bool = false
var _switches: Array[BreakerSwitch] = []


func _ready() -> void:
	_switches = [switch_1, switch_2, switch_3]
	for i: int in range(_switches.size()):
		_switches[i].switch_index = i
		_switches[i].toggled_up.connect(_on_switch_toggled_up)
	power_button.pressed.connect(_on_power_button_pressed)
	set_power_outage(false)


func set_power_outage(active: bool) -> void:
	is_power_out = active
	for sw: BreakerSwitch in _switches:
		sw.set_tripped(active)
	power_button.set_state(active, false)
	if active:
		panel_light.light_color = GameState.COLOR_RED
		panel_light.light_energy = 2.2
	else:
		panel_light.light_color = GameState.COLOR_CYAN
		panel_light.light_energy = 1.2


func _on_switch_toggled_up(_idx: int) -> void:
	switch_flipped.emit()
	var all_up: bool = true
	for sw: BreakerSwitch in _switches:
		if sw.is_tripped:
			all_up = false
			break
	power_button.set_state(is_power_out, all_up)
	if all_up:
		panel_light.light_color = GameState.COLOR_ORANGE
		panel_light.light_energy = 2.0


func _on_power_button_pressed() -> void:
	if not is_power_out:
		return
	set_power_outage(false)
	power_restored.emit()
