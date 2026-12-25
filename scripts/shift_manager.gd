class_name ShiftManager
extends Node

const SHIFT_DURATION: float = 300.0
const MAX_STABILITY: float = 100.0

const DOOR_MAX_TIME: float = 46.0
const POWER_MAX_TIME: float = 55.0
const COOLING_MAX_TIME: float = 55.0

const DRAIN_NORMAL: float = 0.5
const DRAIN_OVERDUE: float = 1.5

const FIRST_ATTACK_DELAY: float = 30.0
const ALARM_INTERVAL_MIN: float = 25.0
const ALARM_INTERVAL_MAX: float = 37.5
const DOOR_BREACH_DAMAGE: float = 25.0
const CAT_PENALTY_SECONDS: float = 10.0

signal sabotage_started(type: int)
signal sabotage_resolved(type: int)
signal shift_ended(victory: bool, reason: String, stats: Dictionary)
signal state_changed()
signal cat_blackout_requested(duration: float)

var time_remaining: float = SHIFT_DURATION
var stability: float = MAX_STABILITY
var is_running: bool = false
var resolved_count: int = 0
var active_sabotages: Dictionary = {}

var _spawn_timer: float = FIRST_ATTACK_DELAY
var _last_sabotage_type: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func start_shift() -> void:
	time_remaining = SHIFT_DURATION
	stability = MAX_STABILITY
	resolved_count = 0
	active_sabotages.clear()
	_spawn_timer = FIRST_ATTACK_DELAY
	_last_sabotage_type = -1
	is_running = true
	state_changed.emit()


func _process(delta: float) -> void:
	if not is_running:
		return

	time_remaining = maxf(0.0, time_remaining - delta)

	var active_keys: Array = active_sabotages.keys()
	for key_var: Variant in active_keys:
		var sabotage_type: int = int(key_var)
		var entry: Dictionary = active_sabotages[sabotage_type]
		var time_left: float = float(entry.get("time_left", 0.0)) - delta

		if sabotage_type == int(GameState.SabotageType.DOOR):
			entry["time_left"] = maxf(0.0, time_left)
			if time_left <= 0.0:
				active_sabotages.erase(sabotage_type)
				sabotage_resolved.emit(sabotage_type)
				stability = maxf(0.0, stability - DOOR_BREACH_DAMAGE)
		else:
			if time_left <= 0.0:
				entry["time_left"] = 0.0
				entry["overdue"] = true
				stability = maxf(0.0, stability - DRAIN_OVERDUE * delta)
			else:
				entry["time_left"] = time_left
				stability = maxf(0.0, stability - DRAIN_NORMAL * delta)

	if stability <= 0.0:
		_finish_shift(false, "Критическая потеря стабильности дата-центра")
		return

	if time_remaining <= 0.0:
		_finish_shift(true, "Ночная смена успешно завершена")
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		if active_sabotages.size() < _active_alarm_limit():
			_spawn_random_sabotage()
			_spawn_timer = _rng.randf_range(ALARM_INTERVAL_MIN, ALARM_INTERVAL_MAX)
		else:
			_spawn_timer = 4.0

	state_changed.emit()


func resolve_sabotage(type: int) -> void:
	if not is_running:
		return
	if not active_sabotages.has(type):
		return

	active_sabotages.erase(type)
	resolved_count += 1
	sabotage_resolved.emit(type)
	state_changed.emit()


func is_sabotage_active(type: int) -> bool:
	return active_sabotages.has(type)


func has_any_alarm() -> bool:
	return not active_sabotages.is_empty()


func get_sabotage_time_left(type: int) -> float:
	if not active_sabotages.has(type):
		return 0.0
	var entry: Dictionary = active_sabotages[type]
	return float(entry.get("time_left", 0.0))


func get_stats() -> Dictionary:
	return {
		"time_survived": SHIFT_DURATION - time_remaining,
		"time_remaining": time_remaining,
		"stability": stability,
		"resolved": resolved_count,
	}


func damage_stability(amount: float) -> void:
	if not is_running:
		return
	stability = maxf(0.0, stability - amount)
	if stability <= 0.0:
		_finish_shift(false, "Жуки вывели серверы из строя")


func trigger_cat_sabotage() -> void:
	if not is_running:
		return
	if active_sabotages.is_empty():
		cat_blackout_requested.emit(CAT_PENALTY_SECONDS)
		return

	if active_sabotages.size() < _active_alarm_limit():
		var targets: Array[int] = [GameState.SabotageType.POWER, GameState.SabotageType.COOLING]
		if _rng.randf() < 0.5:
			targets.reverse()
		for type: int in targets:
			if not active_sabotages.has(type):
				_start_sabotage(type)
				return

	var soonest := INF
	var target := -1
	for type: int in active_sabotages:
		var remaining := get_sabotage_time_left(type)
		if remaining > 0.0 and remaining < soonest:
			soonest = remaining
			target = type
	if target == -1:
		cat_blackout_requested.emit(CAT_PENALTY_SECONDS)
		return
	active_sabotages[target]["time_left"] = maxf(0.0, soonest - CAT_PENALTY_SECONDS)
	state_changed.emit()


func _active_alarm_limit() -> int:
	return 2 if time_remaining < SHIFT_DURATION * 0.5 else 1


func _spawn_random_sabotage() -> bool:
	var candidates: Array[int] = []
	var all_types: Array[int] = [
		int(GameState.SabotageType.DOOR),
		int(GameState.SabotageType.POWER),
		int(GameState.SabotageType.COOLING),
	]

	for sabotage_type: int in all_types:
		if not active_sabotages.has(sabotage_type):
			candidates.append(sabotage_type)

	if candidates.is_empty():
		return false

	var filtered: Array[int] = []
	for sabotage_type: int in candidates:
		if sabotage_type != _last_sabotage_type:
			filtered.append(sabotage_type)

	var pool: Array[int] = filtered if not filtered.is_empty() else candidates
	var chosen_index: int = _rng.randi_range(0, pool.size() - 1)
	var chosen_type: int = pool[chosen_index]
	_start_sabotage(chosen_type)
	return true


func _start_sabotage(type: int) -> void:
	var max_time: float = _get_max_time(type)
	active_sabotages[type] = {
		"time_left": max_time,
		"max_time": max_time,
		"overdue": false,
	}
	_last_sabotage_type = type
	sabotage_started.emit(type)


func _get_max_time(type: int) -> float:
	match type:
		GameState.SabotageType.DOOR:
			return DOOR_MAX_TIME
		GameState.SabotageType.POWER:
			return POWER_MAX_TIME
		GameState.SabotageType.COOLING:
			return COOLING_MAX_TIME
	return 45.0


func _finish_shift(victory: bool, reason: String) -> void:
	is_running = false
	var stats: Dictionary = get_stats()
	var time_survived: float = float(stats.get("time_survived", 0.0))
	GameState.record_run(victory, stability, resolved_count, time_survived)
	state_changed.emit()
	shift_ended.emit(victory, reason, stats)
