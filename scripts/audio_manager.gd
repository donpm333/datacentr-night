class_name AudioManager
extends Node

const AUDIO_DIR: String = "res://assets/audio/"

const MUSIC_VOLUME_DB: float = -18.0
const AMBIENT_NORMAL_DB: float = -9.5
const AMBIENT_OUTAGE_DB: float = -36.0
const AMBIENT_FADE_DURATION: float = 0.45
const ALARM_VOLUME_DB: float = -11.0
const SFX_POOL_SIZE: int = 4

const SFX_FILES: Array[String] = [
	"alarm_alert",
	"switch_click",
	"power_up",
	"power_down",
	"door_lock_tick",
	"door_bolt_slam",
	"cooling_fix",
	"minigame_hit",
	"minigame_miss",
	"footstep",
	"server_hum",
]

var music_player: AudioStreamPlayer = null
var ambient_player: AudioStreamPlayer = null
var alarm_player: AudioStreamPlayer = null

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary[String, AudioStream] = {}
var _sfx_cursor: int = 0

var _shift_active: bool = false
var _alarm_active: bool = false
var _power_outage: bool = false
var _ambient_tween: Tween = null


func _ready() -> void:
	_load_sfx_library()

	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	music_player.volume_db = MUSIC_VOLUME_DB
	music_player.stream = _prepare_looping_stream(AUDIO_DIR + "music_main_loop.mp3")
	music_player.finished.connect(_on_music_finished)
	add_child(music_player)

	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "AmbientPlayer"
	ambient_player.volume_db = AMBIENT_NORMAL_DB
	ambient_player.stream = _prepare_looping_stream(AUDIO_DIR + "server_hum.wav")
	ambient_player.finished.connect(_on_ambient_finished)
	add_child(ambient_player)

	alarm_player = AudioStreamPlayer.new()
	alarm_player.name = "AlarmPlayer"
	alarm_player.volume_db = ALARM_VOLUME_DB
	alarm_player.stream = _prepare_looping_stream(AUDIO_DIR + "alarm_alert.wav")
	alarm_player.finished.connect(_on_alarm_finished)
	add_child(alarm_player)

	for i: int in range(SFX_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		add_child(player)
		_sfx_players.append(player)


func start_shift_audio() -> void:
	_shift_active = true
	if music_player != null and music_player.stream != null and not music_player.playing:
		music_player.volume_db = MUSIC_VOLUME_DB
		music_player.play()
	if ambient_player != null and ambient_player.stream != null:
		ambient_player.volume_db = AMBIENT_OUTAGE_DB if _power_outage else AMBIENT_NORMAL_DB
		if not ambient_player.playing:
			ambient_player.play()


func stop_shift_audio() -> void:
	_shift_active = false
	_alarm_active = false
	_kill_ambient_tween()
	if music_player != null and music_player.playing:
		music_player.stop()
	if ambient_player != null and ambient_player.playing:
		ambient_player.stop()
	if alarm_player != null and alarm_player.playing:
		alarm_player.stop()


func set_alarm_active(active: bool) -> void:
	_alarm_active = active
	if alarm_player == null:
		return
	if _alarm_active:
		if alarm_player.stream != null and not alarm_player.playing:
			alarm_player.volume_db = ALARM_VOLUME_DB
			alarm_player.play()
	else:
		if alarm_player.playing:
			alarm_player.stop()


func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	var key: String = sfx_name.trim_suffix(".wav")
	if not _sfx_streams.has(key):
		push_warning("AudioManager: unknown SFX '%s'" % sfx_name)
		return
	var stream: AudioStream = _sfx_streams[key]
	if stream == null or _sfx_players.is_empty():
		return

	var player: AudioStreamPlayer = _acquire_sfx_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(0.01, pitch_scale)
	player.play()


func set_power_outage(is_out: bool) -> void:
	_power_outage = is_out
	if ambient_player == null:
		return
	var target_db: float = AMBIENT_OUTAGE_DB if _power_outage else AMBIENT_NORMAL_DB
	_kill_ambient_tween()
	if is_inside_tree() and ambient_player.playing:
		_ambient_tween = create_tween()
		_ambient_tween.tween_property(ambient_player, "volume_db", target_db, AMBIENT_FADE_DURATION)
	else:
		ambient_player.volume_db = target_db


func _load_sfx_library() -> void:
	for sfx_name: String in SFX_FILES:
		var path: String = AUDIO_DIR + sfx_name + ".wav"
		var res: Resource = load(path)
		var stream: AudioStream = res as AudioStream
		if stream != null:
			_sfx_streams[sfx_name] = stream
		else:
			push_warning("AudioManager: failed to load '%s'" % path)


func _prepare_looping_stream(path: String) -> AudioStream:
	var res: Resource = load(path)
	var stream: AudioStream = res as AudioStream
	if stream == null:
		push_warning("AudioManager: failed to load looping stream '%s'" % path)
		return null
	if stream is AudioStreamWAV:
		var wav_copy: AudioStreamWAV = (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		if wav_copy != null:
			wav_copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav_copy.loop_begin = 0
			var bytes_per_sample: int = 2 if wav_copy.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var channels: int = 2 if wav_copy.stereo else 1
			var frame_bytes: int = bytes_per_sample * channels
			if frame_bytes > 0 and wav_copy.data.size() > 0:
				wav_copy.loop_end = int(wav_copy.data.size() / frame_bytes)
			return wav_copy
	if stream is AudioStreamMP3:
		var mp3_copy: AudioStreamMP3 = (stream as AudioStreamMP3).duplicate() as AudioStreamMP3
		if mp3_copy != null:
			mp3_copy.loop = true
			return mp3_copy
	return stream


func _acquire_sfx_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in _sfx_players:
		if not player.playing:
			return player
	var chosen: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	return chosen


func _kill_ambient_tween() -> void:
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_tween = null


func _on_music_finished() -> void:
	if _shift_active and music_player != null and music_player.stream != null:
		music_player.play()


func _on_ambient_finished() -> void:
	if _shift_active and ambient_player != null and ambient_player.stream != null:
		ambient_player.play()


func _on_alarm_finished() -> void:
	if _alarm_active and alarm_player != null and alarm_player.stream != null:
		alarm_player.play()
