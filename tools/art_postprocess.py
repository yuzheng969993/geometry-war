"""CYBERPUNK ART V1 — 后处理：色调曲线压暗 / 降饱和 / 暗角 / 近黑底。

用法：
    python -I tools/art_postprocess.py <in.png> <out.png> \
        [--mode bg:far|bg:near|bg:sky|bg:strip|title|ui|decal]

模式：
    bg     加色背景层（星云/天际线/全息条）——压暗但**保住亮芯**，否则 additive 只剩灰雾
    title  标题主视觉——轻度压暗，保留霓虹浓度（标题页还有 0.82 暗幕兜底）
    ui     UI 贴图——只降饱和对齐色板，不动亮度
    decal  贴花——同上，保留更多对比

设计目标见 assets/art/prompts/00-STYLE-ANCHOR.md。

实现要点：
  1. 压暗走 **gamma 色调曲线 + 高光软拐点**，不是线性乘。线性乘会把高光一起压掉，
     加色层就没有亮芯了（实测 hi>200 直接归零）。
  2. 校准在缩略图上迭代（快），全分辨率只应用一次（准且不慢）。
  3. 饱和度在像素自身 luma 上做缩放，保持色相不变。
"""
import colorsys
import os
import sys

from PIL import Image, ImageFilter

# —— 参数区（改这里，不改逻辑） ——
# 目标值来自实测参照：
#   "bg:far"  = assets/generated/nebula_far.png  (lum 15.5 / sat 52.7)
#   "bg:near" = assets/generated/nebula_near.png (lum 22.2 / sat 73.7)
#   "bg:sky" / "bg:strip" = 必须比星云更暗，否则压住网格与敌人轮廓
# 加色层不需要压到标题页那种亮度——它们是叠加在深蓝底上的光，不是画面主体。
LUM_TARGET = {          # 目标平均亮度（0-255）；None = 不动
    # V7 修正：第一版把星云压到 lum 15/22（对齐旧 Blender 图），结果生图里的
    # 霓虹品红/青被整体抹平，局内背景看起来"完全不像赛博朋克"。
    # 现在只做**轻度压暗**：亮度保留在 30–42，饱和度反而不降——
    # 赛博朋克靠的就是高饱和霓虹，压饱和等于自毁风格。
    "bg:far": 30.0,
    "bg:near": 35.0,
    "bg:sky": 26.0,
    "bg:strip": 24.0,
    "title": 54.0,
    "ui": None,
    "decal": None,
}
SAT_TARGET = {          # 目标平均饱和度（%，仅统计 lum>40 的像素）
    # None = 保留生图原饱和度（V7：霓虹是风格主体，不再往回压）
    "bg:far": None,
    "bg:near": None,
    "bg:sky": 62.0,
    "bg:strip": None,
    "title": 62.0,
    "ui": 55.0,
    "decal": 58.0,
}
KNEE = {                # 高光软拐点：原亮度超过该值后逐步停止压暗（0-255）
    "bg:far": 140.0,
    "bg:near": 150.0,
    "bg:sky": 130.0,
    "bg:strip": 130.0,
    "title": 190.0,
    "ui": 0.0,
    "decal": 0.0,
}
BG_MODES = {"bg:far", "bg:near", "bg:sky", "bg:strip"}
FLOOR_MAX = 10          # 加色层压暗后的最暗端上限（保证 additive 不糊成灰）
VIGNETTE = {            # 径向暗角强度（0=关）
    "bg:far": 0.16,
    "bg:near": 0.18,
    "bg:sky": 0.14,
    "bg:strip": 0.0,
    "title": 0.22,
    "ui": 0.0,
    "decal": 0.0,
}
CALIB_W = 320           # 校准缩略图宽度
ITERATIONS = 10         # 校准迭代（只在缩略图上跑，很便宜）
# ————————————————————————————————

SAMPLE = 1              # 缩略图上逐点统计


def clamp8(v):
    """夹到 0..255 的整数。"""
    return int(round(min(255.0, max(0.0, v))))


def stats(px, w, h):
    lums, sats = [], []
    for y in range(0, h, SAMPLE):
        for x in range(0, w, SAMPLE):
            r, g, b = px[x, y][:3]
            v = (r + g + b) / 3.0
            lums.append(v)
            mx, mn = max(r, g, b), min(r, g, b)
            if v > 40 and mx > 0:
                sats.append((mx - mn) / max(mx, 1e-6))
    mean = sum(lums) / max(1, len(lums))
    sat = sum(sats) / max(1, len(sats)) * 100.0
    hi = sum(1 for v in lums if v > 200) / max(1, len(lums)) * 100.0
    return mean, sat, hi


def build_lut(gain, knee, floor_max):
    """每通道 256 项色调曲线：0..knee 走 gamma，knee..255 平滑收到恒等。

    gain < 1 压暗，> 1 提亮。knee=0 表示无高光保护（纯 gamma）。
    """
    lut = []
    for x in range(256):
        t = x / 255.0
        # gamma 压暗：t^gamma，用 gain 表达（gain=1 恒等）
        g = 1.0 / max(gain, 1e-6)
        y = (t ** g) * 255.0
        if knee > 0 and x > knee:
            # knee 以上线性混回原值，x=255 时完全回到 255（亮芯不丢）
            w = (x - knee) / max(1.0, 255.0 - knee)
            y = y * (1.0 - w) + x * w
        v = int(round(min(255.0, max(0.0, y))))
        if floor_max and v < floor_max:
            v = int(round(v * (floor_max / float(FLOOR_MAX))))
        lut.append(v)
    return lut


def apply_lut(im, lut):
    return im.point(lut * 3)


def apply_sat(im, sk):
    """在像素自身 luma 上缩放饱和度：c' = l + sk*(c-l)，色相与 luma 不变。"""
    if abs(sk - 1.0) < 1e-3:
        return im
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            lo = min(r, g, b)
            hi = max(r, g, b)
            l = (lo + hi) / 2.0
            nr = clamp8(l + sk * (r - l))
            ng = clamp8(l + sk * (g - l))
            nb = clamp8(l + sk * (b - l))
            px[x, y] = (nr, ng, nb)
    return im


def calibrate(original, mode):
    """在缩略图上迭代，找出同时命中亮度与饱和度的 (gain, sk)。"""
    small = original.resize(
        (CALIB_W, max(1, int(original.size[1] * CALIB_W / original.size[0]))),
        Image.LANCZOS)
    lm, st = LUM_TARGET[mode], SAT_TARGET[mode]
    knee = KNEE[mode]
    floor_max = FLOOR_MAX if mode in BG_MODES else 0

    gain, sk = 1.0, 1.0
    best, best_err = (1.0, 1.0), float("inf")
    for _ in range(ITERATIONS):
        trial = apply_lut(small.copy(), build_lut(gain, knee, floor_max))
        trial = apply_sat(trial, sk)
        trial = vignette(trial, VIGNETTE[mode])
        mean, sat, _ = stats(trial.load(), *trial.size)
        err = 0.0
        if lm is not None:
            err += abs(mean - lm) / lm
        if st is not None:
            err += abs(sat - st) / max(st, 1.0)
        if err < best_err:
            best_err, best = err, (gain, sk)
        if lm is not None and mean > 0:
            gain = max(0.30, min(1.60, gain * (lm / mean)))
        if st is not None and sat > 0:
            sk = max(0.10, min(1.10, sk * (st / sat)))
    return best


def vignette(im, strength):
    if strength <= 0:
        return im
    w, h = im.size
    mask = Image.new("L", (w, h), 0)
    mpx = mask.load()
    cx, cy = w / 2.0, h / 2.0
    rx, ry = w * 0.72, h * 0.78
    step = 3
    for y in range(0, h, step):
        ny = (y - cy) / ry
        for x in range(0, w, step):
            nx = (x - cx) / rx
            d = (nx * nx + ny * ny) ** 0.5
            v = int(round(255 * min(1.0, d) ** 2))
            for yy in range(y, min(y + step, h)):
                for xx in range(x, min(x + step, w)):
                    mpx[xx, yy] = v
    mask = mask.filter(ImageFilter.GaussianBlur(max(2, min(w, h) // 90)))
    dark = Image.new("RGB", (w, h), (0, 0, 0))
    # 遮罩是 0(中心)..255(边缘)；用 255-strength*v 做 alpha，中心完全保留
    alpha = mask.point(lambda v: 255 - int(round(v * strength)))
    return Image.composite(im, dark, alpha)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, dst = sys.argv[1], sys.argv[2]
    mode = "bg:far"
    for i, a in enumerate(sys.argv):
        if a == "--mode" and i + 1 < len(sys.argv):
            mode = sys.argv[i + 1]
    if mode not in LUM_TARGET:
        print("unknown mode:", mode)
        print("valid:", ", ".join(sorted(LUM_TARGET)))
        return 1

    original = Image.open(src).convert("RGB")
    before = stats(original.copy().resize((CALIB_W, CALIB_W), Image.LANCZOS).load(),
                   CALIB_W, CALIB_W)

    gain, sk = calibrate(original, mode)
    floor_max = FLOOR_MAX if mode in BG_MODES else 0
    out = apply_lut(original, build_lut(gain, KNEE[mode], floor_max))
    out = apply_sat(out, sk)
    out = vignette(out, VIGNETTE[mode])

    after = stats(out.load(), *out.size)

    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    out.save(dst, optimize=True)

    print(f"[{mode}] {os.path.basename(src)} -> {os.path.basename(dst)}")
    print(f"  gain={gain:.3f} sat={sk:.3f} knee={KNEE[mode]:.0f}")
    print(f"  lum {before[0]:.1f} -> {after[0]:.1f}   "
          f"sat {before[1]:.1f} -> {after[1]:.1f}   "
          f"hi>200 {before[2]:.2f}% -> {after[2]:.2f}%")
    print(f"  {out.size[0]}x{out.size[1]}  {os.path.getsize(dst)/1048576:.2f}MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
