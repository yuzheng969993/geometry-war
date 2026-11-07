extends Node2D

# 游戏总控：波次、计分、HUD、镜头震动、顿帧。
# 实体（玩家/敌人/子弹）都在代码里构造，场景文件只挂这个脚本。

const ARENA := Rect2(0.0, 0.0, 1280.0, 720.0)

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const BulletScript := preload("res://scripts/bullet.gd")
const EnemyBulletScript := preload("res://scripts/enemy_bullet.gd")
const BossScript := preload("res://scripts/boss.gd")
const LaserScript := preload("res://scripts/laser.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const ArenaScript := preload("res://scripts/arena.gd")
const UpgradeUI := preload("res://scripts/upgrade_ui.gd")
const Fx := preload("res://scripts/fx.gd")
const OrbitalScript := preload("res://scripts/orbital.gd")
const DroneScript := preload("res://scripts/drone.gd")
const MissileScript := preload("res://scripts/missile.gd")
const MineScript := preload("res://scripts/mine.gd")
const WellScript := preload("res://scripts/well.gd")
const HazardScript := preload("res://scripts/hazard.gd")
const TitleScript := preload("res://scripts/title.gd")
const PauseScript := preload("res://scripts/pause_menu.gd")
const SAVE_PATH := "user://geometry_war.cfg"
const PROTOCOLS := [
	{"id": "proto_overclock", "min_wave": 1, "weight": 1.2, "title": "OVERCLOCK", "desc": "敌人血量 +25%
掉落上限 12 · 分数 +25%", "color": Color(2.4, 1.6, 0.6)},
	{"id": "proto_blitz", "min_wave": 3, "weight": 1.0, "title": "BLITZ", "desc": "敌人移速 +30%
敌人血量 -15% · 分数 +20%", "color": Color(2.6, 0.8, 0.5)},
	{"id": "proto_truce", "min_wave": 4, "weight": 0.8, "title": "TRUCE", "desc": "本波无精英
立即 +1 重抽", "color": Color(0.6, 1.6, 2.4)},
	{"id": "proto_treasure", "min_wave": 1, "weight": 1.0, "title": "TREASURE HUNT", "desc": "额外 3 个拾取 · 上限 10
敌人血量 +15% · 分数 +10%", "color": Color(2.6, 2.0, 0.4)},
	{"id": "proto_swarm", "min_wave": 4, "weight": 1.0, "title": "SWARM", "desc": "生成数 +8
敌人血量 -25% · 分数 +25%", "color": Color(2.2, 1.0, 2.4)},
	{"id": "proto_surge", "min_wave": 1, "weight": 1.0, "title": "SKILL SURGE", "desc": "技能冷却 -30% · 技能伤害 +15%
敌人血量 +15% · 分数 +15%", "color": Color(0.6, 2.2, 1.6)},
	{"id": "proto_siege", "min_wave": 5, "weight": 0.8, "title": "SIEGE", "desc": "敌人血量 +40%
生成数 -25% · 分数 +30%", "color": Color(1.6, 1.4, 2.6)},
	{"id": "proto_glass", "min_wave": 4, "weight": 0.9, "title": "GLASS ENGINE", "desc": "你的伤害 +30% · 分数 +40%
敌人血量 +10%", "color": Color(2.4, 0.6, 2.2)},
	{"id": "proto_drought", "min_wave": 6, "weight": 0.7, "title": "DROUGHT", "desc": "本波不掉落任何道具
伤害 +40% · 分数 +100%", "color": Color(2.0, 1.2, 0.8)},
	{"id": "proto_elitehunt", "min_wave": 7, "weight": 0.9, "title": "ELITE HUNT", "desc": "精英概率 +15%，精英必带爆裂词缀
分数 +30%", "color": Color(2.6, 0.9, 1.4)},
]

const SKILL_CD_IDS := ["skill_lance", "skill_nova", "skill_tesla", "skill_missile",
		"skill_well", "skill_mine"]

const UPGRADES := [
	{"id": "rapid", "title": "RAPID FIRE", "desc": "射速 +18%", "max": 5,
			"color": Color(0.4, 2.6, 2.2)},
	{"id": "multi", "title": "MULTISHOT", "desc": "每轮多发射 1 颗弹丸", "max": 4,
			"color": Color(2.6, 2.2, 0.4)},
	{"id": "damage", "title": "HEAVY ROUNDS", "desc": "弹丸伤害 +1", "max": 3,
			"color": Color(2.6, 1.2, 0.4)},
	{"id": "pierce", "title": "PIERCE", "desc": "弹丸多穿透 1 个敌人", "max": 3,
			"color": Color(2.2, 0.8, 2.8)},
	{"id": "speed", "title": "THRUSTERS", "desc": "移动速度 +10%", "max": 5,
			"color": Color(0.5, 2.0, 2.6)},
	{"id": "shield", "title": "SHIELD", "desc": "获得 1 层护盾，抵挡一次伤害", "max": 3,
			"color": Color(0.6, 1.4, 2.8)},
	{"id": "magnet", "title": "MAGNET", "desc": "道具吸附范围 +50%", "max": 3,
			"color": Color(0.6, 2.2, 1.2)},
	{"id": "velocity", "title": "VELOCITY", "desc": "弹速 +20%", "max": 4,
			"color": Color(1.6, 2.2, 2.8)},
	{"id": "life", "title": "EXTRA SHIP", "desc": "生命 +1（上限 5）", "max": 2,
			"color": Color(2.6, 0.5, 0.9)},
	{"id": "crit", "title": "CRITICAL", "desc": "暴击率 +12%（造成双倍伤害）", "max": 3,
			"color": Color(2.6, 1.9, 0.5)},
	{"id": "luck", "title": "FORTUNE", "desc": "道具掉落概率 +25%", "max": 2,
			"color": Color(0.7, 2.2, 0.8)},
	# —— 技能类：自带冷却的自动武器 ——
	{"id": "skill_lance", "title": "ORBITAL LANCE", "desc": "每 10 秒激光炮轰击最密一列
满级：双列齐射", "max": 4,
			"color": Color(2.6, 0.55, 2.2), "kind": "skill"},
	{"id": "skill_nova", "title": "NOVA BOMB", "desc": "每 30 秒自身范围爆炸 + 击退
与引力场联动：GRAVITY NOVA", "max": 3,
			"color": Color(2.6, 1.3, 0.4), "kind": "skill"},
	{"id": "skill_tesla", "title": "TESLA ARC", "desc": "每 4 秒连锁闪电，电击最近敌人
升级：目标数 / 伤害", "max": 4,
			"color": Color(0.6, 1.8, 2.8), "kind": "skill"},
	{"id": "skill_drone", "title": "ORBIT SENTRY", "desc": "环绕无人机自动开火，每级 +1 台
满级：双连发", "max": 3,
			"color": Color(0.5, 2.4, 1.6), "kind": "skill"},
	{"id": "skill_missile", "title": "HOMING SWARM", "desc": "每 3.5 秒发射追踪导弹
升级：数量 / 伤害", "max": 4,
			"color": Color(2.6, 1.0, 1.5), "kind": "skill"},
	{"id": "skill_aura", "title": "PLASMA AURA", "desc": "常驻光环，持续灼烧靠近的敌人
升级：范围 / 伤害", "max": 4,
			"color": Color(1.8, 0.6, 2.6), "kind": "skill"},
	{"id": "skill_well", "title": "GRAVITY WELL", "desc": "每 12 秒制造引力场
吸附并持续伤害范围内敌人", "max": 3,
			"color": Color(0.8, 0.9, 2.8), "kind": "skill"},
	{"id": "skill_mine", "title": "MINE FIELD", "desc": "每 2.5 秒布一颗感应地雷
敌人靠近即引爆", "max": 4,
			"color": Color(2.4, 1.6, 0.5), "kind": "skill"},
]

var player: Player
var camera: Camera2D
var hud: CanvasLayer
var upgrade_ui: CanvasLayer
var boss_node = null
var arena_node: Node2D
var env_ref: Environment
var dust_node: CPUParticles2D

var enemies: Array[Node] = []
var bullets: Array = []
var hazards: Array = []
var ebullets: Array = []
var wave := 0
var score := 0
var multiplier := 1.0
var lives := 3
var state := "wave"                 # wave | clear | over
var wave_hits := 0
var kills := 0
var combo := 0
var combo_t := 0.0
var peak_enemies := 0
var peak_mult := 1.0
var up_levels := {}
var draft_count_next := 3
var drops_wave := 0
var proto_hp_mul := 1.0
var proto_speed_mul := 1.0
var proto_dmg_mul := 1.0
var proto_score_mul := 1.0
var proto_spawn_mul := 1.0
var proto_drop_cap := 8
var proto_cd_mul := 1.0
var proto_skill_dmg := 1.0
var proto_elite_add := 0.0
var proto_bonus_pickups := 0
var proto_no_elite := false
var proto_spawn_bonus := 0
var proto_affix_volatile := false
var proto_fire_mul := 1.0
var proto_move_mul := 1.0
var proto_mult_gain := 0.0
var proto_no_shield := false
var boss_hp_tax := 1.0
var last_protocol_id := ""
var elite_wave := false
var skill_cd := {}
var drones: Array = []
var skill_hud_t := 0.0
var music_t := 0.0
var pause_menu: CanvasLayer
var crack_cd := 0.0
var rerolls := 3
var active_skills: Array[String] = []
var last_stand_used := false
var last_stand_t := 0.0
var slow_mul := 1.0
var aura_tick := 0.0
var aura_flash := 0.0
var plasma_ring: Line2D
var autoplay := false

var spawn_left := 0
var spawn_delay := 0.0
var wave_burst := false
var laser_cd := 6.0
var storm_cd := 0.0
var ripple_cd := 0.0
var popup_cd := 0.0
var kill_clock := 0.0

var trauma := 0.0
var shake_t := 0.0
var zoom_punch := 0.0
var zoom_base := 1.0
var hit_stop_id := 0
var announce_tween: Tween
var flash_tween: Tween

var bench_mode := false
var hud_dirty := false
var hud_t := 0.0
var mult_color := Color(0, 0, 0, 0)
var perf_on := false
var perf_last_usec := 0
var perf_frames: Array[float] = []
var phys_frames: Array[float] = []
var score_label: Label
var wave_label: Label
var mult_label: Label
var combo_label: Label
var lives_label: Label
var announce_label: Label
var hint_label: Label
var flash_rect: ColorRect
var stats_label: Label
var skills_label: Label
var toast_label: Label
var toast_tween: Tween
var boss_bar: Control
var boss_fill: ColorRect


func _ready() -> void:
	var sv := _arg_value("--seed=")
	if sv != "":
		seed(int(sv))
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	_setup_env()
	_setup_camera()
	_setup_arena()
	_setup_dust()
	_setup_sparks()
	_setup_vignette()
	_setup_hud()
	_setup_upgrade_ui()
	_setup_pause_menu()
	_spawn_player()
	if _has_arg("--shot"):
		_auto_shot()
	if _has_arg("--shocktest"):
		_shock_test()
	if _has_arg("--elitetest"):
		_elite_test()
	if _has_arg("--gridtest"):
		_grid_test()
	if _has_arg("--glitchtest"):
		_glitch_test()
	if _has_arg("--lasertest"):
		_laser_test()
	var lod_v := _arg_value("--lod=")
	if lod_v != "":
		Enemy.lod_cut = int(lod_v)
		Enemy.lod_redraw = maxi(int(lod_v) - 6, 1)
	if _has_arg("--nolod"):
		Enemy.lod_cut = 99999
		Enemy.lod_redraw = 99999
	if _has_arg("--kill="):
		_apply_ablation(_arg_value("--kill="))
	if _has_arg("--perf"):
		_perf_report()
	if _has_arg("--bosstest"):
		_boss_test()
	if _has_arg("--god"):
		player.invuln = 9999.0
	if _has_arg("--showcase"):
		player.auto_fire = false
		_showcase()
	if autoplay:
		if "--idle" in OS.get_cmdline_user_args():
			player.auto_fire = false
		elif "--no-move" not in OS.get_cmdline_user_args():
			player.bot = true
		_autoplay_report()
	if _has_arg("--maxbuild"):
		_max_build()
	var sw := _arg_value("--startwave=")
	if sw != "":
		wave = maxi(int(sw) - 1, 0)
	if _has_arg("--loadouttest"):
		_loadout_test()
	if _has_arg("--prototest"):
		_protocol_test()
	if _has_arg("--laststandtest"):
		_last_stand_test()
	if _has_arg("--pausetest"):
		_pause_test()
	if _has_arg("--evotest"):
		_evo_test()
	if _has_arg("--clearfx"):
		_clearfx_test()
	if _has_arg("--drafttest"):
		_draft_test()
	if _has_arg("--bench"):
		bench_mode = true
		_bench_scene()
	# 调试/自动化参数直接开局；正常启动先过标题界面
	if not bench_mode:
		await _apply_meta_perks()
	var show_title := _has_arg("--title") or OS.get_cmdline_user_args().is_empty()
	if show_title and not bench_mode:
		var t: CanvasLayer = TitleScript.new()
		t.setup(_load_best(), _load_best_wave(), _meta_perk_summary())
		t.started.connect(_on_title_started)
		add_child(t)
		if hud != null:
			hud.visible = false
		# 标题页不显示飞船，避免它挡在 BEST 行后面
		if player != null:
			player.visible = false
	else:
		start_wave()


func _has_arg(prefix: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return true
	return false


func _arg_value(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


# ---------------------------------------------------------------- 场景搭建

func _setup_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_strength = 0.72
	env.glow_bloom = 0.03
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.15
	we.environment = env
	env_ref = env
	add_child(we)


func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.position = ARENA.get_center()
	var zv := _arg_value("--zoom=")
	if zv != "":
		zoom_base = float(zv)
		camera.zoom = Vector2.ONE * zoom_base
	camera.enabled = true
	camera.ignore_rotation = false
	add_child(camera)
	camera.make_current()


func _setup_arena() -> void:
	arena_node = ArenaScript.new()
	arena_node.z_index = -10
	add_child(arena_node)


func _setup_dust() -> void:
	# 漂浮的尘埃，给静止画面一点“活着”的感觉。
	var dust := CPUParticles2D.new()
	dust.position = ARENA.get_center()
	dust.z_index = -5
	dust.fixed_fps = 20
	dust.amount = 160
	dust.lifetime = 6.0
	dust.preprocess = 7.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(620.0, 340.0)
	dust.direction = Vector2(1.0, 0.0)
	dust.spread = 180.0
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 12.0
	dust.scale_amount_min = 0.02
	dust.scale_amount_max = 0.06
	dust.color = Color(0.30, 0.85, 1.20, 0.34)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	dust.color_ramp = ramp
	dust.texture = Fx.dot_texture()
	add_child(dust)
	dust_node = dust


func _setup_sparks() -> void:
	# 常驻碎屑场：参考视频里满屏的白色小 dash
	var sparks := CPUParticles2D.new()
	sparks.position = ARENA.get_center()
	sparks.z_index = -4
	sparks.fixed_fps = 20
	sparks.amount = 40
	sparks.lifetime = 5.0
	sparks.preprocess = 5.0
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(620.0, 340.0)
	sparks.direction = Vector2(1.0, 0.0)
	sparks.spread = 180.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 3.0
	sparks.initial_velocity_max = 12.0
	sparks.scale_amount_min = 0.05
	sparks.scale_amount_max = 0.14
	sparks.angular_velocity_min = -180.0
	sparks.angular_velocity_max = 180.0
	sparks.color = Color(1.05, 1.25, 1.45, 0.34)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	sparks.color_ramp = ramp
	sparks.texture = Fx.shard_texture()
	add_child(sparks)

	var embers := CPUParticles2D.new()
	embers.position = ARENA.get_center()
	embers.z_index = -4
	embers.fixed_fps = 20
	embers.amount = 4
	embers.lifetime = 4.5
	embers.preprocess = 4.5
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(620.0, 340.0)
	embers.direction = Vector2(1.0, 0.0)
	embers.spread = 180.0
	embers.gravity = Vector2.ZERO
	embers.initial_velocity_min = 4.0
	embers.initial_velocity_max = 16.0
	embers.scale_amount_min = 0.03
	embers.scale_amount_max = 0.09
	embers.color = Color(1.5, 0.45, 1.05, 0.28)
	var eramp := Gradient.new()
	eramp.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.0),
	])
	eramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	embers.color_ramp = eramp
	embers.texture = Fx.dot_texture()
	add_child(embers)

	var gold := CPUParticles2D.new()
	gold.position = ARENA.get_center()
	gold.z_index = -4
	gold.fixed_fps = 20
	gold.amount = 4
	gold.lifetime = 5.0
	gold.preprocess = 5.0
	gold.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	gold.emission_rect_extents = Vector2(620.0, 340.0)
	gold.direction = Vector2(1.0, 0.0)
	gold.spread = 180.0
	gold.gravity = Vector2.ZERO
	gold.initial_velocity_min = 4.0
	gold.initial_velocity_max = 14.0
	gold.scale_amount_min = 0.03
	gold.scale_amount_max = 0.08
	gold.color = Color(1.6, 0.9, 0.3, 0.26)
	gold.texture = Fx.dot_texture()
	add_child(gold)


func _setup_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var rect := ColorRect.new()
	rect.size = Vector2(1280, 720)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/vignette.gdshader")
	rect.material = mat
	layer.add_child(rect)


func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)

	flash_rect = ColorRect.new()
	flash_rect.position = Vector2.ZERO
	flash_rect.size = Vector2(1280, 720)
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flash_rect)

	score_label = _mk_label(Vector2(26, 16), Vector2(420, 34), 24,
			Color(0.55, 2.0, 2.3), HORIZONTAL_ALIGNMENT_LEFT)
	wave_label = _mk_label(Vector2(440, 16), Vector2(400, 34), 24,
			Color(0.9, 1.6, 2.0), HORIZONTAL_ALIGNMENT_CENTER)
	mult_label = _mk_label(Vector2(1010, 8), Vector2(244, 46), 30,
			Color(1.2, 2.2, 2.6), HORIZONTAL_ALIGNMENT_RIGHT)
	combo_label = _mk_label(Vector2(1010, 50), Vector2(244, 26), 16,
			Color(2.4, 1.2, 0.9), HORIZONTAL_ALIGNMENT_RIGHT)
	combo_label.visible = false
	lives_label = _mk_label(Vector2(26, 668), Vector2(300, 28), 18,
			Color(0.5, 1.0, 1.2), HORIZONTAL_ALIGNMENT_LEFT)
	announce_label = _mk_label(Vector2(0, 270), Vector2(1280, 170), 52,
			Color(0.5, 2.2, 2.6), HORIZONTAL_ALIGNMENT_CENTER)
	announce_label.modulate.a = 0.0
	hint_label = _mk_label(Vector2(0, 672), Vector2(1280, 24), 15,
			Color(0.35, 1.0, 1.2, 0.70), HORIZONTAL_ALIGNMENT_CENTER)
	hint_label.text = "WASD / ARROWS  MOVE   ·   AUTO-FIRE   ·   WAVE CLEAR → UPGRADE"
	stats_label = _mk_label(Vector2(700, 606), Vector2(554, 28), 15,
			Color(0.45, 1.0, 1.2, 0.95), HORIZONTAL_ALIGNMENT_RIGHT)
	skills_label = _mk_label(Vector2(16, 606), Vector2(670, 28), 14,
			Color(1.0, 0.75, 1.0, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
	toast_label = _mk_label(Vector2(0, 556), Vector2(1280, 40), 26,
			Color(0.6, 2.2, 2.6), HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.modulate.a = 0.0

	boss_bar = Control.new()
	boss_bar.position = Vector2(340, 92)
	boss_bar.size = Vector2(600, 20)
	boss_bar.visible = false
	hud.add_child(boss_bar)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.09, 0.85)
	bg.size = Vector2(600, 18)
	boss_bar.add_child(bg)
	boss_fill = ColorRect.new()
	boss_fill.position = Vector2(2, 2)
	boss_fill.size = Vector2(596, 14)
	boss_fill.color = Color(2.2, 0.55, 0.45)
	boss_bar.add_child(boss_fill)
	var bl := Label.new()
	bl.text = "BOSS"
	bl.position = Vector2(0, -24)
	bl.size = Vector2(600, 20)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.add_theme_font_size_override("font_size", 16)
	bl.add_theme_color_override("font_color", Color(2.4, 0.8, 0.55))
	bl.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	bl.add_theme_constant_override("outline_size", 4)
	boss_bar.add_child(bl)

	if _has_arg("--clean"):
		score_label.visible = false
		wave_label.visible = false
		lives_label.visible = false
		hint_label.visible = false
		stats_label.visible = false
	_update_hud()
	_update_stats()


func _setup_pause_menu() -> void:
	pause_menu = PauseScript.new()
	pause_menu.resumed.connect(_resume_game)
	pause_menu.quit_requested.connect(_quit_game)
	pause_menu.toggle_skill.connect(_on_toggle_skill)
	add_child(pause_menu)


func _quit_game() -> void:
	get_tree().paused = false
	get_tree().quit()


func _resume_game() -> void:
	get_tree().paused = false
	if pause_menu != null:
		pause_menu.close()
	if hud != null:
		hud.visible = true


func _skill_entries() -> Array:
	var out: Array = []
	for u in UPGRADES:
		if str(u.get("kind", "")) != "skill":
			continue
		var sid := str(u["id"])
		var lv := _owned_lvl(sid)
		if lv <= 0:
			continue
		out.append({"id": sid, "title": str(u["title"]), "lvl": lv,
				"active": active_skills.has(sid)})
	return out


func _refresh_loadout() -> void:
	if pause_menu == null:
		return
	pause_menu.set_loadout(_skill_entries(), _slot_cap(), active_skills.size())


func _on_toggle_skill(id: String) -> void:
	var d := _upgrade_data(id)
	var col: Color = d.get("color", Color(0.9, 2.2, 2.6))
	if pause_menu != null:
		# 脉冲挂在暂停层上，才不会被 0.8 暗幕盖住
		Fx.slot_pulse(pause_menu, Vector2(640.0, 260.0), col)
	if active_skills.has(id):
		active_skills.erase(id)
	elif active_skills.size() < _slot_cap():
		active_skills.append(id)
	else:
		toast("SLOTS FULL", Color(2.4, 1.2, 1.2))
	_refresh_loadout()
	_sync_drones()
	_update_skills_hud()


func _toggle_pause() -> void:
	if pause_menu == null:
		return
	if get_tree().paused:
		_resume_game()
	else:
		_refresh_loadout()
		if pause_menu.has_method("set_boss_warning"):
			pause_menu.set_boss_warning((wave + 1) % 5 == 0)
		if hud != null:
			hud.visible = false
		get_tree().paused = true
		pause_menu.open()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE:
		if state == "over":
			return
		if upgrade_ui != null and upgrade_ui.visible:
			return
		if pause_menu != null and not pause_menu.visible:
			_toggle_pause()


func _setup_upgrade_ui() -> void:
	upgrade_ui = UpgradeUI.new()
	upgrade_ui.chosen.connect(_on_upgrade_chosen)
	upgrade_ui.reroll_requested.connect(_on_reroll_requested)
	add_child(upgrade_ui)


func _mk_label(pos: Vector2, size: Vector2, font_size: int, color: Color,
		align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	# 小字用 LDR 颜色：HDR 通道会超过泛光阈值，把 15/16px 的字糊成毛边
	if font_size <= 20:
		color = Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0), color.a)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.06, 1.0))
	l.add_theme_constant_override("outline_size", 6)
	hud.add_child(l)
	return l


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.setup(self)
	player.position = ARENA.get_center()
	player.z_index = 2
	add_child(player)
	_update_stats()


# ---------------------------------------------------------------- 主循环

func _process(delta: float) -> void:
	if hud_dirty:
		hud_t -= delta
		if hud_t <= 0.0:
			_update_hud()
	if perf_on:
		var now_us := Time.get_ticks_usec()
		if perf_last_usec > 0:
			perf_frames.append(float(now_us - perf_last_usec) / 1000.0)
			phys_frames.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		perf_last_usec = now_us
	_update_camera(delta)
	_update_boss_bar()
	var boss_active := boss_node != null and is_instance_valid(boss_node)
	arena_node.set_heat(1.0 if boss_active else 0.0)
	if env_ref != null:
		var heat_mult := clampf((multiplier - 1.0) / 8.9, 0.0, 1.0)
		env_ref.glow_intensity = 0.38 + 0.03 * heat_mult
		env_ref.glow_strength = 0.72 + 0.02 * heat_mult
	if dust_node != null:
		dust_node.speed_scale = 1.0 + 0.25 * clampf(multiplier - 1.0, 0.0, 8.9)
	if player != null:
		player.set_aura(multiplier)
	_tick_last_stand(delta)
	music_t -= delta
	if music_t <= 0.0:
		music_t = 0.2
		Sfx.set_music_intensity(clampf((multiplier - 1.0) / 8.9, 0.0, 1.0))
	ripple_cd = maxf(ripple_cd - delta, 0.0)
	crack_cd = maxf(crack_cd - delta, 0.0)
	popup_cd = maxf(popup_cd - delta, 0.0)
	peak_enemies = maxi(peak_enemies, enemies.size())

	if state == "over":
		if Input.is_key_pressed(KEY_R):
			Engine.time_scale = 1.0
			get_tree().reload_current_scene()
		return

	kill_clock += delta
	if combo > 0:
		combo_t -= delta
		if combo_t <= 0.0:
			combo = 0
			_update_hud()
	if kill_clock > 2.2 and multiplier > 1.0:
		multiplier = maxf(1.0, multiplier - 0.50 * delta)
		mark_hud()

	if state != "wave":
		return

	_tick_skills(delta)

	if combo >= 20:
		storm_cd -= delta
		if storm_cd <= 0.0:
			storm_cd = 0.45
			_strike_random()
	else:
		storm_cd = 0.0

	if spawn_left > 0:
		spawn_delay -= delta
		if spawn_delay <= 0.0:
			var batch := 1
			if wave >= 4:
				batch += 1
			if wave >= 8:
				batch += 1
			if wave >= 12:
				batch += 1
			var n := mini(batch, spawn_left)
			if wave_burst:
				wave_burst = false
				n = mini(6 + wave, 14)
				n = mini(n, spawn_left)
			# 每帧最多生成 4 只：开波时一次性建 14 只敌人的节点树会造成
			# 一次 18ms 的物理尖峰，摊到几帧后曲线平滑很多
			n = mini(n, 4)
			for i in n:
				spawn_left -= 1
				_spawn_enemy()
			spawn_delay = maxf(0.07, 0.26 - 0.006 * float(wave))
			if spawn_left == 0:
				_check_wave_clear()

	if wave >= 10 and (wave % 5 != 0 or wave >= 15):
		laser_cd -= delta
		if laser_cd <= 0.0:
			laser_cd = maxf(4.5, 8.0 - 0.15 * float(wave))
			_spawn_lasers()


func _strike_random() -> void:
	var candidates: Array = []
	for node in enemies:
		if is_instance_valid(node):
			candidates.append(node)
	if candidates.is_empty():
		return
	var target = candidates[randi() % candidates.size()]
	var top := Vector2(target.position.x + randf_range(-40.0, 40.0), -40.0)
	Fx.lightning(self, top, target.position, Color(1.2, 1.9, 2.2))
	Fx.ring(self, target.position, Color(1.6, 2.2, 2.6), 42.0, 0.30)
	target.damage(1, Vector2.DOWN)


func _spawn_lasers() -> void:
	var count := 1
	if wave >= 15:
		count = 2
	var base_angle := randf() * TAU
	if player != null and randf() < 0.6:
		base_angle = (player.position - ARENA.get_center()).angle() + randf_range(-0.5, 0.5)
	for i in count:
		var l: Node2D = LaserScript.new()
		var palette := [Color(2.8, 0.85, 0.65), Color(2.6, 0.45, 1.6),
				Color(2.4, 1.8, 0.45)]
		l.setup(self, player, base_angle + float(i) * PI * 0.5,
				palette[randi() % palette.size()])
		l.z_index = 2
		add_child(l)
	Sfx.play("laser")


func start_wave() -> void:
	if bench_mode:
		return
	wave += 1
	state = "wave"
	wave_hits = 0
	drops_wave = 0
	proto_hp_mul = 1.0
	proto_speed_mul = 1.0
	proto_dmg_mul = 1.0
	proto_score_mul = 1.0
	proto_spawn_mul = 1.0
	proto_drop_cap = 8
	proto_cd_mul = 1.0
	proto_skill_dmg = 1.0
	proto_elite_add = 0.0
	proto_bonus_pickups = 0
	proto_no_elite = false
	proto_spawn_bonus = 0
	proto_affix_volatile = false
	proto_fire_mul = 1.0
	proto_move_mul = 1.0
	proto_mult_gain = 0.0
	proto_no_shield = false
	laser_cd = 3.5
	if wave % 5 == 0:
		spawn_left = 0
		wave_burst = false
		wave_label.text = "WAVE  %d   BOSS" % wave
		if active_skills.is_empty():
			announce("BOSS INCOMING", Color(2.6, 0.7, 0.5), 1.2)
		else:
			announce("BOSS INCOMING
ESC TO SWAP SKILLS", Color(2.6, 0.7, 0.5), 1.4)
			if player != null:
				Fx.slot_pulse(self, player.position, Color(2.4, 1.6, 0.6))
		Sfx.play("wave")
		await get_tree().create_timer(1.6, true, false, true).timeout
		if state == "wave":
			_spawn_boss(wave / 5)
		return
	# 波次协议：每 4 波（非 BOSS）二选一，只作用于本波
	if wave % 4 == 0 and wave % 5 != 0 and wave >= 8:
		await _show_protocol_draft()
	# 特殊波次：每 7 波精英波、每 11 波宝箱波（不覆盖 BOSS 波）
	elite_wave = (wave % 7 == 0 and wave % 5 != 0) and not proto_no_elite
	var treasure := wave % 11 == 0
	spawn_left = mini(12 + wave * 3, 56)
	spawn_left = int(float(spawn_left) * proto_spawn_mul) + proto_spawn_bonus
	if elite_wave:
		spawn_left = int(float(spawn_left) * 0.62)
	wave_burst = true
	spawn_delay = 1.1
	wave_label.text = "WAVE  %d" % wave
	if elite_wave:
		announce("ELITE WAVE
ELITE SURGE", Color(2.6, 1.4, 0.5), 0.9)
		Fx.ring(self, ARENA.get_center(), Color(2.6, 1.4, 0.5), 520.0, 0.7, 8, 1.4)
		Sfx.play("shield")
	elif treasure:
		announce("TREASURE WAVE
PICKUPS", Color(2.2, 2.2, 0.5), 0.9)
		for i in 3:
			spawn_pickup(Vector2(randf_range(180.0, 1100.0), randf_range(160.0, 560.0)))
		Sfx.play("pickup")
	else:
		announce("WAVE %d" % wave, Color(0.55, 2.2, 2.6), 0.45)
		Sfx.play("wave")


func _spawn_enemy() -> void:
	var pool: Array[String] = ["square"]
	if wave >= 2:
		pool.append("tri")
	if wave >= 4:
		pool.append("penta")
		pool.append("gunner")
	if wave >= 5:
		pool.append("splitter")
	if wave >= 7:
		pool.append("orbiter")
	if wave >= 6:
		pool.append("bomber")
	if wave >= 8:
		pool.append("shielder")
	if wave >= 12:
		pool.append("layer")
	if wave >= 16:
		pool.append("weaver")
	if wave >= 20:
		pool.append("weaver")
		pool.append("layer")
	if wave >= 9:
		pool.append("gunner")
	if wave >= 14:
		pool.append("gunner")
	if wave >= 24:
		pool.append("weaver")
		pool.append("layer")
		pool.append("gunner")
		pool.append("bomber")
		pool.append("shielder")
	var kind: String = pool[randi() % pool.size()]
	var elite := elite_wave and randf() < 0.5
	if not elite and wave >= 3:
		elite = randf() < clampf(0.05 + 0.025 * float(wave - 3) + proto_elite_add, 0.0, 0.43)
	var e: Enemy = EnemyScript.new()
	e.setup(kind, player, self, wave, elite)
	e.position = _edge_point()
	e.hp = maxi(1, int(round(float(e.hp) * proto_hp_mul)))
	e.speed *= proto_speed_mul
	add_child(e)
	e.killed.connect(_on_enemy_killed)
	enemies.append(e)
	if elite:
		Fx.ring(self, e.position, e.color, 70.0, 0.45)
		Fx.burst(self, e.position, e.color, 12, 120.0, 2.5)
		Fx.shockwave(self, e.position, 0.025, 0.55, 0.50)
		# 精英词缀播报：让玩家在出场时就建立威胁预期
		var affix := str(e.get("affix"))
		match affix:
			"armored":
				toast("ARMORED ELITE", Color(0.85, 0.95, 1.15))
			"swift":
				toast("SWIFT ELITE", Color(1.6, 2.4, 1.2))
			"volatile":
				toast("VOLATILE ELITE", Color(2.6, 1.0, 0.5))
			_:
				toast("ELITE INBOUND", e.color)


func _edge_point() -> Vector2:
	var m := 48.0
	match randi() % 4:
		0:
			return Vector2(randf_range(m, ARENA.size.x - m), m)
		1:
			return Vector2(ARENA.size.x - m, randf_range(m, ARENA.size.y - m))
		2:
			return Vector2(randf_range(m, ARENA.size.x - m), ARENA.size.y - m)
		_:
			return Vector2(m, randf_range(m, ARENA.size.y - m))


func spawn_bullet(pos: Vector2, dir: Vector2, dmg_override := -1,
		pierce_override := -1, no_crit := false) -> void:
	var b: Bullet = BulletScript.new()
	b.position = pos
	var bh := fposmod(0.50 + 0.035 * multiplier, 1.0)
	var bv := Color.from_hsv(bh, 0.85, 1.0)
	b.tint = Color(bv.r * 2.2, bv.g * 2.2, bv.b * 2.2, 1.0)
	b.velocity = dir * 920.0 * player.bullet_speed_scale
	b.damage = player.bullet_damage if dmg_override < 0 else dmg_override
	b.pierce = player.pierce if pierce_override < 0 else pierce_override
	b.z_index = 1
	b.game = self
	b.no_crit = no_crit
	add_child(b)
	bullets.append(b)


func remove_bullet(b: Node) -> void:
	bullets.erase(b)


func _physics_process(_delta: float) -> void:
	# 手动子弹-敌人碰撞。原先每发子弹是一个 Area2D，几十发 × 几十只敌人时
	# 物理宽相/窄相查询要吃掉半个物理帧；这里用 128px 整数键分桶 + 3×3 邻域，
	# 每发子弹只需要对 1~3 只候选敌人做平方距离判定。
	if bullets.is_empty() or enemies.is_empty():
		return
	const CELL_SHIFT := 7          # 128px
	var grid := {}
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var p: Vector2 = e.position
		var cx := int(p.x) >> CELL_SHIFT
		var cy := int(p.y) >> CELL_SHIFT
		if cx < -4:
			cx = -4
		elif cx > 14:
			cx = 14
		if cy < -4:
			cy = -4
		elif cy > 10:
			cy = 10
		var key := (cx + 16) * 64 + (cy + 16)
		var bucket = grid.get(key)
		if bucket == null:
			grid[key] = [e]
		else:
			bucket.append(e)
	if grid.is_empty():
		return
	# 敌方弹幕：手动判定（BOSS 波几十颗时 Area2D 的宽相/窄相很贵）
	if player != null and player.alive and player.invuln <= 0.0:
		var pr := 14.0
		for b in ebullets:
			if not is_instance_valid(b):
				continue
			var rr: float = float(b.radius) + pr
			if player.position.distance_squared_to(b.position) < rr * rr:
				player_hit()
				b.queue_free()
				break
	# 布场危险区：手动判定，避免再给每个危险区挂一个 Area2D
	if player != null and player.alive:
		for h in hazards:
			if not is_instance_valid(h):
				continue
			if player.position.distance_to(h.position) < float(h.radius) + 10.0:
				player_hit()
				break
	for b in bullets:
		if not is_instance_valid(b):
			continue
		var bx: float = b.position.x
		var by: float = b.position.y
		var bcx := (int(bx) >> CELL_SHIFT) + 16
		var bcy := (int(by) >> CELL_SHIFT) + 16
		for ox in 3:
			for oy in 3:
				var bucket = grid.get((bcx + ox - 1) * 64 + (bcy + oy - 1))
				if bucket == null:
					continue
				for e in bucket:
					if e == b.last_enemy or not is_instance_valid(e) or not e.alive:
						continue
					var rr: float = float(e.get("radius")) + 4.0
					var dx: float = bx - e.position.x
					if dx > rr or dx < -rr:
						continue
					var dy: float = by - e.position.y
					if dy > rr or dy < -rr:
						continue
					if dx * dx + dy * dy > rr * rr:
						continue
					b.last_enemy = e
					_bullet_hit_enemy(b, e)
					if not is_instance_valid(b):
						break
				if not is_instance_valid(b):
					break
			if not is_instance_valid(b):
				break


func _bullet_hit_enemy(b: Node, e: Node) -> void:
	if b.has_hit:
		Fx.lightning(self, b.last_hit, b.position, Color(1.0, 1.7, 2.0))
	b.last_hit = b.position
	b.has_hit = true
	var hit_dmg: int = b.damage
	var is_crit: bool = player != null and not b.no_crit and randf() < player.crit_chance
	if is_crit:
		hit_dmg *= 2
	if last_stand_t > 0.0:
		hit_dmg *= 2
	hit_dmg = maxi(1, int(round(float(hit_dmg) * proto_dmg_mul)))
	e.damage(hit_dmg, b.velocity.normalized())
	# 高密度时降低命中特效密度（视觉 LOD）：50+ 同屏时粒子减半、跳过小环
	var dense := enemies.size() > 40
	Fx.burst(self, b.position, Color(0.9, 2.2, 2.6), 8 if dense else 12, 260.0, 4.2,
			b.velocity.normalized(), 70.0, true)
	if is_crit:
		if crack_cd <= 0.0:
			crack_cd = 0.16
			Fx.crack(self, b.position, Color(2.4, 1.9, 0.8), 0.85)
	if not dense and Fx.budget("fx_ring") < 12:
		Fx.ring(self, b.position, Color(0.9, 2.2, 2.6), 26.0, 0.20, 4, 6.0)
	# 命中不再抖屏：每秒几十次累积会让画面持续颤动（花眼的主因）
	add_grid_ripple(b.position, 0.40, 0.45)
	# 连杀越高音高越高：给出"越打越热"的听觉反馈
	Sfx.play("hit", 1.0 + minf(float(combo), 45.0) * 0.008)
	if b.pierce > 0:
		b.pierce -= 1
	else:
		b.queue_free()


# ---------------------------------------------------------------- BOSS

func _spawn_boss(n: int) -> void:
	boss_node = BossScript.new()
	boss_node.setup(player, self, n)
	# 审计：原公式只算主炮，满配时玩家总 DPS 是主炮的 3 倍以上，BOSS 恒定 1 秒死
	var total := _total_dps_est()
	# 满配主炮单体约 330 DPS、技能约 +200% → 总约 1000 DPS；目标时长约 12~18 秒
	var target_hp := maxi(300, int(total * 0.45 * (6.0 + 0.7 * float(n - 1)) * boss_hp_tax))
	boss_hp_tax = 1.0
	boss_node.max_hp = target_hp
	boss_node.hp = target_hp
	boss_node.points = int(target_hp * 2)
	boss_node.position = Vector2(640.0, 120.0)
	add_child(boss_node)
	var dbg_phase := _arg_value("--bossphase=")
	if dbg_phase != "":
		boss_node._phase_up(clampi(int(dbg_phase), 2, 3))
	boss_node.killed.connect(_on_enemy_killed)
	enemies.append(boss_node)
	Fx.shockwave(self, boss_node.position, 0.045, 0.95, 0.7)
	Fx.ring(self, boss_node.position, boss_node.color, 170.0, 0.7, 12, 1.4)
	Fx.starburst(self, boss_node.position, boss_node.color, 18, 240.0, 0.6)
	add_trauma(0.55)


func _total_dps_est() -> float:
	# 主炮 DPS × 技能加成（每个技能等级约 +12%）
	var lv := 0
	for sid in active_skills:
		lv += int(up_levels.get(sid, 0))
	return _player_dps() * (1.0 + 0.12 * float(lv))


func _player_dps() -> float:
	if player == null:
		return 10.0
	var shots := 1.0 / (0.10 * player.fire_interval_scale)
	var per_shot := float(1 + player.extra_bullets) * float(player.bullet_damage)
	# Pierce 计数写在调用点（BOSS 血量按单体 DPS 算），这里不预增
	return shots * per_shot


func _update_boss_bar() -> void:
	if boss_bar == null:
		return
	var active := boss_node != null and is_instance_valid(boss_node)
	boss_bar.visible = active
	if active:
		var ratio := clampf(float(boss_node.hp) / float(boss_node.max_hp), 0.0, 1.0)
		boss_fill.size = Vector2(596.0 * ratio, 14.0)


func spawn_enemy_bullet(pos: Vector2, dir: Vector2, speed := 210.0) -> void:
	_spawn_enemy_bullet(pos, dir * speed)


func spawn_hazard(pos: Vector2, col: Color, dur := 5.0) -> void:
	var h: Node2D = HazardScript.new()
	h.setup(self, col, dur)
	h.position = pos
	add_child(h)
	hazards.append(h)


func remove_hazard(h: Node) -> void:
	hazards.erase(h)


func remove_enemy_bullet(b: Node) -> void:
	ebullets.erase(b)


func spawn_debris(pos: Vector2, points: PackedVector2Array, color: Color,
		power := 1.0) -> void:
	Fx.debris(self, pos, points, color, power)


func add_grid_ripple(pos: Vector2, strength := 1.0, dur := 0.9) -> void:
	if ripple_cd > 0.0 or "--noripple" in OS.get_cmdline_user_args():
		return
	ripple_cd = 0.10
	arena_node.add_ripple(pos, strength, dur)


func spawn_vortex(pos: Vector2, radius: float, color: Color, dur := 0.55) -> void:
	Fx.vortex(self, pos, radius, color, dur)


func pull_enemies(center: Vector2, radius: float, force: float) -> void:
	for node in enemies:
		if not is_instance_valid(node):
			continue
		var e := node as Enemy
		if e == null:
			continue
		var d: Vector2 = e.position - center
		var dist := d.length()
		if dist > 0.01 and dist < radius:
			var f := (1.0 - dist / radius) * force
			e.knockback(-d / dist * f)


func _spawn_enemy_bullet(pos: Vector2, vel: Vector2) -> void:
	var b = EnemyBulletScript.new()
	b.game = self
	b.position = pos
	b.velocity = vel
	b.z_index = 1
	add_child(b)
	ebullets.append(b)


func spawn_minions_near(pos: Vector2, count: int) -> void:
	# 阶段越往后，召唤物越杂
	var pool: Array[String] = ["square", "tri"]
	if count >= 4:
		pool.append("gunner")
	if count >= 5:
		pool.append("splitter")
		pool.append("orbiter")
		pool.append("bomber")
		pool.append("shielder")
	for i in count:
		var kind: String = pool[randi() % pool.size()]
		var is_elite := count >= 5 and randf() < 0.22
		var e: Enemy = EnemyScript.new()
		e.setup(kind, player, self, wave, is_elite)
		e.position = pos + Vector2(randf_range(-100.0, 100.0), randf_range(-80.0, 80.0))
		e.position.x = clampf(e.position.x, 50.0, 1230.0)
		e.position.y = clampf(e.position.y, 50.0, 670.0)
		add_child(e)
		e.killed.connect(_on_enemy_killed)
		enemies.append(e)
		Fx.ring(self, e.position, e.color, 50.0, 0.4, 4, 4.0)
		Fx.starburst(self, e.position, e.color, 6, 60.0, 0.3)


func spawn_split_child(pos: Vector2, idx: int) -> void:
	var e: Enemy = EnemyScript.new()
	e.setup("tri", player, self, wave, false)
	var ang := TAU * float(idx) / 2.0 + randf_range(-0.3, 0.3)
	e.position = pos + Vector2(cos(ang), sin(ang)) * 26.0
	e.position.x = clampf(e.position.x, 40.0, 1240.0)
	e.position.y = clampf(e.position.y, 40.0, 680.0)
	add_child(e)
	e.killed.connect(_on_enemy_killed)
	enemies.append(e)
	Fx.ring(self, e.position, e.color, 40.0, 0.35)


# ---------------------------------------------------------------- 结算

func _on_enemy_killed(enemy: Node, pos: Vector2, points: int, color: Color) -> void:
	enemies.erase(enemy)
	kills += 1
	combo += 1
	combo_t = 1.6
	if combo > 1 and combo % 30 == 0:
		_overload_blast()
	if combo > 1 and combo % 25 == 0:
		# 连杀里程碑：每 25 连掉一个道具，鼓励保持倍率
		spawn_pickup.call_deferred(pos)
		toast("STREAK %d  ·  DROP" % combo, Color(2.4, 2.0, 0.6))
	if combo > 1 and combo % 10 == 0 and player != null:
		toast("CHAIN  x%d" % combo, Color(2.6, 1.2, 2.2))
		Fx.ring(self, player.position, Color(2.0, 1.2, 2.6), 180.0, 0.5)
		Fx.shockwave(self, player.position, 0.020, 0.65, 0.45)
		add_trauma(0.20)
	var e := enemy as Enemy
	var is_boss: bool = enemy.get("boss") == true
	var is_elite: bool = e != null and e.elite
	var big: bool = points >= 40 or is_elite or is_boss
	arena_node.add_ripple(pos, 2.2 if is_boss else 1.0)
	var old_mult := multiplier
	multiplier = minf(9.9, multiplier + 0.06)
	if is_elite and proto_mult_gain > 0.0:
		multiplier = minf(9.9, multiplier + proto_mult_gain)
	var gain := int(round(float(points) * multiplier * proto_score_mul))
	score += gain
	kill_clock = 0.0
	_popup(pos, "+%d" % gain, color)
	var pcount := 8 if combo < 20 else 6
	Fx.burst(self, pos, color, pcount, 380.0, 5.0, Vector2.ZERO, 180.0, true)
	if Fx.budget("fx_ring") < 12:
		# 每种敌人用自己轮廓的边数收尾：方块 4、三角 3、五边形 5……
		var dsides := 6
		if e != null:
			match e.kind:
				"square":
					dsides = 4
				"tri":
					dsides = 3
				"penta", "orbiter":
					dsides = 5
				"gunner":
					dsides = 6
				"splitter":
					dsides = 8
		Fx.ring(self, pos, color, 58.0, 0.34, dsides, 2.6)
	add_trauma(0.16)
	if big:
		Fx.burst(self, pos, color, 20 if combo < 20 else 14, 500.0, 5.6)
		Fx.shards(self, pos, color, 12, 1.2)
		Fx.ring(self, pos, Color(2.2, 1.6, 2.0), 150.0, 0.7, 8, 1.8)
		if e != null and (is_elite or is_boss):
			Fx.shatter(self, pos, e._shape_points(), Color(color.r, color.g, color.b))
		# 尖刺只给精英/BOSS，普通五边形击杀已经有碎片+六边波，避免叠太多
		if is_elite or is_boss:
			Fx.starburst(self, pos, Color(2.2, 1.6, 2.0), 14, 190.0, 0.45)
		Fx.shockwave(self, pos, 0.045, 0.90, 0.65)
		Fx.hexwave(self, pos, 145.0 if not is_boss else 300.0, color,
				8 if not is_boss else 12, 0.55 if not is_boss else 0.80)
		spawn_vortex(pos, 110.0 if not is_boss else 230.0, color,
				0.55 if not is_boss else 0.85)
		pull_enemies(pos, 220.0 if not is_boss else 400.0, 280.0)
		add_trauma(0.35)
		punch(0.035)
		hit_stop(0.07, 0.12)
		push_enemies(pos, 150.0, 150.0)
	if not big:
		hit_stop(0.030, 0.20)
	Sfx.play("explode")
	mark_hud()
	_check_mult_threshold(old_mult)
	if is_boss:
		boss_node = null
		boss_bar.visible = false
		Fx.burst(self, pos, color, 90, 640.0, 9.0)
		Fx.burst(self, pos, Color(2.0, 1.8, 1.8), 40, 430.0, 5.5)
		Fx.shards(self, pos, color, 34, 1.8)
		Fx.ring(self, pos, color, 220.0, 0.8, 12, 1.4)
		Fx.ring(self, pos, Color(2.4, 1.4, 1.0), 330.0, 1.0, 24, 0.9)
		Fx.starburst(self, pos, Color(2.4, 1.5, 1.2), 24, 430.0, 0.65)
		Fx.shockwave(self, pos, 0.075, 1.20, 0.90)
		Fx.glitch(self, 1.00, 0.50)
		flash(0.22, 0.65)
		punch(0.06)
		add_trauma(0.95)
		hit_stop(0.12, 0.06)
		for i in 3:
			spawn_pickup.call_deferred(pos + Vector2(randf_range(-70.0, 70.0),
					randf_range(-60.0, 60.0)))
		toast("BOSS DOWN   +%d" % gain, color)
		# BOSS 战额外给一张卡：从 3 选 1 变成 4 选 1
		draft_count_next = 4
		rerolls += 1
		if _has_arg("--draftlog"):
			print("DRAFT boss -> 4 cards")
	elif is_elite or randf() < (0.5 if big else 0.12) * (1.0 + (player.luck if player != null else 0.0)):
		spawn_pickup.call_deferred(pos)
	if not is_boss and wave >= 6:
		var vol := clampf(0.10 + 0.02 * float(wave - 6), 0.0, 0.35)
		if randf() < vol:
			for i in 6:
				spawn_enemy_bullet(pos, Vector2.RIGHT.rotated(
						TAU * float(i) / 6.0 + randf_range(-0.2, 0.2)), 190.0)
	if e != null and e.kind == "splitter":
		spawn_split_child.call_deferred(pos, 0)
		spawn_split_child.call_deferred(pos, 1)
	_check_wave_clear.call_deferred()


func _check_wave_clear() -> void:
	if state != "wave" or spawn_left > 0 or not enemies.is_empty():
		return
	state = "clear"
	var perfect := wave_hits == 0
	var bonus := wave * 50 + (wave * 100 if perfect else 0)
	score += bonus
	_update_hud()
	var text := "WAVE CLEAR\n+%d" % bonus
	if perfect:
		text = "PERFECT WAVE\n+%d" % bonus
	announce(text, Color(1.4, 2.6, 0.9), 0.9)
	# BOSS 前提醒：下一波是 BOSS 时提示可以暂停换装
	if (wave + 1) % 5 == 0 and not active_skills.is_empty():
		await get_tree().create_timer(0.5, true, false, true).timeout
		toast("BOSS NEXT — ESC TO SWAP SKILLS", Color(2.4, 1.6, 0.6))
	_clear_sequence()
	Fx.shockwave(self, ARENA.get_center(), 0.060, 1.10, 0.70)
	arena_node.add_ripple(ARENA.get_center(), 2.4)
	flash(0.04, 0.30)
	punch(0.04)
	hit_stop(0.14, 0.25)
	Sfx.play("wave")
	spawn_pickup(Vector2(640.0 + randf_range(-140.0, 140.0),
			360.0 + randf_range(-70.0, 70.0)))
	await get_tree().create_timer(1.4, true, false, true).timeout
	if state == "clear":
		_show_upgrade_draft()


func _overload_blast() -> void:
	# 连杀超载：CHAIN 每 30 的倍数，以玩家为中心打一发冲击
	if player == null:
		return
	var c := player.position
	var dmg := int(round(30.0 * _wave_scale()))
	_damage_radius(c, 280.0, dmg, true)
	Fx.ring(self, c, Color(2.6, 1.7, 0.6), 330.0, 0.6, 12, 1.7)
	Fx.starburst(self, c, Color(2.6, 1.9, 0.6), 18, 320.0, 0.5)
	flash(0.10, 0.30)
	toast("OVERLOAD  x%d" % combo, Color(2.6, 2.0, 0.5))
	Sfx.play("explode")


func _clear_sequence() -> void:
	# 清场结算的几何序列：6 边 → 12 边 → 24 边逐层扩散，最后补一圈尖刺
	var c := ARENA.get_center()
	Fx.ring(self, c, Color(0.9, 2.4, 2.4), 240.0, 0.50, 6, 2.4)
	await get_tree().create_timer(0.10, true, false, true).timeout
	Fx.ring(self, c, Color(1.2, 2.4, 2.0), 430.0, 0.62, 12, 1.6)
	await get_tree().create_timer(0.10, true, false, true).timeout
	Fx.ring(self, c, Color(1.4, 2.6, 1.8), 560.0, 0.80, 18, 1.0)
	Fx.starburst(self, c, Color(0.8, 1.9, 1.9), 16, 420.0, 0.7)


func player_hit() -> void:
	if state == "over" or player == null:
		return
	if not player.alive or player.invuln > 0.0:
		return
	wave_hits += 1
	if player.shields > 0:
		player.consume_shield()
		Fx.ring(self, player.position, Color(0.5, 1.6, 2.8), 90.0, 0.45)
		Fx.burst(self, player.position, Color(0.5, 1.6, 2.8), 30, 300.0, 4.5)
		Fx.shockwave(self, player.position, 0.030, 0.62, 0.50)
		arena_node.add_ripple(player.position, 1.4)
		push_enemies(player.position, 200.0, 240.0)
		flash(0.14, 0.30)
		Fx.glitch(self, 0.45, 0.22)
		add_trauma(0.40)
		punch(0.02)
		Sfx.play("shield")
		_update_stats()
		return
	lives -= 1
	_update_hud()
	Fx.burst(self, player.position, Color(1.2, 2.4, 2.8), 70, 460.0, 7.5)
	Fx.burst(self, player.position, Color(1.8, 1.8, 2.0), 20, 300.0, 4.0)
	Fx.shards(self, player.position, Color(1.2, 2.4, 2.8), 18, 1.2)
	Fx.ring(self, player.position, Color(1.2, 2.4, 2.8), 140.0, 0.5, 8, 2.6)
	Fx.ring(self, player.position, Color(1.4, 1.6, 2.0), 220.0, 0.7, 12, 1.4)
	Fx.starburst(self, player.position, Color(1.6, 1.8, 2.4), 16, 260.0, 0.5)
	Fx.shockwave(self, player.position, 0.065, 1.05, 0.70)
	arena_node.add_ripple(player.position, 2.2)
	push_enemies(player.position, 320.0, 420.0)
	flash(0.42, 0.40)
	Fx.glitch(self, 0.90, 0.35)
	punch(0.06)
	add_trauma(0.9)
	hit_stop(0.12, 0.05)
	Sfx.play("death")
	if lives <= 0 and not last_stand_used:
		_start_last_stand()
	elif lives <= 0:
		_game_over()
	else:
		player.respawn()
		Fx.ring(self, ARENA.get_center(), Color(0.6, 2.2, 2.6), 90.0, 0.5)
		Fx.burst(self, ARENA.get_center(), Color(0.5, 2.0, 2.4), 20, 200.0, 4.0)


func _start_last_stand() -> void:
	# 最后一搏（设计稿 CONTENT_V2）：每局一次。生命停在 0，5 秒无敌 +
	# 双倍伤害 + 敌人与敌弹半速；撑过去才补 1 条命，否则直接结束。
	last_stand_used = true
	player.invuln = 5.0
	slow_mul = 0.5
	last_stand_t = 5.0
	announce("LAST  STAND
5 SECONDS", Color(2.6, 1.6, 0.6), 1.2)
	Fx.ring(self, player.position, Color(2.6, 1.8, 0.6), 360.0, 1.0, 12, 1.4)
	Fx.ring(self, player.position, Color(2.6, 1.2, 0.4), 520.0, 1.2, 24, 0.8)
	Fx.starburst(self, player.position, Color(2.6, 1.9, 0.7), 20, 420.0, 0.8)
	Fx.shockwave(self, player.position, 0.075, 1.20, 0.9)
	flash(0.30, 0.6)
	add_trauma(0.9)
	hit_stop(0.16, 0.08)
	Sfx.play("shield")
	_update_hud()


func _tick_last_stand(delta: float) -> void:
	if last_stand_t <= 0.0:
		return
	last_stand_t -= delta
	if last_stand_t <= 0.0:
		slow_mul = 1.0
		if player != null and player.alive:
			lives = 1
			_update_hud()
			toast("LAST STAND SURVIVED", Color(1.6, 2.4, 1.8))
		else:
			_game_over()


func _game_over() -> void:
	state = "over"
	player.die()
	flash(0.28, 0.7)
	punch(0.08)
	var prev_best_wave := _load_best_wave()
	var prev_best_score := _load_best()
	var lines := ["GAME OVER",
			"WAVE %d   ·   %d KILLS   ·   x%.1f PEAK" % [wave, kills, peak_mult],
			"SCORE %06d" % score]
	if wave > prev_best_wave:
		lines.append("NEW  BEST WAVE")
	elif score > prev_best_score:
		lines.append("NEW  BEST SCORE")
	lines.append("PRESS  [R]  TO RESTART")
	announce("\n".join(lines), Color(2.6, 0.5, 0.6), 9999.0)
	Sfx.play("gameover")
	_save_progress()


func _owned_lvl(id: String) -> int:
	return int(up_levels.get(id, 0))


func _slot_cap() -> int:
	# 技能槽解锁：开局 2，清波 4 后 3，清波 9 后 4
	if wave >= 8:
		return 4
	if wave >= 3:
		return 3
	return 2


func _equip_skill(id: String) -> String:
	# 返回 "ACTIVE" 或 "RESERVE"
	if active_skills.has(id):
		return "ACTIVE"
	if active_skills.size() < _slot_cap():
		active_skills.append(id)
		return "ACTIVE"
	return "RESERVE"


func _skill_power() -> float:
	# ACTIVE SYNC +20%（4 槽解锁后生效） + RESERVE LINK 每级储备 +1%（上限 +16%）
	var power := 1.0
	if _slot_cap() >= 4:
		power *= 1.20
	var reserve := 0
	for u in UPGRADES:
		if str(u.get("kind", "")) != "skill":
			continue
		var sid := str(u["id"])
		if active_skills.has(sid):
			continue
		reserve += _owned_lvl(sid)
	power *= 1.0 + minf(0.01 * float(reserve), 0.16)
	power *= proto_skill_dmg
	return power


func _skill_lvl(id: String) -> int:
	# 执行路径：只有装备在主动槽的技能才会施放
	if not active_skills.has(id):
		return 0
	return int(up_levels.get(id, 0))


func _wave_scale() -> float:
	return 1.0 + 0.06 * float(maxi(wave - 1, 0))


func _tick_skills(delta: float) -> void:
	if player == null:
		return
	for id in SKILL_CD_IDS:
		var lvl := _skill_lvl(id)
		if lvl <= 0:
			continue
		var cd := float(skill_cd.get(id, 0.0)) - delta
		if cd <= 0.0:
			cd = _skill_cooldown(id, lvl) if _cast_skill(id, lvl) else 0.35
		skill_cd[id] = cd
	_sync_drones()
	_sync_aura(delta)
	skill_hud_t -= delta
	if skill_hud_t <= 0.0:
		skill_hud_t = 0.1
		_update_skills_hud()


func _skill_cooldown(id: String, lvl: int) -> float:
	match id:
		"skill_lance":
			return maxf(4.5, 10.0 - 1.6 * float(lvl - 1)) * proto_cd_mul
		"skill_nova":
			return maxf(12.0, 30.0 - 6.0 * float(lvl - 1)) * proto_cd_mul
		"skill_tesla":
			return maxf(1.4, 4.0 - 0.6 * float(lvl - 1)) * proto_cd_mul
		"skill_missile":
			return maxf(2.0, 3.5 - 0.5 * float(lvl - 1)) * proto_cd_mul
		"skill_well":
			return maxf(7.0, 12.0 - 1.5 * float(lvl - 1)) * proto_cd_mul
		"skill_mine":
			return maxf(1.5, 2.5 - 0.3 * float(lvl - 1)) * proto_cd_mul
	return 5.0


func _cast_skill(id: String, lvl: int) -> bool:
	match id:
		"skill_lance":
			if enemies.is_empty():
				return false
			var x := _best_lance_x()
			var dmg := int(round((14.0 + 10.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
			var o: Node2D = OrbitalScript.new()
			o.setup(x, dmg, self)
			add_child(o)
			if lvl >= 4:
				var x2 := _second_lance_x(x)
				if x2 >= 0.0:
					var o2: Node2D = OrbitalScript.new()
					o2.setup(x2, dmg, self)
					add_child(o2)
			Sfx.play("laser")
			return true
		"skill_nova":
			return _cast_nova(lvl)
		"skill_tesla":
			return _cast_tesla(lvl)
		"skill_missile":
			return _cast_missiles(lvl)
		"skill_well":
			return _cast_well(lvl)
		"skill_mine":
			return _cast_mine(lvl)
	return false


func _second_lance_x(x1: float) -> float:
	# 满级激光的第二列：至少离第一列 110px，避免两束叠在一起
	var best_x := -1.0
	var best_n := 0
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		if absf(e.position.x - x1) < 110.0:
			continue
		var cnt := 0
		for o in enemies:
			if not is_instance_valid(o) or not o.alive:
				continue
			if absf(o.position.x - e.position.x) < 46.0:
				cnt += 1
		if cnt > best_n:
			best_n = cnt
			best_x = e.position.x
	return best_x


func _best_lance_x() -> float:
	# 选敌人最密集的那一列开炮（O(n²)，每 10 秒才跑一次）
	var best_x := ARENA.get_center().x
	var best_n := -1
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var cnt := 0
		for o in enemies:
			if not is_instance_valid(o) or not o.alive:
				continue
			if absf(o.position.x - e.position.x) < 46.0:
				cnt += 1
		if cnt > best_n:
			best_n = cnt
			best_x = e.position.x
	return best_x


func lance_damage(x: float, dmg: int) -> void:
	var hit := 0
	for node in enemies.duplicate():
		if not is_instance_valid(node) or not node.alive:
			continue
		if absf(node.position.x - x) > 52.0:
			continue
		node.damage(dmg, Vector2.DOWN)
		Fx.burst(self, node.position, Color(1.8, 0.8, 2.4), 10, 260.0, 3.5)
		hit += 1
	flash(0.10, 0.28)
	add_trauma(0.30)
	if hit > 0:
		punch(0.02)


func _cast_nova(lvl: int) -> bool:
	if player == null:
		return false
	var dmg := int(round((26.0 + 22.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
	var c := player.position
	# 联动：同时拥有「引力场」时，新星变成 GRAVITY NOVA——
	# 伤害 +35%，并在爆心留下一个短暂的引力场把残余敌人吸进来。
	var combo := _skill_lvl("skill_well") > 0
	if combo:
		dmg = int(round(float(dmg) * 1.35))
		toast("GRAVITY NOVA", Color(2.4, 1.2, 2.6))
		var w: Node2D = WellScript.new()
		w.setup(self, c, maxi(int(dmg * 0.25), 1), 300.0, 0.8)
		add_child(w)
		if _has_arg("--combolog"):
			print("COMBO gravity-nova x1.35")
	Fx.shockwave(self, c, 0.070, 1.0, 0.75)
	Fx.ring(self, c, Color(2.6, 1.3, 0.5), 360.0, 0.70, 16, 1.2)
	Fx.ring(self, c, Color(2.2, 0.7, 2.4), 240.0, 0.50, 8, 2.2)
	Fx.starburst(self, c, Color(2.6, 1.4, 0.6), 20, 380.0, 0.55)
	flash(0.20, 0.55)
	add_trauma(0.70)
	punch(0.03)
	Sfx.play("explode")
	for node in enemies.duplicate():
		if not is_instance_valid(node) or not node.alive:
			continue
		var d: Vector2 = node.position - c
		var dist := d.length()
		if dist > 340.0:
			continue
		var n := d / maxf(dist, 0.001)
		node.damage(dmg, n)
		if node.has_method("knockback"):
			node.knockback(n * 300.0)
	return true


func _cast_tesla(lvl: int) -> bool:
	if player == null or enemies.is_empty():
		return false
	var dmg := int(round((4.0 + 3.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
	var targets := _nearest_enemies(player.position, 620.0, 2 + lvl)
	if targets.is_empty():
		return false
	for node in targets:
		Fx.lightning(self, player.position, node.position, Color(1.0, 1.8, 2.6), true)
		node.damage(dmg, (node.position - player.position).normalized())
	Sfx.play("hit")
	return true


func _cast_missiles(lvl: int) -> bool:
	if player == null:
		return false
	var n := 1 + lvl
	var targets := _nearest_enemies(player.position, 720.0, n)
	if targets.is_empty():
		return false
	var dmg := int(round((6.0 + 5.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
	for i in n:
		var tgt = targets[i % targets.size()]
		var m: Node2D = MissileScript.new()
		m.setup(self, player.position, tgt, dmg)
		add_child(m)
	Sfx.play("missile")
	return true


func _cast_well(lvl: int) -> bool:
	var target = _densest_enemy()
	if target == null:
		return false
	var dmg := int(round((5.0 + 4.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
	var w: Node2D = WellScript.new()
	w.setup(self, target.position, dmg, 240.0 + 20.0 * float(lvl), 1.4)
	add_child(w)
	Sfx.play("well")
	return true


func _cast_mine(lvl: int) -> bool:
	if player == null:
		return false
	if get_tree().get_nodes_in_group("skill_mine").size() >= 12:
		return true
	var dmg := int(round((14.0 + 11.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
	var m: Node2D = MineScript.new()
	m.add_to_group("skill_mine")
	m.setup(self, player.position, dmg, Color(2.4, 1.6, 0.5))
	add_child(m)
	Sfx.play("mine")
	return true


func missile_boom(pos: Vector2, dmg: int) -> void:
	Fx.burst(self, pos, Color(2.6, 1.0, 1.5), 14, 320.0, 4.0)
	Fx.ring(self, pos, Color(2.6, 1.0, 1.5), 70.0, 0.30, 4, 5.0)
	_damage_radius(pos, 54.0, dmg)
	Sfx.play("hit")


func mine_boom(pos: Vector2, dmg: int) -> void:
	Fx.ring(self, pos, Color(2.4, 1.6, 0.5), 120.0, 0.35, 8, 2.2)
	Fx.burst(self, pos, Color(2.6, 1.8, 0.6), 18, 380.0, 4.5)
	_damage_radius(pos, 104.0, dmg, true)
	add_trauma(0.10)
	Sfx.play("explode")
	# 联动：拥有连锁闪电时，地雷变成"电磁雷"，爆炸后额外放电
	if _skill_lvl("skill_tesla") > 0:
		if _has_arg("--combolog"):
			print("COMBO tesla-mine")
		var arcs := _nearest_enemies(pos, 260.0, 3)
		for node in arcs:
			if node.position.distance_to(pos) < 24.0:
				continue
			Fx.lightning(self, pos, node.position, Color(1.6, 2.2, 0.8), true)
			node.damage(maxi(dmg / 2, 1), (node.position - pos).normalized())


func well_pull(center: Vector2, radius: float, force: float) -> void:
	pull_enemies(center, radius, force)


func well_damage(center: Vector2, radius: float, dmg: int) -> void:
	_damage_radius(center, radius, dmg)


func well_tick(center: Vector2, radius: float, dmg: int, force: float) -> void:
	# 单趟遍历同时完成吸附与伤害（原来 well.gd 要分两次遍历敌人）
	var r2 := radius * radius
	for node in enemies.duplicate():
		if not is_instance_valid(node) or node.get("alive") != true:
			continue
		var d: Vector2 = node.position - center
		var dist2 := d.length_squared()
		if dist2 > r2:
			continue
		var dist := sqrt(dist2)
		var n := d / maxf(dist, 0.001)
		var e := node as Enemy
		if e != null:
			e.knockback(-n * (1.0 - dist / radius) * force)
		node.damage(dmg, n)


func _damage_radius(center: Vector2, radius: float, dmg: int, knock := false) -> int:
	var hits := 0
	var r2 := radius * radius
	for node in enemies.duplicate():
		if not is_instance_valid(node) or node.get("alive") != true:
			continue
		var d: Vector2 = node.position - center
		var dist2 := d.length_squared()
		if dist2 > r2:
			continue
		var n := d / maxf(sqrt(dist2), 0.001)
		node.damage(dmg, n)
		if knock and node.has_method("knockback"):
			node.knockback(n * 180.0)
		hits += 1
	return hits


func _densest_enemy() -> Node:
	var best = null
	var best_n := -1
	for e in enemies:
		if not is_instance_valid(e) or e.get("alive") != true:
			continue
		var cnt := 0
		for o in enemies:
			if not is_instance_valid(o) or o.get("alive") != true:
				continue
			if o.position.distance_squared_to(e.position) < 120.0 * 120.0:
				cnt += 1
		if cnt > best_n:
			best_n = cnt
			best = e
	return best


func _aura_radius(lvl: int) -> float:
	return 96.0 + 22.0 * float(lvl - 1)


func _sync_aura(delta: float) -> void:
	var lvl := _skill_lvl("skill_aura")
	if lvl <= 0:
		if plasma_ring != null:
			plasma_ring.visible = false
		return
	if player == null:
		return
	var r := _aura_radius(lvl)
	if plasma_ring == null:
		plasma_ring = Line2D.new()
		plasma_ring.closed = true
		plasma_ring.width = 1.0
		plasma_ring.default_color = Color(1.8, 0.6, 2.6, 0.10)
		plasma_ring.antialiased = true
		plasma_ring.z_index = 1
		add_child(plasma_ring)
	if absf(float(plasma_ring.get_meta("r", 0.0)) - r) > 0.01:
		plasma_ring.set_meta("r", r)
		# 八边形而不是圆：与整体几何风格一致，也更便宜
		var pts := PackedVector2Array()
		for i in 8:
			var a := TAU * float(i) / 8.0
			pts.append(Vector2(cos(a), sin(a)) * r)
		plasma_ring.points = pts
	plasma_ring.position = player.position
	plasma_ring.rotation += delta * 0.9
	# 光环不再常驻显示：只在真的灼烧到敌人时闪一下，避免战机外面永远套着八边形
	if aura_flash > 0.0:
		aura_flash -= delta
		plasma_ring.visible = true
	else:
		plasma_ring.visible = false
	aura_tick -= delta
	if aura_tick <= 0.0:
		aura_tick = 0.35
		var dmg := int(round((2.0 + 2.0 * float(lvl - 1)) * _wave_scale() * _skill_power()))
		if _damage_radius(player.position, r, dmg) > 0:
			aura_flash = 0.09
			Fx.ring(self, player.position, Color(1.8, 0.6, 2.6, 0.9), r, 0.22, 8, 1.2)


func nearest_enemy(pos: Vector2, max_dist: float) -> Node:
	var best = null
	var bd := max_dist * max_dist
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d2 := pos.distance_squared_to(e.position)
		if d2 < bd:
			bd = d2
			best = e
	return best


func _nearest_enemies(pos: Vector2, max_dist: float, count: int) -> Array:
	var cand: Array = []
	var lim := max_dist * max_dist
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d2 := pos.distance_squared_to(e.position)
		if d2 <= lim:
			cand.append({"e": e, "d": d2})
	cand.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var out: Array = []
	for i in mini(count, cand.size()):
		out.append(cand[i]["e"])
	return out


func _sync_drones() -> void:
	var want := _skill_lvl("skill_drone")
	while drones.size() > want:
		var d = drones.pop_back()
		if is_instance_valid(d):
			d.queue_free()
	if want <= 0 or player == null:
		return
	# 审计：无人机满级 DPS 318 是 8 技能中位的 5.3 倍（还额外继承了玩家穿透）
	var dmg := int(round((4.0 + 2.0 * float(want - 1)) * _wave_scale() * _skill_power()))
	var interval := 0.75 - 0.06 * float(want - 1)
	# 联动：拥有等离子光环时，无人机"过载"，射速 +18%
	if _skill_lvl("skill_aura") > 0:
		interval *= 0.85
	while drones.size() < want:
		var idx := drones.size()
		var d: Node2D = DroneScript.new()
		d.setup(self, player, TAU * float(idx) / float(want),
				62.0 + 14.0 * float(idx), dmg, interval, 2 if want >= 3 else 1)
		add_child(d)
		drones.append(d)


func _update_skills_hud() -> void:
	if skills_label == null:
		return
	var parts: Array[String] = []
	if _skill_lvl("skill_lance") > 0:
		parts.append("LANCE %.1fs" % maxf(float(skill_cd.get("skill_lance", 0.0)), 0.0))
	if _skill_lvl("skill_nova") > 0:
		parts.append("NOVA %.1fs" % maxf(float(skill_cd.get("skill_nova", 0.0)), 0.0))
	if _skill_lvl("skill_tesla") > 0:
		parts.append("TESLA %.1fs" % maxf(float(skill_cd.get("skill_tesla", 0.0)), 0.0))
	if _skill_lvl("skill_drone") > 0:
		parts.append("DRONE x%d" % _skill_lvl("skill_drone"))
	if _skill_lvl("skill_missile") > 0:
		parts.append("MISSILE %.1fs" % maxf(float(skill_cd.get("skill_missile", 0.0)), 0.0))
	if _skill_lvl("skill_well") > 0:
		parts.append("WELL %.1fs" % maxf(float(skill_cd.get("skill_well", 0.0)), 0.0))
	if _skill_lvl("skill_mine") > 0:
		parts.append("MINE %.1fs" % maxf(float(skill_cd.get("skill_mine", 0.0)), 0.0))
	if _skill_lvl("skill_aura") > 0:
		parts.append("AURA %d" % _skill_lvl("skill_aura"))
	var used := active_skills.size()
	skills_label.text = "SLOTS %d/%d   " % [used, _slot_cap()] + "   ".join(parts)


func mark_hud() -> void:
	# 击杀等高频路径只打脏标记，_process 里按 60ms 合并刷新，
	# 避免每个击杀都让 4 个 Label 重新排版。
	hud_dirty = true


func _update_hud() -> void:
	hud_dirty = false
	hud_t = 0.06
	score_label.text = "SCORE  %06d" % score
	mult_label.text = "x%.1f" % multiplier
	var c := Color(1.2, 2.2, 2.6)
	if multiplier >= 6.0:
		c = Color(2.6, 0.8, 2.2)
	elif multiplier >= 3.0:
		c = Color(2.4, 2.2, 0.6)
	if c != mult_color:
		mult_color = c
		mult_label.add_theme_color_override("font_color", c)
	if combo > 1:
		combo_label.text = "CHAIN  %d" % combo
		combo_label.visible = true
	else:
		combo_label.visible = false
	lives_label.text = "SHIPS  " + "▲ ".repeat(maxi(lives, 0)).strip_edges()


# ---------------------------------------------------------------- 奖励 / 肉鸽强化

func spawn_pickup(pos: Vector2, forced := "", ignore_cap := false) -> void:
	# 设计案：每波掉落上限 8 个，溢出直接转分数（同时减少同屏拾取节点）
	if forced == "" and not ignore_cap and drops_wave >= proto_drop_cap:
		score += 150
		mark_hud()
		return
	if forced == "":
		drops_wave += 1
	var kind := forced
	if kind == "":
		var r := randf()
		if r < 0.24:
			kind = "rapid"
		elif r < 0.44:
			kind = "multi"
		elif r < 0.60:
			kind = "shield"
		elif r < 0.74:
			kind = "skill"
		elif r < 0.86:
			kind = "bomb"
		elif r < 0.97:
			kind = "mult"
		else:
			kind = "life"
	if kind == "life" and lives >= 4:
		kind = "mult"
	# 审计：15 波后 74% 的掉落因为对应属性已满而只换分数
	if not _pickup_usable(kind):
		var fallback: Array[String] = ["damage", "pierce", "velocity", "skill", "mult"]
		kind = fallback[randi() % fallback.size()]
	var p = PickupScript.new()
	p.setup(kind, self, player)
	p.position = pos
	p.z_index = 2
	add_child(p)


func _pickup_usable(kind: String) -> bool:
	if player == null:
		return true
	match kind:
		"rapid":
			return player.fire_interval_scale > 0.54
		"multi":
			return player.extra_bullets < 3
		"shield":
			return player.shields < 3
		"life":
			return lives < 5
	return true


func collect_pickup(kind: String, pos: Vector2) -> void:
	var col := Color(0.6, 2.2, 2.6)
	var text := ""
	match kind:
		"rapid":
			player.apply_upgrade("rapid")
			col = Color(0.4, 2.6, 2.2)
			text = "RAPID FIRE"
		"multi":
			player.apply_upgrade("multi")
			col = Color(2.6, 2.2, 0.4)
			text = "MULTISHOT +1"
		"shield":
			if proto_no_shield:
				score += 250
				text = "+250"
			elif player.shields < 3:
				player.add_shield()
				text = "SHIELD +1"
			else:
				score += 250
				text = "+250"
			col = Color(0.6, 1.4, 2.8)
		"mult":
			multiplier = minf(9.9, multiplier + 0.5)
			col = Color(2.2, 0.8, 2.8)
			text = "x%.1f" % multiplier
		"damage":
			player.apply_upgrade("damage")
			text = "HEAVY ROUNDS"
			col = Color(2.6, 1.2, 0.4)
		"pierce":
			player.apply_upgrade("pierce")
			text = "PIERCE +1"
			col = Color(2.2, 0.8, 2.8)
		"velocity":
			player.apply_upgrade("velocity")
			text = "VELOCITY +20%"
			col = Color(1.6, 2.2, 2.8)
		"skill":
			var got := ""
			var pool: Array[String] = []
			for u in UPGRADES:
				var sid: String = str(u["id"])
				if str(u.get("kind", "")) != "skill":
					continue
				if int(up_levels.get(sid, 0)) < int(u["max"]):
					pool.append(sid)
			if pool.is_empty():
				score += 400
				text = "+400"
			else:
				got = pool[randi() % pool.size()]
				var was_zero := int(up_levels.get(got, 0)) == 0
				up_levels[got] = int(up_levels.get(got, 0)) + 1
				if was_zero:
					_equip_skill(got)
				text = "SKILL  " + got.trim_prefix("skill_").to_upper()
				if _has_arg("--picklog"):
					print("PICKUP skill=%s lv=%d" % [got, int(up_levels.get(got, 0))])
			col = Color(1.6, 2.4, 1.2)
		"bomb":
			col = Color(2.8, 1.4, 0.4)
			text = "BOMB"
			if _has_arg("--picklog"):
				print("PICKUP bomb")
			_instant_bomb()
	Fx.burst(self, pos, col, 22, 240.0, 3.2)
	Fx.ring(self, pos, col, 48.0, 0.32, 4, 3.4)
	flash(0.05, 0.18)
	Sfx.play("pickup")
	toast(text, col)
	_update_hud()
	_update_stats()


func _instant_bomb() -> void:
	# 拾取即引爆：一圈中等伤害 + 击退，清出呼吸空间
	if player == null:
		return
	var c := player.position
	var dmg := int(round(40.0 * _wave_scale()))
	Fx.shockwave(self, c, 0.05, 0.85, 0.6)
	Fx.ring(self, c, Color(2.8, 1.4, 0.4), 300.0, 0.6, 12, 1.6)
	Fx.starburst(self, c, Color(2.8, 1.5, 0.5), 18, 320.0, 0.55)
	flash(0.16, 0.4)
	add_trauma(0.5)
	Sfx.play("explode")
	for node in enemies.duplicate():
		if not is_instance_valid(node) or node.get("alive") != true:
			continue
		var d: Vector2 = node.position - c
		var dist := d.length()
		if dist > 300.0:
			continue
		var n := d / maxf(dist, 0.001)
		node.damage(dmg, n)
		if node.has_method("knockback"):
			node.knockback(n * 320.0)


func _roll_upgrades(count: int) -> Array:
	var pool: Array = []
	var skills: Array = []
	for u in UPGRADES:
		var id: String = str(u["id"])
		if int(up_levels.get(id, 0)) >= int(u["max"]):
			continue
		pool.append(u)
		if str(u.get("kind", "")) == "skill":
			skills.append(u)
	pool.shuffle()
	var out: Array = []
	var n := mini(count, pool.size())
	for i in n:
		var card: Dictionary = pool[i].duplicate()
		card["level"] = int(up_levels.get(str(card["id"]), 0))
		out.append(card)
	# 前三波保证至少出现一张技能卡：让玩家尽早接触"自动武器"这一层
	if wave <= 3 and not skills.is_empty() and not out.is_empty():
		var has_skill := false
		for c in out:
			if str(c.get("kind", "")) == "skill":
				has_skill = true
				break
		if not has_skill:
			skills.shuffle()
			var picked: Dictionary = skills[0].duplicate()
			picked["level"] = int(up_levels.get(str(picked["id"]), 0))
			out[out.size() - 1] = picked
	return out


func _protocol_ok(p: Dictionary) -> bool:
	var id := str(p["id"])
	if wave < int(p.get("min_wave", 1)):
		return false
	if id == last_protocol_id:
		return false
	if id == "proto_surge" and active_skills.is_empty():
		return false
	# 注意：协议选择发生在 elite_wave 赋值之前，这里必须自己推算本波是否为精英波
	var upcoming_elite := wave % 7 == 0 and wave % 5 != 0
	if (id == "proto_siege" or id == "proto_elitehunt") and upcoming_elite:
		return false
	if id == "proto_drought" and wave % 11 == 0:
		return false
	if id == "proto_truce" and wave >= 40:
		return false
	return true


func _protocol_candidates() -> Array:
	var out: Array = []
	for p in PROTOCOLS:
		if _protocol_ok(p):
			out.append(p)
	return out


func _pick_protocol(pool: Array) -> Dictionary:
	# 按 weight 加权抽 1 个（取出后从池里移除，保证两张不重复）
	var total := 0.0
	for p in pool:
		total += float(p.get("weight", 1.0))
	var roll := randf() * total
	for i in pool.size():
		roll -= float(pool[i].get("weight", 1.0))
		if roll <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


func _show_protocol_draft() -> void:
	var pool := _protocol_candidates()
	var cards: Array = []
	var picks := mini(2, pool.size())
	for i in picks:
		var chosen := _pick_protocol(pool)
		pool.erase(chosen)
		var c: Dictionary = chosen.duplicate()
		c["max"] = 1
		c["level"] = 0
		c["kind"] = "proto"
		cards.append(c)
	# 候选不足 2 条时用 SAFE PASS 补位
	while cards.size() < 2:
		cards.append({"id": "proto_safe", "title": "SAFE PASS", "desc": "本波不做任何改动
立即 +500 分",
				"color": Color(0.6, 1.8, 1.8), "max": 1, "level": 0, "kind": "proto"})
	var picked := ""
	if autoplay:
		picked = str(cards[randi() % cards.size()]["id"])
	else:
		if hud != null:
			hud.visible = false
		upgrade_ui.show_cards(cards, "WAVE %d — CHOOSE A PROTOCOL" % wave, 0, 10.0)
		get_tree().paused = true
		picked = str(await upgrade_ui.chosen)
		get_tree().paused = false
		if hud != null:
			hud.visible = true
	_apply_protocol(picked)


func _apply_protocol(id: String) -> void:
	var label := id
	match id:
		"proto_overclock":
			proto_hp_mul = 1.25
			proto_drop_cap = 12
			proto_score_mul = 1.25
		"proto_blitz":
			proto_speed_mul = 1.30
			proto_hp_mul = 0.85
			proto_score_mul = 1.20
			proto_fire_mul = 1.15
		"proto_truce":
			proto_no_elite = true
			rerolls += 1
			boss_hp_tax = 1.20
		"proto_treasure":
			proto_hp_mul = 1.15
			proto_drop_cap = 10
			proto_bonus_pickups = 3
			proto_score_mul = 1.10
		"proto_swarm":
			proto_spawn_mul = 1.0
			proto_hp_mul = 0.75
			proto_drop_cap = 9
			proto_score_mul = 1.25
			proto_spawn_bonus = 8
		"proto_surge":
			proto_cd_mul = 0.70
			proto_skill_dmg = 1.15
			proto_hp_mul = 1.15
			proto_score_mul = 1.15
		"proto_siege":
			proto_hp_mul = 1.40
			proto_spawn_mul = 0.75
			proto_score_mul = 1.30
		"proto_glass":
			proto_dmg_mul = 1.30
			proto_score_mul = 1.40
			proto_hp_mul = 1.10
			proto_move_mul = 0.80
			proto_no_shield = true
			if player != null:
				player.shields = 0
				player._update_shield()
		"proto_drought":
			proto_drop_cap = 0
			proto_dmg_mul = 1.40
			proto_score_mul = 2.00
		"proto_elitehunt":
			proto_elite_add = 0.15
			proto_score_mul = 1.30
			proto_mult_gain = 0.10
			# 联动：本波精英必带爆裂词缀（与敌人词缀系统显式挂钩）
			proto_affix_volatile = true
		"proto_safe":
			score += 500
			mark_hud()
	var data := {}
	for p in PROTOCOLS:
		if str(p["id"]) == id:
			data = p
			break
	if not data.is_empty():
		label = str(data["title"])
		toast("PROTOCOL  " + label, data["color"])
		if player != null:
			Fx.protocol_lock(self, player.position, data["color"], 8)
	for i in proto_bonus_pickups:
		spawn_pickup(Vector2(randf_range(180.0, 1100.0), randf_range(160.0, 560.0)), "", true)
	last_protocol_id = id
	if autoplay and _has_arg("--protocollog"):
		print("PROTOCOL wave=%d %s" % [wave, id])


func _on_reroll_requested() -> void:
	if rerolls <= 0 or not get_tree().paused:
		return
	rerolls -= 1
	var cards := _roll_upgrades(draft_count_next)
	upgrade_ui.show_cards(cards, "WAVE CLEARED — CHOOSE AN UPGRADE", rerolls)


func _show_upgrade_draft() -> void:
	var cards := _roll_upgrades(draft_count_next)
	draft_count_next = 3
	if cards.is_empty():
		start_wave()
		return
	if autoplay:
		if _has_arg("--draftlog"):
			var ids: Array[String] = []
			for c in cards:
				ids.append(str(c["id"]))
			print("DRAFT wave=%d [%s]" % [wave, ", ".join(ids)])
		_on_upgrade_chosen(str(cards[randi() % cards.size()]["id"]))
		return
	if announce_tween and announce_tween.is_valid():
		announce_tween.kill()
	announce_label.modulate.a = 0.0
	toast_label.modulate.a = 0.0
	# 卡面自带深色遮罩，但 0.82 挡不住 HUD，直接隐藏更干净
	if hud != null:
		hud.visible = false
	upgrade_ui.show_cards(cards, "WAVE CLEARED — CHOOSE AN UPGRADE", rerolls)
	get_tree().paused = true
	if _has_arg("--autopick"):
		# 测试用：暂停状态下模拟按 1，验证 ALWAYS 输入链路
		await get_tree().create_timer(0.5, true, false, true).timeout
		var ev := InputEventKey.new()
		ev.keycode = KEY_1
		ev.pressed = true
		Input.parse_input_event(ev)


func _on_upgrade_chosen(id: String) -> void:
	if get_tree().paused:
		get_tree().paused = false
	if hud != null:
		hud.visible = true
	var before := int(up_levels.get(id, 0))
	up_levels[id] = before + 1
	var data := _upgrade_data(id)
	if str(data.get("kind", "")) == "skill" and before == 0:
		var slot := _equip_skill(id)
		toast("SKILL " + str(data.get("title", id)) + " → " + slot, Color(1.4, 2.2, 1.4))
		if player != null:
			Fx.slot_pulse(self, player.position, Color(data.get("color", Color(0.9, 2.2, 2.6))))
	_apply_upgrade(id)
	_update_hud()
	_update_stats()
	if str(data.get("kind", "")) == "skill" and up_levels[id] == int(data["max"]):
		_evolution_fx(str(data.get("title", id)), Color(data["color"]))
	start_wave()


func _evolution_fx(title: String, col: Color) -> void:
	# 技能满级（进化）时刻：给一次独立的结算反馈，让玩家知道自己拿到了什么
	announce("EVOLVED
" + title, col, 1.0)
	if player != null:
		var c := player.position
		Fx.ring(self, c, col, 210.0, 0.65, 6, 2.2)
		Fx.ring(self, c, col, 320.0, 0.85, 12, 1.3)
		Fx.starburst(self, c, col, 16, 300.0, 0.6)
		Fx.shockwave(self, c, 0.035, 0.75, 0.55)
	flash(0.12, 0.4)
	punch(0.03)
	add_trauma(0.35)
	Sfx.play("shield")


func _apply_upgrade(id: String) -> void:
	if id == "life":
		lives = mini(lives + 1, 5)
		toast("EXTRA SHIP", Color(2.6, 0.5, 0.9))
		return
	player.apply_upgrade(id)
	var data := _upgrade_data(id)
	var col: Color = data.get("color", Color(0.6, 2.2, 2.6))
	toast(str(data.get("title", id.to_upper())), col)


func _max_build() -> void:
	active_skills.clear()
	for u in UPGRADES:
		var id: String = str(u["id"])
		var maxl: int = int(u["max"])
		up_levels[id] = maxl
		if str(u.get("kind", "")) == "skill":
			_equip_skill(id)
		for i in maxl:
			if id == "life":
				lives = mini(lives + 1, 5)
			else:
				player.apply_upgrade(id)
	_update_hud()
	_update_stats()


func _upgrade_data(id: String) -> Dictionary:
	for u in UPGRADES:
		if str(u["id"]) == id:
			return u
	return {}


func _update_stats() -> void:
	if stats_label == null or player == null:
		return
	var parts: Array[String] = []
	parts.append("RATE %d%%" % int(round(100.0 / player.fire_interval_scale)))
	if player.extra_bullets > 0:
		parts.append("MULTI +%d" % player.extra_bullets)
	if player.bullet_damage > 1:
		parts.append("DMG %d" % player.bullet_damage)
	if player.pierce > 0:
		parts.append("PIERCE %d" % player.pierce)
	if player.shields > 0:
		parts.append("SHIELD %d" % player.shields)
	stats_label.text = "   ".join(parts)


func toast(text: String, color: Color) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", color)
	if toast_tween and toast_tween.is_valid():
		toast_tween.kill()
	toast_label.modulate.a = 0.0
	toast_tween = create_tween()
	toast_tween.tween_property(toast_label, "modulate:a", 1.0, 0.08)
	toast_tween.tween_interval(0.7)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.30)


# ---------------------------------------------------------------- 反馈

func announce(text: String, color: Color, hold := 0.8) -> void:
	announce_label.text = text
	announce_label.add_theme_color_override("font_color", color)
	if announce_tween and announce_tween.is_valid():
		announce_tween.kill()
	announce_label.modulate.a = 0.0
	announce_tween = create_tween()
	announce_tween.tween_property(announce_label, "modulate:a", 1.0, 0.12)
	announce_tween.tween_interval(hold)
	announce_tween.tween_property(announce_label, "modulate:a", 0.0, 0.4)


func _popup(pos: Vector2, text: String, color: Color) -> void:
	if popup_cd > 0.0:
		return
	popup_cd = 0.14
	if get_tree().get_nodes_in_group("fx_popup").size() > 4:
		return
	var l := Label.new()
	l.text = text
	l.position = pos + Vector2(-18.0, -34.0)
	l.pivot_offset = Vector2(16.0, 10.0)
	l.scale = Vector2(0.65, 0.65)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.04, 1.0))
	l.add_theme_constant_override("outline_size", 4)
	l.add_to_group("fx_popup")
	add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 46.0, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(l.queue_free)


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func punch(amount: float) -> void:
	zoom_punch = clampf(zoom_punch + amount, 0.0, 0.10)


func flash(amount: float, dur := 0.30) -> void:
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	flash_rect.color.a = amount
	flash_tween = create_tween()
	flash_tween.tween_property(flash_rect, "color:a", 0.0, dur)


func _update_camera(delta: float) -> void:
	zoom_punch = maxf(zoom_punch - 3.2 * delta, 0.0)
	camera.zoom = Vector2.ONE * (zoom_base + zoom_punch)

	if trauma <= 0.0:
		camera.offset = Vector2.ZERO
		camera.rotation = 0.0
		return
	trauma = maxf(trauma - 1.8 * delta, 0.0)
	shake_t += delta * 34.0
	# 死区：小创伤不产生位移，避免连续命中时画面一直"嗡"
	var eff := maxf(trauma - 0.20, 0.0) / 0.80
	var s := eff * eff
	camera.offset = Vector2(11.0 * s * sin(shake_t * 1.7), 8.0 * s * sin(shake_t * 2.3))
	camera.rotation = 0.008 * s * sin(shake_t * 1.1)


func hit_stop(dur := 0.07, scale := 0.06) -> void:
	_do_hit_stop.call_deferred(dur, scale)


func _do_hit_stop(dur: float, scale: float) -> void:
	hit_stop_id += 1
	var my_id := hit_stop_id
	Engine.time_scale = scale
	await get_tree().create_timer(dur, true, false, true).timeout
	if my_id == hit_stop_id:
		Engine.time_scale = 1.0


func push_enemies(center: Vector2, radius: float, force: float) -> void:
	for node in enemies:
		if not is_instance_valid(node):
			continue
		var e := node as Enemy
		if e == null:
			continue
		var d: Vector2 = e.position - center
		var dist := d.length()
		if dist > 0.01 and dist < radius:
			var f := (1.0 - dist / radius) * force
			e.knockback(d / dist * f)


func _on_title_started() -> void:
	if hud != null:
		hud.visible = true
	if player != null:
		player.visible = true
	start_wave()


func _load_best_wave() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("progress", "best_wave", 0))


func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var best := int(cfg.get_value("score", "best", 0))
	if score > best:
		cfg.set_value("score", "best", score)
	if wave > int(cfg.get_value("progress", "best_wave", 0)):
		cfg.set_value("progress", "best_wave", wave)
	cfg.set_value("progress", "runs", int(cfg.get_value("progress", "runs", 0)) + 1)
	cfg.save(SAVE_PATH)


func _meta_perk_summary() -> String:
	var bw := _load_best_wave()
	var parts: Array[String] = []
	if bw >= 8:
		parts.append("+1 SHIP")
	if bw >= 15:
		parts.append("+10% RATE")
	if bw >= 22:
		parts.append("FREE SKILL")
	if parts.is_empty():
		return "REACH WAVE 8 TO UNLOCK PERKS"
	return "  ·  ".join(parts)


func _apply_meta_perks() -> void:
	# 局外成长：历史最高波次解锁起始加成，按档位生效（不需要额外商店 UI）
	var bw := _load_best_wave()
	var override := _arg_value("--metabest=")
	if override != "":
		bw = int(override)
	# 可选 perks 列表（按解锁档位）
	var options: Array[Dictionary] = []
	if bw >= 8:
		options.append({"id": "meta_ship", "title": "EXTRA SHIP", "desc": "起始多 1 条命", "color": Color(2.6, 0.5, 0.9), "kind": "meta"})
	if bw >= 15:
		options.append({"id": "meta_rate", "title": "OVERCLOCK", "desc": "射速 +10%", "color": Color(0.4, 2.6, 2.2), "kind": "meta"})
	if bw >= 22:
		var pool: Array[String] = []
		for u in UPGRADES:
			if str(u.get("kind", "")) == "skill":
				pool.append(str(u["id"]))
		if not pool.is_empty():
			var sid: String = pool[randi() % pool.size()]
			options.append({"id": "meta_skill", "title": "FREE SKILL", "desc": sid.trim_prefix("skill_").to_upper() + " +1", "color": Color(1.6, 2.4, 1.2), "skill": sid, "kind": "meta"})
	if options.is_empty():
		return
	# 通过升级卡面给玩家选 1 个
	var cards: Array = []
	for o in options:
		var c: Dictionary = o.duplicate()
		c["max"] = 1
		c["level"] = 0
		cards.append(c)
	var chosen_id := ""
	if autoplay:
		chosen_id = str(cards[randi() % cards.size()]["id"])
	else:
		await get_tree().create_timer(0.6, true, false, true).timeout
		if hud != null:
			hud.visible = false
		upgrade_ui.show_cards(cards, "META PROGRESSION — CHOOSE ONE BONUS")
		get_tree().paused = true
		chosen_id = str(await upgrade_ui.chosen)
		get_tree().paused = false
		if hud != null:
			hud.visible = true
	# 应用
	for o in options:
		if str(o["id"]) != chosen_id:
			continue
		match str(o["id"]):
			"meta_ship":
				lives += 1
			"meta_rate":
				if player != null:
					player.fire_interval_scale *= 0.90
			"meta_skill":
				var sk := str(o["skill"])
				if int(up_levels.get(sk, 0)) == 0:
					_equip_skill(sk)
				up_levels[sk] = int(up_levels.get(sk, 0)) + 1
		toast("META  " + str(o["title"]), Color(o["color"]))
		print("META chosen: ", str(o["id"]))
		break


func _load_best() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("score", "best", 0))


func _save_best() -> void:
	if score <= _load_best():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", score)
	cfg.save(SAVE_PATH)


func _check_mult_threshold(old: float) -> void:
	if player == null:
		return
	for th in [3.0, 5.0, 7.0, 9.0]:
		if old < th and multiplier >= th:
			toast("MULTIPLIER  x%.1f" % th, Color(2.6, 1.2, 2.2))
			Fx.ring(self, player.position, Color(2.0, 1.2, 2.6), 200.0, 0.55)
			Fx.shockwave(self, player.position, 0.030, 0.75, 0.55)
			add_trauma(0.25)


# ---------------------------------------------------------------- 调试

func _auto_shot() -> void:
	var delay := 2.5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			delay = maxf(float(a.trim_prefix("--shot=")), 0.2)
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://_shot.png")
	print("SHOT saved: ", ProjectSettings.globalize_path("res://_shot.png"))
	get_tree().quit()


func _autoplay_report() -> void:
	var ticks := 45
	var al := _arg_value("--al=")
	if al != "":
		ticks = maxi(int(al), 1)
	for i in ticks:
		await get_tree().create_timer(2.0).timeout
		var bh := "-"
		if boss_node != null and is_instance_valid(boss_node):
			bh = str(boss_node.hp)
		var stuck := 0
		for node in enemies:
			if not is_instance_valid(node):
				continue
			var e := node as Enemy
			if e == null:
				continue
			var m: float = e.radius
			var at_wall: bool = (e.position.x <= m + 6.0 or e.position.x >= 1280.0 - m - 6.0
					or e.position.y <= m + 6.0 or e.position.y >= 720.0 - m - 6.0)
			if at_wall and e.velocity.length() < 8.0:
				stuck += 1
		print("AUTOPLAY t=%ds wave=%d state=%s score=%d mult=%.1f lives=%d enemies=%d peak=%d kills=%d stuck=%d boss_hp=%s"
				% [(i + 1) * 2, wave, state, score, multiplier, lives, enemies.size(),
				peak_enemies, kills, stuck, bh])
		if state == "over":
			break
	get_tree().quit()


func _showcase() -> void:
	var kinds := ["square", "tri", "penta", "gunner", "splitter", "orbiter"]
	for i in kinds.size():
		var e: Enemy = EnemyScript.new()
		e.setup(str(kinds[i]), player, self, 1, false)
		var ang := TAU * float(i) / float(kinds.size())
		e.position = ARENA.get_center() + Vector2(cos(ang), sin(ang)) * 85.0
		add_child(e)
		enemies.append(e)


func _apply_ablation(list: String) -> void:
	# 调试用：--kill=glow,arena,dust,sparks,hud,vignette 逐项关闭子系统做 A/B。
	for raw in list.split(","):
		match raw.strip_edges():
			"glow":
				if env_ref != null:
					env_ref.glow_enabled = false
			"arena":
				if arena_node != null:
					arena_node.visible = false
					arena_node.set_process(false)
			"dust":
				if dust_node != null:
					dust_node.emitting = false
					dust_node.visible = false
			"sparks":
				for n in get_children():
					if n is CPUParticles2D:
						n.emitting = false
						n.visible = false
			"hud":
				if hud != null:
					hud.visible = false
			"vignette":
				for n in get_children():
					if n is CanvasLayer and (n as CanvasLayer).layer == 1:
						n.visible = false
			"bullets":
				if player != null:
					player.auto_fire = false


func _loadout_test() -> void:
	await get_tree().create_timer(1.0).timeout
	# 在 maxbuild（8 技能全满、2 槽）下验证换装逻辑
	print("LOADOUT start: active=", active_skills)
	_on_toggle_skill("skill_tesla")     # 槽位已满 → 应被拒绝
	print("LOADOUT after full toggle: ", active_skills)
	_on_toggle_skill("skill_lance")     # 卸下
	_on_toggle_skill("skill_tesla")     # 换上
	print("LOADOUT after swap: ", active_skills)
	print("SKILL POWER: %.2f" % _skill_power())


func _protocol_test() -> void:
	var forced := _arg_value("--prototest=")
	if forced != "":
		await get_tree().create_timer(1.0).timeout
		_apply_protocol(forced)
		return
	await get_tree().create_timer(1.2).timeout
	_show_protocol_draft()


func _last_stand_test() -> void:
	await get_tree().create_timer(1.2).timeout
	_start_last_stand()


func _pause_test() -> void:
	await get_tree().create_timer(1.2).timeout
	_toggle_pause()


func _evo_test() -> void:
	await get_tree().create_timer(1.2).timeout
	_evolution_fx("ORBITAL LANCE", Color(2.6, 0.55, 2.2))


func _clearfx_test() -> void:
	await get_tree().create_timer(1.2).timeout
	_clear_sequence()
	flash(0.06, 0.35)
	Fx.shockwave(self, ARENA.get_center(), 0.060, 1.10, 0.70)


func _draft_test() -> void:
	var dv := _arg_value("--drafttest=")
	var count := 4 if dv == "4" else 3
	if _has_arg("--drafttest=4"):
		count = 4
	await get_tree().create_timer(1.0).timeout
	for u in UPGRADES:
		up_levels[str(u["id"])] = int(u["max"]) - 1
	upgrade_ui.show_cards(_roll_upgrades(count), "WAVE CLEARED — CHOOSE AN UPGRADE", rerolls)
	get_tree().paused = true


func _bench_scene() -> void:
	# 确定性压测场景：48 只固定位置、无限血的敌人 + 满配火力。
	wave = 21
	state = "wave"
	spawn_left = 0
	wave_label.text = "WAVE  %d" % wave
	player.invuln = 99999.0
	player.bot = true
	var kinds := ["square", "tri", "penta", "gunner", "splitter", "orbiter"]
	var i := 0
	for ring in 3:
		var count := 16
		for j in count:
			var e: Enemy = EnemyScript.new()
			e.setup(kinds[i % kinds.size()], player, self, 21, false)
			var a := TAU * float(j) / float(count) + float(ring) * 0.31
			e.position = ARENA.get_center() + Vector2(cos(a), sin(a)) * (210.0 + 95.0 * float(ring))
			e.hp = 999999
			add_child(e)
			e.killed.connect(_on_enemy_killed)
			enemies.append(e)
			i += 1


func _perf_report() -> void:
	perf_on = true
	var total: Array[float] = []
	for i in 8:
		perf_frames.clear()
		await get_tree().create_timer(2.0).timeout
		var s := _perf_stats(perf_frames)
		total.append_array(perf_frames)
		print("PERF t=%ds n=%d avg=%.1f p50=%.1f p95=%.1f p99=%.1f max=%.1f over17=%.0f%% over33=%.0f%% enemies=%d peak=%d draws=%d nodes=%d"
				% [(i + 1) * 2, int(s["n"]), s["avg"], s["p50"], s["p95"], s["p99"], s["max"],
				s["over17"], s["over33"], enemies.size(), peak_enemies,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	var ps := _perf_stats(phys_frames)
	var t := _perf_stats(total)
	print("PERF TOTAL n=%d avg=%.1f p50=%.1f p95=%.1f p99=%.1f max=%.1f over17=%.1f%% over33=%.1f%% bad=%d phys_p50=%.2fms phys_p95=%.2fms phys_max=%.2fms"
			% [int(t["n"]), t["avg"], t["p50"], t["p95"], t["p99"], t["max"],
			t["over17"], t["over33"], int(t["bad"]),
			ps["p50"], ps["p95"], ps["max"]])
	get_tree().quit()


func _perf_stats(frames: Array[float]) -> Dictionary:
	var n := frames.size()
	if n == 0:
		return {"n": 0, "avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0,
				"over17": 0.0, "over33": 0.0, "bad": 0}
	var arr := frames.duplicate()
	arr.sort()
	var sum := 0.0
	var over17 := 0
	var over33 := 0
	for f in arr:
		sum += f
		if f > 17.0:
			over17 += 1
		if f > 33.0:
			over33 += 1
	return {
		"n": n,
		"avg": sum / float(n),
		"p50": arr[int(n * 0.50)],
		"p95": arr[mini(int(n * 0.95), n - 1)],
		"p99": arr[mini(int(n * 0.99), n - 1)],
		"max": arr[n - 1],
		"over17": 100.0 * float(over17) / float(n),
		"over33": 100.0 * float(over33) / float(n),
		"bad": over33,
	}


func _laser_test() -> void:
	await get_tree().create_timer(1.0).timeout
	var l: Node2D = LaserScript.new()
	l.setup(self, player, 0.0)
	l.z_index = 2
	add_child(l)


func _glitch_test() -> void:
	await get_tree().create_timer(1.0).timeout
	Fx.glitch(self, 0.9, 1.2)


func _grid_test() -> void:
	await get_tree().create_timer(1.0).timeout
	arena_node.add_ripple(ARENA.get_center(), 3.0)


func _shock_test() -> void:
	await get_tree().create_timer(1.0).timeout
	Fx.shockwave(self, ARENA.get_center(), 0.020, 0.42, 0.45)


func _elite_test() -> void:
	await get_tree().create_timer(1.0).timeout
	var e: Enemy = EnemyScript.new()
	e.setup("penta", player, self, 8, true)
	e.position = ARENA.get_center() + Vector2(170.0, -30.0)
	add_child(e)
	e.killed.connect(_on_enemy_killed)
	enemies.append(e)


func _boss_test() -> void:
	await get_tree().create_timer(1.0).timeout
	spawn_left = 0
	_spawn_boss(1)
	player.invuln = 9999.0
	if _has_arg("--bossquick"):
		boss_node.hp = 40
