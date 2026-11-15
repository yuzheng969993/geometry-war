extends Node

# 程序化音效：启动时合成几段短促的扫频 + 噪声，不依赖任何音频文件。
# 用法：Sfx.play("shoot")

const RATE := 22050
const VOICES := 16
const SoundLib := preload("res://scripts/library/sound_library.gd")

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cursor := 0
var _music: AudioStreamPlayer = null
var _music_target := -20.0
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
	# 技能差异化 cue（playtest #8）：由 SoundLibrary 合成，与画廊同源。
	# LIBRARY V1：新增/更戏剧化的 cue 直接由 SoundLibrary 实时合成，
	# 复用 Sfx 的 16 声部池，画廊和游戏听到的是同一份合成器代码。
	for id in ["sk_lance", "sk_nova", "sk_tesla", "sk_missile", "sk_mine",
			"sk_dash", "sk_flame", "sk_chrono", "ui_move", "ui_confirm",
			"ui_back", "boss_phase", "last_stand"]:
		_streams[id] = SoundLib.render(id)
	_ready_music()


func _ready_music() -> void:
	if "--nomusic" in OS.get_cmdline_user_args():
		return
	_music = AudioStreamPlayer.new()
	_music.stream = _build_music()
	_music.volume_db = -22.0
	add_child(_music)
	_music.play()


func set_music_intensity(k: float) -> void:
	# 倍率越高，鼓点越响、音高略微上抬
	if _music == null:
		return
	var kk := clampf(k, 0.0, 1.0)
	_music_target = -22.0 + 9.0 * kk
	_music.volume_db = lerpf(_music.volume_db, _music_target, 0.05)
	_music.pitch_scale = lerpf(_music.pitch_scale, 1.0 + 0.05 * kk, 0.05)


func _build_music() -> AudioStreamWAV:
	# 8 秒循环：120BPM、4 小节，低频脉冲 + 三角波琶音 + 极轻噪声 hi-hat
	var dur := 8.0
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var roots := [55.0, 65.41, 49.0, 43.65]      # A1 C2 G1 F1
	var arp := [220.0, 261.63, 329.63, 261.63]   # A3 C4 E4 C4
	var beat := 0.5
	for i in n:
		var t := float(i) / float(RATE)
		var bar := int(t / 2.0) % 4
		var ph := fmod(t, beat)
		# 低音：每拍一个衰减正弦 + 轻微方波
		var env := exp(-ph * 7.0)
		var low := sin(TAU * roots[bar] * t) * 0.55 + sin(TAU * roots[bar] * 2.0 * t) * 0.18
		var s := low * env * 0.5
		# 琶音：八分音符，三角波近似
		var step := int(t / (beat * 0.5)) % 4
		var aph := fmod(t, beat * 0.5)
		var aenv := exp(-aph * 11.0)
		var tri := 2.0 * absf(2.0 * fmod(t * arp[step], 1.0) - 1.0) - 1.0
		s += tri * aenv * 0.10
		# hi-hat：八分音符的短噪声
		if aph < 0.02:
			s += _rng.randf_range(-1.0, 1.0) * (1.0 - aph / 0.02) * 0.05
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xff
		data[i * 2 + 1] = (v >> 8) & 0xff
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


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
