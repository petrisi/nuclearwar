extends Node
## Autoload NWAudio: retro SFX playback (our own synthesized 8-bit Amiga-style samples).
## Pool of players so overlapping events (impacts, screams) don't cut each other off.

const SFX := [
	"click", "confirm", "cancel", "beep", "build", "build_fail", "ready", "load",
	"launch", "explosion", "explosion_big", "intercept", "defense", "propaganda",
	"backfire", "fizzle", "scream", "laugh", "eliminate", "fanfare", "earth_boom", "disaster",
]

var _streams := {}
var _pool: Array = []
var _music: AudioStreamPlayer


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return  # no audio device: skip streams/players entirely (selftest runs)
	for n in SFX:
		var st := load("res://assets/sfx/%s.wav" % n) as AudioStream
		if st:
			_streams[n] = st
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	var m := load("res://assets/music/title_march.wav") as AudioStreamWAV
	if m:
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = int(m.get_length() * m.mix_rate)
		_music.stream = m
		_music.volume_db = -8.0
	get_tree().root.tree_exiting.connect(_shutdown)


func _shutdown() -> void:
	stop_all()


func stop_all() -> void:
	for p in _pool:
		p.stop()
		p.stream = null
	if _music != null:
		_music.stop()
		_music.stream = null
	_streams.clear()


func play(n: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(n):
		return
	var p: AudioStreamPlayer = null
	for cand in _pool:
		if not cand.playing:
			p = cand
			break
	if p == null:
		p = _pool[0]
	p.stream = _streams[n]
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()


func music(on: bool) -> void:
	if _music == null:
		return
	if on and not _music.playing:
		_music.play()
	elif not on:
		_music.stop()