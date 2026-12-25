extends Node3D

@onready var shift_manager: ShiftManager = $ShiftManager
@onready var audio_manager: AudioManager = $AudioManager
@onready var player: Player = $Player
@onready var level: Node3D = $DatacenterLevel
@onready var server_lighting: ServerHallLighting = $DatacenterLevel/Lighting/ServerZones
@onready var hud: GameHUD = $UI/HUD
@onready var cooling_minigame: CoolingMinigame = $UI/CoolingMinigame
@onready var pause_menu: PauseMenu = $UI/PauseMenu
@onready var end_screen: EndScreen = $UI/EndScreen

var _control_terminal: ControlTerminal = null
var _security_door: SecurityDoor = null
var _breaker_panel: BreakerPanel = null
var _cooling_console: CoolingConsole = null
var _alarm_targets: Dictionary[int, Node3D] = {}
var _main_lights: Array[Light3D] = []
var _main_light_energies: Array[float] = []
var _emergency_lights: Array[Light3D] = []
var _alarm_beacons: Array[OmniLight3D] = []
var _beacon_pulse: float = 0.0
var _is_game_over: bool = false
var _patrol: NightPatrol
var _storm_active := false
var _storm_time := 0.0


func _ready() -> void:
	_find_level_nodes()
	_connect_signals()
	_set_power_lights(false)
	_patrol = NightPatrol.new()
	add_child(_patrol)
	_patrol.setup(shift_manager, player, level, hud)
	_patrol.storm_changed.connect(_on_storm_changed)
	_patrol.cat_sabotage.connect(shift_manager.trigger_cat_sabotage)
	_patrol.rack_blackout.connect(server_lighting.cut_at)
	_set_mouse_captured(true)
	shift_manager.start_shift()
	audio_manager.start_shift_audio()
	_update_displays()


func _process(delta: float) -> void:
	hud.update_player_map(player.global_position, player.rotation.y)
	if _storm_active:
		_storm_time += delta
		_refresh_terminal_lights()

	var alarm: bool = shift_manager.has_any_alarm()
	if alarm:
		_beacon_pulse += delta * 6.5
		var intensity: float = 0.3 + 0.7 * absf(sin(_beacon_pulse))
		for beacon: OmniLight3D in _alarm_beacons:
			beacon.visible = true
			beacon.light_energy = intensity * 2.4
	else:
		for beacon: OmniLight3D in _alarm_beacons:
			beacon.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _is_game_over:
		return
	if event.is_action_pressed("pause"):
		if cooling_minigame.call("is_open"):
			return
		_toggle_pause()


func _find_level_nodes() -> void:
	_control_terminal = level.get_node("Equipment/ControlTerminal") as ControlTerminal
	_security_door = level.get_node("Equipment/SecurityDoor") as SecurityDoor
	_breaker_panel = level.get_node("Equipment/BreakerPanel") as BreakerPanel
	_cooling_console = level.get_node("Equipment/CoolingConsole") as CoolingConsole
	_alarm_targets = {
		GameState.SabotageType.DOOR: _security_door,
		GameState.SabotageType.POWER: _breaker_panel,
		GameState.SabotageType.COOLING: _cooling_console,
	}

	var lights_node: Node = level.get_node_or_null("Lighting/MainLights")
	if lights_node != null:
		for child: Node in lights_node.get_children():
			if child is Light3D:
				var l: Light3D = child as Light3D
				_main_lights.append(l)
				_main_light_energies.append(l.light_energy)

	var emergency_node: Node = level.get_node_or_null("Lighting/EmergencyLights")
	if emergency_node != null:
		for child: Node in emergency_node.get_children():
			if child is Light3D:
				_emergency_lights.append(child as Light3D)

	var beacons_node: Node = level.get_node_or_null("Lighting/AlarmBeacons")
	if beacons_node != null:
		for child: Node in beacons_node.get_children():
			if child is OmniLight3D:
				_alarm_beacons.append(child as OmniLight3D)


func _connect_signals() -> void:
	shift_manager.sabotage_started.connect(_on_sabotage_started)
	shift_manager.sabotage_resolved.connect(_on_sabotage_resolved)
	shift_manager.state_changed.connect(_update_displays)
	shift_manager.cat_blackout_requested.connect(_on_cat_blackout)
	shift_manager.shift_ended.connect(_on_shift_ended)

	player.interaction_prompt_changed.connect(_on_prompt_changed)
	player.footstep_played.connect(_on_footstep)

	_security_door.lock_tick.connect(_on_door_lock_tick)
	_security_door.door_locked.connect(_on_door_locked)

	_breaker_panel.switch_flipped.connect(_on_switch_flipped)
	_breaker_panel.power_restored.connect(_on_power_restored)

	_cooling_console.minigame_requested.connect(_on_cooling_minigame_requested)

	cooling_minigame.connect("hit", _on_minigame_hit)
	cooling_minigame.connect("missed", _on_minigame_missed)
	cooling_minigame.connect("completed", _on_minigame_completed)
	cooling_minigame.connect("cancelled", _on_minigame_cancelled)

	pause_menu.resumed.connect(_on_pause_resumed)
	pause_menu.restart_requested.connect(_on_restart_requested)
	pause_menu.main_menu_requested.connect(_on_main_menu_requested)


