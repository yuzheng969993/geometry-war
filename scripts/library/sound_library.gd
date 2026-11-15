class_name SoundLibrary
extends RefCounted

## Code-only sound library: every cue is synthesized in real time into a
## 16-bit mono AudioStreamWAV (no wav/mp3 assets). Streams are cached by
## id + seed, so repeated playbacks share one buffer.
##
## Used by the asset gallery and by the game (via a thin Sfx bridge).

const RATE := 22050
const TRI_SCALE := 0.6366197723675814  # 2 / PI

## Internal definition table. Every entry carries the public spec keys plus
## name/use for the catalog. "layers" is an optional second/third oscillator
## for dramatic cues (boss_phase / last_stand).
const DEFS := {
	"shoot": {
		"name": "Shoot", "wave": "square",
		"f0": 1500.0, "f1": 760.0, "dur": 0.055, "vol": 0.16,
		"noise": 0.10, "attack": 0.001, "release": 0.048,
		"pitch_jitter": 0.05, "use": "Player and drone fire",
	},
	"hit": {
		"name": "Hit", "wave": "mixed",
		"f0": 640.0, "f1": 220.0, "dur": 0.060, "vol": 0.18,
		"noise": 0.55, "attack": 0.001, "release": 0.054,
		"pitch_jitter": 0.08, "use": "Bullet and contact impacts",
	},
	"explode": {
		"name": "Explosion", "wave": "mixed",
		"f0": 190.0, "f1": 52.0, "dur": 0.300, "vol": 0.30,
		"noise": 0.75, "attack": 0.003, "release": 0.280,
		"pitch_jitter": 0.10, "use": "Enemy and player explosions",
	},
	"wave": {
		"name": "Wave Clear", "wave": "sine",
		"f0": 480.0, "f1": 1500.0, "dur": 0.300, "vol": 0.18,
		"noise": 0.04, "attack": 0.012, "release": 0.240,
		"pitch_jitter": 0.0, "use": "Wave cleared",
	},
	"pickup": {
		"name": "Pickup", "wave": "sine",
		"f0": 880.0, "f1": 1760.0, "dur": 0.120, "vol": 0.18,
		"noise": 0.0, "attack": 0.002, "release": 0.070,
		"pitch_jitter": 0.02, "use": "Pickup collected",
	},
	"shield": {
		"name": "Shield", "wave": "triangle",
		"f0": 300.0, "f1": 620.0, "dur": 0.180, "vol": 0.20,
		"noise": 0.10, "attack": 0.008, "release": 0.150,
		"pitch_jitter": 0.03, "use": "Shield absorb / break",
	},
	"laser": {
		"name": "Laser", "wave": "square",
		"f0": 1600.0, "f1": 260.0, "dur": 0.340, "vol": 0.20,
		"noise": 0.15, "attack": 0.002, "release": 0.300,
		"pitch_jitter": 0.02, "use": "Beam weapon",
	},
	"missile": {
		"name": "Missile", "wave": "mixed",
		"f0": 1000.0, "f1": 280.0, "dur": 0.160, "vol": 0.16,
		"noise": 0.45, "attack": 0.006, "release": 0.140,
		"pitch_jitter": 0.06, "use": "Missile launch",
	},
	"mine": {
		"name": "Mine", "wave": "square",
		"f0": 240.0, "f1": 90.0, "dur": 0.100, "vol": 0.16,
		"noise": 0.55, "attack": 0.001, "release": 0.090,
		"pitch_jitter": 0.08, "use": "Mine detonation",
	},
	"well": {
		"name": "Gravity Well", "wave": "sine",
		"f0": 70.0, "f1": 320.0, "dur": 0.400, "vol": 0.18,
		"noise": 0.18, "attack": 0.020, "release": 0.330,
		"pitch_jitter": 0.02, "use": "Gravity well pulse",
	},
	# —— 技能差异化音效（playtest #8）：每个主动技能一个可辨识的 cue ——
	"sk_lance": {
		"name": "Skill Lance", "wave": "square",
		"f0": 2200.0, "f1": 180.0, "dur": 0.420, "vol": 0.22,
		"noise": 0.08, "attack": 0.002, "release": 0.380,
		"pitch_jitter": 0.0, "use": "光矛：高音俯冲，一道从天而降",
	},
	"sk_nova": {
		"name": "Skill Nova", "wave": "sine",
		"f0": 180.0, "f1": 1400.0, "dur": 0.500, "vol": 0.24,
		"noise": 0.05, "attack": 0.008, "release": 0.420,
		"pitch_jitter": 0.0, "use": "新星：低频上扬爆发，环形扩散",
	},
	"sk_tesla": {
		"name": "Skill Tesla", "wave": "mixed",
		"f0": 1200.0, "f1": 900.0, "dur": 0.120, "vol": 0.20,
		"noise": 0.72, "attack": 0.001, "release": 0.100,
		"pitch_jitter": 0.28, "use": "电弧：高频噪声滋滋声，短促锐利",
	},
	"sk_missile": {
		"name": "Skill Missile", "wave": "mixed",
		"f0": 420.0, "f1": 1100.0, "dur": 0.280, "vol": 0.20,
		"noise": 0.30, "attack": 0.012, "release": 0.220,
		"pitch_jitter": 0.05, "use": "导弹：升调排气 + 噪声推进",
	},
	"sk_mine": {
		"name": "Skill Mine", "wave": "triangle",
		"f0": 520.0, "f1": 140.0, "dur": 0.180, "vol": 0.18,
		"noise": 0.20, "attack": 0.004, "release": 0.150,
		"pitch_jitter": 0.04, "use": "地雷：放下时的低频部署声",
	},
	"sk_dash": {
		"name": "Skill Dash", "wave": "mixed",
		"f0": 340.0, "f1": 1500.0, "dur": 0.160, "vol": 0.20,
		"noise": 0.40, "attack": 0.002, "release": 0.130,
		"pitch_jitter": 0.03, "use": "冲刺：急速上扫 + 气流噪声",
	},
	"sk_flame": {
		"name": "Skill Flame", "wave": "mixed",
		"f0": 90.0, "f1": 640.0, "dur": 0.460, "vol": 0.24,
		"noise": 0.62, "attack": 0.018, "release": 0.400,
		"pitch_jitter": 0.10, "use": "烈焰环：低频轰燃 + 噪声火舌",
	},
	"sk_chrono": {
		"name": "Skill Chrono", "wave": "sine",
		"f0": 1500.0, "f1": 240.0, "dur": 0.600, "vol": 0.20,
		"noise": 0.04, "attack": 0.010, "release": 0.520,
		"pitch_jitter": 0.0, "use": "时缓：高音下坠成低频，时间拉伸感",
	},
	"boss_phase": {
		"name": "Boss Phase", "wave": "mixed",
		"f0": 140.0, "f1": 46.0, "dur": 1.100, "vol": 0.30,
		"noise": 0.14, "attack": 0.012, "release": 0.900,
		"pitch_jitter": 0.01, "use": "Boss phase transition",
		"layers": [
			{"wave": "sine", "f0": 70.0, "f1": 23.0, "vol": 0.65},
			{"wave": "triangle", "f0": 280.0, "f1": 92.0, "vol": 0.22},
		],
	},
	"last_stand": {
		"name": "Last Stand", "wave": "mixed",
		"f0": 220.0, "f1": 880.0, "dur": 1.000, "vol": 0.28,
		"noise": 0.10, "attack": 0.020, "release": 0.820,
		"pitch_jitter": 0.01, "use": "Low health drama cue",
		"layers": [
			{"wave": "sine", "f0": 110.0, "f1": 440.0, "vol": 0.55},
			{"wave": "triangle", "f0": 330.0, "f1": 1320.0, "vol": 0.18},
		],
	},
	"ui_move": {
		"name": "UI Move", "wave": "sine",
		"f0": 720.0, "f1": 1040.0, "dur": 0.045, "vol": 0.12,
		"noise": 0.0, "attack": 0.001, "release": 0.035,
		"pitch_jitter": 0.0, "use": "Menu cursor",
	},
	"ui_confirm": {
		"name": "UI Confirm", "wave": "triangle",
		"f0": 620.0, "f1": 1240.0, "dur": 0.100, "vol": 0.14,
		"noise": 0.0, "attack": 0.002, "release": 0.075,
		"pitch_jitter": 0.0, "use": "Menu confirm",
	},
	"ui_back": {
		"name": "UI Back", "wave": "sine",
		"f0": 760.0, "f1": 380.0, "dur": 0.080, "vol": 0.12,
		"noise": 0.0, "attack": 0.002, "release": 0.060,
		"pitch_jitter": 0.0, "use": "Menu back",
	},
}

static var _cache: Dictionary = {}


## Gallery-facing list, in contract order.
static func catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in DEFS:
		var d: Dictionary = DEFS[id]
		out.append({
			"id": id,
			"name": d["name"],
			"wave": d["wave"],
			"dur": d["dur"],
			"use": d["use"],
		})
	return out


## Public synth parameters for one cue. Unknown ids return an empty dict.
static func spec(id: String) -> Dictionary:
	if not DEFS.has(id):
		return {}
	var d: Dictionary = DEFS[id]
	return {
		"wave": d["wave"],
		"f0": d["f0"],
		"f1": d["f1"],
		"dur": d["dur"],
		"vol": d["vol"],
		"noise": d["noise"],
		"attack": d["attack"],
		"release": d["release"],
		"pitch_jitter": d["pitch_jitter"],
	}


## Synthesize once per id+seed, then return the cached stream.
## Returns null for an unknown id.
static func render(id: String, seed := 0) -> AudioStreamWAV:
	var key := "%s|%d" % [id, seed]
	var cached: AudioStreamWAV = _cache.get(key)
	if cached != null:
		return cached
	if not DEFS.has(id):
		return null
	var stream := _render(id, DEFS[id], seed)
	_cache[key] = stream
	return stream


## One-shot player: attached to parent, freed when playback finishes.
## Returns null when parent is null or the id is unknown.
static func play(parent: Node, id: String, pitch := 1.0) -> AudioStreamPlayer:
	if parent == null:
		return null
	var stream := render(id)
	if stream == null:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = clampf(pitch, 0.25, 4.0)
	player.volume_db = 0.0
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	player.play()
	return player


