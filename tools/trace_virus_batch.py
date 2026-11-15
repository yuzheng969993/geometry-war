"""批次 04 机械病毒剪影批量追踪：raw 剪影 → traced.json。

用法（在仓库根目录）：
    python -I tools/trace_virus_batch.py

输入：assets/art/raw/model_<id>_virus.png（本批 11 张）
输出：更新 assets/art/models/traced.json（保留 player_ship 等未动条目）

处理细节：
  - 若模型出图反相（黑底白形），自动反相回白底黑形再追踪
  - 复用 tools/trace_silhouette.py 的追踪函数（不重复造轮子）
"""
import importlib.util
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "assets", "art", "raw")
OUT_PATH = os.path.join(ROOT, "assets", "art", "models", "traced.json")
TRACE_SPEC = importlib.util.spec_from_file_location(
    "trace_silhouette", os.path.join(ROOT, "tools", "trace_silhouette.py"))
trace_mod = importlib.util.module_from_spec(TRACE_SPEC)
TRACE_SPEC.loader.exec_module(trace_mod)

MODELS = {
    "enemy_square": "model_enemy_square_virus",
    "enemy_penta": "model_enemy_penta_virus",
    "enemy_shielder": "model_enemy_shielder_virus",
    "enemy_splitter": "model_enemy_splitter_virus",
    "enemy_orbiter": "model_enemy_orbiter_virus",
    "enemy_tri": "model_enemy_tri_virus",
    "enemy_gunner": "model_enemy_gunner_virus",
    "enemy_weaver": "model_enemy_weaver_virus",
    "enemy_bomber": "model_enemy_bomber_virus",
    "enemy_layer": "model_enemy_layer_virus",
    "boss": "model_boss_virus",
}

EXTS = (".png", ".jpg", ".jpeg", ".webp")


def find_raw(stem):
    """按 stem 找原始图（生图通道可能落成 png/jpg 任一扩展名）。"""
    for ext in EXTS:
        p = os.path.join(RAW_DIR, stem + ext)
        if os.path.exists(p):
            return p
    return None


def ensure_white_bg(path, tmp_dir):
    """若图像是黑底白形（生图模型偶发反相），返回反相后的临时文件路径。"""
    im = Image.open(path).convert("L")
    w, h = im.size
    corners = [im.load()[0, 0], im.load()[w - 1, 0],
               im.load()[0, h - 1], im.load()[w - 1, h - 1]]
    if sum(corners) / 4.0 < 128:
        print(f"[fix] inverted silhouette detected, inverting: {os.path.basename(path)}")
        inv = Image.eval(im, lambda p: 255 - p)
        tmp_path = os.path.join(tmp_dir, "inv_" + os.path.basename(path))
        inv.save(tmp_path)
        return tmp_path
    return path


def main():
    import math
    import tempfile
    tmp_dir = tempfile.mkdtemp(prefix="virus_trace_")
    if os.path.exists(OUT_PATH):
        with open(OUT_PATH, encoding="utf-8") as f:
            payload = json.load(f)
    else:
        payload = {"models": {}}
    models = payload.setdefault("models", {})
    ok, missing = 0, []
    for model_id, stem in MODELS.items():
        path = find_raw(stem)
        if path is None:
            print(f"[skip] missing {stem}.(png/jpg)")
            missing.append(model_id)
            continue
        path = ensure_white_bg(path, tmp_dir)
        try:
            # 与 trace_silhouette.py main() 完全同构的流程
            mask, w, h = trace_mod.load_mask(path)
            raw = trace_mod.trace_loops(mask, w, h)
            tol = math.hypot(w, h) * trace_mod.RDP_TOLERANCE
            simplified = []
            for loop in raw:
                closed = loop + [loop[0]]
                s = trace_mod.rdp(closed, tol)
                if len(s) > 1 and s[0] == s[-1]:
                    s = s[:-1]
                if len(s) >= trace_mod.MIN_LOOP_POINTS:
                    simplified.append(s)
            entry = trace_mod.build_entry(simplified, w, h)
            models[model_id] = entry
            b = entry["bounds"]
            print(f"[ok] {model_id:16s} raw={len(raw):3d} loops={len(entry['loops'])} "
                  f"pts={sum(len(l) for l in entry['loops'])} "
                  f"bounds=[{b[0]:.2f},{b[1]:.2f},{b[2]:.2f},{b[3]:.2f}]")
            ok += 1
        except Exception as exc:
            print(f"[fail] {model_id}: {exc}")
            missing.append(model_id)
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)
        f.write("\n")
    print(f"\ntraced {ok}/{len(MODELS)} -> {OUT_PATH}")
    if missing:
        print("missing:", ", ".join(missing))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
