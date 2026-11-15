extends RefCounted
class_name HpFormat

# 血量数值缩写系统（playtest #10）：
#   1~999     → "87"      （裸数字，最常见区间）
#   1K~999K   → "42K"     （千位）
#   1M~999M   → "3M"      （百万位）
#   ≥1G       → "1G"      （十亿位）
# 后缀颜色也分层：裸数字 = 白，K = 青，M = 紫，G = 金。
# 玩家一眼就能从字母颜色读出"这怪有多肉"。

const TIER_COLOR := [
	Color(1.0, 1.0, 1.0, 1.0),          # 无后缀：白
	Color(0.42, 0.92, 1.0, 1.0),        # K：青
	Color(0.78, 0.55, 1.0, 1.0),        # M：紫
	Color(1.0, 0.78, 0.30, 1.0),        # G：金
]


static func format(hp: int) -> String:
	if hp < 0:
		hp = 0
	if hp < 1000:
		return str(hp)
	if hp < 1000000:
		var k := hp / 1000.0
		if k >= 100.0:
			return str(int(round(k))) + "K"
		if k >= 10.0:
			return "%.1fK" % k
		return "%.2fK" % k
	if hp < 1000000000:
		var m := hp / 1000000.0
		if m >= 100.0:
			return str(int(round(m))) + "M"
		if m >= 10.0:
			return "%.1fM" % m
		return "%.2fM" % m
	var g := hp / 1000000000.0
	return "%.1fG" % g


static func tier_index(hp: int) -> int:
	if hp < 1000:
		return 0
	if hp < 1000000:
		return 1
	if hp < 1000000000:
		return 2
	return 3


static func tier_color(hp: int) -> Color:
	return TIER_COLOR[tier_index(hp)]
