"""CYBERPUNK ART V1 — UI 资产切图。

用法：
    python -I tools/art_slice_ui.py icon-atlas
    python -I tools/art_slice_ui.py frames

做三件事：
  1. 裁掉 gpt-image 在画布四周留下的黑边（实测 6–54px 不等）。
  2. atlas 归一到 2 的幂并等分 4×4，逐格切出独立图标（透明底）。
  3. 卡片框/面板裁成紧凑矩形，交给 Godot 的 NinePatchRect 或 StyleBoxTexture。

所有输出写 assets/art/ui/，原图留在 assets/art/raw/（不入库）。
"""
import os
import sys

from PIL import Image, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "assets", "art", "raw")
OUT = os.path.join(ROOT, "assets", "art", "ui")

# 判定"黑"的阈值：通道最大值低于此视为背景。
BLACK = 20
# 裁边后额外留的内边距（像素），避免把发光边缘切掉一点。
PAD = 2


def content_box(im, thr=BLACK):
    """返回非黑内容的包围盒；整图纯黑时返回 None。"""
    g = im.convert("L")
    mask = g.point(lambda v: 255 if v > thr else 0)
    return mask.getbbox()


def crop_content(im, pad=PAD):
    box = content_box(im)
    if box is None:
        return im
    l, t, r, b = box
    l = max(0, l - pad)
    t = max(0, t - pad)
    r = min(im.size[0], r + pad)
    b = min(im.size[1], b + pad)
    return im.crop((l, t, r, b))


def to_alpha_on_black(im, thr=BLACK):
    """黑底转透明。保留原 RGB（避免预乘问题），alpha 用亮度做软边。"""
    rgb = im.convert("RGB")
    g = rgb.convert("L")
    # 低于阈值的直接全透明；阈值附近做一段软过渡，防止锯齿。
    def a_of(v):
        if v <= thr:
            return 0
        if v >= thr + 26:
            return 255
        return int(round((v - thr) / 26.0 * 255))
    alpha = g.point(a_of)
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def slice_atlas():
    """4×4 atlas → 16 张独立 PNG，1024 等分（每格 256）。"""
    src = os.path.join(RAW, "ui_icon_atlas.png")
    im = crop_content(Image.open(src).convert("RGB"), pad=0)
    # 归一到 2 的幂正方形，再做一次裁边（缩放会引入新的边缘）
    side = 1024
    im = im.resize((side, side), Image.LANCZOS)
    im = crop_content(im, pad=0)
    # 第二遍裁边后可能不再是正方形，补成正方形（居中放到透明画布）
    w, h = im.size
    sq = max(w, h)
    canvas = Image.new("RGB", (sq, sq), (0, 0, 0))
    canvas.paste(im, ((sq - w) // 2, (sq - h) // 2))
    canvas = canvas.resize((side, side), Image.LANCZOS)

    names = [
        # 与提示词清单顺序一致（左上→右下）
        "skill_lance", "skill_nova", "skill_tesla", "skill_drone",
        "skill_missile", "skill_aura", "skill_well", "skill_mine",
        "rapid", "multi", "pierce", "speed",
        "shield", "crit", "luck", "pickup",
    ]
    cell = side // 4
    os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
    made = []
    for r in range(4):
        for c in range(4):
            tile = canvas.crop((c * cell, r * cell, (c + 1) * cell, (r + 1) * cell))
            tile = to_alpha_on_black(tile)
            # 每格再紧一次包围盒并居中，保证 16 个图标的视觉尺寸一致
            bbox = tile.getbbox()
            if bbox:
                tile = tile.crop(bbox)
            tw, th = tile.size
            box = max(tw, th)
            framed = Image.new("RGBA", (box, box), (0, 0, 0, 0))
            framed.paste(tile, ((box - tw) // 2, (box - th) // 2))
            final = framed.resize((128, 128), Image.LANCZOS)
            name = names[r * 4 + c]
            path = os.path.join(OUT, "icons", name + ".png")
            final.save(path, optimize=True)
            made.append((name, os.path.getsize(path)))
    print("atlas -> %d icons @128px" % len(made))
    for n, s in made:
        print("   %-14s %5.1f KB" % (n, s / 1024.0))


def crop_frames():
    """卡片框/面板：只裁黑边并转透明，不切九宫（留给 Godot 的 NinePatchRect）。"""
    os.makedirs(OUT, exist_ok=True)
    pairs = [
        ("ui_card_frame", "card_frame.png"),
        ("ui_card_frame_max", "card_frame_max.png"),
        ("ui_hud_panel", "hud_panel.png"),
    ]
    for src_name, dst_name in pairs:
        src = os.path.join(RAW, src_name + ".png")
        if not os.path.exists(src):
            print("missing:", src)
            continue
        im = crop_content(Image.open(src).convert("RGB"))
        im = to_alpha_on_black(im)
        dst = os.path.join(OUT, dst_name)
        im.save(dst, optimize=True)
        print("%-22s -> %-20s %dx%d  %.1f KB"
              % (src_name, dst_name, im.size[0], im.size[1],
                 os.path.getsize(dst) / 1024.0))


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "all"
    if mode in ("icon-atlas", "all"):
        slice_atlas()
    if mode in ("frames", "all"):
        crop_frames()
    return 0


if __name__ == "__main__":
    sys.exit(main())
