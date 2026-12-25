class_name ProceduralBgm
extends Node

const SAMPLE_RATE: int = 16000

static var _track_cache: Dictionary = {}
var _player: AudioStreamPlayer = null
var _current_track: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.volume_db = -17.0
	add_child(_player)


func play_track(track_name: String) -> void:
	if track_name.is_empty():
		return
	_current_track = track_name
	if not _track_cache.has(track_name):
		_track_cache[track_name] = _synth_track(track_name)
	var stream := _track_cache[track_name] as AudioStreamWAV
	if _player != null and stream != null:
		if _player.stream != stream:
			_player.stream = stream
		sync_mute()


func sync_mute() -> void:
	if _player == null:
		return
	if GameState.is_sfx_muted():
		_player.stop()
	elif _player.stream != null and not _player.playing:
		_player.play()


static func has_track_cached(track_name: String) -> bool:
	return _track_cache.has(track_name)


func _synth_track(track_name: String) -> AudioStreamWAV:
	# D-minor Dark Fantasy 16-bit chiptune loops (zero external copyright)
	var step_sec: float = 0.28
	var melody := []
	var bass := []
	if track_name == "hall":
		step_sec = 0.36
		melody = [293.66, 349.23, 440.0, 349.23, 261.63, 329.63, 392.0, 329.63]
		bass = [146.83, 146.83, 110.0, 110.0, 130.81, 130.81, 110.0, 110.0]
	elif track_name == "boss":
		step_sec = 0.16
		melody = [293.66, 440.0, 466.16, 440.0, 349.23, 329.63, 293.66, 277.18, 293.66, 523.25, 466.16, 440.0, 392.0, 349.23, 329.63, 220.0]
		bass = [146.83, 146.83, 146.83, 116.54, 130.81, 130.81, 110.0, 110.0, 146.83, 146.83, 116.54, 116.54, 98.0, 98.0, 110.0, 110.0]
	else:  # "combat"
		step_sec = 0.21
		melody = [293.66, 349.23, 440.0, 392.0, 349.23, 329.63, 293.66, 220.0]
		bass = [146.83, 146.83, 116.54, 116.54, 130.81, 130.81, 110.0, 110.0]

	var total_sec: float = step_sec * float(melody.size())
	var count: int = maxi(1, int(SAMPLE_RATE * total_sec))
	var data := PackedByteArray()
	data.resize(count * 2)
	var p1: float = 0.0
	var p2: float = 0.0

	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var step_i: int = mini(melody.size() - 1, int(t / step_sec))
		var local_t: float = fmod(t, step_sec) / step_sec
		var f_lead: float = float(melody[step_i])
		var f_bass: float = float(bass[step_i])
		p1 += TAU * f_lead / float(SAMPLE_RATE)
		p2 += TAU * f_bass / float(SAMPLE_RATE)
		var lead_w: float = 0.35 if sin(p1) >= 0.0 else -0.35
		if track_name == "hall":
			lead_w = sin(p1) * 0.45
		var bass_w: float = sin(p2) * 0.42
		var env: float = minf(1.0, local_t * 14.0) * (0.45 + 0.55 * (1.0 - local_t))
		var sample: float = (lead_w * env * 0.65) + (bass_w * 0.6)
		var pcm: int = clampi(int(sample * 24000.0), -32767, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav
