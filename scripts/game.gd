extends Node2D

# 游戏总控：波次、计分、HUD、镜头震动、顿帧。
# 实体（玩家/敌人/子弹）都在代码里构造，场景文件只挂这个脚本。

# 竖版：720×1280，怪物只从上方袭来。玩家底部活动，上下方向为"威胁轴"。
const ARENA := Rect2(0.0, 0.0, 720.0, 1280.0)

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
const EffectLib := preload("res://scripts/library/effect_library.gd")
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
	{"id": "proto_overclock", "min_wave": 1, "weight": 1.2, "title": "OVERCLOCK", "title_zh": "超频",
			"desc": "Enemy HP +25% · Drop cap 12 · Score +25%",
			"desc_zh": "敌人血量 +25% · 掉落上限 12 · 分数 +25%", "color": Palette.AMBER},
	{"id": "proto_blitz", "min_wave": 3, "weight": 1.0, "title": "BLITZ", "title_zh": "闪击",
			"desc": "Enemy speed +30% · Enemy HP -15% · Score +20%",
			"desc_zh": "敌人移速 +30% · 血量 -15% · 分数 +20%", "color": Palette.RED_SOFT},
	{"id": "proto_truce", "min_wave": 4, "weight": 0.8, "title": "TRUCE", "title_zh": "休战",
			"desc": "No elites this wave · +1 reroll now",
			"desc_zh": "本波无精英 · 立即 +1 重抽", "color": Palette.CYAN_SOFT},
	{"id": "proto_treasure", "min_wave": 1, "weight": 1.0, "title": "TREASURE HUNT", "title_zh": "寻宝",
			"desc": "+3 pickups · Drop cap 10 · Enemy HP +15% · Score +10%",
			"desc_zh": "额外 3 个拾取 · 上限 10 · 敌人血量 +15% · 分数 +10%", "color": Palette.AMBER},
	{"id": "proto_swarm", "min_wave": 4, "weight": 1.0, "title": "SWARM", "title_zh": "蜂群",
			"desc": "+8 spawns · Enemy HP -25% · Score +25%",
			"desc_zh": "生成数 +8 · 敌人血量 -25% · 分数 +25%", "color": Palette.VIOLET},
	{"id": "proto_surge", "min_wave": 1, "weight": 1.0, "title": "SKILL SURGE", "title_zh": "技能涌动",
			"desc": "Skill cooldown -30% · Skill damage +15% · Enemy HP +15% · Score +15%",
			"desc_zh": "技能冷却 -30% · 技能伤害 +15% · 敌人血量 +15% · 分数 +15%", "color": Palette.VIOLET},
	{"id": "proto_siege", "min_wave": 5, "weight": 0.8, "title": "SIEGE", "title_zh": "围攻",
			"desc": "Enemy HP +40% · Spawns -25% · Score +30%",
			"desc_zh": "敌人血量 +40% · 生成数 -25% · 分数 +30%", "color": Palette.AMBER_SOFT},
	{"id": "proto_glass", "min_wave": 4, "weight": 0.9, "title": "GLASS ENGINE", "title_zh": "玻璃引擎",
			"desc": "Your damage +30% · Score +40% · Enemy HP +10%",
			"desc_zh": "你的伤害 +30% · 分数 +40% · 敌人血量 +10%", "color": Palette.RED_SOFT},
	{"id": "proto_drought", "min_wave": 6, "weight": 0.7, "title": "DROUGHT", "title_zh": "干旱",
			"desc": "No drops this wave · Damage +40% · Score +100%",
			"desc_zh": "本波不掉落任何道具 · 伤害 +40% · 分数 +100%", "color": Palette.AMBER_SOFT},
	{"id": "proto_elitehunt", "min_wave": 7, "weight": 0.9, "title": "ELITE HUNT", "title_zh": "精英猎杀",
			"desc": "Elite chance +15% · Elites always volatile · Score +30%",
			"desc_zh": "精英概率 +15% · 精英必带爆裂词缀 · 分数 +30%", "color": Palette.AMBER},
]

const SKILL_CD_IDS := ["skill_lance", "skill_nova", "skill_tesla", "skill_missile",
		"skill_well", "skill_mine", "skill_flame", "skill_chrono"]

const UPGRADES := [
	{"id": "rapid", "title": "RAPID FIRE", "title_zh": "速射", "desc": "Fire rate +18%",
			"desc_zh": "射速 +18%", "max": 5, "color": Palette.CYAN},
	{"id": "multi", "title": "MULTISHOT", "title_zh": "多重射击", "desc": "+1 projectile per volley",
			"desc_zh": "每轮多发射 1 颗弹丸", "max": 4, "color": Palette.AMBER},
	{"id": "damage", "title": "HEAVY ROUNDS", "title_zh": "重型弹头", "desc": "Bullet damage +1",
			"desc_zh": "弹丸伤害 +1", "max": 3, "color": Palette.AMBER},
	{"id": "pierce", "title": "PIERCE", "title_zh": "穿透", "desc": "+1 enemy pierced",
			"desc_zh": "弹丸多穿透 1 个敌人", "max": 3, "color": Palette.VIOLET},
	{"id": "speed", "title": "THRUSTERS", "title_zh": "推进器", "desc": "Move speed +10%",
			"desc_zh": "移动速度 +10%", "max": 5, "color": Palette.CYAN_SOFT},
	{"id": "shield", "title": "SHIELD", "title_zh": "护盾", "desc": "Gain 1 shield charge",
			"desc_zh": "获得 1 层护盾，抵挡一次伤害", "max": 3, "color": Palette.CYAN_SOFT},
	{"id": "magnet", "title": "MAGNET", "title_zh": "磁力", "desc": "Pickup range +50%",
			"desc_zh": "道具吸附范围 +50%", "max": 3, "color": Palette.CYAN_FAINT},
	{"id": "velocity", "title": "VELOCITY", "title_zh": "弹速", "desc": "Bullet speed +20%",
			"desc_zh": "弹速 +20%", "max": 4, "color": Palette.CYAN_SOFT},
	{"id": "life", "title": "EXTRA SHIP", "title_zh": "额外舰体", "desc": "+1 hull (max 5)",
			"desc_zh": "生命 +1（上限 5）", "max": 2, "color": Palette.MINT},
	{"id": "crit", "title": "CRITICAL", "title_zh": "暴击", "desc": "+12% crit chance (double damage)",
			"desc_zh": "暴击率 +12%（造成双倍伤害）", "max": 3, "color": Palette.AMBER},
	{"id": "luck", "title": "FORTUNE", "title_zh": "幸运", "desc": "+25% drop chance",
			"desc_zh": "道具掉落概率 +25%", "max": 2, "color": Palette.MINT},
	# —— 技能类：自带冷却的自动武器 ——
	{"id": "skill_lance", "title": "ORBITAL LANCE", "title_zh": "轨道光矛",
			"desc": "Every 10s, bombard the densest column. Max: twin beams.",
			"desc_zh": "每 10 秒轰击最密一列；满级双列齐射", "max": 4,
			"color": Palette.CYAN, "kind": "skill"},
	{"id": "skill_nova", "title": "NOVA BOMB", "title_zh": "新星炸弹",
			"desc": "Every 30s, blast and knock back around you. Combos with Gravity Well.",
			"desc_zh": "每 30 秒自身范围爆炸并击退；与引力场联动", "max": 3,
			"color": Palette.AMBER, "kind": "skill"},
	{"id": "skill_tesla", "title": "TESLA ARC", "title_zh": "特斯拉电弧",
			"desc": "Every 4s, chain lightning to nearby enemies. Upgrades: targets / damage.",
			"desc_zh": "每 4 秒连锁闪电；升级目标数与伤害", "max": 4,
			"color": Palette.CYAN, "kind": "skill"},
	{"id": "skill_drone", "title": "ORBIT SENTRY", "title_zh": "环绕无人机",
			"desc": "Orbiting drone auto-fires. +1 drone per level. Max: twin shot.",
			"desc_zh": "环绕无人机自动开火；每级 +1 台；满级双连发", "max": 3,
			"color": Palette.VIOLET, "kind": "skill"},
	{"id": "skill_missile", "title": "HOMING SWARM", "title_zh": "追踪导弹",
			"desc": "Every 3.5s, launch homing missiles. Upgrades: count / damage.",
			"desc_zh": "每 3.5 秒发射追踪导弹；升级数量与伤害", "max": 4,
			"color": Palette.AMBER, "kind": "skill"},
	{"id": "skill_aura", "title": "PLASMA AURA", "title_zh": "等离子光环",
			"desc": "Constant aura burns nearby enemies. Upgrades: radius / damage.",
			"desc_zh": "常驻光环，持续灼烧靠近的敌人；升级范围与伤害", "max": 4,
			"color": Palette.VIOLET, "kind": "skill"},
	{"id": "skill_well", "title": "GRAVITY WELL", "title_zh": "引力场",
			"desc": "Every 12s, create a well that pulls and damages enemies.",
			"desc_zh": "每 12 秒制造引力场，吸附并持续伤害范围内敌人", "max": 3,
			"color": Palette.VIOLET, "kind": "skill"},
	{"id": "skill_mine", "title": "MINE FIELD", "title_zh": "感应雷区",
			"desc": "Every 2.5s, lay a proximity mine.",
			"desc_zh": "每 2.5 秒布一颗感应地雷，敌人靠近即引爆", "max": 4,
			"color": Palette.AMBER, "kind": "skill"},
	# —— 元素弹（playtest #4）：切换主炮弹种，选一次即生效，可与其余强化叠加 ——
	{"id": "ammo_lightning", "title": "LIGHTNING ROUNDS", "title_zh": "闪电弹",
			"desc": "Switch to lightning rounds: chain to nearby enemies on hit.",
			"desc_zh": "切换闪电弹：命中后连锁电弧到附近敌人", "max": 1,
			"color": Palette.CYAN, "kind": "ammo"},
	{"id": "ammo_fire", "title": "FIREBALL", "title_zh": "火球弹",
			"desc": "Switch to fireball: explosive area damage on hit.",
			"desc_zh": "切换火球弹：命中爆炸造成范围伤害", "max": 1,
			"color": Palette.AMBER, "kind": "ammo"},
	{"id": "ammo_frost", "title": "FROST ROUNDS", "title_zh": "冰霜弹",
			"desc": "Switch to frost rounds: slow enemies on hit.",
			"desc_zh": "切换冰霜弹：命中减速敌人", "max": 1,
			"color": Palette.CYAN_SOFT, "kind": "ammo"},
	# —— 无限成长卡（playtest #3）：40 波后奖励池不再枯竭 ——
	{"id": "inf_fire", "title": "OVERDRIVE", "title_zh": "超频射击",
			"desc": "Fire rate +5% (stackable).",
			"desc_zh": "射速 +5%（可无限叠加）", "max": 99,
			"color": Palette.CYAN, "kind": "infinite"},
	{"id": "inf_damage", "title": "OVERCHARGE", "title_zh": "过载弹头",
			"desc": "Bullet damage +5% (stackable).",
			"desc_zh": "弹丸伤害 +5%（可无限叠加）", "max": 99,
			"color": Palette.AMBER, "kind": "infinite"},
	{"id": "inf_speed", "title": "AFTERBURNER", "title_zh": "加力推进",
			"desc": "Move speed +4% (stackable).",
			"desc_zh": "移动速度 +4%（可无限叠加）", "max": 99,
			"color": Palette.CYAN_SOFT, "kind": "infinite"},
	{"id": "inf_crit", "title": "DEADEYE", "title_zh": "致命瞄准",
			"desc": "Crit chance +3% (stackable).",
			"desc_zh": "暴击率 +3%（可无限叠加）", "max": 99,
			"color": Palette.AMBER_SOFT, "kind": "infinite"},
	# —— 新技能（playtest #3） ——
	{"id": "skill_flame", "title": "FLAME RING", "title_zh": "烈焰环",
			"desc": "Every 8s, emit a burning ring that scorches enemies.",
			"desc_zh": "每 8 秒释放扩散烈焰环，灼烧范围内敌人", "max": 4,
			"color": Palette.AMBER, "kind": "skill"},
	{"id": "skill_chrono", "title": "CHRONO FIELD", "title_zh": "时缓力场",
			"desc": "Every 15s, slow all enemies for 3s.",
			"desc_zh": "每 15 秒使全场敌人减速 3 秒", "max": 3,
			"color": Palette.CYAN, "kind": "skill"},
]

