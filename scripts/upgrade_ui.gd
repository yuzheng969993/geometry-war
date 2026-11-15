extends CanvasLayer

# 波次之间的「三选一 / 四选一」强化卡面。
# 显示时由 game.gd 暂停场景树；本节点 process_mode = ALWAYS 所以仍能接收输入。
#
# 布局要点：
# - 3 张：卡宽 320 / 间距 40，总宽 1040，左右各 120。
# - 4 张：卡宽 292 / 间距 20，总宽 1228，左右各 26。
# - 卡面：PANEL 底 + 1px LINE 边框 + 4px 圆角 + 顶部强调线 + 纵向渐变薄雾；
#   文字统一走 UITheme（标题 Bahnschrift 21px / 描述 16px / 数据 mono）。
# - 入场：卡片淡入 + 6px 上浮，按索引 45ms 错峰（Tween）。
# - 悬停：scale 1.01 + 4px 上浮 + 边框提亮，全部用 Tween；无全屏 bloom。

signal chosen(id: String)
signal reroll_requested

const CARD_Y := 200.0
const CARD_H := 336.0
const HOVER_LIFT := 4.0
const ENTRY_RISE := 6.0

var cards: Array = []
var reroll_left := 0
var buttons: Array[Button] = []
var title: Label
var hint: Label
var _mouse_pos := Vector2(-9999, -9999)
var _mouse_seen := false
var auto_after := 0.0
var auto_left := 0.0
var _hint_base := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	# 深海军蓝暗幕（≈ #05080F），避免纯黑；卡片自己是 PANEL 深蓝。
	dim.color = Palette.alpha(Palette.mix(Palette.VOID, Palette.BG, 0.5), 0.89)
	dim.size = Vector2(720, 1280)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	title = Label.new()
	title.position = Vector2(0, 112)
	title.size = Vector2(720, 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text = Loc.t("draft_title")
	UITheme.apply_label(title, 36, Palette.HUD_CYAN, 3)
	add_child(title)

	# 标题下的细 cyan 分隔线，给标题一个明确的基线。
	var rule := ColorRect.new()
	rule.color = Palette.alpha(Palette.CYAN_SOFT, 0.35)
	rule.position = Vector2(490, 178)
	rule.size = Vector2(300, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)

	hint = Label.new()
	hint.position = Vector2(0, 636)
	hint.size = Vector2(720, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_base = Loc.t("draft_click") + "1   2   3"
	hint.text = _hint_base
	UITheme.apply_label(hint, 12, Palette.alpha(Palette.TEXT_DIM, 0.95))
	add_child(hint)


func show_cards(list: Array, title_text := "",
		rerolls := 0, auto_seconds := 0.0) -> void:
	if title_text == "":
		title_text = Loc.t("draft_title")
	title.text = title_text
	reroll_left = rerolls
	auto_after = auto_seconds
	auto_left = auto_seconds
	cards = list
	for b in buttons:
		if is_instance_valid(b):
			remove_child(b)
			b.queue_free()
	buttons.clear()
	# 面板隐藏期间不追踪鼠标，重新显示时改回用 viewport 的真实位置
	_mouse_seen = false

	var n := list.size()
	# 竖版 720px 宽：4 张卡改为 2×2 网格，3 张以下仍横排（卡宽收窄到 216）。
	# 2×2 时每卡 330×292，上下两行，间距 24。
	var use_grid := n > 3
	var w := 216.0
	var gap := 20.0
	var total := n * w + maxf(n - 1, 0) * gap
	var x0 := (720.0 - total) * 0.5
	var keys: Array[String] = []
	for i in n:
		keys.append(str(i + 1))
	_hint_base = Loc.t("draft_click") + "  ".join(keys)
	hint.text = _hint_base
	if reroll_left > 0:
		hint.text += "      ·      [R]  " + Loc.t("reroll") + "  %d" % reroll_left
	if use_grid:
		# 2×2：两列两行。列宽 330，行距 20，起始 y 与单排一致。
		w = 330.0
		gap = 20.0
		var col0 := (720.0 - (w * 2.0 + gap)) * 0.5
		for i in n:
			var data: Dictionary = list[i]
			var col := i % 2
			var row := i / 2
			var b := _make_card(data, i, w)
			b.position = Vector2(col0 + col * (w + gap), CARD_Y + row * (CARD_H + 20.0))
			b.set_meta("base_y", b.position.y)
			add_child(b)
			buttons.append(b)
	else:
		w = 216.0
		gap = 20.0
		total = n * w + maxf(n - 1, 0) * gap
		x0 = (720.0 - total) * 0.5
		for i in n:
			var data: Dictionary = list[i]
			var b := _make_card(data, i, w)
			b.position = Vector2(x0 + i * (w + gap), CARD_Y)
			b.set_meta("base_y", CARD_Y)
			add_child(b)
			buttons.append(b)
	visible = true

	# 入场动画：淡入 + 6px 上浮，逐张错峰。
	for i in buttons.size():
		var b: Button = buttons[i]
		var base_y := float(b.get_meta("base_y", CARD_Y))
		b.position = Vector2(b.position.x, base_y + ENTRY_RISE)
		var tw := b.create_tween()
		var delay := float(i) * 0.045
		tw.set_parallel(true)
		tw.tween_property(b, "modulate:a", 1.0, 0.20) \
			.set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "position:y", base_y, 0.24) \
			.set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(_mark_entry_done.bind(b))


func _mark_entry_done(b: Button) -> void:
	if is_instance_valid(b):
		b.set_meta("entry_done", true)


# ---------------------------------------------------------------- 卡面

## 每张卡只取一个强调色：stat=cyan / skill=violet / protocol|meta=amber。
## 满级卡在调用处统一覆盖成 amber。game.gd 传入的 data["color"] 是 HDR 字面量，
## 这里不再直接使用，避免卡面出现高 HDR 的洋红/荧光绿。
func _accent_color(kind: String) -> Color:
	match kind:
		"skill":
			return Palette.VIOLET
		"proto", "meta":
			return Palette.AMBER_SOFT
		_:
			return Palette.CYAN_SOFT


func _make_card(data: Dictionary, idx: int, w: float) -> Button:
	var kind := str(data.get("kind", ""))
	var pad := 20.0 if w >= 320.0 else 18.0
	var content_w := w - pad * 2.0

	var lvl_now := maxi(int(data.get("level", 0)), 0)
	var max_lvl := maxi(int(data.get("max", 3)), 1)
	lvl_now = mini(lvl_now, max_lvl)
	# 「选完即满级」或已经满级：amber 描边 + MAX 角标。
	var is_meta := kind == "meta"
	# META 卡是一次性开局加成，不属于"升级到满级"，不显示 MAX 角标
	var maxed := (lvl_now >= max_lvl - 1) and not is_meta and kind != "proto"
	var reaches_max := lvl_now + 1 >= max_lvl
	var can_light := lvl_now < max_lvl
	var accent := Palette.AMBER_SOFT if maxed else _accent_color(kind)

	# 底：PANEL；边框：1px LINE；满级只加一点暖色底，不铺金。
	var cold_bg := Palette.alpha(Palette.PANEL, 0.98)
	var hot_bg := Palette.alpha(Palette.mix(Palette.PANEL, Palette.LINE, 0.18), 0.99)
	var cold_border := Palette.alpha(Palette.LINE, 0.95)
	var hot_border := Palette.alpha(accent, 0.85)
	if maxed:
		cold_bg = Palette.alpha(Palette.mix(Palette.PANEL, Palette.AMBER_DIM, 0.08), 0.98)
		hot_bg = Palette.alpha(Palette.mix(Palette.PANEL, Palette.AMBER_DIM, 0.14), 0.99)
		cold_border = Palette.alpha(Palette.AMBER_SOFT, 0.65)
		hot_border = Palette.alpha(Palette.AMBER_SOFT, 0.95)

	var b := Button.new()
	b.size = Vector2(w, CARD_H)
	b.custom_minimum_size = Vector2(w, CARD_H)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pivot_offset = Vector2(w, CARD_H) * 0.5
	b.modulate.a = 0.0
	b.set_meta("entry_done", false)

	var cold := _card_style(cold_bg, cold_border, 1)
	var hot := _card_style(hot_bg, hot_border, 1)
	b.add_theme_stylebox_override("normal", cold)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_meta("style_cold", cold)
	b.set_meta("style_hot", hot)
	b.mouse_entered.connect(_on_card_hover.bind(b, true))
	b.mouse_exited.connect(_on_card_hover.bind(b, false))

	# CYBERPUNK ART V1：卡框纹理底图。放在最下层，StyleBoxFlat 叠在上面——
	# 这样 hover 变色仍然可用（改的是 StyleBoxFlat，不是纹理），
	# 同时卡面有生图的镀铬/扫描线质感。缺图时这层直接不加。
	var frame_tex := ArtLibrary.card_frame(maxed)
	if frame_tex != null:
		var frame_rect := TextureRect.new()
		frame_rect.texture = frame_tex
		frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame_rect.stretch_mode = TextureRect.STRETCH_SCALE
		frame_rect.position = Vector2.ZERO
		frame_rect.size = Vector2(w, CARD_H)
		frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 低 alpha：只提供质感，不改变卡片的明度关系。
		frame_rect.modulate = Color(1.0, 1.0, 1.0, 0.34)
		b.add_child(frame_rect)

	# 纵向薄雾：顶部一点点冷光，底部略压暗，让 PANEL 不再是纯色块。
	var sheen := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	g.colors = PackedColorArray([
		Palette.alpha(Palette.TEXT, 0.045),
		Palette.alpha(Palette.TEXT, 0.0),
		Palette.alpha(Palette.VOID, 0.24),
	])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 8
	gt.height = 128
	gt.fill_from = Vector2.ZERO
	gt.fill_to = Vector2(0.0, 1.0)
	sheen.texture = gt
	sheen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheen.stretch_mode = TextureRect.STRETCH_SCALE
	sheen.position = Vector2(1, 1)
	sheen.size = Vector2(w - 2.0, CARD_H - 2.0)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sheen)

	# 1px 顶部强调线：强调色只出现在这里、标题、类型标签和 hover 边框。
	var edge := ColorRect.new()
	edge.color = Palette.alpha(accent, 0.62)
	edge.position = Vector2(1, 0)
	edge.size = Vector2(w - 2.0, 1.0)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(edge)

	# 标题（MAX 卡给右上角角标留位置）。标题同样要裁切：中文协议标题最长
	# 5 个字（寻宝/精英猎杀/玻璃引擎），加上 21px 字号在 4 卡布局里会顶到角标。
	var title_w := content_w - (58.0 if maxed else 0.0)
	var t := Label.new()
	t.text = str(data["title"])
	t.position = Vector2(pad, 22)
	t.size = Vector2(title_w, 30)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply(t, UITheme.sans_bold(), 21, accent, 2)
	b.add_child(t)

	# MAX 角标的创建延后到类型标签那一行（图标已占右上角，这里不再有位置）。

	var divider := ColorRect.new()
	divider.color = Palette.alpha(Palette.LINE, 0.55)
	divider.position = Vector2(pad, 58)
	divider.size = Vector2(content_w, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(divider)

	# CYBERPUNK ART V1：卡片图标（生图，128px，已量化到透明底）。
	# 放标题行右端：那里原本只有 MAX 角标，非满级卡是空着的。
	# 满级卡把角标左移，避免和图标叠在一起。
	var icon := ArtLibrary.card_icon(str(data.get("id", "")))
	if icon != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size = Vector2(40, 40)
		icon_rect.position = Vector2(w - pad - 40.0, 18)
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.modulate = Color(1.0, 1.0, 1.0, 0.92)
		b.add_child(icon_rect)
		# 图标占了右上角，标题可用宽度再收 40px。
		title_w = maxf(60.0, title_w - 44.0)
		t.size = Vector2(title_w, 30)

	# 描述：正文 16px，无字距，保证中英文都易读。
	# 关键顺序：先设 autowrap 再设 size。反过来的话 Label 会先按未换行的整串
	# 文字把 width 撑到 345px（卡片内宽只有 280px），之后即使打开换行也不会
	# 缩回，右侧直接压到隔壁卡片上——V7 截图里那条"被遮挡"就是这么来的。
	var d := Label.new()
	d.text = str(data["desc"])
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.position = Vector2(pad, 68)
	d.size = Vector2(content_w, 110)
	d.clip_text = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply(d, UITheme.sans(), 16, Palette.TEXT_DIM)
	d.add_theme_constant_override("line_spacing", UITheme.line_spacing(16, 3))
	b.add_child(d)

	# 类型标签：10px tracked label，底色保持 NAVY，保证可读、不过曝。
	var tag_text := Loc.t("tag_stat")
	if kind == "meta":
		tag_text = Loc.t("tag_meta")
	elif kind == "proto":
		tag_text = Loc.t("tag_protocol")
	elif kind == "skill":
		tag_text = Loc.t("tag_skill")
	var tag := _make_pill(tag_text, Vector2(76, 20), 10, accent,
			Palette.alpha(accent, 0.45),
			Palette.alpha(Palette.NAVY, 0.92))
	tag.position = Vector2(pad, 186)
	b.add_child(tag)

	if maxed:
		# 图标占了右上角，MAX 角标改到类型标签右边同一行。
		var badge := _make_pill("MAX", Vector2(44, 18), 10, Palette.AMBER_SOFT,
				Palette.alpha(Palette.AMBER_SOFT, 0.70),
				Palette.alpha(Palette.NAVY, 0.95))
		badge.position = Vector2(pad + 80.0, 187)
		b.add_child(badge)

	# 等级文字：mono，右对齐。
	var lv := Label.new()
	if kind == "proto":
		lv.text = Loc.t("this_wave")
	elif is_meta:
		lv.text = Loc.t("start_bonus")
	elif lvl_now >= max_lvl:
		lv.text = Loc.t("lv_max", [lvl_now])
	elif reaches_max:
		lv.text = Loc.t("lv_next_max", [lvl_now])
	else:
		lv.text = Loc.t("lv_to", [lvl_now, lvl_now + 1])
	lv.position = Vector2(pad + 84.0, 186)
	lv.size = Vector2(content_w - 84.0, 20)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_data(lv, 11,
			Palette.AMBER_SOFT if reaches_max else Palette.TEXT_DIM)
	b.add_child(lv)

	# 等级格：已点亮 / 本次将点亮（描边高亮）/ 未点亮；统一 1px 描边保持锐利。
	for i in max_lvl:
		var pip := Panel.new()
		pip.position = Vector2(pad + i * 22.0, 224)
		pip.size = Vector2(18, 7)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UITheme.panel(Palette.alpha(Palette.LINE, 0.32),
				Palette.alpha(Palette.LINE, 0.55), 2, 1)
		if i < lvl_now:
			sb.bg_color = Palette.alpha(accent, 0.90)
			sb.border_color = Palette.alpha(accent, 0.90)
		elif i == lvl_now and can_light:
			# 本次会点亮的那一格：加高 + 强调色描边，和已点亮/未点亮都区分开
			pip.position.y -= 1.0
			pip.size = Vector2(18, 9)
			sb.bg_color = Palette.alpha(Palette.mix(Palette.NAVY, accent, 0.22), 0.95)
			sb.border_color = Palette.alpha(accent, 0.90)
		pip.add_theme_stylebox_override("panel", sb)
		b.add_child(pip)

	# 角落键帽：卡片序号，mono。
	var key := Panel.new()
	key.position = Vector2(w - pad - 26.0, CARD_H - pad - 26.0)
	key.size = Vector2(26, 26)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel", UITheme.panel(
			Palette.alpha(Palette.NAVY, 0.95), Palette.alpha(accent, 0.55), 4, 1))
	var kl := Label.new()
	kl.text = str(idx + 1)
	kl.position = Vector2.ZERO
	kl.size = Vector2(26, 26)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_data(kl, 12, accent)
	key.add_child(kl)
	b.add_child(key)

	b.pressed.connect(_choose.bind(str(data["id"])))
	return b


func _card_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	# V4 统一卡面：PANEL 底 + 1px LINE + 4px 圆角；只留极轻的落影。
	var sb := UITheme.panel(bg, border, 4, width)
	sb.shadow_color = Palette.alpha(Palette.SHADOW, 0.35)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	return sb


func _make_pill(text: String, sz: Vector2, font_size: int, fg: Color,
		border: Color, bg: Color) -> Panel:
	var p := Panel.new()
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UITheme.panel(bg, border, 4, 1))

	var l := Label.new()
	l.text = text
	l.position = Vector2.ZERO
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label(l, font_size, fg)
	p.add_child(l)
	return p


func _on_card_hover(b: Button, entered: bool) -> void:
	if not is_instance_valid(b):
		return
	if not bool(b.get_meta("entry_done", false)):
		return
	if entered:
		_apply_hover(b, true)
		return
	# 上浮后卡片底边已离开鼠标，此时 exit 不算真离开：只有鼠标同时离开
	# 「未上浮矩形」才复位；否则交给 _process 在真正移出时收起。
	var base_y := float(b.get_meta("base_y", CARD_Y))
	var settled := Rect2(b.position.x, base_y, b.size.x, b.size.y)
	var mp := _mouse_pos if _mouse_seen else get_viewport().get_mouse_position()
	if not settled.has_point(mp):
		_apply_hover(b, false)


func _apply_hover(b: Button, on: bool) -> void:
	# 卡片在 _choose() 后会被销毁，而悬停检查可能在本帧稍后才跑到它。
	if b == null or not is_instance_valid(b):
		return
	if bool(b.get_meta("hovered", false)) == on:
		return
	b.set_meta("hovered", on)
	# Godot 4.7 的 Object.get_meta(key, null) 对对象类型返回不会兜底 null
	# （会直接报 "does not have any meta values with the key"）。必须先 has_meta。
	var old: Tween = null
	if b.has_meta("hover_tween"):
		old = b.get_meta("hover_tween")
	if old != null and old.is_valid():
		old.kill()
	var base_y := float(b.get_meta("base_y", CARD_Y))
	var tw := b.create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "position:y", base_y - (HOVER_LIFT if on else 0.0), 0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2(1.01, 1.01) if on else Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	b.set_meta("hover_tween", tw)
	var cold: StyleBoxFlat = b.get_meta("style_cold") if b.has_meta("style_cold") else null
	var hot: StyleBoxFlat = b.get_meta("style_hot") if b.has_meta("style_hot") else null
	if cold != null and hot != null:
		b.add_theme_stylebox_override("normal", hot if on else cold)


func _process(_delta: float) -> void:
	if not visible:
		return
	# 协议卡有倒计时：超时自动选第一张（避免玩家离开时卡死）
	if auto_after > 0.0 and not buttons.is_empty():
		auto_left -= _delta
		if auto_left <= 0.0:
			auto_after = 0.0
			_choose(str(cards[0]["id"]))
			return
		if hint != null:
			hint.text = "%s      ·      %s" % [_hint_base, Loc.t("auto", [ceili(auto_left)])]
	# 悬停态由鼠标位置对齐：上浮后卡片底边离开鼠标时，用未上浮矩形做迟滞，
	# 只有鼠标真正移出两张矩形才收起。只在状态变化时改样式，不是每帧重建。
	var mp := _mouse_pos if _mouse_seen else get_viewport().get_mouse_position()
	for b in buttons:
		if not is_instance_valid(b):
			continue
		if not bool(b.get_meta("entry_done", false)):
			continue
		var was := bool(b.get_meta("hovered", false))
		var lifted := Rect2(b.position, b.size)
		var settled := Rect2(b.position.x, float(b.get_meta("base_y", CARD_Y)),
				b.size.x, b.size.y)
		var want := lifted.has_point(mp) or (was and settled.has_point(mp))
		if want != was:
			_apply_hover(b, want)


# ---------------------------------------------------------------- 输入

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		_mouse_seen = true
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var idx := -1
		match event.keycode:
			KEY_1:
				idx = 0
			KEY_2:
				idx = 1
			KEY_3:
				idx = 2
			KEY_4:
				idx = 3
		if event.keycode == KEY_R and reroll_left > 0:
			# Do NOT decrement here: game.gd owns the authoritative count and
			# will pass the new value back through show_cards(). Decrementing in
			# both places consumed two rerolls per press and left the two
			# counters out of sync, which is why pressing R appeared to do
			# nothing after the first press.
			reroll_requested.emit()
			return
		if idx >= 0 and idx < cards.size():
			_choose(str(cards[idx]["id"]))


func _choose(id: String) -> void:
	if not visible:
		return
	visible = false
	chosen.emit(id)
