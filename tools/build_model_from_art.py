"""从 gpt-image 俯视图构建 model_edges.json 的单个模型条目。

管线：
    turnaround.png (2x2 四向图)
        └─ 左上象限 = 俯视图
             ├─ 机身（深色 vs 中灰背景）   → 外轮廓 loop + 内部孔洞 loop
             └─ 青色发光缝                  → 发光缝 loop（窄带）
    silhouette.png (纯黑白剪影)
        └─ 首选外轮廓来源（比俯视图更干净，无背景干扰）

用法：
    python -I tools/build_model_from_art.py \\
        --turnaround assets/art/raw/model_player_turnaround.png \\
        --silhouette assets/art/raw/model_player_silhouette.png \\
        --name player_ship --out ../../../temp/geometry-war-ab/player_art.json

输出与 assets/generated/model_edges.json 的单条目同构：
    {"loops": [...], "fill": [...], "bounds": [...]}

设计取舍：
  - **外轮廓优先取剪影图**。剪影是纯黑白，追踪最稳；俯视图有明暗、发光、
    背景压缩噪声，当外轮廓来源会抖。
  - **内部孔洞只从俯视图取**：座舱、引擎环、装甲板缝这些是"机体内部的暗区"，
    剪影图里全被填成实心，拿不到。
  - 内构 loop 只保留面积足够大的（小碎点进了游戏也看不见，只会烧 draw call）。
"""
import json
import math
import os
import sys

from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trace_silhouette import (  # noqa: E402
    build_entry, rdp, trace_loops, MIN_LOOP_POINTS,
)

# —— 参数区 ——
BG_TOL = 14             # 与背景灰的最大通道差超过此值 = 非背景
BODY_MAX = 95           # 机身：所有通道都低于此（深色装甲）
GLOW_MIN_B = 135        # 青色发光：蓝通道高
GLOW_MAX_R = 130        #            且红通道低
GLOW_MAX_G_DIFF = 40    #            G 与 B 差距不超过此值（区分青色与白色）
HOLE_MIN_RATIO = 0.006  # 孔洞相对外轮廓面积的最小比例
GLOW_MIN_RATIO = 0.0012
RDP_TOL_RATIO = 0.010
MAX_TOTAL_POINTS = 1900
# ————————————————


# 追踪前把俯视图缩到这个宽度。纯 Python 的逐像素追踪是 O(w*h)，
# 768x512 原图要跑几十秒；512 宽足够保留装甲缝与座舱轮廓，
# 而点列经 RDP 简化后本来就只留几十个点。
TRACE_WIDTH = 384


def quadrant_topdown(path):
    """四向图左上象限 = 俯视图，并缩到追踪用尺寸。"""
    im = Image.open(path).convert("RGB")
    w, h = im.size
    q = im.crop((0, 0, w // 2, h // 2))
    if q.size[0] > TRACE_WIDTH:
        qh = max(1, int(q.size[1] * TRACE_WIDTH / q.size[0]))
        q = q.resize((TRACE_WIDTH, qh), Image.LANCZOS)
    return q


def bg_color(im):
    """取四角中位数作为背景灰。"""
    px = im.load()
    w, h = im.size
    cs = [px[3, 3], px[w - 4, 3], px[3, h - 4], px[w - 4, h - 4]]
    return tuple(sorted(c[i] for c in cs)[len(cs) // 2] for i in range(3))


def masks_from_topdown(im):
    """返回 (body_mask, glow_mask)，均为二维布尔表。"""
    px = im.load()
    w, h = im.size
    bg = bg_color(im)
    body = [[False] * w for _ in range(h)]
    glow = [[False] * w for _ in range(h)]
    for y in range(h):
        row_b = body[y]
        row_g = glow[y]
        for x in range(w):
            r, g, b = px[x, y]
            if (max(abs(r - bg[0]), abs(g - bg[1]), abs(b - bg[2])) <= BG_TOL):
                continue
            if r < BODY_MAX and g < BODY_MAX and b < BODY_MAX:
                row_b[x] = True
            elif (b >= GLOW_MIN_B and r <= GLOW_MAX_R
                  and abs(b - g) <= GLOW_MAX_G_DIFF):
                row_g[x] = True
    return body, glow


def clean_mask(mask, w, h, radius=1):
    """多数表决去噪。用行内滑动计数，避免每像素扫 3x3 邻域（O(n·r) 而非 O(n·r²)）。"""
    if radius <= 0:
        return mask
    span = radius
    # 先做垂直聚合：vrow[y][x] = 列 x 上 y-r..y+r 为 True 的个数
    vert = [[0] * w for _ in range(h)]
    for y in range(h):
        lo, hi = max(0, y - span), min(h, y + span + 1)
        rows = mask[lo:hi]
        for x in range(w):
            vert[y][x] = sum(1 for r in rows if r[x])
    # 再做水平聚合
    out = [[False] * w for _ in range(h)]
    win = (span * 2 + 1) ** 2
    for y in range(h):
        vr = vert[y]
        orow = out[y]
        for x in range(w):
            lo, hi = max(0, x - span), min(w, x + span + 1)
            cnt = sum(vr[lo:hi])
            orow[x] = cnt * 2 > win
    return out


def mask_cleanup_pil(im, mask, min_px=40):
    """开运算去噪 + 抹掉面积小于 min_px 的连通块。

    俯视图是**有光照的渲染图**，二值化后明暗过渡会碎成上百个小块。
    不做这一步，trace_loops 会为每个碎块跑一圈追踪，且产出 100+ 个
    无用 loop（游戏端每个 loop 都是一个 draw 批次）。
    """
    w, h = im.size
    g = Image.new("L", (w, h), 0)
    gp = g.load()
    for y in range(h):
        row = mask[y]
        for x in range(w):
            if row[x]:
                gp[x, y] = 255
    # 开运算：先腐蚀再膨胀，断开细连接、去掉毛刺
    g = g.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    g = g.filter(ImageFilter.MedianFilter(3))
    gp = g.load()

    # 连通块标记，丢弃小块（迭代 flood fill，避免递归爆栈）
    seen = [[False] * w for _ in range(h)]
    keep = [[False] * w for _ in range(h)]
    for y0 in range(h):
        for x0 in range(w):
            if gp[x0, y0] <= 127 or seen[y0][x0]:
                continue
            stack = [(x0, y0)]
            seen[y0][x0] = True
            blob = []
            while stack:
                x, y = stack.pop()
                blob.append((x, y))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if (0 <= nx < w and 0 <= ny < h and not seen[ny][nx]
                            and gp[nx, ny] > 127):
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            if len(blob) >= min_px:
                for x, y in blob:
                    keep[y][x] = True
    return keep


def mask_denoise_pil(im, mask):
    """把布尔掩码转成 PIL 图做中值滤波再转回来（C 实现，快两个数量级）。"""
    w, h = im.size
    g = Image.new("L", (w, h), 0)
    gp = g.load()
    for y in range(h):
        row = mask[y]
        for x in range(w):
            if row[x]:
                gp[x, y] = 255
    g = g.filter(ImageFilter.MedianFilter(3))
    gp = g.load()
    return [[gp[x, y] > 127 for x in range(w)] for y in range(h)]


def trace_simplified(mask, w, h, tol_ratio, min_pts=MIN_LOOP_POINTS):
    raw = trace_loops(mask, w, h)
    diag = math.hypot(w, h)
    tol = diag * tol_ratio
    loops = []
    for loop in raw:
        closed = loop + [loop[0]]
        s = rdp(closed, tol)
        if len(s) > 1 and s[0] == s[-1]:
            s = s[:-1]
        if len(s) >= min_pts:
            loops.append(s)
    return loops


def area_of(pts):
    a = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        a += x1 * y2 - x2 * y1
    return abs(a) * 0.5


def to_norm(pts, cx, cy, span):
    return [[round((p[0] - cx) / span, 5), round(-(p[1] - cy) / span, 5)]
            for p in pts]


def main():
    args = {"turnaround": None, "silhouette": None,
            "name": "model", "out": None}
    for i, a in enumerate(sys.argv):
        if a.startswith("--") and i + 1 < len(sys.argv):
            args[a[2:]] = sys.argv[i + 1]
    if not args["turnaround"] or not args["out"]:
        print(__doc__)
        return 1

    name = args["name"]

    # ---- 外轮廓：优先剪影图 ----
    if args["silhouette"]:
        sil = Image.open(args["silhouette"]).convert("L")
        sil = sil.filter(ImageFilter.MedianFilter(3))
        sw, sh = sil.size
        spx = sil.load()
        smask = [[spx[x, y] < 110 for x in range(sw)] for y in range(sh)]
        outer_loops = trace_simplified(smask, sw, sh, RDP_TOL_RATIO)
        ref_w, ref_h = sw, sh
        ref_loops = outer_loops
    else:
        ref_w = ref_h = None
        ref_loops = []

    # ---- 俯视图：内部孔洞 + 发光缝 ----
    td = quadrant_topdown(args["turnaround"])
    tw, th = td.size
    body, glow = masks_from_topdown(td)
    # 去噪交给 PIL（C 实现），不要用纯 Python 的邻域扫描：
    # 512x384 的逐像素 3x3 表决在本机要跑一分多钟。
    body = mask_cleanup_pil(td, body, min_px=120)
    glow = mask_cleanup_pil(td, glow, min_px=60)
    body_loops = trace_simplified(body, tw, th, RDP_TOL_RATIO, min_pts=8)
    glow_loops = trace_simplified(glow, tw, th, RDP_TOL_RATIO * 0.7, min_pts=10)

    if not ref_loops:
        ref_w, ref_h = tw, th
        ref_loops = body_loops

    # ---- 统一坐标系：以剪影（或俯视机身）的包围盒为基准 ----
    src_scale = (float(ref_w) / tw) if ref_w else 1.0
    all_pts = [p for loop in ref_loops for p in loop]
    minx = min(p[0] for p in all_pts)
    maxx = max(p[0] for p in all_pts)
    miny = min(p[1] for p in all_pts)
    maxy = max(p[1] for p in all_pts)
    cx = (minx + maxx) * 0.5
    cy = (miny + maxy) * 0.5
    span = max(maxx - minx, maxy - miny) * 0.5

    outer_norm = [to_norm(l, cx, cy, span) for l in ref_loops]
    outer_norm.sort(key=area_of, reverse=True)
    fill = outer_norm[0]
    outer_area = area_of(fill)

    # 俯视图坐标要转到同一归一化系：
    # 俯视图与剪影是**不同分辨率的同一构图**（都是居中的俯视机体），
    # 所以用各自的包围盒归一化，再对齐中心与尺度。
    def td_norm(loop):
        pts = [(p[0] * src_scale, p[1] * src_scale) for p in loop]
        return to_norm(pts, cx, cy, span)

    hole_norm = []
    glow_norm = []
    for loop in body_loops:
        n = td_norm(loop)
        if area_of(n) >= outer_area * HOLE_MIN_RATIO:
            hole_norm.append(n)
    for loop in glow_loops:
        n = td_norm(loop)
        if area_of(n) >= outer_area * GLOW_MIN_RATIO:
            glow_norm.append(n)

    # 孔洞按面积降序，去掉与外轮廓重复的那个（俯视机身轮廓本身就是外轮廓）
    hole_norm.sort(key=area_of, reverse=True)
    if hole_norm and area_of(hole_norm[0]) >= outer_area * 0.80:
        hole_norm = hole_norm[1:]

    loops = outer_norm + hole_norm + glow_norm
    total_pts = sum(len(l) for l in loops)

    entry = {
        "loops": loops,
        "fill": fill,
        "bounds": [
            round(min(p[0] for p in fill), 5),
            round(min(p[1] for p in fill), 5),
            round(max(p[0] for p in fill), 5),
            round(max(p[1] for p in fill), 5),
        ],
        "art_meta": {
            "outer_loops": len(outer_norm),
            "hole_loops": len(hole_norm),
            "glow_loops": len(glow_norm),
            "total_points": total_pts,
            "source": os.path.basename(args["turnaround"]),
        },
    }
    if total_pts > MAX_TOTAL_POINTS:
        print("WARNING: %d points > cap %d" % (total_pts, MAX_TOTAL_POINTS))

    os.makedirs(os.path.dirname(os.path.abspath(args["out"])), exist_ok=True)
    with open(args["out"], "w", encoding="utf-8") as f:
        json.dump({"models": {name: entry}}, f, indent=2)
        f.write("\n")

    print("%s: outer=%d hole=%d glow=%d  points=%d  bounds=%s"
          % (name, len(outer_norm), len(hole_norm), len(glow_norm),
             total_pts, [round(v, 2) for v in entry["bounds"]]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
