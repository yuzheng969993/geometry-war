extends Node

# 中英双语文本层。默认中文；L 键可在标题页 / 暂停菜单切换，选择写入
# user://geometry_war.cfg 的 [ui] lang，下次启动沿用。
#
# 用法：
#   Loc.t("score")                       -> "得分" / "SCORE"
#   Loc.t("wave_n", [wave])              -> "第 3 波"
#   Loc.card_title(upgrade_dict)         -> 根据 title / title_zh 取当前语言
#   Loc.card_desc(upgrade_dict)          -> 根据 desc / desc_zh 取当前语言

signal changed

const SAVE_PATH := "user://geometry_war.cfg"

# 所有界面文案集中在这里。en 是英文原文，zh 是中文；键名保持短、稳定。
const DICT := {
	# ---- HUD ----
	"score": {"en": "SCORE", "zh": "得分"},
	"wave": {"en": "WAVE", "zh": "波次"},
	"multiplier": {"en": "MULTIPLIER", "zh": "倍率"},
	"hull": {"en": "HULL", "zh": "舰体"},
	"shield": {"en": "SHIELD", "zh": "护盾"},
	"boss": {"en": "BOSS", "zh": "首领"},
	"chain": {"en": "CHAIN", "zh": "连击"},
	"hint_move": {
		"en": "WASD MOVE  ·  SHIFT DASH  ·  AUTO-FIRE  ·  WAVE CLEAR → UPGRADE",
		"zh": "WASD 移动   ·   SHIFT 冲刺闪避   ·   自动开火   ·   清波后选择强化",
	},
	"slots": {"en": "SLOTS %d/%d", "zh": "技能槽 %d/%d"},
	"dash_ready": {"en": "SHIFT DASH ▸ READY", "zh": "SHIFT 冲刺 ▸ 就绪"},
	"dash_cd": {"en": "SHIFT DASH ▸ %.1fs", "zh": "SHIFT 冲刺 ▸ %.1fs"},

	# ---- 数值栏 ----
	"rate": {"en": "RATE %d%%", "zh": "射速 %d%%"},
	"multi_n": {"en": "MULTI +%d", "zh": "多重 +%d"},
	"dmg_n": {"en": "DMG %d", "zh": "伤害 %d"},
	"pierce_n": {"en": "PIERCE %d", "zh": "穿透 %d"},
	"shield_n": {"en": "SHIELD %d", "zh": "护盾 %d"},
	"chain_n": {"en": "CHAIN +%d", "zh": "连锁 +%d"},
	"zap_n": {"en": "ARC %d%%", "zh": "电弧 %d%%"},

	# ---- 技能简称（HUD） ----
	"sk_lance": {"en": "LANCE", "zh": "光矛"},
	"sk_nova": {"en": "NOVA", "zh": "新星"},
	"sk_tesla": {"en": "TESLA", "zh": "电弧"},
	"sk_drone": {"en": "DRONE", "zh": "无人机"},
	"sk_missile": {"en": "MISSILE", "zh": "导弹"},
	"sk_well": {"en": "WELL", "zh": "引力井"},
	"sk_mine": {"en": "MINE", "zh": "地雷"},
	"sk_flame": {"en": "FLAME", "zh": "烈焰"},
	"sk_chrono": {"en": "CHRONO", "zh": "时缓"},
	"sk_aura": {"en": "AURA", "zh": "光环"},
	"cd_sec": {"en": "%.1fs", "zh": "%.1fs"},

	# ---- 标题页 ----
	"title_eyebrow": {"en": "TWIN-STICK  ·  VECTOR  SURVIVAL", "zh": "双摇杆  ·  矢量  ·  生存"},
	"title_tagline": {"en": "NEON  ·  SURVIVE  ·  ESCALATE", "zh": "霓虹  ·  生存  ·  进化"},
	"best_score": {"en": "BEST SCORE", "zh": "最高分"},
	"best_wave": {"en": "BEST WAVE", "zh": "最高波次"},
	"press_start": {"en": "PRESS  SPACE  TO START", "zh": "按 空格 开始"},
	"title_hint": {
		"en": "WASD / ARROWS  MOVE     ·     AUTO-FIRE     ·     WAVE CLEAR  →  CHOOSE UPGRADE",
		"zh": "WASD / 方向键 移动     ·     自动开火     ·     清波后  →  选择强化",
	},
	"runs": {"en": "RUNS", "zh": "局数"},
	"lang_hint": {"en": "L   LANGUAGE  /  语言", "zh": "L   语言  /  LANGUAGE"},
	"meta_prefix": {"en": "META", "zh": "局外"},

	# ---- 暂停 / 装配 ----
	"paused": {"en": "PAUSED", "zh": "已暂停"},
	"audio": {"en": "AUDIO", "zh": "音频"},
	"on": {"en": "ON", "zh": "开"},
	"muted": {"en": "MUTED", "zh": "静音"},
	"boss_next": {
		"en": "NEXT WAVE IS A BOSS — SWAP BEFORE FIGHT",
		"zh": "下一波是首领 — 开战前先换装",
	},
	"skill_loadout": {"en": "SKILL LOADOUT", "zh": "技能装配"},
	"equip_hint": {"en": "1-8  TO  EQUIP / RESERVE", "zh": "1-8  装备 / 后备"},
	"slot_n": {"en": "SLOT %d", "zh": "槽位 %d"},
	"empty": {"en": "EMPTY", "zh": "空"},
	"locked_wave": {"en": "LOCKED  ·  W%d", "zh": "第 %d 波解锁"},
	"no_skills": {"en": "NO SKILLS DRAFTED YET", "zh": "尚未获得技能"},
	"clear_first": {"en": "CLEAR A WAVE TO DRAFT YOUR FIRST SKILL", "zh": "清完一波后可抽取第一个技能"},
	"resume": {"en": "ESC  TO  RESUME", "zh": "ESC  继续"},
	"pause_foot": {
		"en": "1-8  EQUIP / RESERVE      ·      M  MUTE      ·      Q  QUIT      ·      L  LANGUAGE",
		"zh": "1-8  装备 / 后备      ·      M  静音      ·      Q  退出      ·      L  语言",
	},
	"active": {"en": "ACTIVE", "zh": "启用"},
	"reserve": {"en": "RESERVE", "zh": "后备"},
	"lvl": {"en": "Lv %d/%d", "zh": "等级 %d/%d"},

	# ---- 强化抽取 ----
	"draft_title": {"en": "WAVE CLEARED — CHOOSE AN UPGRADE", "zh": "波次结束 — 选择强化"},
	"draft_click": {"en": "CLICK A CARD   /   PRESS  ", "zh": "点击卡片   /   按 "},
	"reroll": {"en": "REROLL", "zh": "重抽"},
	"auto": {"en": "AUTO  %ds", "zh": "自动  %ds"},
	"this_wave": {"en": "THIS WAVE", "zh": "本波"},
	"start_bonus": {"en": "START BONUS", "zh": "开局加成"},
	"lv_max": {"en": "Lv %d  ·  MAX", "zh": "等级 %d  ·  满级"},
	"lv_next_max": {"en": "Lv %d  →  MAX", "zh": "等级 %d  →  满级"},
	"lv_to": {"en": "Lv %d  →  %d", "zh": "等级 %d  →  %d"},
	"tag_stat": {"en": "STAT", "zh": "属性"},
	"tag_meta": {"en": "META", "zh": "局外"},
	"tag_protocol": {"en": "PROTOCOL", "zh": "协议"},
	"tag_skill": {"en": "SKILL", "zh": "技能"},
	"meta_draft": {"en": "META PROGRESSION — CHOOSE ONE BONUS", "zh": "局外成长 — 选择一项加成"},
	"protocol_draft": {"en": "WAVE %d — CHOOSE A PROTOCOL", "zh": "第 %d 波 — 选择协议"},
	"safe_pass": {"en": "SAFE PASS", "zh": "安全通行"},
	"safe_pass_desc": {"en": "No modifiers this wave. +500 score.", "zh": "本波不做任何改动，立即 +500 分"},

	# ---- 波次播报 ----
	"wave_n": {"en": "WAVE %d", "zh": "第 %d 波"},
	"boss_incoming": {"en": "BOSS INCOMING", "zh": "首领来袭"},
	"boss_incoming_swap": {"en": "BOSS INCOMING\nESC TO SWAP SKILLS", "zh": "首领来袭\nESC 可换装"},
	"elite_wave": {"en": "ELITE WAVE\nELITE SURGE", "zh": "精英波\n精英潮"},
	"treasure_wave": {"en": "TREASURE WAVE\nPICKUPS", "zh": "宝藏波\n掉落补给"},
	"wave_clear": {"en": "WAVE CLEAR\n+%d", "zh": "波次清空\n+%d"},
	"perfect_wave": {"en": "PERFECT WAVE\n+%d", "zh": "完美波次\n+%d"},
	"boss_next_toast": {
		"en": "BOSS NEXT — ESC TO SWAP SKILLS",
		"zh": "下一波首领 — ESC 可换装",
	},
	"boss_down": {"en": "BOSS DOWN   +%d", "zh": "首领击破   +%d"},
	"last_stand": {"en": "LAST  STAND\n5 SECONDS", "zh": "最后 一搏\n5 秒"},
	"last_stand_survived": {"en": "LAST STAND SURVIVED", "zh": "最后搏斗成功"},
	"overload": {"en": "OVERLOAD  x%d", "zh": "过载  x%d"},

	# ---- 掉落 / 拾取 ----
	"streak_drop": {"en": "STREAK %d  ·  DROP", "zh": "连击 %d  ·  掉落"},
	"chain_x": {"en": "CHAIN  x%d", "zh": "连击  x%d"},
	"supply_drop": {"en": "SUPPLY DROP", "zh": "补给空投"},
	"p_rapid": {"en": "RAPID FIRE", "zh": "速射"},
	"p_multi": {"en": "MULTISHOT +1", "zh": "多重弹 +1"},
	"p_shield": {"en": "SHIELD +1", "zh": "护盾 +1"},
	"p_damage": {"en": "HEAVY ROUNDS", "zh": "重型弹头"},
	"p_pierce": {"en": "PIERCE +1", "zh": "穿透 +1"},
	"p_velocity": {"en": "VELOCITY +20%", "zh": "弹速 +20%"},
	"p_bomb": {"en": "BOMB", "zh": "炸弹"},
	"p_drone": {"en": "ESCORT DRONE +1", "zh": "随身无人机 +1"},
	"p_chain": {"en": "CHAIN ROUNDS +1", "zh": "连锁弹 +1"},
	"p_zap": {"en": "ARC ROUNDS +15%", "zh": "闪电弹 +15%"},
	"p_skill": {"en": "SKILL  %s", "zh": "技能  %s"},
	"p_score": {"en": "+%d", "zh": "+%d"},

	# ---- 受击 ----
	"hull_breach": {"en": "HULL BREACH  -1", "zh": "舰体受创  -1"},
	"shield_absorb": {"en": "SHIELD ABSORBED", "zh": "护盾吸收"},
	"ship_restored": {"en": "SHIP RESTORED", "zh": "舰体恢复"},

	# ---- 精英词缀 ----
	"armored_elite": {"en": "ARMORED ELITE", "zh": "装甲精英"},
	"swift_elite": {"en": "SWIFT ELITE", "zh": "迅捷精英"},
	"volatile_elite": {"en": "VOLATILE ELITE", "zh": "爆裂精英"},
	"elite_inbound": {"en": "ELITE INBOUND", "zh": "精英出现"},
	"boss_phase": {"en": "BOSS PHASE %d", "zh": "首领 第 %d 阶段"},

	# ---- 强化 / 协议反馈 ----
	"slots_full": {"en": "SLOTS FULL", "zh": "技能槽已满"},
	"gravity_nova": {"en": "GRAVITY NOVA", "zh": "引力新星"},
	"protocol": {"en": "PROTOCOL  %s", "zh": "协议  %s"},
	"skill_to": {"en": "SKILL %s → %s", "zh": "技能 %s → %s"},
	"evolved": {"en": "EVOLVED\n%s", "zh": "进化\n%s"},
	"extra_ship": {"en": "EXTRA SHIP", "zh": "额外舰体"},
	"meta_toast": {"en": "META  %s", "zh": "局外  %s"},
	"mult_x": {"en": "MULTIPLIER  x%.1f", "zh": "倍率  x%.1f"},

	# ---- 局外成长 ----
	"reach_w8": {"en": "REACH WAVE 8 TO UNLOCK PERKS", "zh": "达到第 8 波解锁局外加成"},
	"perk_ship": {"en": "+1 SHIP", "zh": "额外舰体"},
	"perk_rate": {"en": "+10% RATE", "zh": "射速 +10%"},
	"perk_skill": {"en": "FREE SKILL", "zh": "免费技能"},

	# ---- 结算 ----
	"game_over": {"en": "GAME OVER", "zh": "游戏结束"},
	"run_stats": {"en": "WAVE %d   ·   %d KILLS   ·   x%.1f PEAK", "zh": "第 %d 波   ·   %d 击杀   ·   x%.1f 峰值"},
	"score_line": {"en": "SCORE %06d", "zh": "得分 %06d"},
	"new_best_wave": {"en": "NEW  BEST WAVE", "zh": "新纪录 · 最高波次"},
	"new_best_score": {"en": "NEW  BEST SCORE", "zh": "新纪录 · 最高分"},
	"restart": {"en": "PRESS  [R]  TO RESTART", "zh": "按 [R] 重新开始"},
	"go_wave": {"en": "WAVE", "zh": "波次"},
	"go_kills": {"en": "KILLS", "zh": "击杀"},
	"go_peak": {"en": "PEAK  MULT", "zh": "峰值倍率"},
	"go_score": {"en": "FINAL  SCORE", "zh": "最终得分"},

	# ---- 新增强化（随身无人机 / 连锁弹 / 闪电弹） ----
	"bonus_drone": {"en": "ESCORT DRONE", "zh": "随身无人机"},
	"bonus_chain": {"en": "CHAIN ROUNDS", "zh": "连锁弹"},
	"bonus_zap": {"en": "ARC ROUNDS", "zh": "闪电弹"},
}

var lang := "zh"


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var saved := str(cfg.get_value("ui", "lang", "zh"))
		if saved == "en" or saved == "zh":
			lang = saved
	# 自动化 / 截图用：--lang=en 强制英文，不写回存档。
	for a in OS.get_cmdline_user_args():
		if a == "--lang=en":
			lang = "en"
		elif a == "--lang=zh":
			lang = "zh"


func is_zh() -> bool:
	return lang == "zh"


func t(key: String, args: Array = []) -> String:
	var entry = DICT.get(key, null)
	if entry == null:
		return key
	var text := str(entry.get(lang, entry.get("en", key)))
	if not args.is_empty():
		text = text % args
	return text


# 数据表里同时带 title / title_zh；按当前语言取一个。
func card_title(data: Dictionary) -> String:
	if is_zh():
		return str(data.get("title_zh", data.get("title", "")))
	return str(data.get("title", ""))


func card_desc(data: Dictionary) -> String:
	if is_zh():
		return str(data.get("desc_zh", data.get("desc", "")))
	return str(data.get("desc", ""))


func toggle() -> void:
	set_lang("en" if is_zh() else "zh")


func set_lang(next_lang: String) -> void:
	if next_lang != "en" and next_lang != "zh":
		return
	if next_lang == lang:
		return
	lang = next_lang
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("ui", "lang", lang)
	cfg.save(SAVE_PATH)
	changed.emit()