var player: Player
var camera: Camera2D
var hud: CanvasLayer
var upgrade_ui: CanvasLayer
var game_over_screen: GameOverScreen
var boss_node = null
var arena_node: Node2D
var parallax: ParallaxBackdrop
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
var _hit_stop_at := 0
var announce_tween: Tween
var flash_tween: Tween
var damage_tween: Tween
var damage_rect: ColorRect
var damage_mat: ShaderMaterial

var bench_mode := false
var hud_dirty := false
var hud_t := 0.0
var mult_color := Color(0, 0, 0, 0)
var perf_on := false
var perf_last_usec := 0
var perf_frames: Array[float] = []
var phys_frames: Array[float] = []
var score_label: Label
var score_caption: Label
var wave_label: Label
var wave_caption: Label
var boss_tag: Label
var mult_label: Label
var mult_caption: Label
var mult_bar: ColorRect
var combo_label: Label
var lives_label: Label
var lives_tween: Tween
var ships_caption: Label
var dash_label: Label
var announce_label: Label
var hint_label: Label
var flash_rect: ColorRect
var stats_label: Label
var skills_label: Label
var top_rule: ColorRect
var bottom_rule: ColorRect
var top_scrim: TextureRect
var bottom_scrim: TextureRect
var hud_frame: HudFrame
var art_lod_count := -1
# V8 弹幕节流：同一时刻允许保持"可开火"状态的敌人数。
# 原先同屏 30+ 只 gunner/weaver 都在各自的冷却里独立开火，弹幕量随敌人
# 数线性上涨，前几波就可能同时 100 颗。现在超出配额的敌人拿到一次较长的
# 射击冷却，弹幕随波次缓慢上升而不是跟着人数暴涨。
var shooter_budget := 0
var shot_gate := 0.0
var _shots_in_window := 0
var toast_label: Label
var toast_tween: Tween
# 技能冷却环形指示器（playtest #6）：id → SkillCdRing 节点
var skill_rings: Dictionary = {}
var rings_container: HBoxContainer
var boss_bar: Control
var boss_fill: ColorRect
var boss_trail: ColorRect
var boss_caption: Label
var shield_caption: Label
var hull_pips: Array[Panel] = []
var shield_pips: Array[Panel] = []
var _hull_on: StyleBoxFlat
var _hull_off: StyleBoxFlat
var _shield_on: StyleBoxFlat
var _shield_off: StyleBoxFlat
var supply_t := 10.0
var escort_drones := 0


func _ready() -> void:
	var sv := _arg_value("--seed=")
	if sv != "":
		seed(int(sv))
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	Loc.changed.connect(_apply_lang)
	_apply_window_icon()
	_setup_env()
	_setup_camera()
	_setup_arena()
	_setup_parallax()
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
	if _has_arg("--bonustest") and player != null:
		# 自动化：把补给专属弹道与随身无人机直接拉满，验证代码路径。
		player.chain_hits = 3
		player.zap_chance = 0.60
		escort_drones = 3
		_sync_drones()
		_update_stats()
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
	if _has_arg("--fxdemo"):
		_fxdemo()
	if _has_arg("--drafttest"):
		_draft_test()
	if _has_arg("--bench"):
		bench_mode = true
		_bench_scene()
	# 调试/自动化参数直接开局；正常启动先过标题界面。
	# 局外成长在按下 START 之后才弹，不能挡在标题页前面。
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
		if not bench_mode:
			await _apply_meta_perks()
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

func _apply_window_icon() -> void:
	# icon.png has no import sidecar, so decode the packed PNG directly; this
	# keeps the window/taskbar icon working in the exported build too.
	var bytes := FileAccess.get_file_as_bytes("res://icon.png")
	if bytes.is_empty():
		return
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return
	DisplayServer.set_icon(img)


func _setup_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	# V7 Cyberpunk：V3 为了"安静霓虹"把泛光腰斩（intensity 0.30 / threshold 1.20），
	# 结果敌人描边即使改成霓虹品红也只占画面 0.76%——赛博朋克的"光污染"出不来。
	# 现在：阈值降到 1.05（让 HDR 1.1+ 的敌方描边参与泛光）、强度提高、
	# 保留 ADDITIVE 混合。仍不追求整屏发白：普通敌人填充是暗的，只有描边发光。
	env.glow_intensity = 0.62
	env.glow_strength = 0.85
	env.glow_bloom = 0.075
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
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


func _setup_parallax() -> void:
	if _has_arg("--noparallax"):
		return
	parallax = ParallaxBackdrop.new()
	add_child(parallax)


func _setup_dust() -> void:
	# 漂浮的尘埃，给静止画面一点“活着”的感觉。
	var dust := CPUParticles2D.new()
	dust.position = ARENA.get_center()
	dust.z_index = -5
	dust.fixed_fps = 20
	dust.amount = 96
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
	dust.color = Palette.alpha(Palette.CYAN_SOFT, 0.26)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.0),
	])
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	dust.color_ramp = ramp
	dust.texture = Fx.dot_texture()
	add_child(dust)
	dust_node = dust

	# 大颗散景光斑：给星云和网格之间补一层缓慢漂移的景深。
	var bokeh := CPUParticles2D.new()
	bokeh.position = ARENA.get_center()
	bokeh.z_index = -6
	bokeh.fixed_fps = 12
	bokeh.amount = 14
	bokeh.lifetime = 9.0
	bokeh.preprocess = 10.0
	bokeh.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bokeh.emission_rect_extents = Vector2(660.0, 380.0)
	bokeh.direction = Vector2.RIGHT
	bokeh.spread = 180.0
	bokeh.gravity = Vector2.ZERO
	bokeh.initial_velocity_min = 2.0
	bokeh.initial_velocity_max = 7.0
	bokeh.scale_amount_min = 0.32
	bokeh.scale_amount_max = 0.78
	bokeh.color = Palette.alpha(Palette.CYAN_FAINT, 0.07)
	var bramp := Gradient.new()
	bramp.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0),
	])
	bramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	bokeh.color_ramp = bramp
	bokeh.texture = Fx.glow_texture()
	var bm := CanvasItemMaterial.new()
	bm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	bokeh.material = bm
	add_child(bokeh)


func _setup_sparks() -> void:
	# 常驻碎屑场：参考视频里满屏的白色小 dash
	var sparks := CPUParticles2D.new()
	sparks.position = ARENA.get_center()
	sparks.z_index = -4
	sparks.fixed_fps = 20
	sparks.amount = 24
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
	sparks.color = Palette.alpha(Palette.TEXT_DIM, 0.28)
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
	embers.color = Palette.alpha(Palette.ROSE_DIM, 0.20)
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
	gold.color = Palette.alpha(Palette.AMBER_DIM, 0.22)
	gold.texture = Fx.dot_texture()
	add_child(gold)


func _setup_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var rect := ColorRect.new()
	rect.size = Vector2(ARENA.size.x, ARENA.size.y)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/vignette.gdshader")
	rect.material = mat
	layer.add_child(rect)

	# Edge-only damage flash sits above the arena and below the HUD.
	var dmg_layer := CanvasLayer.new()
	dmg_layer.layer = 2
	add_child(dmg_layer)
	damage_rect = ColorRect.new()
	damage_rect.size = Vector2(ARENA.size.x, ARENA.size.y)
	damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_mat = ShaderMaterial.new()
	damage_mat.shader = load("res://assets/damage_vignette.gdshader")
	damage_mat.set_shader_parameter("strength", 0.0)
	damage_rect.material = damage_mat
	dmg_layer.add_child(damage_rect)


func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)

	flash_rect = ColorRect.new()
	flash_rect.position = Vector2.ZERO
	flash_rect.size = Vector2(ARENA.size.x, ARENA.size.y)
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flash_rect)

	# VISUAL V4：HUD 变成上下两条 rail + caption/data 层级，而不是一排裸文字。
	# 上下各加一条极淡的 scrim，保证高密度弹幕下文字仍然可读。
	top_scrim = _mk_scrim(0, 84, 0.40, 0.0)
	bottom_scrim = _mk_scrim(1196, 84, 0.0, 0.40)
	top_rule = _mk_rule(62)
	bottom_rule = _mk_rule(1218)
	hud_frame = HudFrame.new()
	hud.add_child(hud_frame)

	score_caption = _mk_label(Vector2(26, 6), Vector2(360, 14), 11,
			Palette.TEXT_FAINT, HORIZONTAL_ALIGNMENT_LEFT)
	score_caption.text = Loc.t("score")
	score_label = _mk_data_label(Vector2(24, 22), Vector2(420, 36), 30,
			Palette.AMBER_SOFT, HORIZONTAL_ALIGNMENT_LEFT)

	wave_caption = _mk_label(Vector2(360, 6), Vector2(360, 14), 11,
			Palette.TEXT_FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	wave_caption.text = Loc.t("wave")
	wave_label = _mk_data_label(Vector2(360, 22), Vector2(360, 34), 28,
			Palette.alpha(Palette.HUD_TEXT, 0.90), HORIZONTAL_ALIGNMENT_CENTER)
	wave_label.text = "1"
	boss_tag = _mk_label(Vector2(360, 66), Vector2(360, 16), 11,
			Palette.RED_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	boss_tag.text = Loc.t("boss")
	boss_tag.visible = false

	mult_caption = _mk_label(Vector2(596, 6), Vector2(118, 14), 11,
			Palette.TEXT_FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
	mult_caption.text = Loc.t("multiplier")
	mult_label = _mk_data_label(Vector2(596, 21), Vector2(118, 36), 30,
			Palette.HUD_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	combo_label = _mk_data_label(Vector2(596, 72), Vector2(118, 18), 12,
			Palette.alpha(Palette.AMBER_SOFT, 0.95), HORIZONTAL_ALIGNMENT_RIGHT)
	combo_label.visible = false
	mult_bar = ColorRect.new()
	mult_bar.position = Vector2(564, 67)
	mult_bar.size = Vector2(90, 2)
	mult_bar.color = Palette.alpha(Palette.HUD_CYAN, 0.55)
	mult_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(mult_bar)

	ships_caption = _mk_label(Vector2(26, 1200), Vector2(200, 14), 10,
			Palette.TEXT_FAINT, HORIZONTAL_ALIGNMENT_LEFT)
	ships_caption.text = Loc.t("hull")
	# 舰体不再只靠一排"▲"表达：5 格实体条 + 数字，受击时一眼能看出掉了 1 格。
	_hull_on = UITheme.panel(Palette.alpha(Palette.CYAN, 0.95),
			Palette.alpha(Palette.CYAN_SOFT, 0.90), 2, 1)
	_hull_off = UITheme.panel(Palette.alpha(Palette.LINE, 0.22),
			Palette.alpha(Palette.LINE, 0.55), 2, 1)
	_shield_on = UITheme.panel(Palette.alpha(Palette.AMBER_SOFT, 0.95),
			Palette.alpha(Palette.AMBER_SOFT, 0.90), 2, 1)
	_shield_off = UITheme.panel(Palette.alpha(Palette.LINE, 0.18),
			Palette.alpha(Palette.LINE, 0.45), 2, 1)
	for i in 5:
		var pip := Panel.new()
		pip.position = Vector2(26.0 + float(i) * 20.0, 1220.0)
		pip.size = Vector2(16, 9)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.add_theme_stylebox_override("panel", _hull_off)
		hud.add_child(pip)
		hull_pips.append(pip)
	lives_label = _mk_data_label(Vector2(134, 1212), Vector2(90, 24), 16,
			Palette.alpha(Palette.CYAN, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
	# 冲刺冷却指示：紧挨舰体数字右侧，就绪时常亮，冷却中按比例回填。
	dash_label = _mk_data_label(Vector2(134, 1234), Vector2(100, 16), 10,
			Palette.alpha(Palette.TEXT_DIM, 0.85), HORIZONTAL_ALIGNMENT_LEFT)
	dash_label.text = Loc.t("dash_ready")
	shield_caption = _mk_label(Vector2(246, 1200), Vector2(180, 14), 10,
			Palette.TEXT_FAINT, HORIZONTAL_ALIGNMENT_LEFT)
	shield_caption.text = Loc.t("shield")
	for i in 3:
		var spip := Panel.new()
		spip.position = Vector2(246.0 + float(i) * 20.0, 1220.0)
		spip.size = Vector2(16, 9)
		spip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spip.add_theme_stylebox_override("panel", _shield_off)
		hud.add_child(spip)
		shield_pips.append(spip)
	announce_label = _mk_label(Vector2(0, 560), Vector2(720, 160), 46,
			Palette.alpha(Palette.CYAN_SOFT, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	announce_label.modulate.a = 0.0
	hint_label = _mk_label(Vector2(0, 1238), Vector2(720, 20), 11,
			Palette.alpha(Palette.TEXT_DIM, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	hint_label.text = Loc.t("hint_move")
	stats_label = _mk_data_label(Vector2(360, 1196), Vector2(344, 22), 12,
			Palette.alpha(Palette.TEXT_DIM, 0.90), HORIZONTAL_ALIGNMENT_RIGHT)
	skills_label = _mk_data_label(Vector2(16, 1148), Vector2(688, 24), 12,
			Palette.alpha(Palette.TEXT_DIM, 0.90), HORIZONTAL_ALIGNMENT_LEFT)
	# 技能冷却环行：位于 skills_label 下方，每个已装备技能一个圆环
	rings_container = HBoxContainer.new()
	rings_container.position = Vector2(16, 1178)
	rings_container.add_theme_constant_override("separation", 10)
	rings_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(rings_container)
	toast_label = _mk_label(Vector2(0, 1100), Vector2(720, 38), 24,
			Palette.alpha(Palette.CYAN_SOFT, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.modulate.a = 0.0

	boss_bar = Control.new()
	boss_bar.position = Vector2(110, 92)
	boss_bar.size = Vector2(500, 14)
	boss_bar.visible = false
	hud.add_child(boss_bar)
	# Boss 血条 V2（playtest #7）：
	# 1) 外壳：2px 青色外框 + 深底，比原来两根裸边线有"仪表"的质感
	# 2) 延迟白条（damage trail）：受击瞬间白条立刻反映扣血，主红条
	#    用 0.4s 缓动追上——两段式读法，"我打掉了很多"和"血量在哪"分开。
	# 3) 填充色：从纯红改为琥珀→红的横向渐变（ColorRect 无渐变，用两层
	#    ColorRect 模拟：底层暗红 + 上层半透明亮红），顶部 2px 提亮线。
	var shell := ColorRect.new()
	shell.color = Palette.alpha(Palette.CYAN_FAINT, 0.35)
	shell.size = Vector2(500, 14)
	boss_bar.add_child(shell)
	var bg := ColorRect.new()
	bg.color = Palette.alpha(Color(0.02, 0.03, 0.06), 0.94)
	bg.position = Vector2(2, 2)
	bg.size = Vector2(496, 10)
	boss_bar.add_child(bg)
	# 延迟白条：满血时与 fill 重合，受击后先于红条收缩，0.4s 缓动跟上
	boss_trail = ColorRect.new()
	boss_trail.position = Vector2(2, 2)
	boss_trail.size = Vector2(496, 10)
	boss_trail.color = Palette.alpha(Palette.WHITE, 0.55)
	boss_bar.add_child(boss_trail)
	boss_fill = ColorRect.new()
	boss_fill.position = Vector2(2, 2)
	boss_fill.size = Vector2(496, 10)
	boss_fill.color = Palette.alpha(Palette.RED_SOFT, 0.85)
	boss_bar.add_child(boss_fill)
	# 顶部提亮线：让填充有一点"体积"
	var fill_hi := ColorRect.new()
	fill_hi.color = Palette.alpha(Palette.WHITE, 0.22)
	fill_hi.position = Vector2(2, 2)
	fill_hi.size = Vector2(496, 2)
	boss_fill.add_child(fill_hi)
	# 10% 刻度：让血条从"一整块红"变成可读的分段数据。
	for ti in range(1, 10):
		var tick := ColorRect.new()
		tick.color = Palette.alpha(Palette.BG, 0.55)
		tick.position = Vector2(2.0 + 49.6 * float(ti), 2)
		tick.size = Vector2(1, 10)
		boss_bar.add_child(tick)
	boss_caption = Label.new()
	boss_caption.text = Loc.t("boss")
	boss_caption.position = Vector2(0, -20)
	boss_caption.size = Vector2(500, 16)
	boss_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label(boss_caption, 12, Palette.alpha(Palette.TEXT_DIM, 0.95))
	boss_bar.add_child(boss_caption)

	if _has_arg("--clean"):
		score_label.visible = false
		score_caption.visible = false
		wave_label.visible = false
		wave_caption.visible = false
		boss_tag.visible = false
		mult_label.visible = false
		mult_caption.visible = false
		mult_bar.visible = false
		combo_label.visible = false
		lives_label.visible = false
		ships_caption.visible = false
		hint_label.visible = false
		stats_label.visible = false
		skills_label.visible = false
		top_rule.visible = false
		bottom_rule.visible = false
		top_scrim.visible = false
		bottom_scrim.visible = false
		hud_frame.visible = false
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
		out.append({"id": sid, "title": Loc.card_title(u), "lvl": lv,
				"active": active_skills.has(sid)})
	return out


func _refresh_loadout() -> void:
	if pause_menu == null:
		return
	pause_menu.set_loadout(_skill_entries(), _slot_cap(), active_skills.size())


func _on_toggle_skill(id: String) -> void:
	var d := _upgrade_data(id)
	var col: Color = d.get("color", Palette.CYAN_SOFT)
	if pause_menu != null:
		# 脉冲挂在暂停层上，才不会被 0.8 暗幕盖住
		Fx.slot_pulse(pause_menu, ARENA.get_center(), col)
	if active_skills.has(id):
		active_skills.erase(id)
	elif active_skills.size() < _slot_cap():
		active_skills.append(id)
	else:
		toast(Loc.t("slots_full"), Palette.RED_SOFT)
	_refresh_loadout()
	_sync_drones()
	_update_skills_hud()


func _toggle_pause() -> void:
	if pause_menu == null:
		return
	TransitionFx.play(self, "iris", 0.16, 0.0, 0.18)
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

	game_over_screen = GameOverScreen.new()
	game_over_screen.restart_requested.connect(_restart_run)
	add_child(game_over_screen)


func _mk_label(pos: Vector2, size: Vector2, font_size: int, color: Color,
		align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 小字用 LDR 颜色：HDR 通道会超过泛光阈值，把 15/16px 的字糊成毛边
	if font_size <= 20:
		color = Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0), color.a)
	UITheme.apply_label(l, font_size, color, 2 if font_size >= 24 else 0)
	hud.add_child(l)
	return l


func _mk_data_label(pos: Vector2, size: Vector2, font_size: int, color: Color,
		align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font_size <= 20:
		color = Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0), color.a)
	UITheme.apply_data(l, font_size, color, 0)
	hud.add_child(l)
	return l


func _mk_scrim(y: float, height: float, from_a: float, to_a: float) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([
		Color(0.012, 0.018, 0.031, from_a),
		Color(0.012, 0.018, 0.031, to_a),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 1
	tex.height = 128
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = tex
	r.position = Vector2(0, y)
	r.size = Vector2(ARENA.size.x, height)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(r)
	return r


func _mk_rule(y: float) -> ColorRect:
	var r := ColorRect.new()
	r.position = Vector2(24, y)
	r.size = Vector2(1232, 1)
	r.color = Palette.alpha(Palette.LINE, 0.55)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(r)
	return r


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
	# 高密度时隐藏敌人内构/外晕/尾迹，保留主轮廓与精英环：画面更干净、也省节点。
	if enemies.size() != art_lod_count:
		art_lod_count = enemies.size()
		# V8：阈值 28 → 22。实测 28 只以上的波次里 draw call 会跳到 1000+，
		# 而 22 只已经是"满屏都是机体"的画面；再高只会让玩家分不清哪只是精英。
		var dense_art := art_lod_count > mini(22, Enemy.lod_cut)
		for e in enemies:
			if is_instance_valid(e) and e.has_method("set_art_lod"):
				e.set_art_lod(dense_art)
	var boss_active := boss_node != null and is_instance_valid(boss_node)
	arena_node.set_heat(1.0 if boss_active else 0.0)
	if env_ref != null:
		# V7：这里的基线必须和 _setup_env() 一致，否则每帧都会被覆写回旧值
		# （V3 的 0.30 基线曾把我设的 0.62 每帧抹掉，导致"改了 glow 却看不见变化"）。
		var heat_mult := clampf((multiplier - 1.0) / 8.9, 0.0, 1.0)
		env_ref.glow_intensity = 0.62 + 0.10 * heat_mult
		env_ref.glow_strength = 0.85 + 0.06 * heat_mult
	if dust_node != null:
		dust_node.speed_scale = 1.0 + 0.25 * clampf(multiplier - 1.0, 0.0, 8.9)
	if player != null:
		player.set_aura(multiplier)
		if parallax != null:
			parallax.player_pos = player.position
		if dash_label != null and player.alive:
			if player.dash_ready():
				dash_label.text = Loc.t("dash_ready")
				dash_label.modulate = Palette.alpha(Palette.HUD_CYAN, 0.9)
			else:
				dash_label.text = Loc.t("dash_cd", [player.dash_cooldown() * 1.1])
				dash_label.modulate = Palette.alpha(Palette.TEXT_DIM, 0.7)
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
		# R is handled by GameOverScreen._input (which consumes the event and
		# emits restart_requested). Do NOT poll is_key_pressed here as well:
		# doing both meant one press could reload twice in the same frame.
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

	# 短波次也能见到的定时补给：每 ~15 秒空投一台随身无人机 / 连锁弹 / 闪电弹。
	# 原先的掉落奖励依赖击杀里程碑与宝箱波，前几波根本来不及触发。
	supply_t -= delta
	if supply_t <= 0.0:
		supply_t = 15.0
		_spawn_supply_drop()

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
	Fx.lightning(self, top, target.position, Palette.CYAN_SOFT)
	Fx.ring(self, target.position, Palette.CYAN, 42.0, 0.30)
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
		var palette := [Palette.AMBER, Palette.RED_SOFT, Palette.VIOLET]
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
	supply_t = minf(supply_t, 8.0)
	if wave % 5 == 0:
		spawn_left = 0
		wave_burst = false
		wave_label.text = str(wave)
		boss_tag.visible = true
		TransitionFx.play(self, "glitch", 0.18, 0.0, 0.22)
		if active_skills.is_empty():
			announce(Loc.t("boss_incoming"), Palette.RED_SOFT, 1.2)
		else:
			announce(Loc.t("boss_incoming_swap"), Palette.RED_SOFT, 1.4)
			if player != null:
				Fx.slot_pulse(self, player.position, Palette.AMBER_SOFT)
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
	# V8：单波总生成量封顶从 56 降到 40。56 只 × 手动碰撞 + 每只 3~4 个
	# ColorRect/Line2D 子节点，在 1280x720 的场地上本来就挤成一堵墙；
	# 波 18 实测同屏 50+ 只、draw call 1000+，玩家读不出自己该往哪走。
	# 40 只在同样场地里仍能形成包围，但留下可读的机动缝隙。
	spawn_left = mini(12 + wave * 3, 40)
	spawn_left = int(float(spawn_left) * proto_spawn_mul) + proto_spawn_bonus
	if elite_wave:
		spawn_left = int(float(spawn_left) * 0.62)
	wave_burst = true
	spawn_delay = 1.1
	wave_label.text = str(wave)
	boss_tag.visible = false
	if elite_wave:
		announce(Loc.t("elite_wave"), Palette.AMBER, 0.9)
		Fx.ring(self, ARENA.get_center(), Palette.AMBER, 360.0, 0.55, 8, 1.2)
		Sfx.play("shield")
	elif treasure:
		announce(Loc.t("treasure_wave"), Palette.AMBER_SOFT, 0.9)
		for i in 3:
			spawn_pickup(Vector2(randf_range(180.0, 1100.0), randf_range(160.0, 560.0)))
		Sfx.play("pickup")
	else:
		announce(Loc.t("wave_n", [wave]), Palette.CYAN_SOFT, 0.45)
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
	# V8：gunner 权重从"每 9/14 波各加一份"改为按波次封顶。
	# 波 18 池里 gunner 占 3/12，配合 weaver 的持续射击，同屏常在 100 颗弹以上——
	# 前几波就被打成筛子的观感来自这里，而不是单发弹速。
	if wave >= 9:
		pool.append("gunner")
	if wave >= 24:
		pool.append("weaver")
		pool.append("layer")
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
				toast(Loc.t("armored_elite"), Palette.TEXT_DIM)
			"swift":
				toast(Loc.t("swift_elite"), Palette.CYAN_SOFT)
			"volatile":
				toast(Loc.t("volatile_elite"), Palette.AMBER_SOFT)
			_:
				toast(Loc.t("elite_inbound"), e.color)


func _edge_point() -> Vector2:
	# 竖版：只从顶部生成（威胁来自上方）。左右边缘保留少量空间作为入口缓冲。
	var m := 48.0
	return Vector2(randf_range(m, ARENA.size.x - m), -m)


func spawn_bullet(pos: Vector2, dir: Vector2, dmg_override := -1,
		pierce_override := -1, no_crit := false, elem := "normal") -> void:
	var b: Bullet = BulletScript.new()
	b.position = pos
	# Quiet Neon：子弹颜色由 bullet.gd 统一供应（BULLET / 穿透 BULLET_HOT），
	# 不再随倍率做 HSV 彩虹偏移。元素弹按 player.element 切换配色与效果。
	b.velocity = dir * 920.0 * player.bullet_speed_scale
	var base_dmg := player.bullet_damage if dmg_override < 0 else dmg_override
	if dmg_override < 0:
		# 无限成长卡 dmg_bonus 只作用于主炮，不影响技能子弹的独立数值
		base_dmg = maxi(1, int(round(float(base_dmg) * player.dmg_bonus)))
	b.damage = base_dmg
	b.pierce = player.pierce if pierce_override < 0 else pierce_override
	b.element = elem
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
	if player != null and player.alive and player.invuln <= 0.0 \
			and player.iframe_t <= 0.0:
		var pr := 14.0
		for b in ebullets:
			if not is_instance_valid(b):
				continue
			# AABB reject before distance_squared_to (no sqrt, cheap scalar ops)
			var bb := float(b.radius) + pr
			var dx: float = player.position.x - b.position.x
			var dy: float = player.position.y - b.position.y
			if absf(dx) > bb or absf(dy) > bb:
				continue
			if dx * dx + dy * dy < bb * bb:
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


func _chain_from(src: Node, base_dmg: int, count: int) -> void:
	# 连锁弹：从被命中的敌人依次跳到最近的未命中目标，伤害递减。
	if src == null or not is_instance_valid(src) or not src.get("alive"):
		return
	var from: Vector2 = src.position
	var dmg := maxi(1, int(round(float(base_dmg) * 0.55)))
	var used := {src: true}
	for _i in count:
		var best: Node = null
		var best_d := 240.0
		for e in enemies:
			if not is_instance_valid(e) or not e.get("alive") or used.has(e):
				continue
			var d: float = from.distance_to(e.position)
			if d < best_d:
				best_d = d
				best = e
		if best == null:
			break
		used[best] = true
		Fx.lightning(self, from, best.position, Palette.CYAN_SOFT)
		best.damage(dmg, (best.position - from).normalized())
		from = best.position


func _zap_from(src: Node, base_dmg: int) -> void:
	# 闪电弹：命中时从上方落一道电弧，额外结算一次伤害。
	if src == null or not is_instance_valid(src) or not src.get("alive"):
		return
	var dmg := maxi(1, int(round(float(base_dmg) * 0.80)))
	var top: Vector2 = src.position + Vector2(randf_range(-30.0, 30.0), -150.0)
	Fx.lightning(self, top, src.position, Palette.AMBER)
	Fx.ring(self, src.position, Palette.AMBER_SOFT, 42.0, 0.24, 6, 1.8)
	Fx.burst(self, src.position, Palette.AMBER_SOFT, 6, 150.0, 3.0)
	src.damage(dmg, Vector2.DOWN)


func _aoe_damage(center: Vector2, dmg: int, radius: float) -> void:
	# 火球弹命中：范围伤害。对半径内所有敌人结算，附带轻微击退。
	if enemies.is_empty():
		return
	for node in enemies.duplicate():
		if not is_instance_valid(node) or not node.alive:
			continue
		var d: Vector2 = node.position - center
		if d.length_squared() > radius * radius:
			continue
		var dist := d.length()
		var falloff := clampf(1.0 - dist / radius * 0.5, 0.5, 1.0)
		node.damage(maxi(1, int(round(float(dmg) * falloff))),
				d.normalized() if dist > 1.0 else Vector2.ZERO)
		if node.has_method("knockback"):
			node.knockback((d.normalized() if dist > 1.0 else Vector2.UP) * 160.0)


func is_elite_enemy(e: Node) -> bool:
	return e != null and is_instance_valid(e) and bool(e.get("elite"))


func _bullet_hit_enemy(b: Node, e: Node) -> void:
	if b.has_hit:
		Fx.lightning(self, b.last_hit, b.position, Palette.CYAN_SOFT)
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
	# 元素弹命中效果（playtest #4）：闪电连锁 / 火球 AOE / 冰霜减速。
	# 都走 e.has_method 守卫，Enemy 与 Boss 都有 damage/slow 接口。
	match b.element:
		"lightning":
			# 连锁电弧：命中后跳到附近 2 个敌人，伤害递减
			_chain_from(e, hit_dmg, 2)
			Fx.lightning(self, b.position, e.position, Palette.CYAN_SOFT, true)
		"fire":
			# 火球爆炸：半径 70px 内 60% 伤害 + 火焰爆裂视觉
			_aoe_damage(b.position, maxi(1, int(round(float(hit_dmg) * 0.6))), 70.0)
			Fx.burst(self, b.position, Color(1.0, 0.5, 0.16), 12, 200.0, 3.5)
		"frost":
			# 冰霜减速：2 秒内速度 -45%（精英/boss 效果减半）
			if e.has_method("slow"):
				e.call("slow", 2.0, 0.55 if not is_elite_enemy(e) else 0.72)
			Fx.burst(self, b.position, Color(0.55, 0.85, 1.0), 6, 120.0, 2.2)
	# 击中伤害数字（playtest #10）：白=普攻，琥珀=暴击。走 _popup 的
	# 节流和上限池（同屏最多 4 个浮动字），不会因密集射击爆节点。
	_popup(b.position, str(hit_dmg),
			Palette.AMBER_SOFT if is_crit else Palette.alpha(Palette.WHITE, 0.92))
	# 补给专属弹道：连锁弹继续跳向附近目标，闪电弹按概率补一道落雷。
	if not b.no_crit and player != null:
		if player.chain_hits > 0:
			_chain_from(e, hit_dmg, player.chain_hits)
		if player.zap_chance > 0.0 and randf() < player.zap_chance:
			_zap_from(e, hit_dmg)
	# 高密度时降低命中特效密度（视觉 LOD）：40+ 同屏时只留一个更小的 impact
	var dense := enemies.size() > 40
	var impact_col := Palette.BULLET_HOT if is_crit else Palette.BULLET
	EffectLib.play("impact", self, b.position, {
		"color": impact_col,
		"power": 0.72 if dense else 1.0,
		"dir": b.velocity.normalized(),
	})
	if is_crit:
		if crack_cd <= 0.0:
			crack_cd = 0.16
			Fx.crack(self, b.position, Palette.AMBER, 0.85)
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
	boss_node.position = Vector2(360.0, 100.0)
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


var boss_trail_ratio := 1.0   # 延迟白条的血量比例，以缓动速度追踪主血条


func _update_boss_bar() -> void:
	if boss_bar == null:
		return
	var active := boss_node != null and is_instance_valid(boss_node)
	boss_bar.visible = active
	if active:
		var ratio := clampf(float(boss_node.hp) / float(boss_node.max_hp), 0.0, 1.0)
		boss_fill.size = Vector2(496.0 * ratio, 10.0)
		# 延迟白条：受伤瞬间立刻收缩到目标值的 1.02 倍，随后 0.4s 缓动追上。
		# 用 lerp 逼近：每帧向 ratio 收敛（60fps 下约 0.35s 完成大部分行程）。
		if ratio < boss_trail_ratio:
			boss_trail_ratio = maxf(ratio * 1.02,
					lerpf(boss_trail_ratio, ratio, 0.10))
		else:
			boss_trail_ratio = ratio
		boss_trail.size = Vector2(496.0 * boss_trail_ratio, 10.0)


func spawn_enemy_bullet(pos: Vector2, dir: Vector2, speed := 210.0) -> void:
	_spawn_enemy_bullet(pos, dir * speed)


## 小怪开火闸门：同一时间窗口里只放行 N 只敌人开火，其余延后重试。
## Boss 不走这里（它的节奏是设计好的 boss 弹幕），只用来按住小怪齐射。
##
## 曲线：250ms 窗口内放行 2 + wave/4 发（上限 8）。
##   wave 4  → 每秒 12 发   screen ≈ 30 颗
##   wave 12 → 每秒 20 发   screen ≈ 50 颗
##   wave 20 → 每秒 28 发   screen ≈ 70 颗
## 原先 30 只 gunner + weaver 各自独立冷却，波 12 就能到 100+ 颗，且完全
## 由"这一波抽到几只 gunner"决定，难度随机跳变。现在弹幕随波次单调上升。
func try_shoot(wave_no: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - shot_gate >= 250:
		shot_gate = now
		_shots_in_window = 0
	var budget := mini(2 + wave_no / 4, 8)
	if _shots_in_window >= budget:
		return false
	_shots_in_window += 1
	return true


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


# 同屏敌弹上限：超过后不再生成新弹（弹幕密度不再随波次无限上涨）。
# 波 18 实测同屏 100+ 颗时 draw call 冲到 1100+，而 64 颗已经能铺满半个屏幕。
const MAX_EBULLETS := 64


func _spawn_enemy_bullet(pos: Vector2, vel: Vector2) -> void:
	# V8 弹幕上限：同屏 64 颗后新弹直接丢弃。这是"弹幕多就卡"的最后一道闸，
	# try_shoot 已经按波次给预算，但预算随波次单调上涨，封顶后仍然可以
	# 达到 100+ 颗；这里给绝对上限，让 draw call 有界。
	if ebullets.size() >= MAX_EBULLETS:
		return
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
		e.position.x = clampf(e.position.x, 50.0, ARENA.end.x - 50.0)
		e.position.y = clampf(e.position.y, 50.0, ARENA.end.y - 50.0)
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
	e.position.x = clampf(e.position.x, 40.0, ARENA.end.x - 40.0)
	e.position.y = clampf(e.position.y, 40.0, ARENA.end.y - 40.0)
	add_child(e)
	e.killed.connect(_on_enemy_killed)
	enemies.append(e)
	Fx.ring(self, e.position, e.color, 40.0, 0.35)


## 消灭病毒式分裂：大型敌人死亡后炸出 2~3 只小型后代。
## 后代 = tri 底盘 + 缩小体型 + 血量按本体比例折算 + 移速提升。
## is_split_child 标记防止后代再裂（只有一代分裂）。
func spawn_virus_child(pos: Vector2, idx: int, total: int) -> void:
	var e: Enemy = EnemyScript.new()
	e.setup("tri", player, self, wave, false)
	e.is_split_child = true
	# 后代属性：血量约为本体 85%（原 60% 太脆）、体型 0.62×、速度 ×1.5（小而快）
	e.hp = maxi(1, int(round(float(e.hp) * 0.85)))
	e.radius *= 0.62
	e.speed *= 1.5
	e.points = 6
	var ang := TAU * float(idx) / float(total) + randf_range(-0.25, 0.25)
	e.position = pos + Vector2(cos(ang), sin(ang)) * 30.0
	e.position.x = clampf(e.position.x, 40.0, ARENA.end.x - 40.0)
	e.position.y = clampf(e.position.y, 40.0, ARENA.end.y - 40.0)
	add_child(e)
	e.killed.connect(_on_enemy_killed)
	enemies.append(e)
	Fx.ring(self, e.position, e.color, 44.0, 0.38, 6, 3.0)
	Fx.burst(self, e.position, e.color, 6, 140.0, 2.6)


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
		toast(Loc.t("streak_drop", [combo]), Palette.AMBER)
	if combo > 1 and combo % 10 == 0 and player != null:
		toast(Loc.t("chain_x", [combo]), Palette.AMBER_SOFT)
		Fx.ring(self, player.position, Palette.AMBER_SOFT, 180.0, 0.5)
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
	# V5：碎屑沿 Blender 外轮廓炸开；EffectLibrary 统一合成闪光/火花/烟雾。
	var outline := PackedVector2Array()
	if enemy != null and enemy.has_method("outline_points"):
		outline = enemy.call("outline_points")
	if is_boss:
		EffectLib.play("boss_death", self, pos, {
			"color": color, "power": 2.65, "sides": 10, "points": outline,
		})
	elif big:
		EffectLib.play("elite_death", self, pos, {
			"color": color, "power": 1.55, "sides": dsides, "points": outline,
		})
	else:
		EffectLib.play("enemy_death", self, pos, {
			"color": color, "power": 0.85, "sides": dsides, "points": outline,
		})
	add_trauma(0.16)
	if big:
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
		flash(0.22, 0.65)
		punch(0.06)
		add_trauma(0.95)
		hit_stop(0.12, 0.06)
		for i in 3:
			spawn_pickup.call_deferred(pos + Vector2(randf_range(-70.0, 70.0),
					randf_range(-60.0, 60.0)))
		toast(Loc.t("boss_down", [gain]), color)
		# BOSS 战额外给一张卡：从 3 选 1 变成 4 选 1
		draft_count_next = 4
		rerolls += 1
		if _has_arg("--draftlog"):
			print("DRAFT boss -> 4 cards")
	elif is_elite or randf() < (0.5 if big else 0.12) * (1.0 + (player.luck if player != null else 0.0)):
		spawn_pickup.call_deferred(pos)
	# 纯碰撞版：击杀不再喷六向散弹（消灭病毒玩法，威胁只来自机体）
	if false and not is_boss and wave >= 6:
		var vol := clampf(0.10 + 0.02 * float(wave - 6), 0.0, 0.35)
		if randf() < vol:
			for i in 6:
				spawn_enemy_bullet(pos, Vector2.RIGHT.rotated(
						TAU * float(i) / 6.0 + randf_range(-0.2, 0.2)), 190.0)
	if e != null:
		# —— 消灭病毒式分裂（核心玩法）——
		# 大型敌人死亡必然分裂成小型后代，小敌人不再分裂。
		# 大型家族：square / penta / shielder / splitter / orbiter
		# 后代一律是"tri 小体型"（血薄+快），分裂体数量按本体体型 4~6 只。
		# 用 call_deferred：分裂发生在 _die() 内部，直接 add_child 不安全。
		var big_family := e.kind in ["square", "penta", "shielder", "splitter", "orbiter"]
		var small_family := e.kind in ["tri", "gunner", "weaver", "bomber", "layer"]
		if big_family and not e.get("is_split_child"):
			var n_kids := 4 + randi() % 3   # 4~6 只，母体越大越多
			if e.kind in ["penta", "shielder"]:
				n_kids += 1                 # 厚甲母体再 +1，最高 7
			for i in n_kids:
				spawn_virus_child.call_deferred(pos, i, n_kids)
		elif small_family and e.get("is_split_child"):
			pass  # 小体已是分裂后代，不再继续裂
		elif e.kind == "splitter":
			# splitter 保留原有双裂（与 virus child 同机制，数量不同）
			pass
	_check_wave_clear.call_deferred()


func _check_wave_clear() -> void:
	if state != "wave" or spawn_left > 0 or not enemies.is_empty():
		return
	state = "clear"
	var perfect := wave_hits == 0
	var bonus := wave * 50 + (wave * 100 if perfect else 0)
	score += bonus
	_update_hud()
	var text := Loc.t("wave_clear", [bonus])
	if perfect:
		text = Loc.t("perfect_wave", [bonus])
	announce(text, Palette.CYAN, 0.9)
	# BOSS 前提醒：下一波是 BOSS 时提示可以暂停换装
	if (wave + 1) % 5 == 0 and not active_skills.is_empty():
		await get_tree().create_timer(0.5, true, false, true).timeout
		toast(Loc.t("boss_next_toast"), Palette.AMBER_SOFT)
	_clear_sequence()
	Fx.shockwave(self, ARENA.get_center(), 0.040, 0.80, 0.60)
	arena_node.add_ripple(ARENA.get_center(), 2.4)
	flash(0.04, 0.30)
	punch(0.04)
	hit_stop(0.14, 0.25)
	Sfx.play("wave")
	spawn_pickup(Vector2(360.0 + randf_range(-140.0, 140.0),
			ARENA.get_center().y + randf_range(-70.0, 70.0)))
	# 每波保底一个"随身/弹道"类补给，并让过场把全图掉落吸干净。
	var bonus_kinds: Array[String] = ["drone", "chain", "lightning"]
	spawn_pickup(Vector2(360.0 + randf_range(-120.0, 120.0),
			ARENA.get_center().y + randf_range(-60.0, 60.0)), bonus_kinds[wave % bonus_kinds.size()], true)
	_vacuum_pickups()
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
	Fx.ring(self, c, Palette.AMBER, 260.0, 0.5, 12, 1.4)
	Fx.starburst(self, c, Palette.AMBER, 18, 320.0, 0.5)
	flash(0.10, 0.30)
	toast(Loc.t("overload", [combo]), Palette.AMBER)
	Sfx.play("explode")


func _clear_sequence() -> void:
	# 清场结算的几何序列：6 边 → 12 边 → 24 边逐层扩散，最后补一圈尖刺
	var c := ARENA.get_center()
	Fx.ring(self, c, Palette.CYAN_SOFT, 180.0, 0.42, 6, 2.2)
	await get_tree().create_timer(0.10, true, false, true).timeout
	Fx.ring(self, c, Palette.CYAN, 320.0, 0.52, 12, 1.5)
	await get_tree().create_timer(0.10, true, false, true).timeout
	Fx.ring(self, c, Palette.AMBER_SOFT, 430.0, 0.64, 18, 1.0)
	Fx.starburst(self, c, Palette.AMBER_SOFT, 16, 340.0, 0.6)


func player_dash_cue(from: Vector2, dir: Vector2) -> void:
	# 冲刺起手的表现层：青色拖尾 + 短促上扬音 + 轻微屏震。无敌判定在
	# player.gd 的 iframe_t 里，这里只管"看得见听得到"。
	Fx.burst(self, from, Palette.CYAN_SOFT, 14, 240.0, 3.5)
	Fx.ring(self, from, Palette.alpha(Palette.CYAN_SOFT, 0.8), 60.0, 0.28)
	Sfx.play("sk_dash")
	add_trauma(0.12)


func player_hit() -> void:
	if state == "over" or player == null:
		return
	if not player.alive or player.invuln > 0.0:
		return
	wave_hits += 1
	if player.shields > 0:
		player.consume_shield()
		Fx.ring(self, player.position, Palette.CYAN_SOFT, 90.0, 0.45)
		Fx.burst(self, player.position, Palette.CYAN_SOFT, 30, 300.0, 4.5)
		Fx.shockwave(self, player.position, 0.030, 0.62, 0.50)
		arena_node.add_ripple(player.position, 1.4)
		push_enemies(player.position, 200.0, 240.0)
		flash(0.14, 0.30)
		damage_pulse(0.55, 0.30)
		Fx.glitch(self, 0.45, 0.22)
		add_trauma(0.40)
		punch(0.02)
		Sfx.play("shield")
		toast(Loc.t("shield_absorb"), Palette.CYAN_SOFT)
		_update_stats()
		_update_hud()
		return
	lives -= 1
	_update_hud()
	# 掉一格舰体必须"看得见"：中央短提示 + 舰体数字变红回弹 + 玩家处 -1 浮字。
	toast(Loc.t("hull_breach"), Palette.RED_SOFT)
	_popup(player.position, "-1", Palette.RED_SOFT)
	if lives_label != null:
		lives_label.modulate = Palette.RED_SOFT
		if lives_tween != null and lives_tween.is_valid():
			lives_tween.kill()
		lives_tween = create_tween()
		lives_tween.tween_property(lives_label, "modulate", Palette.WHITE, 0.55) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Fx.burst(self, player.position, Palette.WHITE, 70, 460.0, 7.5)
	Fx.burst(self, player.position, Palette.RED_SOFT, 20, 300.0, 4.0)
	Fx.shards(self, player.position, Palette.RED_SOFT, 18, 1.2)
	Fx.ring(self, player.position, Palette.RED_SOFT, 140.0, 0.5, 8, 2.6)
	Fx.ring(self, player.position, Palette.WHITE, 220.0, 0.7, 12, 1.4)
	Fx.starburst(self, player.position, Palette.RED_SOFT, 16, 260.0, 0.5)
	Fx.shockwave(self, player.position, 0.035, 0.62, 0.55)
	arena_node.add_ripple(player.position, 2.2)
	push_enemies(player.position, 320.0, 420.0)
	flash(0.42, 0.40)
	damage_pulse(1.0, 0.60)
	Fx.glitch(self, 0.90, 0.35)
	punch(0.06)
	add_trauma(0.9)
	hit_stop(0.12, 0.05)
	# 掉舰体不再播放"game over"式的死亡音，避免误读为整局结束。
	Sfx.play("explode", 0.72)
	if lives <= 0 and not last_stand_used:
		_start_last_stand()
	elif lives <= 0:
		_game_over()
	else:
		player.respawn()
		Fx.ring(self, ARENA.get_center(), Palette.CYAN_SOFT, 90.0, 0.5)
		Fx.burst(self, ARENA.get_center(), Palette.CYAN_SOFT, 20, 200.0, 4.0)


func _start_last_stand() -> void:
	# 最后一搏（设计稿 CONTENT_V2）：每局一次。生命停在 0，5 秒无敌 +
	# 双倍伤害 + 敌人与敌弹半速；撑过去才补 1 条命，否则直接结束。
	last_stand_used = true
	player.invuln = 5.0
	slow_mul = 0.5
	last_stand_t = 5.0
	TransitionFx.play(self, "glitch", 0.22, 0.04, 0.28)
	announce(Loc.t("last_stand"), Palette.AMBER, 1.2)
	Fx.ring(self, player.position, Palette.AMBER, 300.0, 0.85, 12, 1.2)
	Fx.ring(self, player.position, Palette.AMBER_SOFT, 420.0, 1.0, 24, 0.7)
	Fx.starburst(self, player.position, Palette.AMBER, 20, 420.0, 0.8)
	Fx.shockwave(self, player.position, 0.075, 1.20, 0.9)
	flash(0.30, 0.6)
	damage_pulse(0.80, 1.0)
	add_trauma(0.9)
	hit_stop(0.16, 0.08)
	Sfx.play("last_stand")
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
			toast(Loc.t("last_stand_survived"), Palette.MINT)
		else:
			_game_over()


func _restart_run() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _game_over() -> void:
	state = "over"
	player.die()
	flash(0.28, 0.7)
	punch(0.08)
	var prev_best_wave := _load_best_wave()
	var prev_best_score := _load_best()
	# V7: dedicated end screen (dim + panel + stat rows + score + breathing
	# prompt) instead of an announce() string pinned with hold=9999, which read
	# as "a column of text pasted over the battlefield" in playtest.
	if hud != null:
		hud.visible = false
	if game_over_screen != null:
		game_over_screen.open(wave, kills, peak_mult, score,
				wave > prev_best_wave, score > prev_best_score)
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
	# 冷却环：每帧推进（弧形进度要平滑），比 Label 便宜
	_update_skill_rings()
	skill_hud_t -= delta
	if skill_hud_t <= 0.0:
		skill_hud_t = 0.1
		_update_skills_hud()


func _update_skill_rings() -> void:
	if rings_container == null:
		return
	var wanted: Array[String] = []
	if _skill_lvl("skill_lance") > 0:
		wanted.append("skill_lance")
	if _skill_lvl("skill_nova") > 0:
		wanted.append("skill_nova")
	if _skill_lvl("skill_tesla") > 0:
		wanted.append("skill_tesla")
	if _skill_lvl("skill_drone") + escort_drones > 0:
		wanted.append("skill_drone")
	if _skill_lvl("skill_missile") > 0:
		wanted.append("skill_missile")
	if _skill_lvl("skill_well") > 0:
		wanted.append("skill_well")
	if _skill_lvl("skill_mine") > 0:
		wanted.append("skill_mine")
	if _skill_lvl("skill_aura") > 0:
		wanted.append("skill_aura")
	# 按需增删环
	for id in skill_rings.keys():
		if id not in wanted:
			var old: Control = skill_rings[id]
			rings_container.remove_child(old)
			old.queue_free()
			skill_rings.erase(id)
	for id in wanted:
		if not skill_rings.has(id):
			var r: SkillCdRing = preload("res://scripts/skill_cd_ring.gd").new()
			rings_container.add_child(r)
			skill_rings[id] = r
	# 刷新每个环的状态
	for id in wanted:
		var ring: SkillCdRing = skill_rings[id]
		var lvl := _skill_lvl(id)
		var full_cd := _skill_cooldown(id, lvl)
		var cd_now := maxf(float(skill_cd.get(id, 0.0)), 0.0)
		var ratio := cd_now / maxf(full_cd, 0.01) if full_cd > 0.0 else 0.0
		# drone/aura 是常驻型，恒亮
		if id == "skill_drone" or id == "skill_aura":
			ratio = 0.0
		ring.set_state(_skill_short(id), _skill_color(id), ratio)


func _skill_short(id: String) -> String:
	match id:
		"skill_lance":
			return Loc.t("sk_lance").left(1)
		"skill_nova":
			return Loc.t("sk_nova").left(1)
		"skill_tesla":
			return Loc.t("sk_tesla").left(1)
		"skill_drone":
			return Loc.t("sk_drone").left(1)
		"skill_missile":
			return Loc.t("sk_missile").left(1)
		"skill_well":
			return Loc.t("sk_well").left(1)
		"skill_mine":
			return Loc.t("sk_mine").left(1)
		"skill_aura":
			return Loc.t("sk_aura").left(1)
		"skill_flame":
			return Loc.t("sk_flame").left(1)
		"skill_chrono":
			return Loc.t("sk_chrono").left(1)
	return "?"


func _skill_color(id: String) -> Color:
	match id:
		"skill_lance":
			return Palette.CYAN_SOFT
		"skill_nova":
			return Palette.VIOLET
		"skill_tesla":
			return Palette.AMBER_SOFT
		"skill_drone":
			return Palette.MINT
		"skill_missile":
			return Palette.AMBER
		"skill_well":
			return Palette.CYAN
		"skill_mine":
			return Palette.RED_SOFT
		"skill_aura":
			return Palette.VIOLET
		"skill_flame":
			return Palette.AMBER_SOFT
		"skill_chrono":
			return Palette.CYAN
	return Palette.CYAN_SOFT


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
		"skill_flame":
			return maxf(4.0, 8.0 - 1.2 * float(lvl - 1)) * proto_cd_mul
		"skill_chrono":
			return maxf(9.0, 15.0 - 2.5 * float(lvl - 1)) * proto_cd_mul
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
			Sfx.play("sk_lance")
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
		"skill_flame":
			return _cast_flame(lvl)
		"skill_chrono":
			return _cast_chrono(lvl)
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
		Fx.burst(self, node.position, Palette.VIOLET, 10, 260.0, 3.5)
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
		toast(Loc.t("gravity_nova"), Palette.VIOLET)
		var w: Node2D = WellScript.new()
		w.setup(self, c, maxi(int(dmg * 0.25), 1), 300.0, 0.8)
		add_child(w)
		if _has_arg("--combolog"):
			print("COMBO gravity-nova x1.35")
	Fx.shockwave(self, c, 0.070, 1.0, 0.75)
	# VISUAL V9：新星三波发光冲击环（glow 环纹理扩散），代替单条 Line2D 圈
	_v9_shockwave_ring(c, Palette.AMBER, 120.0, 0.22)
	_v9_shockwave_ring(c, Palette.VIOLET, 200.0, 0.30)
	_v9_shockwave_ring(c, Palette.AMBER_SOFT, 300.0, 0.45)
	Fx.starburst(self, c, Palette.AMBER, 20, 380.0, 0.55)
	Fx.explosion(self, c, Palette.AMBER, 1.4, {"sides": 12, "smoke": true,
			"shards": true})
	flash(0.20, 0.55)
	add_trauma(0.70)
	punch(0.03)
	Sfx.play("sk_nova")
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
		Fx.lightning(self, player.position, node.position, Palette.CYAN_SOFT, true)
		node.damage(dmg, (node.position - player.position).normalized())
	Sfx.play("sk_tesla")
	return true


## V9 新星冲击环：一枚 glow 纹理从中心扩散放大并淡出，ADD 混合。
## 用于 nova / flame 的多层冲击波读感，比 draw_arc 细线有体积。
func _v9_shockwave_ring(center: Vector2, col: Color, radius: float,
		dur: float) -> void:
	var s := Sprite2D.new()
	s.texture = Fx.glow_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	s.position = center
	s.scale = Vector2.ONE * 0.3
	s.modulate = Color(col.r, col.g, col.b, 0.55)
	s.z_index = 2
	add_child(s)
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector2.ONE * (radius / 32.0), dur) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, dur) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(s.queue_free)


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
	Sfx.play("sk_missile")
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
	m.setup(self, player.position, dmg, Palette.AMBER)
	add_child(m)
	Sfx.play("sk_mine")
	return true


func _cast_flame(lvl: int) -> bool:
	# 烈焰环（playtest #3）：以玩家为中心的扩散灼烧环，分 3 波扩散伤害。
	# 每波对不断扩大的半径内敌人结算 45% 基础伤害，视觉上三层扩散 ring。
	if player == null:
		return false
	var dmg := maxi(1, int(round((10.0 + 9.0 * float(lvl - 1)) * _wave_scale() * _skill_power())))
	var c := player.position
	var radii := [70.0, 115.0, 160.0]
	for i in radii.size():
		var r: float = radii[i]
		var delay := 0.28 * float(i)
		if delay <= 0.0:
			_flame_wave(c, r, dmg)
		else:
			get_tree().create_timer(delay).timeout.connect(
				_flame_wave.bind(c, r, dmg))
	Fx.ring(self, c, Palette.AMBER, 170.0, 0.55, 16, 1.4)
	Fx.ring(self, c, Palette.RED_SOFT, 120.0, 0.40, 8, 1.1)
	flash(0.10, 0.30)
	add_trauma(0.35)
	Sfx.play("sk_flame")
	return true


func _flame_wave(c: Vector2, r: float, dmg: int) -> void:
	# 烈焰环单波：对半径内敌人结算伤害 + 火焰视觉。
	if not is_inside_tree():
		return
	Fx.ring(self, c, Palette.AMBER_SOFT, r, 0.35, 8, 1.2)
	Fx.burst(self, c, Palette.AMBER, 10, r * 1.6, 3.5)
	_damage_radius(c, r, dmg, true)


func _cast_chrono(lvl: int) -> bool:
	# 时缓力场（playtest #3）：全场敌人减速 3 秒。青色全场 ring 提示。
	if enemies.is_empty():
		return false
	var dur := 3.0 + 0.5 * float(lvl - 1)
	var mul := 0.45 - 0.05 * float(lvl - 1)
	for e in enemies:
		if is_instance_valid(e) and e.has_method("slow"):
			e.call("slow", dur, mul)
	Fx.ring(self, ARENA.get_center(), Palette.CYAN, 420.0, 0.85, 24, 1.6)
	Fx.ring(self, ARENA.get_center(), Palette.CYAN_SOFT, 300.0, 0.60, 12, 1.2)
	flash(0.08, 0.35)
	Sfx.play("sk_chrono")
	return true


func missile_boom(pos: Vector2, dmg: int) -> void:
	Fx.burst(self, pos, Palette.AMBER, 14, 320.0, 4.0)
	Fx.ring(self, pos, Palette.AMBER, 70.0, 0.30, 4, 5.0)
	_damage_radius(pos, 54.0, dmg)
	Sfx.play("hit")


func mine_boom(pos: Vector2, dmg: int) -> void:
	Fx.ring(self, pos, Palette.AMBER, 120.0, 0.35, 8, 2.2)
	Fx.burst(self, pos, Palette.RED_SOFT, 18, 380.0, 4.5)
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
			Fx.lightning(self, pos, node.position, Palette.CYAN_SOFT, true)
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
		plasma_ring.default_color = Palette.alpha(Palette.VIOLET, 0.10)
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
			Fx.ring(self, player.position, Palette.alpha(Palette.VIOLET, 0.9), r, 0.22, 8, 1.2)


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
	# 技能无人机 + 补给掉落的随身无人机；总数封顶 4 台，避免屏幕被围满。
	var want := mini(_skill_lvl("skill_drone") + escort_drones, 4)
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
		parts.append(Loc.t("sk_lance") + " " + Loc.t("cd_sec", [maxf(float(skill_cd.get("skill_lance", 0.0)), 0.0)]))
	if _skill_lvl("skill_nova") > 0:
		parts.append(Loc.t("sk_nova") + " " + Loc.t("cd_sec", [maxf(float(skill_cd.get("skill_nova", 0.0)), 0.0)]))
	if _skill_lvl("skill_tesla") > 0:
		parts.append(Loc.t("sk_tesla") + " " + Loc.t("cd_sec", [maxf(float(skill_cd.get("skill_tesla", 0.0)), 0.0)]))
	var drone_total := _skill_lvl("skill_drone") + escort_drones
	if drone_total > 0:
		parts.append(Loc.t("sk_drone") + " x%d" % drone_total)
	if _skill_lvl("skill_missile") > 0:
		parts.append(Loc.t("sk_missile") + " " + Loc.t("cd_sec", [maxf(float(skill_cd.get("skill_missile", 0.0)), 0.0)]))
	if _skill_lvl("skill_well") > 0:
		parts.append(Loc.t("sk_well") + " " + Loc.t("cd_sec", [maxf(float(skill_cd.get("skill_well", 0.0)), 0.0)]))
	if _skill_lvl("skill_mine") > 0:
		parts.append(Loc.t("sk_mine") + " " + Loc.t("cd_sec", [maxf(float(skill_cd.get("skill_mine", 0.0)), 0.0)]))
	if _skill_lvl("skill_aura") > 0:
		parts.append(Loc.t("sk_aura") + " %d" % _skill_lvl("skill_aura"))
	var used := active_skills.size()
	var head := Loc.t("slots", [used, _slot_cap()])
	skills_label.text = head if parts.is_empty() else head + "  ·  " + "  ·  ".join(parts)


func mark_hud() -> void:
	# 击杀等高频路径只打脏标记，_process 里按 60ms 合并刷新，
	# 避免每个击杀都让 4 个 Label 重新排版。
	hud_dirty = true


func _update_hud() -> void:
	hud_dirty = false
	hud_t = 0.06
	score_label.text = "%06d" % score
	mult_label.text = "x%.1f" % multiplier
	var c := Palette.HUD_CYAN
	if multiplier >= 6.0:
		c = Palette.RED_SOFT
	elif multiplier >= 3.0:
		c = Palette.AMBER_SOFT
	if c != mult_color:
		mult_color = c
		mult_label.add_theme_color_override("font_color", c)
		mult_bar.color = Palette.alpha(c, 0.55)
	var mw := 100.0 * clampf((multiplier - 1.0) / 8.9, 0.0, 1.0)
	mult_bar.size.x = mw
	mult_bar.position.x = 1250.0 - mw
	if combo > 1:
		combo_label.text = Loc.t("chain_x", [combo])
		combo_label.visible = true
	else:
		combo_label.visible = false
	lives_label.text = "%d / 5" % maxi(lives, 0)
	for i in hull_pips.size():
		hull_pips[i].add_theme_stylebox_override("panel",
				_hull_on if i < lives else _hull_off)
	var shields_now: int = player.shields if player != null else 0
	for i in shield_pips.size():
		shield_pips[i].add_theme_stylebox_override("panel",
				_shield_on if i < shields_now else _shield_off)


# ---------------------------------------------------------------- 奖励 / 肉鸽强化

func _spawn_supply_drop() -> void:
	# 玩家附近空投，必定是三种"随身/弹道"类奖励之一：
	# 随身无人机、连锁弹、闪电弹。拾取即生效，不依赖技能槽。
	if player == null or not player.alive:
		return
	var kinds: Array[String] = ["drone", "chain", "lightning"]
	var kind := kinds[randi() % kinds.size()]
	var pos := player.position + Vector2(randf_range(-170.0, 170.0),
			randf_range(-130.0, 130.0))
	pos.x = clampf(pos.x, 100.0, 1180.0)
	pos.y = clampf(pos.y, 100.0, 620.0)
	spawn_pickup(pos, kind, true)
	var bonus_key := {"drone": "bonus_drone", "chain": "bonus_chain", "lightning": "bonus_zap"}
	toast(Loc.t("supply_drop") + "  ·  " + Loc.t(str(bonus_key[kind])), Palette.MINT)
	Fx.ring(self, pos, Palette.MINT, 46.0, 0.45, 6, 2.0)
	Sfx.play("pickup")


func _vacuum_pickups() -> void:
	# 清波过场：把场上所有掉落自动吸向玩家并结算。
	# 之前 15 秒寿命 + 磁力范围有限，短波次结束时经常留下捡不到的道具。
	if player == null:
		return
	var all := get_tree().get_nodes_in_group("pickup")
	var idx := 0
	for p in all:
		if not is_instance_valid(p) or bool(p.get("taken")):
			continue
		p.set("taken", true)
		p.set("life", 6.0)
		var start: Vector2 = p.position
		var dur := clampf(start.distance_to(player.position) / 1500.0, 0.18, 0.55)
		var tw := create_tween()
		# 无视暂停与顿帧：过场结束会立刻暂停并弹强化卡，tween 必须照常走完。
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_ignore_time_scale(true)
		tw.tween_interval(float(idx) * 0.035)
		tw.tween_method(_vacuum_step.bind(p, start), 0.0, 1.0, dur) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(_vacuum_collect.bind(p))
		idx += 1
	if idx > 0:
		Fx.ring(self, player.position, Palette.CYAN_SOFT, 78.0, 0.42, 8, 2.2)
		Sfx.play("pickup", 0.86)


func _vacuum_step(k: float, p: Node, start: Vector2) -> void:
	# 每帧用玩家当前位置重算落点：玩家在过场里仍在移动，固定终点会吸偏。
	if not is_instance_valid(p) or player == null:
		return
	p.position = start.lerp(player.position, k)


func _vacuum_collect(p: Node) -> void:
	if not is_instance_valid(p):
		return
	collect_pickup(str(p.get("kind")), p.position)
	p.queue_free()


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
	var col := Palette.CYAN_SOFT
	var text := ""
	match kind:
		"rapid":
			player.apply_upgrade("rapid")
			col = Palette.CYAN
			text = Loc.t("p_rapid")
		"multi":
			player.apply_upgrade("multi")
			col = Palette.AMBER
			text = Loc.t("p_multi")
		"shield":
			if proto_no_shield:
				score += 250
				text = "+250"
			elif player.shields < 3:
				player.add_shield()
				text = Loc.t("p_shield")
			else:
				score += 250
				text = "+250"
			col = Palette.CYAN_SOFT
		"mult":
			multiplier = minf(9.9, multiplier + 0.5)
			col = Palette.VIOLET
			text = "x%.1f" % multiplier
		"damage":
			player.apply_upgrade("damage")
			text = Loc.t("p_damage")
			col = Palette.AMBER
		"pierce":
			player.apply_upgrade("pierce")
			text = Loc.t("p_pierce")
			col = Palette.VIOLET
		"velocity":
			player.apply_upgrade("velocity")
			text = Loc.t("p_velocity")
			col = Palette.CYAN_SOFT
		"drone":
			col = Palette.VIOLET
			if escort_drones < 3:
				escort_drones += 1
				_sync_drones()
				text = Loc.t("p_drone")
			else:
				score += 300
				text = "+300"
		"chain":
			col = Palette.CYAN
			if player.chain_hits < 3:
				player.chain_hits += 1
				text = Loc.t("p_chain")
			else:
				score += 300
				text = "+300"
		"lightning":
			col = Palette.AMBER_SOFT
			if player.zap_chance < 0.60:
				player.zap_chance = minf(0.60, player.zap_chance + 0.15)
				text = Loc.t("p_zap")
			else:
				score += 300
				text = "+300"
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
				text = Loc.t("p_skill", [Loc.card_title(_upgrade_data(got))])
				if _has_arg("--picklog"):
					print("PICKUP skill=%s lv=%d" % [got, int(up_levels.get(got, 0))])
			col = Palette.VIOLET
		"bomb":
			col = Palette.AMBER
			text = Loc.t("p_bomb")
			if _has_arg("--picklog"):
				print("PICKUP bomb")
			_instant_bomb()
	EffectLib.play("pickup", self, pos, {"color": col})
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
	Fx.ring(self, c, Palette.AMBER, 240.0, 0.5, 12, 1.4)
	Fx.starburst(self, c, Palette.AMBER, 18, 320.0, 0.55)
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


func _localize_card(card: Dictionary) -> Dictionary:
	card["title"] = Loc.card_title(card)
	card["desc"] = Loc.card_desc(card)
	return card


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
		out.append(_localize_card(card))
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
			out[out.size() - 1] = _localize_card(picked)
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
		cards.append(_localize_card(c))
	# 候选不足 2 条时用 SAFE PASS 补位
	while cards.size() < 2:
		cards.append({"id": "proto_safe", "title": Loc.t("safe_pass"),
				"desc": Loc.t("safe_pass_desc"),
				"color": Palette.CYAN_SOFT, "max": 1, "level": 0, "kind": "proto"})
	var picked := ""
	if autoplay:
		picked = str(cards[randi() % cards.size()]["id"])
	else:
		if hud != null:
			hud.visible = false
		# V8：去掉 10 秒自动选择。协议会改写整波规则（血量/精英/掉落），
		# 玩家没读完就被自动决定，读起来像"没选就自动下一波了"。
		# 现在协议卡一直停着，直到玩家点击或按 1/2。
		upgrade_ui.show_cards(cards, Loc.t("protocol_draft", [wave]), 0)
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
		label = Loc.card_title(data)
		toast(Loc.t("protocol", [label]), data["color"])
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
	upgrade_ui.show_cards(cards, "", rerolls)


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
	TransitionFx.play(self, "scan", 0.22, 0.02, 0.24)
	upgrade_ui.show_cards(cards, "", rerolls)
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
		toast(Loc.t("skill_to", [Loc.card_title(data), slot]), Palette.CYAN_SOFT)
		if player != null:
			Fx.slot_pulse(self, player.position, Color(data.get("color", Palette.CYAN_SOFT)))
	_apply_upgrade(id)
	_update_hud()
	_update_stats()
	if str(data.get("kind", "")) == "skill" and up_levels[id] == int(data["max"]):
		_evolution_fx(Loc.card_title(data), Color(data["color"]))
	start_wave()


func _evolution_fx(title: String, col: Color) -> void:
	# 技能满级（进化）时刻：给一次独立的结算反馈，让玩家知道自己拿到了什么
	announce(Loc.t("evolved", [title]), col, 1.0)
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
		toast(Loc.t("extra_ship"), Palette.MINT)
		_update_hud()
		return
	player.apply_upgrade(id)
	var data := _upgrade_data(id)
	var col: Color = data.get("color", Palette.CYAN_SOFT)
	toast(Loc.card_title(data), col)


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
	parts.append(Loc.t("rate", [int(round(100.0 / player.fire_interval_scale))]))
	if player.extra_bullets > 0:
		parts.append(Loc.t("multi_n", [player.extra_bullets]))
	if player.bullet_damage > 1:
		parts.append(Loc.t("dmg_n", [player.bullet_damage]))
	if player.pierce > 0:
		parts.append(Loc.t("pierce_n", [player.pierce]))
	if player.chain_hits > 0:
		parts.append(Loc.t("chain_n", [player.chain_hits]))
	if player.zap_chance > 0.0:
		parts.append(Loc.t("zap_n", [int(round(player.zap_chance * 100.0))]))
	stats_label.text = "  ·  ".join(parts)


func _apply_lang() -> void:
	# 语言切换时只改 caption 与常驻标签；toast / announce 在下次触发时自然更新。
	if score_caption != null:
		score_caption.text = Loc.t("score")
		wave_caption.text = Loc.t("wave")
		mult_caption.text = Loc.t("multiplier")
		ships_caption.text = Loc.t("hull")
		shield_caption.text = Loc.t("shield")
		boss_tag.text = Loc.t("boss")
		hint_label.text = Loc.t("hint_move")
	if boss_caption != null:
		boss_caption.text = Loc.t("boss")
	_update_hud()
	_update_stats()
	_update_skills_hud()
	if pause_menu != null and pause_menu.visible:
		_refresh_loadout()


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
	l.add_theme_color_override("font_outline_color", Palette.SHADOW)
	l.add_theme_constant_override("outline_size", 3)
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
	# VISUAL V3：全屏闪白腰斩，并用冷白代替纯白，避免每次受击都像闪光弹。
	flash_rect.color = Color(0.82, 0.90, 1.0, amount * 0.55)
	flash_tween = create_tween()
	flash_tween.tween_property(flash_rect, "color:a", 0.0, dur)


func damage_pulse(strength := 1.0, dur := 0.45) -> void:
	# 受击时只压暗边缘，不闪整屏；比纯白 flash 更容易读出"被打了"。
	if damage_mat == null:
		return
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	var from := clampf(strength, 0.0, 1.0)
	damage_mat.set_shader_parameter("strength", from)
	damage_tween = create_tween()
	damage_tween.tween_method(_set_damage_strength, from, 0.0, dur) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_damage_strength(v: float) -> void:
	if damage_mat != null:
		damage_mat.set_shader_parameter("strength", v)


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
	# V8：连杀时的 hit_stop 节流。
	# 每只敌人死亡都会调一次 hit_stop(0.03, 0.20)，而 time_scale 被反复改写
	# 会在短时间内造成"时间忽快忽慢"，观感上就是卡顿。同一帧里只保留最长
	# 的一次；距离上一次不到 90ms 的小停顿直接丢弃（反馈已经给过了）。
	var now := Time.get_ticks_msec()
	if now - _hit_stop_at < 90 and dur <= 0.08:
		return
	_hit_stop_at = now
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
	# 标题页的 scan 转场结束后再弹 META 选卡。
	await _apply_meta_perks()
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
		parts.append(Loc.t("perk_ship"))
	if bw >= 15:
		parts.append(Loc.t("perk_rate"))
	if bw >= 22:
		parts.append(Loc.t("perk_skill"))
	if parts.is_empty():
		return Loc.t("reach_w8")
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
		options.append({"id": "meta_ship", "title": "EXTRA SHIP", "title_zh": "额外舰体",
				"desc": "Start with +1 hull", "desc_zh": "起始多 1 条命",
				"color": Palette.MINT, "kind": "meta"})
	if bw >= 15:
		options.append({"id": "meta_rate", "title": "OVERCLOCK", "title_zh": "超频",
				"desc": "Fire rate +10%", "desc_zh": "射速 +10%",
				"color": Palette.CYAN, "kind": "meta"})
	if bw >= 22:
		var pool: Array[String] = []
		for u in UPGRADES:
			if str(u.get("kind", "")) == "skill":
				pool.append(str(u["id"]))
		if not pool.is_empty():
			var sid: String = pool[randi() % pool.size()]
			var sk_name := Loc.card_title(_upgrade_data(sid))
			options.append({"id": "meta_skill", "title": "FREE SKILL", "title_zh": "免费技能",
					"desc": sk_name + " +1", "desc_zh": sk_name + " +1",
					"color": Palette.VIOLET, "skill": sid, "kind": "meta"})
	if options.is_empty():
		return
	# 通过升级卡面给玩家选 1 个
	var cards: Array = []
	for o in options:
		var c: Dictionary = o.duplicate()
		c["max"] = 1
		c["level"] = 0
		cards.append(_localize_card(c))
	var chosen_id := ""
	if autoplay:
		chosen_id = str(cards[randi() % cards.size()]["id"])
	else:
		await get_tree().create_timer(0.6, true, false, true).timeout
		if hud != null:
			hud.visible = false
		upgrade_ui.show_cards(cards, Loc.t("meta_draft"))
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
		toast(Loc.t("meta_toast", [Loc.card_title(o)]), Color(o["color"]))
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
			toast(Loc.t("mult_x", [th]), Palette.AMBER_SOFT)
			Fx.ring(self, player.position, Palette.AMBER_SOFT, 200.0, 0.55)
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
	# res:// is read-only inside an exported build; use user:// there so the
	# packaged exe can be screenshot-verified too.
	var shot_path := "user://_shot.png" if OS.has_feature("template") \
			else "res://_shot.png"
	img.save_png(shot_path)
	print("SHOT saved: ", ProjectSettings.globalize_path(shot_path))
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
			var at_wall: bool = (e.position.x <= m + 6.0 or e.position.x >= ARENA.end.x - m - 6.0
					or e.position.y <= m + 6.0 or e.position.y >= ARENA.end.y - m - 6.0)
			if at_wall and e.velocity.length() < 8.0:
				stuck += 1
		print("AUTOPLAY t=%ds wave=%d state=%s score=%d mult=%.1f lives=%d enemies=%d peak=%d kills=%d stuck=%d bullets=%d boss_hp=%s"
				% [(i + 1) * 2, wave, state, score, multiplier, lives, enemies.size(),
				peak_enemies, kills, stuck, ebullets.size(), bh])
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
	_evolution_fx("ORBITAL LANCE", Palette.CYAN)


func _fxdemo() -> void:
	# Visual QA bench for the V5 FX pass: three weight classes side by side.
	# Used with --shot=1.0; the arena grid stays visible so glow reads correctly.
	await get_tree().create_timer(0.55).timeout
	for node in enemies.duplicate():
		if is_instance_valid(node):
			node.queue_free()
	enemies.clear()
	for node in ebullets.duplicate():
		if is_instance_valid(node):
			node.queue_free()
	ebullets.clear()
	if player != null:
		player.visible = false
		player.auto_fire = false
		player.invuln = 9999.0
	if hud != null:
		hud.visible = false
	hazards.clear()
	await get_tree().create_timer(0.15).timeout
	var mid := ARENA.get_center()
	var pent := PackedVector2Array()
	for i in 7:
		var a := -PI * 0.5 + TAU * float(i) / 7.0
		pent.append(Vector2(cos(a), sin(a)) * 26.0)
	EffectLib.play("enemy_death", self, mid + Vector2(-360, 0), {
		"color": Palette.ROSE, "power": 0.9, "sides": 7, "points": pent,
	})
	EffectLib.play("elite_death", self, mid, {
		"color": Palette.ROSE_HOT, "power": 1.65, "sides": 9, "points": pent,
	})
	EffectLib.play("boss_death", self, mid + Vector2(360, 0), {
		"color": Palette.VIOLET, "power": 2.6, "sides": 11, "points": pent,
	})
	EffectLib.play("impact_crit", self, mid + Vector2(-160, 210), {
		"color": Palette.BULLET_HOT, "dir": Vector2.RIGHT,
	})
	EffectLib.play("pickup", self, mid + Vector2(120, 210), {})
	EffectLib.play("shield_break", self, mid + Vector2(360, 210), {})


func _clearfx_test() -> void:
	await get_tree().create_timer(1.2).timeout
	_clear_sequence()
	flash(0.06, 0.35)
	Fx.shockwave(self, ARENA.get_center(), 0.040, 0.80, 0.60)


func _draft_test() -> void:
	var dv := _arg_value("--drafttest=")
	var count := 4 if dv == "4" else 3
	if _has_arg("--drafttest=4"):
		count = 4
	await get_tree().create_timer(1.0).timeout
	for u in UPGRADES:
		up_levels[str(u["id"])] = int(u["max"]) - 1
	upgrade_ui.show_cards(_roll_upgrades(count), Loc.t("draft_title"), rerolls)
	get_tree().paused = true


func _bench_scene() -> void:
	# 确定性压测场景：48 只固定位置、无限血的敌人 + 满配火力。
	wave = 21
	state = "wave"
	spawn_left = 0
	wave_label.text = str(wave)
	boss_tag.visible = false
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
