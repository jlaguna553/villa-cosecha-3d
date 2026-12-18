extends Node

var _players: Array[AudioStreamPlayer] = []
var _idx: int = 0
var muted: bool = false

func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

func play_sfx(kind: String) -> void:
	if muted:
		return
	var stream := _make_tone(kind)
	if stream == null:
		return
	var p := _players[_idx]
	_idx = (_idx + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()

func _make_tone(kind: String) -> AudioStreamWAV:
	var sr := 16000
	var dur := 0.14
	var f0 := 520.0
	var f1 := 760.0
	match kind:
		"plant":   dur = 0.12; f0 = 320.0; f1 = 460.0
		"water":   dur = 0.18; f0 = 420.0; f1 = 680.0
		"harvest": dur = 0.20; f0 = 580.0; f1 = 920.0
		"coin":    dur = 0.22; f0 = 880.0; f1 = 1320.0
		"build":   dur = 0.18; f0 = 240.0; f1 = 360.0
		"hit":     dur = 0.12; f0 = 220.0; f1 = 110.0
		"crit":    dur = 0.24; f0 = 660.0; f1 = 1180.0
		"boss":    dur = 0.45; f0 = 140.0; f1 = 90.0
		"fanfare": dur = 0.36; f0 = 523.0; f1 = 1046.0
		_:         dur = 0.08; f0 = 540.0; f1 = 420.0

	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var u := float(i) / float(n)
		var freq := lerpf(f0, f1, u)
		var env := sin(u * PI) * exp(-u * 2.5)
		var sample := int(clampf(sin(TAU * freq * t) * env * 0.65, -1.0, 1.0) * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav
