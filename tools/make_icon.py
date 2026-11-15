"""Build res://icon.png from the Blender player-ship preview.

Run:  python -I tools/make_icon.py
"""
from PIL import Image, ImageDraw, ImageFilter
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "_metrics", "blender_player_ship.png")
OUT = os.path.join(ROOT, "icon.png")
S = 256


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def main():
    ship = Image.open(SRC).convert("RGB")
    px = ship.load()
    w, h = ship.size
    mask = Image.new("L", (w, h), 0)
    mp = mask.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            v = max(r, g, b)
            # Hull fill is ~#0E2A33 on a near-black background; anything above
            # 0.10 of full scale is ship, not backdrop.
            mp[x, y] = 255 if v > 26 else 0
    mask = mask.filter(ImageFilter.MaxFilter(3))
    bbox = mask.getbbox()
    mask = mask.crop(bbox)
    mw, mh = mask.size
    target = 186
    k = target / max(mw, mh)
    mask = mask.resize((max(1, int(mw * k)), max(1, int(mh * k))), Image.LANCZOS)

    # Navy rounded tile with a soft cyan pool behind the hull.
    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    tile = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    for y in range(S):
        t = y / (S - 1)
        d.line([(0, y), (S, y)], fill=lerp((13, 20, 38), (5, 9, 17), t) + (255,))
    rounded = Image.new("L", (S, S), 0)
    ImageDraw.Draw(rounded).rounded_rectangle([0, 0, S - 1, S - 1], radius=46, fill=255)
    tile.putalpha(rounded)
    icon.alpha_composite(tile)

    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([34, 42, S - 34, S - 30], fill=(46, 200, 240, 120))
    glow = glow.filter(ImageFilter.GaussianBlur(38))
    icon.alpha_composite(glow)

    # Ship silhouette in a cyan vertical gradient.
    grad = Image.new("RGBA", mask.size, (0, 0, 0, 0))
    gp = grad.load()
    for y in range(mask.size[1]):
        t = y / max(1, mask.size[1] - 1)
        c = lerp((150, 246, 255), (44, 190, 232), t)
        for x in range(mask.size[0]):
            gp[x, y] = c + (255,)
    ship_rgba = Image.new("RGBA", mask.size, (0, 0, 0, 0))
    ship_rgba.paste(grad, (0, 0), mask)

    # Soft cyan halo under the crisp silhouette.
    halo = ship_rgba.filter(ImageFilter.GaussianBlur(9))
    hx = (S - halo.size[0]) // 2
    hy = (S - halo.size[1]) // 2 + 6
    icon.alpha_composite(halo, (hx, hy))
    icon.alpha_composite(ship_rgba, (hx, hy))

    icon.save(OUT)
    print("wrote", OUT, icon.size)


if __name__ == "__main__":
    main()
