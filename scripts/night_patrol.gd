class_name NightPatrol
extends Node3D

signal storm_changed(active: bool)
signal cat_sabotage()
signal rack_blackout(world_position: Vector3, duration: float)

enum Event { NONE, STORM, QUIET }

const EVENT_INTERVAL := 90.0
const STORM_LENGTH := 24.0
const QUIET_LENGTH := 18.0
const FLASH_COOLDOWN := 10.0
const TANK_CAPACITY := 6
const BUG_LIMIT := 6
const BUG_SPAWN_RATE := 1.05
const RACK_BLACKOUT_TIME := 3.5
const BUG_DAMAGE_PER_SECOND := 0.30
const MAIN_HATCH := Vector3(0, 0, -9.5)
const COOLING_HATCH := Vector3(0, 0, -18.0)
const RACK_TARGETS: Array[Vector3] = [
	Vector3(-1.82, 0, -7.0), Vector3(1.82, 0, -8.8),
	Vector3(-1.82, 0, -10.6), Vector3(1.82, 0, -10.6),
	Vector3(-1.82, 0, -12.4), Vector3(1.82, 0, -12.4),
	Vector3(-1.82, 0, -16.0), Vector3(1.82, 0, -16.0),
]
const BACK_APPROACH_CHANCE := 0.15
const RACK_BACK_X := -3.38
const SIDE_AISLE_X := -4.4
const FRONT_OF_ROW_Z := -5.8
const BACK_OF_ROW_Z := -17.5
const RACK_BACK_TARGETS: Array[Vector3] = [
	Vector3(RACK_BACK_X, 0, -7.0), Vector3(RACK_BACK_X, 0, -10.6),
	Vector3(RACK_BACK_X, 0, -12.4), Vector3(RACK_BACK_X, 0, -16.0),
]
const SUCTION_SOUND = preload("res://assets/audio/vacuum_motor.wav")
const CATCH_SOUND = preload("res://assets/audio/bug_catch.wav")
const KGEU_LOGO = preload("res://assets/textures/kgeu_logo.svg")

var _shift: ShiftManager
var _player: Player
var _light: SpotLight3D
var _overlay: PatrolHUD
var _hud: GameHUD
var _vacuum: Node3D
var _beam := MeshInstance3D.new()
var _motor: AudioStreamPlayer
var _catch_sound: AudioStreamPlayer
var _tank_visuals: Array[MeshInstance3D] = []
var _bugs: Array[DigitalBug] = []
var _first_bug: DigitalBug
var _first_bug_marker: Label3D
var _cat: NightCat
var _hatch_lights: Array[OmniLight3D] = []
var _disposal_indicator: StandardMaterial3D
var _disposal_buzzer: AudioStreamPlayer3D
var _disposal_light: OmniLight3D
var _disposal: Node3D

var _tank := 0
var _caught := 0
var _events_survived := 0
var _secrets: Array[String] = []
var _flash_remaining := 0.0
var _flash_glow := 0.0
var _spawn_delay := 4.0
var _next_event := EVENT_INTERVAL
var _event := Event.NONE
var _previous_event := Event.QUIET
var _event_end := 0.0
var _spawned := 0
var _floor_height := 0.0
var _cat_appeared := false
var _gold_appeared := false
var _jumper_explained := false
var _quiet_bus := -1
var _previous_mute := false


func setup(shift: ShiftManager, player: Player, level: Node3D, hud: GameHUD) -> void:
	_shift = shift
	_player = player
	_hud = hud
	_floor_height = level.position.y
	_light = player.camera.get_node("PersonalLight") as SpotLight3D

	_overlay = PatrolHUD.new()
	add_child(_overlay)
	_overlay.announce("ЗАЩИТИТЕ ДАТА-ЦЕНТР", "Продержитесь 5 минут и не дайте стабильности упасть до нуля.", 6.0)

	_build_world_props()
	_build_equipment()


func _physics_process(delta: float) -> void:
	if _shift == null or not _shift.is_running:
		return

	var elapsed := ShiftManager.SHIFT_DURATION - _shift.time_remaining
	var hatch_glow := 0.22 + 0.64 * (0.5 + 0.5 * sin(elapsed * TAU / 2.6))
	for hatch_light: OmniLight3D in _hatch_lights:
		hatch_light.light_energy = hatch_glow
	_update_events(elapsed)
	_update_spawns(delta, elapsed)
	_update_cat(delta, elapsed)

	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	_flash_glow = maxf(0.0, _flash_glow - delta)
	if _player.controls_enabled and Input.is_action_just_pressed("bug_flash") and _flash_remaining <= 0.0:
		_flash()
	_light.light_energy = 1.15 + _flash_glow * 12.0

	var sucking := _player.controls_enabled and Input.is_action_pressed("bug_vacuum")
	_set_suction(sucking and _tank < TANK_CAPACITY)
	_update_bugs(delta, sucking)
	_overlay.update_tools(_tank, TANK_CAPACITY, _flash_remaining, _caught, is_instance_valid(_first_bug))
	_overlay.advance(delta)


