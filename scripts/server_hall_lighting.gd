class_name ServerHallLighting
extends Node3D

const STORM_STEP := 2.8
const STORM_DARK_TIME := 0.48
const FAR_NORMAL_ENERGY := 0.22

@onready var _zones: Array[Node3D] = [$Entrance, $Middle, $FarEnd]

var _outages := PackedFloat32Array([0.0, 0.0, 0.0])
var _power_out := false
var _storm_active := false
var _storm_time := 0.0


func _ready() -> void:
	for light: Light3D in $FarEnd/Normal.get_children():
		light.light_energy *= FAR_NORMAL_ENERGY
	_refresh()


func _process(delta: float) -> void:
	var changed := _storm_active
	if _storm_active:
		_storm_time += delta
	for index: int in range(_outages.size()):
		if _outages[index] > 0.0:
			_outages[index] = maxf(0.0, _outages[index] - delta)
			changed = true
	if changed:
		_refresh()


func set_power_out(active: bool) -> void:
	_power_out = active
	_refresh()


func set_storm(active: bool) -> void:
	_storm_active = active
	_storm_time = 0.0
	_refresh()


func cut_at(world_position: Vector3, duration: float) -> void:
	var local_z := to_local(world_position).z
	var zone := 0
	if local_z <= -15.0:
		zone = 2
	elif local_z <= -10.5:
		zone = 1
	_outages[zone] = maxf(_outages[zone], duration)
	_refresh()


func _refresh() -> void:
	var storm_zone := -1
	if _storm_active and fposmod(_storm_time, STORM_STEP) < STORM_DARK_TIME:
		storm_zone = int(_storm_time / STORM_STEP) % _zones.size()

	for index: int in range(_zones.size()):
		var dark := _power_out or _outages[index] > 0.0 or index == storm_zone
		_zones[index].get_node("Normal").visible = not dark
		_zones[index].get_node("Emergency").visible = dark

