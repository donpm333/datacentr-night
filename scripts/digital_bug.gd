class_name DigitalBug
extends Node3D

enum Kind { COMMON, JUMPER, GOLD }

const SCRATCH = preload("res://assets/audio/bug_scratch.wav")
const CLICK = preload("res://assets/audio/bug_click.wav")
const BITE_INTERVAL := 2.0
const RACK_REACH := 0.06
const BLOCKED_TIMEOUT := 0.65

var kind: Kind
var destination: Vector3
var gnawing := false
var caught := false
var has_cut_lights := false
var needs_new_target := false
var player_body: RID

var _body: Node3D
var _legs: Array[Node3D] = []
var _voice: AudioStreamPlayer3D
var _sparks: CPUParticles3D
var _age := 0.0
var _frozen := 0.0
var _escape_cooldown := 0.0
var _hop := 0.0
var _hop_target: Vector3
var _sound_delay := 0.0
var _emergence := 0.0
var _route: Array[Vector3] = []
var _rack_yaw := 0.0
var _bite_elapsed := 0.0
var _blocked_time := 0.0


func _ready() -> void:
	var color: Color = [Color("#8ee957"), Color("#59d3ff"), Color("#ffcf56")][kind]
	_body = Node3D.new()
	add_child(_body)
	var shell := NightProps.material(color.darkened(0.25), 0.5, color * 0.75)
	var dark := NightProps.material(Color("#222739"), 0.6)
	NightProps.oval(_body, Vector3(0, 0.12, 0.04), Vector3(0.34, 0.24, 0.40), shell)
	NightProps.oval(_body, Vector3(0, 0.12, -0.17), Vector3(0.24, 0.16, 0.23), dark)
	for side: int in [-1, 1]:
		var eye := Vector3(side * 0.072, 0.15, -0.26)
		NightProps.oval(_body, eye, Vector3.ONE * 0.045, shell)
		for index: int in range(3):
			var leg := Node3D.new()
			leg.position = Vector3(side * 0.12, 0.10, index * 0.1 - 0.11)
			_body.add_child(leg)
			var foot := NightProps.box(
				leg, Vector3(side * 0.085, -0.023, 0), Vector3(0.18, 0.024, 0.038), dark
			)
			foot.rotation.z = side * -0.4
			_legs.append(leg)
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = CLICK if kind == Kind.JUMPER else SCRATCH
	_voice.unit_size = 3.5
	_voice.max_distance = 15.0
	_voice.volume_db = -10.0
	add_child(_voice)
	_voice.play()
	if kind != Kind.GOLD:
		_build_sparks()
	_body.position.y = -0.15
	_body.scale = Vector3.ONE * 0.1


func set_rack_target(target: Vector3, route: Array[Vector3]) -> void:
	destination = target
	_route = route
	_rack_yaw = -PI * 0.5 * signf(target.x - route[-1].x)
	_bite_elapsed = 0.0
	_blocked_time = 0.0
	needs_new_target = false


