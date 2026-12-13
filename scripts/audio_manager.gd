extends Node

const MUSIC_TRACKS := {
	"vinata": "res://assets/audio/music_vinata.ogg",
	"flight": "res://assets/audio/music_flight.ogg",
	"colossus": "res://assets/audio/music_colossus.ogg",
	"mountain": "res://assets/audio/music_mountain.ogg",
}

const SFX_PATHS := {
	"wingbeat": "res://assets/audio/sfx_wingbeat.wav",
	"dive_whoosh": "res://assets/audio/sfx_dive_whoosh.wav",
	"tempest_gust": "res://assets/audio/sfx_tempest_gust.wav",
	"colossus_roar": "res://assets/audio/sfx_colossus_roar.wav",
	"water_splash": "res://assets/audio/sfx_water_splash.wav",
	"impact_armor": "res://assets/audio/sfx_impact_armor.wav",
	"impact_strike": "res://assets/audio/sfx_impact_strike.wav",
	"awaken": "res://assets/audio/sfx_awaken.wav",
	"pickup": "res://assets/audio/sfx_pickup.wav",
	"ui_advance": "res://assets/audio/sfx_ui_advance.wav",
	"stone_slam": "res://assets/audio/sfx_stone_slam.wav",
	"stone_shatter": "res://assets/audio/sfx_stone_shatter.wav",
	"momentum_boom": "res://assets/audio/sfx_momentum_boom.wav",
}

const EFFECTS_HEADROOM_DB := -4.0
const EFFECT_REPEAT_MS := 85
const WINGBEAT_REPEAT_MS := 180

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _current_track: String = ""
var _pending_track: String = ""
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _fade_tween: Tween
var _last_played_ms: Dictionary = {}
var _effects_bus: int
var _save_volume_timer: Timer
var _music_volume_db: float = -7.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	_music_a.bus = &"Music"
	_music_b.bus = &"Music"
	_music_a.volume_db = _music_volume_db
	_music_b.volume_db = -80.0
	add_child(_music_a)
	add_child(_music_b)
	_active_music = _music_a

	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = &"Effects"
		add_child(p)
		_sfx_players.append(p)
	_effects_bus = AudioServer.get_bus_index(&"Effects")
	_save_volume_timer = Timer.new()
	_save_volume_timer.one_shot = true
	_save_volume_timer.wait_time = 0.35
	_save_volume_timer.timeout.connect(GameState.save_progress_async)
	add_child(_save_volume_timer)
	GameState.audio_preferences_loaded.connect(_apply_preferences)
	_apply_preferences()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed() and not GameState.muted:
			if _pending_track != "" and (_active_music == null or not _active_music.playing):
				_start_track_now(_pending_track, 0.8)


func play_music(track_name: String, fade_duration: float = 1.4) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if track_name == _current_track and _active_music != null and _active_music.playing:
		return
	_pending_track = track_name
	_current_track = track_name
	call_deferred("_deferred_play_music", track_name, fade_duration)


func _deferred_play_music(track_name: String, fade_duration: float) -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _current_track != track_name:
		return
	_start_track_now(track_name, fade_duration)


func _start_track_now(track_name: String, fade_duration: float) -> void:
	if not MUSIC_TRACKS.has(track_name):
		return
	var stream: AudioStream = _music_cache.get(track_name)
	if stream == null:
		stream = load(MUSIC_TRACKS[track_name])
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		_music_cache[track_name] = stream
	if stream == null:
		return

	var next_player := _music_b if _active_music == _music_a else _music_a
	var prev_player := _active_music
	next_player.stream = stream
	next_player.volume_db = -40.0 if fade_duration > 0.05 else _music_volume_db
	next_player.play()
	_active_music = next_player

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if fade_duration > 0.05:
		_fade_tween = create_tween()
		_fade_tween.set_parallel(true)
		_fade_tween.tween_property(next_player, "volume_db", _music_volume_db, fade_duration)
		if prev_player.playing:
			_fade_tween.tween_property(prev_player, "volume_db", -50.0, fade_duration)
			_fade_tween.chain().tween_callback(prev_player.stop)


func fade_to_silence(duration: float = 1.6) -> void:
	_current_track = ""
	_pending_track = ""
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	if _music_a.playing:
		_fade_tween.tween_property(_music_a, "volume_db", -55.0, duration)
	if _music_b.playing:
		_fade_tween.tween_property(_music_b, "volume_db", -55.0, duration)
	_fade_tween.chain().tween_callback(func() -> void:
		_music_a.stop()
		_music_b.stop()
	)


func play_sfx(sfx_name: String, volume_db: float = -2.0, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless" or GameState.muted or GameState.effects_volume <= 0.0 or not SFX_PATHS.has(sfx_name):
		return
	var now := Time.get_ticks_msec()
	var gap := WINGBEAT_REPEAT_MS if sfx_name == "wingbeat" else EFFECT_REPEAT_MS
	if now - int(_last_played_ms.get(sfx_name, -gap)) < gap:
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name)
	if stream == null:
		stream = load(SFX_PATHS[sfx_name])
		_sfx_cache[sfx_name] = stream
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = minf(volume_db, 0.0)
			p.pitch_scale = pitch_scale
			p.play()
			_last_played_ms[sfx_name] = now
			return


func set_muted(muted: bool) -> void:
	GameState.muted = muted
	AudioServer.set_bus_mute(0, muted)
	_save_volume_timer.start()


func set_effects_volume(value: float) -> void:
	GameState.effects_volume = clampf(value, 0.0, 1.0)
	_apply_effects_volume()
	_save_volume_timer.start()


func _apply_preferences() -> void:
	AudioServer.set_bus_mute(0, GameState.muted)
	_apply_effects_volume()


func _apply_effects_volume() -> void:
	var gain := GameState.effects_volume * GameState.effects_volume
	AudioServer.set_bus_mute(_effects_bus, gain == 0.0)
	AudioServer.set_bus_volume_db(_effects_bus, EFFECTS_HEADROOM_DB + linear_to_db(maxf(gain, 0.0001)))