## Peak amplitude per bucket over the rendered PCM, for the gallery's live
## waveform. Cheap: only reads the cached 16-bit buffer. Empty unknown id.
static func waveform(id: String, points := 64, seed := 0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var stream := render(id, seed)
	if stream == null:
		return out
	var data := stream.data
	var sample_count := data.size() / 2
	if sample_count <= 0:
		return out
	var buckets := clampi(points, 2, 512)
	out.resize(buckets)
	for b in buckets:
		var s0 := int(float(b) * float(sample_count) / float(buckets))
		var s1 := int(float(b + 1) * float(sample_count) / float(buckets))
		if s1 <= s0:
			s1 = s0 + 1
		s0 = mini(s0, sample_count - 1)
		s1 = mini(s1, sample_count)
		var peak := 0.0
		for i in range(s0, s1):
			var raw := int(data[i * 2]) | (int(data[i * 2 + 1]) << 8)
			if raw >= 32768:
				raw -= 65536
			var amp := absf(float(raw) / 32768.0)
			if amp > peak:
				peak = amp
		out[b] = peak
	return out


# --- synthesis -------------------------------------------------------------

static func _render(id: String, d: Dictionary, seed: int) -> AudioStreamWAV:
	var dur := maxf(float(d["dur"]), 0.01)
	var count := maxi(2, int(round(RATE * dur)))
	var data := PackedByteArray()
	data.resize(count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(id + ":" + str(seed)))

	# One per-render pitch offset, deterministic from the seed.
	var jitter := float(d["pitch_jitter"])
	var pitch_mul := 1.0
	if jitter > 0.0:
		pitch_mul = 1.0 + rng.randf_range(-jitter, jitter)

	# Primary oscillator plus optional layered voices.
	var layers: Array = [{
		"wave": d["wave"],
		"f0": float(d["f0"]) * pitch_mul,
		"f1": float(d["f1"]) * pitch_mul,
		"vol": 1.0,
	}]
	var extra: Variant = d.get("layers", [])
	if extra is Array:
		for e in extra:
			if e is Dictionary:
				layers.append({
					"wave": str(e.get("wave", "sine")),
					"f0": float(e.get("f0", 1.0)) * pitch_mul,
					"f1": float(e.get("f1", 1.0)) * pitch_mul,
					"vol": float(e.get("vol", 1.0)),
				})

	var phases := PackedFloat32Array()
	phases.resize(layers.size())
	var layer_count := layers.size()
	var vol := float(d["vol"])
	var noise := clampf(float(d["noise"]), 0.0, 1.0)
	var attack := float(d["attack"])
	var release := float(d["release"])
	var inv := 1.0 / float(count - 1)

	for i in count:
		var k := float(i) * inv
		var env := _envelope(k, attack, release, dur)
		var tonal := 0.0
		for li in layer_count:
			var layer: Dictionary = layers[li]
			var f := _glide(float(layer["f0"]), float(layer["f1"]), k)
			phases[li] = phases[li] + TAU * f / float(RATE)
			tonal += _wave_sample(str(layer["wave"]), phases[li], rng) * float(layer["vol"])
		var s := tonal * (1.0 - noise)
		if noise > 0.0:
			s += rng.randf_range(-1.0, 1.0) * noise
		s = clampf(s * env * vol, -1.0, 1.0)
		var v := int(round(s * 32767.0))
		data[i * 2] = v & 0xff
		data[i * 2 + 1] = (v >> 8) & 0xff

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream


## Exponential frequency glide when both endpoints are positive, linear
## otherwise. Exponential keeps wide sweeps musical instead of back-loaded.
static func _glide(f0: float, f1: float, k: float) -> float:
	if f0 > 0.0 and f1 > 0.0:
		return f0 * pow(f1 / f0, k)
	return lerpf(f0, f1, k)


## Attack/sustain/release envelope. Smoothstep ramps keep both ends at exactly
## zero and swallow the oscillator's first/last half-cycle click.
static func _envelope(k: float, attack: float, release: float, dur: float) -> float:
	var env := 1.0
	var a := clampf(attack / dur, 0.00001, 1.0)
	if k < a:
		var x := k / a
		env = x * x * (3.0 - 2.0 * x)
	var r := clampf(release / dur, 0.0, 1.0)
	if r > 0.0 and k > 1.0 - r:
		var x2 := clampf((1.0 - k) / r, 0.0, 1.0)
		env *= x2 * x2 * (3.0 - 2.0 * x2)
	elif k >= 1.0:
		env = 0.0
	return env


static func _wave_sample(kind: String, phase: float, rng: RandomNumberGenerator) -> float:
	match kind:
		"triangle":
			return TRI_SCALE * asin(sin(phase))
		"square":
			return 1.0 if sin(phase) >= 0.0 else -1.0
		"noise":
			return rng.randf_range(-1.0, 1.0)
		"mixed":
			var s := sin(phase)
			return 0.65 * s + 0.35 * TRI_SCALE * asin(s)
		_:
			return sin(phase)
