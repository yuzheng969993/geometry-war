class_name UITheme
extends RefCounted

# ---------------------------------------------------------------------------
# Geometry War — VISUAL V8 typography
#
# V7 之前中文全部走 SystemFont 的"系统兜底"（微软雅黑 + 合成字重），
# 结果是小字号笔画糊成一团。V8 把中文显式交给 Noto Sans SC：
#   - 拉丁文字仍是 Bahnschrift（窄体技术字，标题/数字的骨架没变）；
#   - 汉字从 Noto Sans SC Regular/Bold 取形，不再由 TextServer 合成加粗；
#   - 关掉 allow_system_fallback，避免雅黑插队；Noto 是最后一档兜底。
# 找不到字体文件时自动退回旧行为，不影响其他平台。
# ---------------------------------------------------------------------------

const TRACK_LABEL := 2
const TRACK_DATA := 1
const TRACK_TITLE := 3

const FONT_REGULAR := "res://assets/fonts/NotoSansSC-Regular.otf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.otf"

static var _sans: Font = null
static var _sans_bold: Font = null
static var _mono: Font = null
static var _sans_tracked_1: FontVariation = null
static var _sans_tracked_2: FontVariation = null
static var _mono_tracked_1: FontVariation = null
static var _mono_tracked_2: FontVariation = null


## Noto 字体。工程里的裸 .otf 没有走 Godot 的导入器（OTF 不被识别为可导入
## 资源），所以这里直接读文件字节喂给 FontFile.set_data()：既不需要 .import
## 边车，也保证导出后的 pck 里带的是同一份字节。
## 文件缺失（其他平台 / 被删）时返回 null，调用方自动退回系统字体栈。
static var _noto_cache := {}

static func _noto(bold: bool) -> Font:
	if _noto_cache.has(bold):
		return _noto_cache[bold]
	var path := FONT_BOLD if bold else FONT_REGULAR
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		_noto_cache[bold] = null
		return null
	var ff := FontFile.new()
	ff.set_data(bytes)
	ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	ff.hinting = TextServer.HINTING_LIGHT
	_noto_cache[bold] = ff
	return ff


static func _system(names: Array, weight: int, with_noto: bool) -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(names)
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sf.hinting = TextServer.HINTING_LIGHT
	sf.force_autohinter = false
	# 显式 fallback 优先于系统兜底：汉字一定走 Noto，而不是雅黑。
	var noto := _noto(false)
	if with_noto and noto != null:
		sf.fallbacks = [noto]
		sf.allow_system_fallback = false
	else:
		sf.allow_system_fallback = true
	return sf


static func sans() -> Font:
	if _sans == null:
		# 500 而不是 600：Bahnschrift 600 在 1280 逻辑分辨率下小字发糊。
		_sans = _system(["Bahnschrift", "Segoe UI Variable Display", "Segoe UI", "Arial"],
				500, true)
	return _sans


## 标题/强调用：拉丁取 Bahnschrift Bold 的实字重，汉字取 Noto Bold。
static func sans_bold() -> Font:
	if _sans_bold == null:
		var noto := _noto(true)
		var sf := _system(["Bahnschrift", "Segoe UI Variable Display", "Segoe UI", "Arial"],
				700, false)
		if noto != null:
			sf.fallbacks = [noto]
			sf.allow_system_fallback = false
		else:
			sf.allow_system_fallback = true
		_sans_bold = sf
	return _sans_bold


static func mono() -> Font:
	if _mono == null:
		# mono 只承担数字/拉丁统计行；汉字（如"本波"）仍可能混进来，同样挂 Noto。
		_mono = _system(["Cascadia Mono", "Consolas", "Segoe UI Mono", "Courier New"],
				500, true)
	return _mono


static func sans_tracked(tracking := TRACK_LABEL) -> FontVariation:
	if tracking == 2:
		if _sans_tracked_2 == null:
			_sans_tracked_2 = _track(sans(), tracking)
		return _sans_tracked_2
	if _sans_tracked_1 == null:
		_sans_tracked_1 = _track(sans(), tracking)
	return _sans_tracked_1


static func mono_tracked(tracking := TRACK_DATA) -> FontVariation:
	if tracking == 2:
		if _mono_tracked_2 == null:
			_mono_tracked_2 = _track(mono(), tracking)
		return _mono_tracked_2
	if _mono_tracked_1 == null:
		_mono_tracked_1 = _track(mono(), tracking)
	return _mono_tracked_1


static func _track(base: Font, tracking: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = tracking
	return fv


## 汉字行高：Noto 的 CJK 字形基线比拉丁略高，16px 正文用 3px 行距会挤。
static func line_spacing(size: int, base := 0) -> int:
	if Loc != null and Loc.is_zh():
		return maxi(base, 2) + maxi(1, size / 6)
	return base


## 一次给 Label 设好字体/字号/颜色/描边，避免每个 UI 文件重复 4 行 override。
static func apply(label: Label, font: Font, size: int, color: Color,
		outline := 0, outline_color := Palette.SHADOW) -> void:
	# 中文笔画更密：小字号加 1px，并把最暗的 TEXT_FAINT 提到 TEXT_DIM，
	# 否则 10px 的说明文字在 1600×900 下几乎糊成灰块。
	if Loc != null and Loc.is_zh():
		if size <= 11:
			size += 1
		var faint := Palette.TEXT_FAINT
		if absf(color.r - faint.r) < 0.02 and absf(color.g - faint.g) < 0.02 \
				and absf(color.b - faint.b) < 0.02:
			color = Color(Palette.TEXT_DIM.r, Palette.TEXT_DIM.g, Palette.TEXT_DIM.b, color.a)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_color_override("font_outline_color", outline_color)
		label.add_theme_constant_override("outline_size", outline)


static func apply_data(label: Label, size: int, color: Color, outline := 0) -> void:
	apply(label, mono_tracked(TRACK_DATA), size, color, outline)


static func apply_label(label: Label, size: int, color: Color, outline := 0) -> void:
	apply(label, sans_tracked(TRACK_LABEL), size, color, outline)


static func panel(bg: Color, border: Color, radius := 4, border_width := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_width
	sb.border_width_top = border_width
	sb.border_width_right = border_width
	sb.border_width_bottom = border_width
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb
