extends Node

# 程序化音效：启动时合成几段短促的扫频 + 噪声，不依赖任何音频文件。
# 用法：Sfx.play("shoot")

const RATE := 22050
const VOICES := 16

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cursor := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261106
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)

	_streams["shoot"] = _tone(1400.0, 780.0, 0.055, 0.16, 0.05)
	_streams["hit"] = _tone(520.0, 260.0, 0.055, 0.18, 0.35)
	_streams["explode"] = _tone(220.0, 70.0, 0.22, 0.30, 0.70)
	_streams["wave"] = _tone(600.0, 1500.0, 0.28, 0.20, 0.0)
	_streams["death"] = _tone(340.0, 50.0, 0.55, 0.35, 0.45)
	_streams["gameover"] = _tone(260.0, 45.0, 1.10, 0.35, 0.25)
	_streams["pickup"] = _tone(900.0, 1600.0, 0.12, 0.20, 0.0)
	_streams["shield"] = _tone(320.0, 640.0, 0.16, 0.22, 0.15)
	_streams["laser"] = _tone(1500.0, 260.0, 0.30, 0.22, 0.25)
	_streams["missile"] = _tone(980.0, 320.0, 0.13, 0.15, 0.35)
	_streams["mine"] = _tone(200.0, 110.0, 0.09, 0.15, 0.55)
	_streams["well"] = _tone(85.0, 340.0, 0.36, 0.16, 0.22)


func play(sound: String, pitch := 1.0) -> void:
	if not _streams.has(sound):
		return
	var p := _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.play()


func _tone(f0: float, f1: float, dur: float, vol: float, noise: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var k := float(i) / float(maxi(n, 1))
		var f := lerpf(f0, f1, k)
		phase += TAU * f / float(RATE)
		var env := pow(1.0 - k, 2.0)
		var s := sin(phase) * (1.0 - noise)
		s += _rng.randf_range(-1.0, 1.0) * noise
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xff
		data[i * 2 + 1] = (v >> 8) & 0xff
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
