class_name Player
extends CharacterBody3D

@export var walk_speed: float = 4.5
@export var sprint_speed: float = 7.0
@export var mouse_sensitivity: float = 0.0022
@export var gravity: float = 18.0

signal interaction_prompt_changed(text: String, hold_progress: float)
signal footstep_played()

var controls_enabled: bool = true:
	set(value):
		controls_enabled = value
		if not controls_enabled:
			_cancel_hold()
			velocity.x = 0.0
			velocity.z = 0.0
			_emit_prompt("", 0.0)

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay

var _pitch: float = 0.0
var _footstep_timer: float = 0.0
var _holding_target: Interactable = null
var _hold_elapsed: float = 0.0
var _hold_locked: bool = false
var _last_prompt_text: String = ""
var _last_hold_progress: float = -1.0


func _ready() -> void:
	_pitch = head.rotation.x


func _input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, deg_to_rad(-80.0), deg_to_rad(80.0))
		head.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if controls_enabled:
		var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		var move_dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
		var is_sprinting: bool = Input.is_action_pressed("sprint") and move_dir.length_squared() > 0.01
		var target_speed: float = sprint_speed if is_sprinting else walk_speed

		if move_dir.length_squared() > 0.01:
			velocity.x = move_dir.x * target_speed
			velocity.z = move_dir.z * target_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, target_speed * 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, target_speed * 10.0 * delta)

		_update_footsteps(delta, move_dir.length_squared() > 0.01, is_sprinting)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()
	_update_interaction(delta)


func _update_footsteps(delta: float, is_moving: bool, is_sprinting: bool) -> void:
	if not is_on_floor() or not is_moving:
		_footstep_timer = 0.12
		return

	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		footstep_played.emit()
		_footstep_timer = 0.33 if is_sprinting else 0.48


func _update_interaction(delta: float) -> void:
	if not controls_enabled:
		return

	if not Input.is_action_pressed("interact"):
		_hold_locked = false

	var target: Interactable = _get_ray_interactable()
	if target == null or not target.can_interact():
		_cancel_hold()
		_emit_prompt("", 0.0)
		return

	var prompt: String = target.get_prompt()
	var progress: float = 0.0

	if target.is_hold_interaction():
		if Input.is_action_pressed("interact") and not _hold_locked:
			if _holding_target != target:
				_cancel_hold()
				_holding_target = target
				_hold_elapsed = 0.0

			var duration: float = maxf(target.get_hold_duration(), 0.05)
			_hold_elapsed += delta
			progress = clampf(_hold_elapsed / duration, 0.0, 1.0)
			target.on_hold_progress(progress)

			if progress >= 1.0:
				var completed_target: Interactable = _holding_target
				_holding_target = null
				_hold_elapsed = 0.0
				_hold_locked = true
				completed_target.on_hold_complete()
				progress = 0.0
		else:
			_cancel_hold()
	else:
		_cancel_hold()
		if Input.is_action_just_pressed("interact"):
			target.interact()

	_emit_prompt(prompt, progress)


func _get_ray_interactable() -> Interactable:
	if not interact_ray.is_colliding():
		return null

	var collider: Object = interact_ray.get_collider()
	if collider is Interactable:
		return collider as Interactable
	return null


func _cancel_hold() -> void:
	if _holding_target != null:
		_holding_target.on_hold_cancel()
		_holding_target = null
		_hold_elapsed = 0.0


func _emit_prompt(text: String, hold_progress: float) -> void:
	if text != _last_prompt_text or not is_equal_approx(hold_progress, _last_hold_progress):
		_last_prompt_text = text
		_last_hold_progress = hold_progress
		interaction_prompt_changed.emit(text, hold_progress)