func _update_displays() -> void:
	hud.update_shift(shift_manager.time_remaining, shift_manager.stability)
	hud.update_alarms(shift_manager, _alarm_targets)
	if _control_terminal != null:
		_control_terminal.update_display(shift_manager)
	audio_manager.set_alarm_active(shift_manager.has_any_alarm())


func _on_sabotage_started(type: int) -> void:
	match type:
		GameState.SabotageType.DOOR:
			_security_door.set_attack_active(true)
		GameState.SabotageType.POWER:
			_breaker_panel.set_power_outage(true)
			_set_power_lights(true)
			audio_manager.set_power_outage(true)
			audio_manager.play_sfx("power_down", 1.0)
		GameState.SabotageType.COOLING:
			_cooling_console.set_overheat_active(true)
	_update_displays()


func _on_sabotage_resolved(type: int) -> void:
	match type:
		GameState.SabotageType.DOOR:
			_security_door.set_attack_active(false)
		GameState.SabotageType.POWER:
			_set_power_lights(false)
			audio_manager.set_power_outage(false)
		GameState.SabotageType.COOLING:
			_cooling_console.set_overheat_active(false)
	_update_displays()


func _on_prompt_changed(text: String, hold_progress: float) -> void:
	hud.update_prompt(text, hold_progress)


func _on_footstep() -> void:
	audio_manager.play_sfx("footstep", -8.0, randf_range(0.92, 1.08))


func _on_door_lock_tick() -> void:
	audio_manager.play_sfx("door_lock_tick", -2.0, randf_range(0.95, 1.1))


func _on_door_locked() -> void:
	audio_manager.play_sfx("door_bolt_slam", 2.0)
	shift_manager.resolve_sabotage(int(GameState.SabotageType.DOOR))


func _on_switch_flipped() -> void:
	audio_manager.play_sfx("switch_click", 0.0, randf_range(0.95, 1.05))


func _on_power_restored() -> void:
	audio_manager.play_sfx("power_up", 1.0)
	shift_manager.resolve_sabotage(int(GameState.SabotageType.POWER))


func _on_cooling_minigame_requested() -> void:
	if _is_game_over:
		return
	player.controls_enabled = false
	_set_mouse_captured(false)
	cooling_minigame.call("open")


func _on_minigame_hit() -> void:
	audio_manager.play_sfx("minigame_hit", -1.0)


func _on_minigame_missed() -> void:
	audio_manager.play_sfx("minigame_miss", -1.0)


func _on_minigame_completed() -> void:
	audio_manager.play_sfx("cooling_fix", 1.0)
	player.controls_enabled = true
	_set_mouse_captured(true)
	shift_manager.resolve_sabotage(int(GameState.SabotageType.COOLING))


func _on_minigame_cancelled() -> void:
	player.controls_enabled = true
	_set_mouse_captured(true)


func _on_shift_ended(victory: bool, reason: String, stats: Dictionary) -> void:
	_is_game_over = true
	stats.merge(_patrol.get_stats())
	_patrol.stop()
	if cooling_minigame.call("is_open"):
		cooling_minigame.call("close")
	player.controls_enabled = false
	audio_manager.set_alarm_active(false)
	audio_manager.stop_shift_audio()
	_set_mouse_captured(false)
	end_screen.call("show_result", victory, reason, stats)


func _toggle_pause() -> void:
	var paused: bool = not get_tree().paused
	get_tree().paused = paused
	pause_menu.visible = paused
	player.controls_enabled = not paused
	_set_mouse_captured(not paused)


func _on_pause_resumed() -> void:
	get_tree().paused = false
	pause_menu.visible = false
	player.controls_enabled = true
	_set_mouse_captured(true)


func _on_restart_requested() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_main_menu_requested() -> void:
	get_tree().paused = false
	_set_mouse_captured(false)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _set_power_lights(is_out: bool) -> void:
	for light: Light3D in _emergency_lights:
		light.visible = is_out
	for index: int in range(_main_lights.size()):
		var intensity := 0.05 if is_out else 1.0
		_main_lights[index].light_energy = _main_light_energies[index] * intensity
	server_lighting.set_power_out(is_out)


func _on_storm_changed(active: bool) -> void:
	_storm_active = active
	_storm_time = 0.0
	server_lighting.set_storm(active)
	_refresh_terminal_lights()


func _on_cat_blackout(duration: float) -> void:
	var panel := level.to_global(Vector3(2.6, 2.4, -8.78))
	server_lighting.cut_at(panel, duration)


func _refresh_terminal_lights() -> void:
	if _control_terminal != null:
		var display_on := not _storm_active or fposmod(_storm_time, 2.8) >= 0.38
		_control_terminal.screen_mesh.visible = display_on
		_control_terminal.screen_light.visible = display_on
	if _cooling_console != null:
		var display_on := not _storm_active or fposmod(_storm_time - 5.6, 8.4) >= 0.48
		_cooling_console.status_strip.visible = display_on
		_cooling_console.status_light.visible = display_on


func _set_mouse_captured(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
