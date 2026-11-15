"""把 gpt-image 生成的纯黑白剪影追踪成归一化轮廓折线。

用法：
    python -I tools/trace_silhouette.py <silhouette.png> <out.json> [--name player_ship]

输出格式与 assets/generated/model_edges.json 的单个 model 条目兼容：
    {"loops": [[[x,y], ...], ...], "fill": [[x,y], ...], "bounds": [...]}

设计取舍：
  - 只做**外轮廓 + 内部大孔洞**，不做逐像素细节。运行时是 Line2D 矢量线稿，
    点太多会让 draw call 和碎裂开销爆炸（现有 BOSS 也只有 248 点）。
  - 用 RDP（Ramer–Douglas–Peucker）简化，容差按对角线百分比给，
    这样换分辨率不用重调。
  - 坐标归一化到 [-1, 1] 且**保持宽高比**（与 gen_library_assets.py 的
    NORMALIZED_EXTENT = 2.0 约定一致），Y 轴翻转成 Godot 的"向上为正"。

依赖：Pillow（本机已有）。不依赖 numpy。
"""
import json
import math
import os
import sys

from PIL import Image, ImageFilter

# —— 参数区 ——
ALPHA_THRESHOLD = 110     # 低于此视为形状内部（剪影是黑=形状）
RDP_TOLERANCE = 0.011     # 相对对角线长度的简化容差
MIN_LOOP_POINTS = 6      # 少于这个点数的 loop 丢弃（噪点）
MIN_LOOP_AREA = 0.012     # 相对总面积的比例；小于此的孔洞丢弃
MAX_POINTS_TOTAL = 1900   # 与 gen_library_assets.py 的 MAX_POINTS 对齐
SMOOTH_RADIUS = 1         # 追踪前的中值滤波半径（0 = 关闭）
TRACE_MAX_SIDE = 900      # 追踪前把最长边压到这个像素数

# gpt-image 出图尺寸不稳定：请求 1024 可能得到 1254（157 万像素）。
# 纯 Python 的逐像素追踪是 O(w*h)，1254² 比 1024² 慢 1.5 倍，
# 而轮廓经 RDP 简化后只留几十个点 —— 全分辨率纯属浪费。
# 压到 900 长边既保住形状细节，又把像素数压到一半以下。
# ————————————————


def load_mask(path):
    """返回 (mask 二维布尔表, w, h)；True = 形状内部。"""
    im = Image.open(path).convert("L")
    if max(im.size) > TRACE_MAX_SIDE:
        k = TRACE_MAX_SIDE / float(max(im.size))
        im = im.resize((max(1, int(im.size[0] * k)),
                        max(1, int(im.size[1] * k))), Image.LANCZOS)
        print(f"[trace] downscaled to {im.size} for tracing")
    if SMOOTH_RADIUS > 0:
        im = im.filter(ImageFilter.MedianFilter(SMOOTH_RADIUS * 2 + 1))
    # 闭运算（膨胀→腐蚀）：补平 1px 阶梯与 JPEG 压缩噪声，让边界追踪
    # 不会在锯齿上绕圈。2026-11-15 病毒批次实测：不闭运算时核孔边界被
    # 追成 590 点的多圈螺旋，鞋带面积虚高到压过外轮廓，fill 误选核孔。
    im = im.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    w, h = im.size
    px = im.load()
    # 剪影是"白底黑形"，所以内部 = 暗像素
    mask = [[px[x, y] < ALPHA_THRESHOLD for x in range(w)] for y in range(h)]
    return mask, w, h


def trace_loops(mask, w, h):
    """Moore 邻域边界追踪。返回若干闭合点列（像素坐标）。"""
    visited = [[False] * w for _ in range(h)]
    loops = []

    # 8 邻域，从正上方开始顺时针
    NB = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]

    def inside(x, y):
        return 0 <= x < w and 0 <= y < h and mask[y][x]

    # 边界预筛：一个像素可能是轮廓起点，当且仅当它自身在形状内、且存在
    # 一个"上/左"方向的背景邻居。没有这个预筛时，任何未访问的内部像素都会
    # 启动一次注定失败的扫描 —— 对 33% 覆盖率的机身掩码是 O(w*h) 次空跑。
    # 惰性扫描：边找边追踪。早期版本先把所有候选点收进列表再逐一处理，
    # 对细长/大面积的剪影要预扫 100 万+ 像素、收集上万个候选点，
    # 实测个别形状（新月盾）会卡住两分钟。这里改成"找到就追踪"，
    # 追踪覆盖过的像素立刻标记，后续扫描直接跳过。
    for y0 in range(h):
      for x0 in range(w):
        if not mask[y0][x0] or visited[y0][x0]:
            continue
        if inside(x0 - 1, y0) and inside(x0, y0 - 1):
            continue
        pts = []
        x, y = x0, y0
        d = 0  # 起始方向
        start = (x, y, d)
        steps = 0
        # 单 loop 步数上限取"周长量级"，不是"像素数 × 常数"。
        # 实测：1254x1254 的新月盾剪影曾追出两个各 324 万点的 loop ——
        # Moore 追踪在锯齿/细长边缘上打转，而 limit 设成 w*h*4（630 万步）
        # 根本挡不住，一次扫描就吃掉几分钟。sqrt(w*h)*8 覆盖任何正常轮廓。
        # 2026-11-15：病毒批次的放射长刺剪影（16 刺 boss / 12 刺 penta）在
        # 900px 下外轮廓周长（含锯齿抖动）超过 8*sqrt(w*h)=7200 步，外轮廓
        # 被截断成非闭合 loop，polygon_area 失真后 fill 误选内核孔。系数提到
        # 20，640px 图上限 12800 步，实测全部完整闭合。
        limit = max(4000, int(20.0 * math.sqrt(w * h)))
        while True:
            visited[y][x] = True
            pts.append((x, y))
            # 从当前方向的反向再逆时针回退一格，开始找下一个连通邻居
            found = False
            for k in range(8):
                nd = (d + 5 + k) % 8   # 从上一次方向稍后开始扫
                nx, ny = x + NB[nd][0], y + NB[nd][1]
                if inside(nx, ny):
                    x, y, d = nx, ny, nd
                    found = True
                    break
            if not found:
                break  # 孤岛
            steps += 1
            if steps > limit:
                break
            if (x, y) == (start[0], start[1]) and len(pts) > 2:
                # 终止条件：回到起点**位置**即可（不要求进入方向一致）。
                # 旧条件要求 (x,y,d) 三元组完全相同，JPEG 锯齿边界上会绕
                # 好几圈才碰巧同向，loop 变成多圈螺旋，面积排序随之失真。
                break
        if len(pts) >= MIN_LOOP_POINTS:
            loops.append(pts)
    return loops


def rdp(points, tol):
    """Ramer–Douglas–Peucker，迭代版（避免深递归）。"""
    if len(points) < 3:
        return points
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        i0, i1 = stack.pop()
        if i1 <= i0 + 1:
            continue
        ax, ay = points[i0]
        bx, by = points[i1]
        dx, dy = bx - ax, by - ay
        den = math.hypot(dx, dy)
        best_i, best_d = -1, -1.0
        for i in range(i0 + 1, i1):
            px, py = points[i]
            if den < 1e-9:
                d = math.hypot(px - ax, py - ay)
            else:
                d = abs((px - ax) * dy - (py - ay) * dx) / den
            if d > best_d:
                best_d, best_i = d, i
        if best_d > tol and best_i > 0:
            keep[best_i] = True
            stack.append((i0, best_i))
            stack.append((best_i, i1))
    return [p for p, k in zip(points, keep) if k]


def polygon_area(pts):
    a = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        a += x1 * y2 - x2 * y1
    return abs(a) * 0.5


def build_entry(loops_px, w, h):
    """像素 loop -> 归一化 [-1,1]、Y 翻转、保持宽高比。"""
    if not loops_px:
        raise RuntimeError("no loops traced")
    pts_all = [p for loop in loops_px for p in loop]
    minx = min(p[0] for p in pts_all)
    maxx = max(p[0] for p in pts_all)
    miny = min(p[1] for p in pts_all)
    maxy = max(p[1] for p in pts_all)
    span = max(maxx - minx, maxy - miny, 1.0) * 0.5

    cx = (minx + maxx) * 0.5
    cy = (miny + maxy) * 0.5

    def norm(p):
        x = (p[0] - cx) / span
        y = -(p[1] - cy) / span   # 图像 Y 向下，游戏 Y 向上
        return [round(x, 5), round(y, 5)]

    loops = []
    areas = []
    for loop in loops_px:
        n = [norm(p) for p in loop]
        loops.append(n)
        areas.append(polygon_area(n))

    total_area = max(areas[0], 1e-9)
    floor = total_area * MIN_LOOP_AREA
    kept = [(a, l) for a, l in zip(areas, loops) if a >= floor]

    # 面积降序：第一个是外轮廓，作为 fill
    kept.sort(key=lambda t: t[0], reverse=True)
    loops_sorted = [l for _a, l in kept]
    fill = loops_sorted[0]

    bounds = [
        round(min(p[0] for p in fill), 5),
        round(min(p[1] for p in fill), 5),
        round(max(p[0] for p in fill), 5),
        round(max(p[1] for p in fill), 5),
    ]
    return {"loops": loops_sorted, "fill": fill, "bounds": bounds}


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, dst = sys.argv[1], sys.argv[2]
    name = "model"
    for i, a in enumerate(sys.argv):
        if a == "--name" and i + 1 < len(sys.argv):
            name = sys.argv[i + 1]

    mask, w, h = load_mask(src)
    raw = trace_loops(mask, w, h)
    diag = math.hypot(w, h)
    tol = diag * RDP_TOLERANCE
    simplified = []
    for loop in raw:
        # 闭合 loop：把端点也纳入 RDP（复制首点做尾点）
        closed = loop + [loop[0]]
        s = rdp(closed, tol)
        if len(s) > 1 and s[0] == s[-1]:
            s = s[:-1]           # 去掉重复的闭合点（与现有 JSON 约定一致）
        if len(s) >= MIN_LOOP_POINTS:
            simplified.append(s)

    entry = build_entry(simplified, w, h)
    total_pts = sum(len(l) for l in entry["loops"])
    if total_pts > MAX_POINTS_TOTAL:
        print("WARNING: %d points exceeds cap %d" % (total_pts, MAX_POINTS_TOTAL))

    out = {"models": {name: entry}}
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2)
        f.write("\n")

    print("%s: %d raw loops -> %d loops, %d points, bounds %s"
          % (name, len(raw), len(entry["loops"]), total_pts,
             [round(v, 2) for v in entry["bounds"]]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