func get_stats() -> Dictionary:
	return {
		"bugs": _caught,
		"events": _events_survived,
		"secrets": _secrets.size(),
		"gold_found": _secrets.has("gold"),
	}


func stop() -> void:
	_restore_audio()
	if _event == Event.STORM:
		storm_changed.emit(false)
	_event = Event.NONE
	_set_suction(false)
	_set_disposal_ready(false)
	_overlay.visible = false
	_hud.update_patrol_markers(PackedVector3Array(), Vector3.INF, Vector3.INF)
	_vacuum.hide()
	for bug: DigitalBug in _bugs:
		bug.queue_free()
	_bugs.clear()
	if is_instance_valid(_cat):
		_cat.queue_free()


func _exit_tree() -> void:
	_restore_audio()


func _update_events(elapsed: float) -> void:
	if _event != Event.NONE and elapsed >= _event_end:
		var finished_event := _event
		_event = Event.NONE
		_events_survived += 1
		if finished_event == Event.STORM:
			storm_changed.emit(false)
			_overlay.announce("ГРОЗА УШЛА", "", 2.5)
		else:
			_restore_audio()
			for index: int in range(3):
				if _bugs.size() >= BUG_LIMIT:
					break
				_spawn_bug()
			_overlay.announce("ШУМ ВЕРНУЛСЯ", "Движение у люков", 3.0)

	if elapsed < _next_event or _event != Event.NONE:
		return

	_next_event += EVENT_INTERVAL
	_event = Event.STORM if _previous_event == Event.QUIET else Event.QUIET
	_event_end = elapsed + (STORM_LENGTH if _event == Event.STORM else QUIET_LENGTH)
	_previous_event = _event
	if _event == Event.STORM:
		storm_changed.emit(true)
		_overlay.announce("ВНИМАНИЕ: ГРОЗА", "Свет мигает. Жуки чаще выходят из люков.", 5.0)
	else:
		_quiet_bus = AudioServer.get_bus_index("Master")
		_previous_mute = AudioServer.is_bus_mute(_quiet_bus)
		AudioServer.set_bus_mute(_quiet_bus, true)
		_overlay.announce("ТИШИНА", "", 5.0)


func _restore_audio() -> void:
	if _quiet_bus < 0:
		return
	AudioServer.set_bus_mute(_quiet_bus, _previous_mute)
	_quiet_bus = -1


func _update_spawns(delta: float, elapsed: float) -> void:
	if not _gold_appeared and elapsed >= 125.0 and _bugs.size() < BUG_LIMIT:
		_gold_appeared = true
		_spawn_bug(DigitalBug.Kind.GOLD)

	_spawn_delay -= delta
	if _spawn_delay > 0.0 or _event == Event.QUIET:
		return
	var cap := clampi(3 + int(elapsed / 80.0), 3, BUG_LIMIT)
	if _event == Event.STORM:
		cap = mini(BUG_LIMIT, cap + 1)
	if _bugs.size() < cap:
		var kind := DigitalBug.Kind.COMMON
		if elapsed >= 150.0 and _spawned % 3 == 2:
			kind = DigitalBug.Kind.JUMPER
		_spawn_bug(kind)

	if _spawned < 3:
		_spawn_delay = 1.25
	elif _event == Event.STORM:
		_spawn_delay = randf_range(3.0, 5.0) / BUG_SPAWN_RATE
	else:
		_spawn_delay = randf_range(7.0, 10.0) / BUG_SPAWN_RATE


func _spawn_bug(kind: DigitalBug.Kind = DigitalBug.Kind.COMMON) -> void:
	var bug := DigitalBug.new()
	bug.kind = kind
	bug.player_body = _player.get_rid()
	var hatch := COOLING_HATCH if kind != DigitalBug.Kind.GOLD and _spawned % 2 == 1 else MAIN_HATCH
	bug.position = hatch + Vector3(randf_range(-0.4, 0.4), _floor_height, randf_range(-0.35, 0.35))
	if kind == DigitalBug.Kind.GOLD:
		bug.destination = Vector3(1.45, _floor_height, -18.6)
	else:
		var approach_from_back := _spawned >= 3 and randf() < BACK_APPROACH_CHANCE
		var racks := RACK_BACK_TARGETS if approach_from_back else RACK_TARGETS
		_route_to_rack(bug, _choose_rack(bug.position, racks))
		_spawned += 1
	add_child(bug)
	_bugs.append(bug)
	if kind == DigitalBug.Kind.COMMON and _caught == 0 and not is_instance_valid(_first_bug):
		_first_bug = bug
		_first_bug_marker = NightProps.label(bug, Vector3.UP * 0.58, "Поймайте жука", Color("#B3F5C9"))
		_first_bug_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED


func _choose_rack(from: Vector3, racks: Array[Vector3], avoid := Vector3.INF) -> Vector3:
	var occupied := {}
	for bug: DigitalBug in _bugs:
		if bug.kind != DigitalBug.Kind.GOLD:
			var rack_id := Vector2(signf(bug.destination.x), bug.destination.z)
			occupied[rack_id] = int(occupied.get(rack_id, 0)) + 1
	var best_target := Vector3.INF
	var best_score := INF
	for rack: Vector3 in racks:
		var target := rack + Vector3.UP * _floor_height
		if target == avoid:
			continue
		var rack_id := Vector2(signf(target.x), target.z)
		var score := from.distance_to(target) + 30.0 * int(occupied.get(rack_id, 0))
		if score < best_score:
			best_target = target
			best_score = score
	return best_target


func _route_to_rack(bug: DigitalBug, target: Vector3, aisle_x := 0.0) -> void:
	var route: Array[Vector3] = []
	if is_equal_approx(target.x, RACK_BACK_X):
		# The left side aisle connects to the central aisle at both ends of the row.
		if bug.position.x > -2.6:
			var row_midpoint := (FRONT_OF_ROW_Z + BACK_OF_ROW_Z) * 0.5
			var turn_z := FRONT_OF_ROW_Z if bug.position.z > row_midpoint else BACK_OF_ROW_Z
			route.append(Vector3(0.0, target.y, turn_z))
			route.append(Vector3(SIDE_AISLE_X, target.y, turn_z))
		aisle_x = SIDE_AISLE_X
	route.append(Vector3(aisle_x, target.y, target.z))
	bug.set_rack_target(target, route)


func _update_cat(delta: float, elapsed: float) -> void:
	if not _cat_appeared and elapsed >= 228.0:
		_cat_appeared = true
		_cat = NightCat.new()
		_cat.position = NightCat.ROUTE[0] + Vector3.UP * _floor_height
		add_child(_cat)
		_cat.button_pressed.connect(_on_cat_button_pressed)
	if is_instance_valid(_cat):
		_cat.advance(delta)


func _on_cat_button_pressed() -> void:
	_overlay.announce("КОТ У ПАНЕЛИ", "Кажется, он что-то нажал", 3.2)
	cat_sabotage.emit()


func _flash() -> void:
	_flash_remaining = FLASH_COOLDOWN
	_flash_glow = 0.16
	for bug: DigitalBug in _bugs:
		if _aim_hits(bug.global_position + Vector3.UP * 0.14, 8.5, 0.78):
			bug.freeze(3.0)
	if is_instance_valid(_cat):
		if _aim_hits(_cat.global_position + Vector3.UP * 0.40, 8.5, 0.78):
			_cat.scare()


func _update_bugs(delta: float, sucking: bool) -> void:
	var nozzle := _player.camera.to_global(Vector3(0.11, -0.10, -0.65))
	var player_position := to_local(_player.global_position)
	var attacks := PackedVector3Array()
	var damage := 0.0
	for index: int in range(_bugs.size() - 1, -1, -1):
		var bug := _bugs[index]
		var aim_point := bug.global_position + Vector3.UP * 0.14
		if not _jumper_explained and bug.kind == DigitalBug.Kind.JUMPER and _player.controls_enabled:
			if _player.camera.is_position_in_frustum(aim_point) and _aim_hits(aim_point, 8.5, 0.55):
				_jumper_explained = true
				_overlay.announce("ЖУК-ПРЫГУН", "Наведитесь на жука и нажмите F, чтобы оглушить его вспышкой.", 5.0)
		if sucking and _tank < TANK_CAPACITY:
			if _aim_hits(aim_point, 5.0, 0.90):
				if bug.pull_toward(nozzle, delta):
					_catch_bug(bug, index)
				continue

		bug.drop_to_floor(_floor_height)
		if bug.advance(delta, player_position):
			damage += DigitalBug.BITE_INTERVAL * BUG_DAMAGE_PER_SECOND
			if not bug.has_cut_lights:
				bug.has_cut_lights = true
				rack_blackout.emit(bug.global_position, RACK_BLACKOUT_TIME)
		if bug.gnawing:
			attacks.append(bug.global_position)
		if bug.needs_new_target:
			var racks := RACK_BACK_TARGETS if is_equal_approx(bug.destination.x, RACK_BACK_X) else RACK_TARGETS
			var target := _choose_rack(bug.position, racks, bug.destination)
			var aisle_x := -1.05 if bug.position.x > 0.0 else 1.05
			_route_to_rack(bug, target, aisle_x)

	var first_position := _first_bug.global_position if is_instance_valid(_first_bug) else Vector3.INF
	var disposal_position := _disposal.global_position if _tank == TANK_CAPACITY else Vector3.INF
	_hud.update_patrol_markers(attacks, first_position, disposal_position)
	if damage > 0.0:
		_hud.flash_stability_damage()
		_shift.damage_stability(damage)