func advance(delta: float, player_position: Vector3) -> bool:
	if caught:
		return false
	_age += delta
	_emergence = minf(1.0, _emergence + delta * 1.8)
	_body.scale = Vector3.ONE * _emergence
	gnawing = false
	_body.rotation.x = 0.0
	if _frozen > 0.0:
		_frozen = maxf(0.0, _frozen - delta)
		return false

	_escape_cooldown = maxf(0.0, _escape_cooldown - delta)
	var player_offset := player_position - position
	player_offset.y = 0.0
	if _emergence < 1.0:
		_body.position.y = lerpf(-0.15, 0.0, _emergence)
		return false
	if kind == Kind.JUMPER and player_offset.length() < 2.45 and _escape_cooldown <= 0.0:
		_hop_target = position - player_offset.normalized() * 2.5
		if absf(position.x) < 2.0:
			_hop_target.x = clampf(_hop_target.x, -1.78, 1.78)
		_hop_target.z = clampf(_hop_target.z, -18.4, -5.0)
		_hop = 0.48
		_escape_cooldown = 3.8

	if _hop > 0.0:
		_hop = maxf(0.0, _hop - delta)
		_move_toward(_hop_target, 6.0 * delta)
		_body.position = Vector3.UP * sin(_hop / 0.48 * PI) * 0.60
		return false

	if kind != Kind.GOLD and position.distance_squared_to(destination) <= RACK_REACH * RACK_REACH:
		return _bite_rack(delta)

	var speed := 1.48 if kind == Kind.JUMPER else 0.84
	if not _route.is_empty() and position.distance_squared_to(_route[0]) <= RACK_REACH * RACK_REACH:
		_route.pop_front()
	var waypoint := destination if _route.is_empty() else _route[0]
	if _move_toward(waypoint, speed * delta):
		_blocked_time = 0.0
	else:
		_blocked_time += delta
		needs_new_target = kind != Kind.GOLD and _blocked_time >= BLOCKED_TIMEOUT
	_sound_delay -= delta
	if _sound_delay <= 0.0:
		_voice.pitch_scale = randf_range(0.85, 1.15)
		_voice.play()
		_sound_delay = randf_range(1.0, 2.2)
	_body.position = Vector3.UP * absf(sin(_age * 13.0)) * 0.045
	for index: int in range(_legs.size()):
		_legs[index].rotation.y = sin(_age * 16.0 + index * PI) * 0.30
	return false


func _bite_rack(delta: float) -> bool:
	gnawing = true
	rotation.y = _rack_yaw
	_bite_elapsed += delta
	var lunge := pow(0.5 + 0.5 * cos(_bite_elapsed * TAU / BITE_INTERVAL * 3.0), 4.0)
	_body.position = Vector3(0.0, lunge * 0.06, -lunge * 0.095)
	_body.rotation.x = -lunge * 0.42
	if _bite_elapsed < BITE_INTERVAL:
		return false
	_bite_elapsed -= BITE_INTERVAL
	_sparks.restart()
	_voice.pitch_scale = 1.28
	_voice.play()
	_sound_delay = 0.5
	return true


func _build_sparks() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.position = Vector3(0.0, 0.17, -0.16)
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.amount = 12
	_sparks.lifetime = 0.35
	_sparks.direction = Vector3(0.0, 1.0, 0.4)
	_sparks.spread = 65.0
	_sparks.gravity = Vector3(0.0, -6.0, 0.0)
	_sparks.initial_velocity_min = 0.8
	_sparks.initial_velocity_max = 2.2
	var spark := BoxMesh.new()
	spark.size = Vector3(0.018, 0.065, 0.018)
	spark.material = NightProps.material(Color("#FFBE66"), 0.0, Color("#FF922D") * 2.5)
	_sparks.mesh = spark
	add_child(_sparks)


func freeze(seconds: float) -> void:
	_frozen = seconds
	_hop = 0.0
	_body.position = Vector3.ZERO
	_body.rotation.x = 0.0


func pull_toward(point: Vector3, delta: float) -> bool:
	gnawing = false
	_hop = 0.0
	_body.position = Vector3.UP * 0.04
	_body.rotation.x = 0.0
	global_position = global_position.move_toward(point, 11.5 * delta)
	_body.rotation.z = sin(_age * 23.0) * 0.35
	_age += delta
	return global_position.distance_squared_to(point) < 0.10


func drop_to_floor(floor_height: float) -> void:
	position.y = floor_height
	_body.rotation.z = 0.0


func _move_toward(point: Vector3, distance: float) -> bool:
	var direction := point - position
	direction.y = 0.0
	if direction.is_zero_approx():
		return true
	var next := position.move_toward(point, distance)
	var parent := get_parent_node_3d()
	var start := global_position + Vector3.UP * 0.12
	var finish := parent.to_global(next + direction.normalized() * 0.1) + Vector3.UP * 0.12
	var query := PhysicsRayQueryParameters3D.create(start, finish, 1, [player_body])
	query.hit_from_inside = true
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	rotation.y = atan2(-direction.x, -direction.z)
	position = next
	return true
