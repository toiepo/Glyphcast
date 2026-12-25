class_name ProceduralSfx
extends Node

const SAMPLE_RATE: int = 22050

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _lowpass_idx: int = -1
var _lowpass_effect: AudioEffectLowPassFilter = null


func _ready() -> void:
	_ensure_lowpass()
	for _i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_streams["step"] = _synth_tone(520.0, 740.0, 0.07, false)
	_streams["crack"] = _synth_tone(180.0, 85.0, 0.14, true)
	_streams["cast"] = _synth_tone(240.0, 90.0, 0.22, true)
	_streams["perfect"] = _synth_tone(760.0, 1180.0, 0.18, false)
	_streams["fizzle"] = _synth_tone(160.0, 70.0, 0.18, true)
	_streams["parry"] = _synth_tone(920.0, 620.0, 0.12, false)
	_streams["enter"] = _synth_tone(320.0, 140.0, 0.09, false)
	_streams["coin"] = _synth_tone(880.0, 1320.0, 0.09, false)
	_streams["heal"] = _synth_tone(520.0, 880.0, 0.2, false)
	_streams["boss_warn"] = _synth_tone(210.0, 85.0, 0.36, true)
	_streams["combo"] = _synth_tone(640.0, 980.0, 0.12, false)


func _ensure_lowpass() -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	for i in range(AudioServer.get_bus_effect_count(bus_idx)):
		var fx := AudioServer.get_bus_effect(bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_lowpass_idx = i
			_lowpass_effect = fx as AudioEffectLowPassFilter
			return
	_lowpass_effect = AudioEffectLowPassFilter.new()
	_lowpass_effect.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(bus_idx, _lowpass_effect)
	_lowpass_idx = AudioServer.get_bus_effect_count(bus_idx) - 1
	AudioServer.set_bus_effect_enabled(bus_idx, _lowpass_idx, false)


func set_lowpass(active: bool) -> void:
	if _lowpass_idx < 0 or _lowpass_effect == null:
		return
	var bus_idx: int = AudioServer.get_bus_index("Master")
	_lowpass_effect.cutoff_hz = 800.0 if active else 20000.0
	AudioServer.set_bus_effect_enabled(bus_idx, _lowpass_idx, active)


func play(sfx_name: String, pitch: float = 1.0) -> void:
	if GameState.is_sfx_muted():
		return
	if not _streams.has(sfx_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sfx_name]
			p.pitch_scale = pitch
			p.play()
			return
	_players[0].stream = _streams[sfx_name]
	_players[0].pitch_scale = pitch
	_players[0].play()


func _synth_tone(freq_start: float, freq_end: float, duration: float, add_noise: bool) -> AudioStreamWAV:
	var count: int = maxi(1, int(SAMPLE_RATE * duration))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sample: float = sin(phase) * 0.6
		if add_noise:
			sample += randf_range(-0.35, 0.35)
		var env: float = (1.0 - t) * minf(1.0, t * 18.0)
		var pcm: int = clampi(int(sample * env * 28000.0), -32767, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
