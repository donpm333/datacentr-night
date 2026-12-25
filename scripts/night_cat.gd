class_name NightCat
extends Node3D

signal button_pressed()

const MODEL = preload("res://assets/models/night_cat.glb")
const MEOW = preload("res://assets/audio/night_meow.wav")
const SWITCH_CLICK = preload("res://assets/audio/switch_click.wav")

const ROUTE: Array[Vector3] = [
	Vector3(0, 0, -16.4),
	Vector3(1.0, 0, -12.0),
	Vector3(1.8, 0, -10.6),
	Vector3(2.6, 2.4, -10.6),
	Vector3(2.6, 2.4, -8.8),
	Vector3(1.55, 0, -8.8),
	Vector3(0, 0, -5.2),
	Vector3(0, 0, -7.5),
	Vector3(0, 0, -13.6),
	Vector3(0, 0, -18.4),
]

var _model: Node3D
var _voice: AudioStreamPlayer3D
var _target := 1
var _retreating := false
var _wait := 0.0
var _trot := 0.0
var _ground_height := 0.0


func _ready() -> void:
	_ground_height = position.y
	var eyes := NightProps.material(Color("#a4fe62"), 0.0, Color("#7dff46"))
	_model = Node3D.new()
	add_child(_model)
	var cat_mesh := MODEL.instantiate() as Node3D
	_model.add_child(cat_mesh)
	# Keep the baked low-poly markings, with a darker tint for the server room.
	for node: Node in cat_mesh.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface: int in range(mesh.mesh.get_surface_count()):
			var original := mesh.get_active_material(surface) as StandardMaterial3D
			if original != null:
				var tint := original.duplicate() as StandardMaterial3D
				tint.albedo_color = Color("#898d90")
				mesh.set_surface_override_material(surface, tint)
	cat_mesh.rotation.y = PI
	for side: int in [-1, 1]:
		NightProps.oval(
			_model, Vector3(side * 0.058, 0.55, -0.36), Vector3(0.045, 0.033, 0.028), eyes
		)
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = MEOW
	_voice.unit_size = 5.0
	_voice.max_distance = 23.0
	add_child(_voice)
	_voice.play()


func advance(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _wait > 0.0:
		_wait -= delta
		return

	var target := ROUTE[_target] + Vector3.UP * _ground_height
	var direction := target - position
	if absf(direction.x) + absf(direction.z) > 0.02:
		rotation.y = atan2(-direction.x, -direction.z)
	_trot += delta
	_model.position.y = absf(sin(_trot * 19.0)) * 0.10
	_model.rotation.z = sin(_trot * 12.0) * 0.065
	var speed := 6.4 if _retreating else 3.2
	position = position.move_toward(target, speed * delta)
	if position.distance_squared_to(target) > 0.015:
		return

	if _target == 4 and not _retreating:
		_voice.stream = SWITCH_CLICK
		_voice.play()
		_wait = 1.2
		button_pressed.emit()
	_target += 1
	if _target >= ROUTE.size():
		queue_free()


func scare() -> void:
	if _retreating or is_queued_for_deletion():
		return
	_retreating = true
	_wait = 0.0
	_voice.stream = MEOW
	_voice.pitch_scale = 1.45
	_voice.play()
	if _target < 3:
		_target = 8
	elif _target < 6:
		_target = 5
	else:
		_target = maxi(_target, 7)