func _catch_bug(bug: DigitalBug, index: int) -> void:
	bug.caught = true
	bug.queue_free()
	_bugs.remove_at(index)
	_tank += 1
	_caught += 1
	_tank_visuals[_tank - 1].show()
	_catch_sound.pitch_scale = randf_range(0.92, 1.16)
	_catch_sound.play()
	if _caught == 1:
		if is_instance_valid(_first_bug_marker):
			_first_bug_marker.queue_free()
		_first_bug = null
		_overlay.announce("ПЕРВЫЙ ЖУК ПОЙМАН", "Бак: %d/%d" % [_tank, TANK_CAPACITY], 2.6)
	if bug.kind == DigitalBug.Kind.GOLD:
		_find_secret("gold", "ЗОЛОТОЙ ЖУК", "Бонус к оценке смены")
	if _tank == TANK_CAPACITY:
		_set_disposal_ready(true)
		if bug.kind != DigitalBug.Kind.GOLD:
			_overlay.announce("БАК ПОЛОН", "", 2.8)


func _aim_hits(point: Vector3, reach: float, aim_threshold: float) -> bool:
	var start := _player.camera.global_position
	var offset := point - start
	if offset.length_squared() > reach * reach:
		return false
	if offset.normalized().dot(-_player.camera.global_basis.z) < aim_threshold:
		return false
	var ray := PhysicsRayQueryParameters3D.create(start, point, 1, [_player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _set_suction(active: bool) -> void:
	_beam.visible = active
	if active and not _motor.playing:
		_motor.play()
	elif not active and _motor.playing:
		_motor.stop()


func _empty_tank() -> void:
	if _tank == 0:
		_overlay.announce("БАК ПУСТ", "", 1.6)
		return
	_tank = 0
	_set_disposal_ready(false)
	for visual: MeshInstance3D in _tank_visuals:
		visual.hide()
	_overlay.announce("БАК ОПУСТОШЁН", "", 1.8)


func _set_disposal_ready(active: bool) -> void:
	_disposal_indicator.emission_energy_multiplier = 3.25 if active else 0.25
	_disposal_light.visible = active
	if active and not _disposal_buzzer.playing:
		_disposal_buzzer.play()
	elif not active:
		_disposal_buzzer.stop()


func _find_secret(id: String, title: String, detail: String) -> void:
	if _secrets.has(id):
		return
	_secrets.append(id)
	_overlay.announce(title, detail, 5.0)


func _build_world_props() -> void:
	for hatch: Vector3 in [MAIN_HATCH, COOLING_HATCH]:
		_hatch_lights.append(NightProps.build_hatch(self, hatch + Vector3.UP * _floor_height))
	_build_service_button()
	var bin := _make_pickup(Vector3(2.6, 0, -0.60), Vector3(0.78, 0.88, 0.65))
	_disposal = bin
	bin.prompt_text = "[E] — опустошить бак"
	bin.used.connect(_empty_tank)
	_disposal_indicator = NightProps.build_disposal(bin)
	_build_disposal_signal(bin)

	var note := _make_pickup(Vector3(3.24, 0, -21.30), Vector3(0.54, 0.68, 0.56))
	note.prompt_text = "[E] — прочесть записку"
	var steel := NightProps.material(Color("#292d31"), 0.7)
	var paper := NightProps.material(Color("#dfc88e"), 0.0, Color("#876f3e"))
	NightProps.box(note, Vector3(0, 0.28, 0), Vector3(0.45, 0.56, 0.46), steel)
	var sheet := NightProps.box(note, Vector3(0.02, 0.57, 0.02), Vector3(0.22, 0.014, 0.30), paper)
	sheet.rotation.y = -0.24
	note.used.connect(func() -> void:
		_find_secret("note", "ЗАПИСКА ПРЕЖНЕГО ДЕЖУРНОГО",
			"«Кот здесь числится старшим. А золотой жук — его любимчик»")
	)

	var screen := _make_pickup(Vector3(4.62, 0, -21.22), Vector3(0.65, 1.1, 0.54))
	screen.rotation.y = -PI * 0.5
	screen.prompt_text = "[E] — осмотреть монитор"
	NightProps.box(screen, Vector3(0, 0.37, 0), Vector3(0.56, 0.74, 0.42), steel)
	NightProps.box(screen, Vector3(0, 0.77, -0.02), Vector3(0.18, 0.13, 0.14), steel)
	NightProps.box(screen, Vector3(0, 0.93, 0), Vector3(0.58, 0.34, 0.24), steel)
	_add_university_display(screen)
	screen.used.connect(func() -> void:
		_find_secret(
			"university", "АРХИВ КГЭУ",
			"Ночная смена КГЭУ. Запись об инциденте найдена."
		)
	)


func _add_university_display(screen: Node3D) -> void:
	var backlight := NightProps.material(Color("#dbe5e8"))
	backlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	NightProps.box(screen, Vector3(0, 0.93, 0.125), Vector3(0.48, 0.24, 0.018), backlight)

	var logo := Sprite3D.new()
	logo.name = "KgeuLogo"
	logo.texture = KGEU_LOGO
	logo.pixel_size = 0.0030
	logo.position = Vector3(0, 0.93, 0.138)
	logo.double_sided = false
	logo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	screen.add_child(logo)


func _build_disposal_signal(bin: Node3D) -> void:
	_disposal_light = OmniLight3D.new()
	_disposal_light.position = Vector3(0, 0.70, 0.36)
	_disposal_light.light_color = Color("#52dfa7")
	_disposal_light.light_energy = 1.05
	_disposal_light.omni_range = 4.2
	_disposal_light.hide()
	bin.add_child(_disposal_light)

	_disposal_buzzer = AudioStreamPlayer3D.new()
	_disposal_buzzer.stream = _motor_loop()
	_disposal_buzzer.unit_size = 5.5
	_disposal_buzzer.max_distance = 23.0
	_disposal_buzzer.volume_db = -13.0
	_disposal_buzzer.pitch_scale = 0.55
	bin.add_child(_disposal_buzzer)


func _build_service_button() -> void:
	var housing := NightProps.material(Color("#343232"), 0.6)
	var amber := NightProps.material(Color("#a05533"), 0.35, Color("#fb793b"))
	var panel := Vector3(2.6, _floor_height + 2.38, -8.78)
	NightProps.box(self, panel, Vector3(0.35, 0.10, 0.28), housing)
	NightProps.tube(self, panel + Vector3.UP * 0.073, 0.069, 0.069, 0.055, amber)


func _make_pickup(at: Vector3, size: Vector3) -> NightPickup:
	var pickup := NightPickup.new()
	pickup.position = at + Vector3.UP * _floor_height
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.position.y = size.y * 0.5
	collision.shape = shape
	pickup.add_child(collision)
	add_child(pickup)
	return pickup


func _build_equipment() -> void:
	_vacuum = Node3D.new()
	_vacuum.position = Vector3(0.32, -0.28, -0.65)
	_vacuum.rotation = Vector3(-0.03, 0.16, -0.10)
	_vacuum.scale = Vector3.ONE * 0.86
	_player.camera.add_child(_vacuum)
	NightProps.build_vacuum(_vacuum, _beam)
	_beam.hide()
	var green := NightProps.material(Color("#75d98a"), 0.0, Color("#399a69"))
	for index: int in range(TANK_CAPACITY):
		var row := index / 2
		var point := Vector3((index % 2 - 0.5) * 0.058, 0.077, 0.10 - row * 0.068)
		var shape := NightProps.oval(_vacuum, point, Vector3(0.046, 0.039, 0.056), green)
		shape.hide()
		_tank_visuals.append(shape)

	_motor = AudioStreamPlayer.new()
	_motor.stream = _motor_loop()
	_motor.volume_db = -12.0
	add_child(_motor)
	_catch_sound = AudioStreamPlayer.new()
	_catch_sound.stream = CATCH_SOUND
	_catch_sound.volume_db = -7.0
	add_child(_catch_sound)


func _motor_loop() -> AudioStreamWAV:
	var loop := SUCTION_SOUND.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = loop.data.size() / 2
	return loop
