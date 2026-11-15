class_name ArtLibrary
extends RefCounted

# CYBERPUNK ART V1 — 位图资产注册表（对齐 LIBRARY V1 的架构）。
#
# 与 MaterialLibrary/ModelLibrary 并列：这两者管**程序化**资产，
# ArtLibrary 管**由 GPT 号池生图、离线后处理**的位图。
#
# 载入方式：FileAccess.get_file_as_bytes + load_png_from_buffer。
# assets/art/ 故意不生成 .import sidecar（与 assets/generated/ 一致），
# 所以导出包里不会有 .ctex；走导入器会静默丢图。
#
# 所有 getter 都缓存结果；文件缺失时返回 null，调用方必须自己兜底
# （游戏的退路是"退回纯程序化绘制"，不能因为缺图而崩）。

const UI_DIR := "res://assets/art/ui/"
const ICON_DIR := "res://assets/art/ui/icons/"

# 升级卡 / 拾取物 id -> 图标文件名。生图清单见 assets/art/prompts/02-batch-ui.md
const CARD_ICONS := {
	# 技能（8）—— 与 scripts/game.gd 的 skill_* id 一一对应
	"skill_lance": "skill_lance",
	"skill_nova": "skill_nova",
	"skill_tesla": "skill_tesla",
	"skill_drone": "skill_drone",
	"skill_missile": "skill_missile",
	"skill_aura": "skill_aura",
	"skill_well": "skill_well",
	"skill_mine": "skill_mine",
	# 属性（8）
	"rapid": "rapid",
	"multi": "multi",
	"pierce": "pierce",
	"speed": "speed",
	"shield": "shield",
	"crit": "crit",
	"luck": "luck",
	# 属性里没有独立图标的复用相邻语义
	"damage": "crit",
	"magnet": "luck",
	"velocity": "speed",
	"life": "shield",
	# 协议（10）—— 与 scripts/game.gd 的 PROTOCOLS id 一一对应
	"proto_overclock": "proto_overclock",
	"proto_blitz": "proto_blitz",
	"proto_truce": "proto_truce",
	"proto_treasure": "proto_treasure",
	"proto_swarm": "proto_swarm",
	"proto_surge": "proto_surge",
	"proto_siege": "proto_siege",
	"proto_glass": "proto_glass",
	"proto_drought": "proto_drought",
	"proto_elitehunt": "proto_elitehunt",
}

# 拾取物 kind -> 图标。13 种道具（见 scripts/pickup.gd 的 match）。
const PICKUP_ICONS := {
	"rapid": "rapid",
	"multi": "multi",
	"shield": "shield",
	"life": "shield",
	"mult": "luck",
	"damage": "crit",
	"pierce": "pierce",
	"velocity": "speed",
	"skill": "pickup",
	"bomb": "skill_nova",
	"drone": "skill_drone",
	"chain": "rapid",
	"lightning": "skill_tesla",
}

static var _cache := {}
static var _missing := {}


static func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	if _missing.has(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		_missing[path] = true
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		_missing[path] = true
		return null
	var tex: Texture2D = ImageTexture.create_from_image(img)
	_cache[path] = tex
	return tex


## 升级卡 / 协议卡图标。未知 id 返回 null。
static func card_icon(id: String) -> Texture2D:
	var file: String = CARD_ICONS.get(id, "")
	if file == "":
		return null
	return _load(ICON_DIR + file + ".png")


## 拾取物图标。未知 kind 返回 null（调用方保留字母版本）。
static func pickup_icon(kind: String) -> Texture2D:
	var file: String = PICKUP_ICONS.get(kind, "")
	if file == "":
		return null
	return _load(ICON_DIR + file + ".png")


## 卡片外框。maxed=true 取琥珀描边版本。
static func card_frame(maxed := false) -> Texture2D:
	return _load(UI_DIR + ("card_frame_max.png" if maxed else "card_frame.png"))


## HUD / 暂停面板底板。
static func hud_panel() -> Texture2D:
	return _load(UI_DIR + "hud_panel.png")


## 装甲板填充纹理（model_art.gd 的 fill_texture 钩子）。
## 用逐顶点色当着色器乘算，所以同一张钢板能染成品红/青/暗色等各种阵营色。
static func hull_plate() -> Texture2D:
	return _load("res://assets/art/decal/hull_plate.png")


## 是否有任何生图资产可用（供画廊/调试显示来源）。
static func available() -> bool:
	return card_icon("rapid") != null


## 诊断：列出缺失的文件（首次访问后调用才有意义）。
static func missing_paths() -> Array:
	return _missing.keys()
