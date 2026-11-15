"""
Geometry War - headless Blender asset generator.

Creates 12 low-poly 2.5D ship/enemy meshes, extracts top-down feature-edge
line-art plus convex-hull fills for the Godot game, renders QA previews, and
renders two 2048x1152 procedural nebula backdrops.

Run:
    blender.exe -b --factory-startup -P tools/blender/gen_library_assets.py

Outputs:
    assets/generated/model_edges.json
    assets/generated/model_library.blend
    assets/generated/nebula_far.png
    assets/generated/nebula_near.png
    assets/generated/starfield.png
    _metrics/blender_<model_id>.png

No external images or textures are read. All nebula art is procedural shader
nodes evaluated by EEVEE.
"""

from __future__ import annotations

import json
import math
import os
import struct
import sys
import traceback
from datetime import date
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix


# ---------------------------------------------------------------------------
# Paths / constants
# ---------------------------------------------------------------------------

PROJECT_DIR = Path(__file__).resolve().parents[2]
GEN_DIR = PROJECT_DIR / "assets" / "generated"
METRICS_DIR = PROJECT_DIR / "_metrics"
BLEND_PATH = GEN_DIR / "model_library.blend"
JSON_PATH = GEN_DIR / "model_edges.json"

TAU = math.pi * 2.0
FEATURE_ANGLE = math.radians(20.0)
MIN_SEGMENT_2D = 0.0010
MIN_PATH_LENGTH = 0.015
SIMPLIFY_DISTANCE = 0.0015
MAX_LOOPS = 40
MAX_POINTS = 2000
NORMALIZED_EXTENT = 2.0
PREVIEW_SIZE = 512
TEXTURE_W, TEXTURE_H = 2048, 1152

MODEL_IDS = [
    "player_ship",
    "enemy_square",
    "enemy_tri",
    "enemy_penta",
    "enemy_gunner",
    "enemy_orbiter",
    "enemy_splitter",
    "enemy_layer",
    "enemy_weaver",
    "enemy_shielder",
    "enemy_bomber",
    "boss",
]


# ---------------------------------------------------------------------------
# Small math / geometry helpers
# ---------------------------------------------------------------------------

def _signed_area(points):
    total = 0.0
    for i, (x, y) in enumerate(points):
        x2, y2 = points[(i + 1) % len(points)]
        total += x * y2 - x2 * y
    return total * 0.5


def _ensure_ccw(points):
    if _signed_area(points) < 0.0:
        return list(reversed(points))
    return list(points)


def _rect_points(cx, cy, length, width, angle=0.0):
    ca, sa = math.cos(angle), math.sin(angle)
    local = [
        (-length * 0.5, -width * 0.5),
        (length * 0.5, -width * 0.5),
        (length * 0.5, width * 0.5),
        (-length * 0.5, width * 0.5),
    ]
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in local]


def _rot_points(points, angle, offset=(0.0, 0.0)):
    ca, sa = math.cos(angle), math.sin(angle)
    ox, oy = offset
    return [
        (ox + x * ca - y * sa, oy + x * sa + y * ca)
        for x, y in points
    ]


def _ngon_points_explicit(center, radii, angle_offset=0.0):
    cx, cy = center
    n = len(radii)
    return [
        (
            cx + math.cos(angle_offset + TAU * i / n) * radii[i],
            cy + math.sin(angle_offset + TAU * i / n) * radii[i],
        )
        for i in range(n)
    ]


def _star_points(center, radii, angle_offset=0.0):
    return _ngon_points_explicit(center, radii, angle_offset)


def _segment_intersection(a, b, c, d):
    """Proper segment intersection; shared endpoints are ignored."""
    if a in (c, d) or b in (c, d):
        return False
    ax, ay = a
    bx, by = b
    cx, cy = c
    dx, dy = d

    def orient(p, q, r):
        v = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
        if abs(v) < 1e-9:
            return 0
        return 1 if v > 0 else -1

    o1 = orient(a, b, c)
    o2 = orient(a, b, d)
    o3 = orient(c, d, a)
    o4 = orient(c, d, b)
    return o1 != o2 and o3 != o4


def _polygon_is_simple(points):
    n = len(points)
    if n < 3:
        return False
    for i in range(n):
        a, b = points[i], points[(i + 1) % n]
        for j in range(i + 1, n):
            if j == i or (j + 1) % n == i or j == (i + 1) % n:
                continue
            c, d = points[j], points[(j + 1) % n]
            if _segment_intersection(a, b, c, d):
                return False
    return True


def _dist_point_to_segment(p, a, b):
    px, py = p
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    denom = dx * dx + dy * dy
    if denom <= 1e-18:
        return math.hypot(px - ax, py - ay)
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / denom))
    qx, qy = ax + t * dx, ay + t * dy
    return math.hypot(px - qx, py - qy)


def _path_length(points, closed):
    if len(points) < 2:
        return 0.0
    total = 0.0
    for i in range(len(points) - 1):
        total += math.hypot(
            points[i + 1][0] - points[i][0],
            points[i + 1][1] - points[i][1],
        )
    if closed and len(points) > 2:
        total += math.hypot(
            points[0][0] - points[-1][0],
            points[0][1] - points[-1][1],
        )
    return total


def _convex_hull(points):
    unique = sorted({(round(float(x), 6), round(float(y), 6)) for x, y in points})
    if len(unique) <= 1:
        return [(float(x), float(y)) for x, y in unique]
    if len(unique) == 2:
        return [(float(x), float(y)) for x, y in unique]

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower = []
    for p in unique:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 1e-10:
            lower.pop()
        lower.append(p)
    upper = []
    for p in reversed(unique):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 1e-10:
            upper.pop()
        upper.append(p)
    hull = lower[:-1] + upper[:-1]
    if _signed_area(hull) < 0.0:
        hull.reverse()
    return [(float(x), float(y)) for x, y in hull]


# ---------------------------------------------------------------------------
# Blender scene / object construction
# ---------------------------------------------------------------------------

MODEL_ROOT = None
CURRENT_COLLECTION = None
CURRENT_OBJECTS = []
CURRENT_MODEL_ID = None

MAT_HULL = None
MAT_PLATE = None
MAT_DETAIL = None
MAT_CORE = None


def _make_material(name, color, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1.0)
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    out.location = (280, 0)
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (0, 0)
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.62
    bsdf.inputs["Metallic"].default_value = metallic
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _init_materials():
    global MAT_HULL, MAT_PLATE, MAT_DETAIL, MAT_CORE
    MAT_HULL = _make_material("GW_Hull", (0.030, 0.040, 0.070), metallic=0.20)
    MAT_PLATE = _make_material("GW_Plate", (0.085, 0.080, 0.115), metallic=0.35)
    MAT_DETAIL = _make_material("GW_Detail", (0.220, 0.260, 0.350), metallic=0.50)
    MAT_CORE = _make_material(
        "GW_CoreRed", (0.45, 0.025, 0.035),
        metallic=0.0, emission=(1.0, 0.05, 0.06), emission_strength=2.2,
    )


def _register_object(obj):
    obj["gw_model"] = CURRENT_MODEL_ID
    CURRENT_OBJECTS.append(obj)
    return obj


def _mesh_object(name, verts, faces, material, sharp_edges=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update(calc_edges=True)

    bm = bmesh.new()
    bm.from_mesh(mesh)
    if bm.faces:
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if sharp_edges:
        for edge in bm.edges:
            edge.smooth = False
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material)
    CURRENT_COLLECTION.objects.link(obj)
    return _register_object(obj)


# 2026-11-15 病毒批次：玩法改为《消灭病毒》纯碰撞后，11 个怪物全部换成
# 机械病毒剪影。旧飞船时代的内构附件（天线/装甲板/散热鳍/挂架…）与新
# 轮廓语义完全不匹配（目检：layer 内构成乱线团、splitter 被旧三裂突起撑
# 成三角形读形）。打开此开关后，下列 add_* 附件 helper 在病毒模型上直接
# 跳过——builder 只留 hull 挤出，统一由 main() 补一个发光"细胞核"环。
VIRUS_PURGE = True
VIRUS_MODELS = {
    "enemy_square", "enemy_tri", "enemy_penta", "enemy_gunner",
    "enemy_orbiter", "enemy_splitter", "enemy_layer", "enemy_weaver",
    "enemy_shielder", "enemy_bomber", "boss",
}


def _virus_purge_active() -> bool:
    return VIRUS_PURGE and CURRENT_MODEL_ID in VIRUS_MODELS


def add_extruded(name, points, z0, depth, material, bevel=0.0,
                 bevel_segments=1, sharp_edges=True):
    points = _ensure_ccw(points)
    if not _polygon_is_simple(points):
        print(f"WARNING: self-intersecting polygon in {CURRENT_MODEL_ID}/{name}")
    n = len(points)
    if n < 3:
        raise ValueError(f"{name}: polygon needs at least 3 points")
    z1 = z0 + depth
    verts = [(x, y, z0) for x, y in points] + [(x, y, z1) for x, y in points]
    faces = [list(range(n - 1, -1, -1)), list(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
    obj = _mesh_object(name, verts, faces, material, sharp_edges=sharp_edges)
    if bevel > 0.0:
        mod = obj.modifiers.new("EdgeBevel", "BEVEL")
        mod.width = bevel
        mod.segments = max(1, int(bevel_segments))
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(28.0)
        mod.miter_outer = "MITER_ARC"
    return obj


def add_box(name, center, size, angle=0.0, z0=0.0, depth=0.10,
            material=None, sharp_edges=True):
    if _virus_purge_active():
        return None
    pts = _rect_points(center[0], center[1], size[0], size[1], angle)
    return add_extruded(
        name, pts, z0, depth,
        material or MAT_PLATE, sharp_edges=sharp_edges,
    )


def add_rod(name, start, end, width, z0, depth, material=None):
    dx = end[0] - start[0]
    dy = end[1] - start[1]
    length = math.hypot(dx, dy)
    angle = math.atan2(dy, dx)
    center = ((start[0] + end[0]) * 0.5, (start[1] + end[1]) * 0.5)
    return add_box(
        name, center, (length, width), angle=angle, z0=z0, depth=depth,
        material=material or MAT_PLATE,
    )


def add_cylinder(name, center, radius, z0, depth, sides=12, angle=0.0,
                 material=None, sharp_edges=True):
    if _virus_purge_active():
        return None
    bm = bmesh.new()
    mat = Matrix.Translation((center[0], center[1], z0 + depth * 0.5))
    if abs(angle) > 1e-9:
        mat = mat @ Matrix.Rotation(angle, 4, "Z")
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=max(3, int(sides)),
        radius1=float(radius), radius2=float(radius), depth=float(depth),
        matrix=mat,
    )
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if sharp_edges:
        for edge in bm.edges:
            edge.smooth = False
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material or MAT_PLATE)
    CURRENT_COLLECTION.objects.link(obj)
    return _register_object(obj)


def add_stack(name, center, levels, z0, sides=8, rotations=None,
              material=None, sharp_edges=True):
    """Stack untapered cylinders. Each level projects to one clean loop."""
    rotations = rotations or [0.0] * len(levels)
    z = z0
    for i, (radius, height) in enumerate(levels):
        add_cylinder(
            f"{name}_L{i}", center, radius, z, height, sides=sides,
            angle=rotations[i % len(rotations)],
            material=material or MAT_PLATE,
            sharp_edges=sharp_edges,
        )
        z += height
    return z


def add_ring(name, outer_points, inner_points, z0, depth, material=None,
             sharp_edges=False, force=False):
    if _virus_purge_active() and not force:
        return None
    outer = _ensure_ccw(outer_points)
    inner = _ensure_ccw(inner_points)
    if len(outer) != len(inner) or len(outer) < 3:
        raise ValueError(f"{name}: ring loops must have equal size >= 3")
    # Keep angular correspondence. _ensure_ccw may reverse one ring; reverse
    # the inner ring again when orientation differs so quads do not twist.
    if (_signed_area(outer) > 0) != (_signed_area(inner) > 0):
        inner = list(reversed(inner))
    # Re-align the paired outer/inner start by closest direction.
    if len(outer) == len(inner):
        best_shift, best_d = 0, 1e30
        ox, oy = outer[0]
        for shift, (ix, iy) in enumerate(inner):
            d = (ox - ix) ** 2 + (oy - iy) ** 2
            if d < best_d:
                best_d, best_shift = d, shift
        inner = inner[best_shift:] + inner[:best_shift]

    n = len(outer)
    z1 = z0 + depth
    verts = []
    verts.extend((x, y, z0) for x, y in outer)
    verts.extend((x, y, z1) for x, y in outer)
    verts.extend((x, y, z0) for x, y in inner)
    verts.extend((x, y, z1) for x, y in inner)
    ob, ot, ib, it = 0, n, 2 * n, 3 * n
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append([ob + i, ob + j, ot + j, ot + i])       # outer wall
        faces.append([ib + j, ib + i, it + i, it + j])       # inner wall
        faces.append([ot + i, ot + j, it + j, it + i])       # top annulus
        faces.append([ob + j, ob + i, ib + i, ib + j])       # bottom annulus
    return _mesh_object(name, verts, faces, material or MAT_PLATE,
                        sharp_edges=sharp_edges)


def add_arc_plate(name, center, outer_r, inner_r, a0, a1, segments,
                  z0, depth, material=None, radius_wave=0.0, phase=0.0):
    outer = []
    inner = []
    for i in range(segments + 1):
        t = i / float(segments)
        a = a0 + (a1 - a0) * t
        wave = math.sin(3.0 * a + phase) * radius_wave
        inner_wave = math.sin(3.0 * a + phase + 0.7) * radius_wave * 0.55
        ro = outer_r + wave
        ri = inner_r + inner_wave
        outer.append((center[0] + math.cos(a) * ro,
                      center[1] + math.sin(a) * ro))
        inner.append((center[0] + math.cos(a) * ri,
                      center[1] + math.sin(a) * ri))
    poly = outer + list(reversed(inner))
    return add_extruded(name, poly, z0, depth, material or MAT_PLATE,
                        sharp_edges=False)


def _leg_points(angle, r0, r1, w0, w1):
    """The six-point outline of one leg, without creating an object."""
    d = (math.cos(angle), math.sin(angle))
    n = (-math.sin(angle), math.cos(angle))
    return [
        (d[0] * r0 + n[0] * w0, d[1] * r0 + n[1] * w0),
        (d[0] * (r0 + (r1 - r0) * 0.55) + n[0] * w0 * 0.85,
         d[1] * (r0 + (r1 - r0) * 0.55) + n[1] * w0 * 0.85),
        (d[0] * r1 + n[0] * w1, d[1] * r1 + n[1] * w1),
        (d[0] * r1 - n[0] * w1, d[1] * r1 - n[1] * w1),
        (d[0] * (r0 + (r1 - r0) * 0.55) - n[0] * w0 * 0.85,
         d[1] * (r0 + (r1 - r0) * 0.55) - n[1] * w0 * 0.85),
        (d[0] * r0 - n[0] * w0, d[1] * r0 - n[1] * w0),
    ]


def add_leg(name, angle, r0, r1, w0, w1, z0=0.0, depth=0.12,
            material=None):
    d = (math.cos(angle), math.sin(angle))
    n = (-math.sin(angle), math.cos(angle))
    pts = [
        (d[0] * r0 + n[0] * w0, d[1] * r0 + n[1] * w0),
        (d[0] * (r0 + (r1 - r0) * 0.55) + n[0] * w0 * 0.85,
         d[1] * (r0 + (r1 - r0) * 0.55) + n[1] * w0 * 0.85),
        (d[0] * r1 + n[0] * w1, d[1] * r1 + n[1] * w1),
        (d[0] * r1 - n[0] * w1, d[1] * r1 - n[1] * w1),
        (d[0] * (r0 + (r1 - r0) * 0.55) - n[0] * w0 * 0.85,
         d[1] * (r0 + (r1 - r0) * 0.55) - n[1] * w0 * 0.85),
        (d[0] * r0 - n[0] * w0, d[1] * r0 - n[1] * w0),
    ]
    return add_extruded(name, pts, z0, depth, material or MAT_PLATE,
                        sharp_edges=True)


# ---------------------------------------------------------------------------
# CYBERPUNK ART V1 · silhouette loader
# ---------------------------------------------------------------------------
# HULLS traced from gpt-image silhouettes (tools/trace_silhouette.py) live in
# assets/art/models/traced.json. Each entry is already normalised to
# [-1, 1] with +Y up (Godot's convention).
#
# The authored builders use +X as "nose forward". Rather than edit every
# coordinate by hand, we rotate the traced outline -90 degrees so traced +Y
# becomes builder +X. This keeps the traced data (which is the thing actually
# verified against the generated art) in its natural orientation on disk.
#
# If the traced file is missing, builders fall back to their authored hull, so
# a checkout without assets/art still produces a working model library.

TRACED_PATH = PROJECT_DIR / "assets" / "art" / "models" / "traced.json"
_TRACED_CACHE = None


def _load_traced():
    global _TRACED_CACHE
    if _TRACED_CACHE is not None:
        return _TRACED_CACHE
    if not TRACED_PATH.exists():
        print(f"[hull] traced silhouettes missing: {TRACED_PATH}")
        _TRACED_CACHE = {}
        return _TRACED_CACHE
    try:
        with open(TRACED_PATH, encoding="utf-8") as f:
            payload = json.load(f)
        _TRACED_CACHE = payload.get("models", {})
        print(f"[hull] traced silhouettes loaded: {len(_TRACED_CACHE)} models")
    except Exception as exc:  # noqa: BLE001 - a bad trace file must not kill the build
        print(f"[hull] traced silhouettes unreadable ({exc}); using authored hulls")
        _TRACED_CACHE = {}
    return _TRACED_CACHE


# Which silhouettes were drawn "nose up" (portrait) and therefore need the
# -90 degree rotation into builder space (+X forward), and which were drawn
# "wide" (their long axis is the wing span, already Y in builder space).
#
# This matters more than it looks: enemy_weaver is a very wide, very shallow
# spindle. Its prompt asked for "two very long thin curved wings sweeping
# outward", so gpt-image drew the span horizontally. Rotating that -90 degrees
# would turn the wing span INTO the forward axis — the model would end up
# looking like a narrow dart pointing sideways, and hull_fit then squeezed the
# real span to 0.67 of its intended width.
PORTRAIT_SILHOUETTES = {
    "player_ship", "enemy_square", "enemy_tri", "enemy_penta",
    "enemy_gunner", "enemy_shielder", "enemy_splitter", "boss",
    # 2026-11-15 病毒批次：全部新剪影都是"朝上"绘制（原 wide 的
    # weaver/layer/orbiter/bomber 也已改为纵向构图），一律走 -90° 旋转。
    # 不旋转时 hull 长轴沿 Y 而旧内构沿 X，hull_fit 会把细节拧 90°。
    "enemy_weaver", "enemy_layer", "enemy_orbiter", "enemy_bomber",
}


def _rot_traced(loop, model_id=None):
    """Map traced coordinates into builder space.

    Portrait silhouettes (nose up) are rotated -90 degrees so +Y becomes +X.
    Wide silhouettes are used as-is: their horizontal axis is already the
    wing span, which is Y in builder space.
    """
    if model_id is not None and model_id not in PORTRAIT_SILHOUETTES:
        return [(round(px, 5), round(py, 5)) for px, py in loop]
    return [(round(py, 5), round(-px, 5)) for px, py in loop]


def traced_hull(model_id):
    """Return the traced OUTER outline rotated into builder space, or None."""
    entry = _load_traced().get(model_id)
    if not entry:
        return None
    loop = entry.get("fill") or (entry.get("loops") or [None])[0]
    if not loop or len(loop) < 4:
        return None
    return _rot_traced(loop, model_id)


def traced_parts(model_id):
    """Return every traced loop except the outer one, already rotated.

    Multi-part silhouettes are real: enemy_shielder traced to three loops —
    the crescent shield plus two mounting arms. Taking only the largest loop
    would silently drop the shield, which is the drone's defining feature.
    """
    entry = _load_traced().get(model_id)
    if not entry:
        return []
    loops = entry.get("loops") or []
    if len(loops) <= 1:
        return []
    outer = entry.get("fill")
    return [_rot_traced(l, model_id) for l in loops
            if l is not outer and len(l) >= 4]


def hull_fit(original_hull, new_hull):
    """Return (scale_x, scale_y, offset) mapping authored detail onto a new hull.

    Why this exists: every builder's attachments (antennas, canards, barrels,
    pylons) were authored against the ORIGINAL hull's extents. Swapping the
    outline to a traced silhouette without re-fitting those attachments leaves
    hardware poking outside the new silhouette — measured on enemy_tri, the
    traced outline is 0.61 wide but the canards pushed the final bounds to
    0.95, so the ship read as a blunt dart instead of a narrow one.

    We scale detail about the hull centroid so the proportion change lands
    where the silhouette actually changed, rather than uniformly shrinking
    everything (which would detach details from their mounting points).
    """
    if not original_hull or not new_hull:
        return (1.0, 1.0, (0.0, 0.0))

    def ext(pts):
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        return (max(xs) - min(xs), max(ys) - min(ys),
                (min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5)

    ow, oh, ocx, ocy = ext(original_hull)
    nw, nh, ncx, ncy = ext(new_hull)
    sx = (nw / ow) if ow > 1e-9 else 1.0
    sy = (nh / oh) if oh > 1e-9 else 1.0
    return (sx, sy, (ncx - ocx, ncy - ocy))


# Interior details are allowed to reach this fraction of the silhouette extent.
# 1.0 would put detail exactly on the outline (no headroom); 0.94 keeps a thin
# margin so the bright outer stroke still reads as the silhouette edge.
DETAIL_INSET = 0.94


def _hull_extent(hull):
    xs = [p[0] for p in hull]
    ys = [p[1] for p in hull]
    return (min(xs), max(xs), min(ys), max(ys))


def hull_span_at(hull, y):
    """Return (x_lo, x_hi) of the hull's interior at the given y, or None.

    Needed whenever a detail has to be PLACED on a wing rather than merely
    clamped into it. clamp_into_hull only guarantees "inside"; it says nothing
    about the part of the silhouette the detail lands on. Measured on
    player_ship, the left cannon mount sat at y = +0.60 where the traced wing
    only spans x = -0.56 .. -0.33: clamping would have dragged the cannon into
    that narrow strip, but the mount was looking for a hardpoint out near the
    bow where the silhouette simply is not.
    """
    xs = []
    n = len(hull)
    for i in range(n):
        a = hull[i]
        b = hull[(i + 1) % n]
        if abs(b[1] - a[1]) < 1e-12:
            continue
        if (a[1] - y) * (b[1] - y) <= 0.0:
            t = (y - a[1]) / (b[1] - a[1])
            xs.append(a[0] + t * (b[0] - a[0]))
    if len(xs) < 2:
        return None
    xs.sort()
    # The first and last crossings bound the outermost span; interior hull
    # outlines (concave notches) can add more crossings, and for placing a
    # detail the outer span is what the player reads as "the wing".
    return (xs[0], xs[-1])


def _point_in_poly(pt, poly):
    """Ray-casting point-in-polygon test."""
    x, y = pt
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and                 (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


def _shrink_toward(pt, centre, poly, inset, steps=14):
    """Move pt toward centre until it lands inside the polygon.

    Returns the last point that was still outside, scaled by `inset`, so the
    detail keeps its direction but stops at the real silhouette edge.
    """
    cx, cy = centre
    lo, hi = 0.0, 1.0
    for _ in range(steps):
        mid = (lo + hi) * 0.5
        test = (cx + (pt[0] - cx) * mid, cy + (pt[1] - cy) * mid)
        if _point_in_poly(test, poly):
            lo = mid
        else:
            hi = mid
    k = lo * inset
    return (cx + (pt[0] - cx) * k, cy + (pt[1] - cy) * k)


def clamp_into_hull(points, hull, inset=DETAIL_INSET):
    """Scale a detail polyline so it fits inside the hull's bounding box.

    hull_fit alone is not enough: it maps the detail's authored proportions
    onto the new hull's proportions, but a detail that stuck OUT of the old
    outline still sticks out of the new one after the same scaling. Measured
    on enemy_weaver, the fins reached y = 0.54 while the traced hull only spans
    ±0.34, so the fins — not the hull — decided the final bounds and the
    spindle came out 1.79 wide/tall instead of 2.98.

    Clamping about the detail's own centre keeps its shape, only its size.
    """
    if not points:
        return points
    hx0, hx1, hy0, hy1 = _hull_extent(hull)
    hcx, hcy = (hx0 + hx1) * 0.5, (hy0 + hy1) * 0.5
    half_w = (hx1 - hx0) * 0.5 * inset
    half_h = (hy1 - hy0) * 0.5 * inset
    # Scale about the HULL centre, not the detail's own centre.
    #
    # The earlier version computed the detail's own extent, scaled by
    # (half_h / detail_half_h), and then re-centred on the hull. That is wrong
    # whenever the two centres differ: a detail sitting 0.4 units off-centre
    # gets its offset scaled by the same factor, so it lands back outside the
    # box. Measured on enemy_weaver, the fins still reached y = 0.56 after the
    # "clamp" even though the hull spans only ±0.34.
    #
    # Correct: measure each point's distance from the HULL centre and shrink
    # about that centre, which preserves the direction of every vertex.
    if not points:
        return points
    # Use the REAL silhouette, not its bounding box.
    #
    # Measured on player_ship: two fin loops had vertices at y = ±1.000 while
    # the hull only reaches that height near its centreline. A box-shaped clamp
    # let those tips sit at the box corner, so the ship grew two spikes poking
    # out of the outline — the "protruding corner" reported in playtest.
    #
    # Each vertex is pulled toward the hull centre until it is inside the
    # polygon. That preserves its direction (so fins still fan outward) but
    # guarantees nothing crosses the edge.
    if len(hull) >= 3:
        return [_shrink_toward(p, (hcx, hcy), hull, inset) for p in points]
    # Fallback for degenerate hulls: the old box clamp.
    k = 1.0
    for px, py in points:
        if half_w > 0:
            k = min(k, half_w / (abs(px - hcx) or 1e-9))
        if half_h > 0:
            k = min(k, half_h / (abs(py - hcy) or 1e-9))
    k = max(0.0, min(1.0, k))
    return [(hcx + (p[0] - hcx) * k, hcy + (p[1] - hcy) * k) for p in points]


def fit_points(points, fit):
    """Apply hull_fit to a list of authored points."""
    sx, sy, (ox, oy) = fit
    return [(p[0] * sx + ox, p[1] * sy + oy) for p in points]


def choose_hull(model_id, authored):
    """Traced outline when available, else the authored one."""
    traced = traced_hull(model_id)
    if traced is None:
        return authored
    # Keep the authored point count as a sanity ceiling: a traced outline that
    # collapses to a handful of points means the trace failed, and falling back
    # is safer than shipping a triangle.
    if len(traced) < 8:
        print(f"[hull] {model_id}: traced outline only {len(traced)} points, "
              f"falling back to authored hull")
        return authored
    return traced


# ---------------------------------------------------------------------------
# CYBERPUNK ART V1 · model detail kit
# ---------------------------------------------------------------------------
# The 12 hulls were authored in a clean "aerospace" language: smooth outlines,
# few panel breaks, no exposed hardware. Cyberpunk reads differently — sharp
# chamfered cuts, staggered armour plates that overlap the silhouette, exposed
# conduit runs, heat fins, and thin emissive seams that catch the neon rim light.
#
# These helpers ADD detail loops on top of an existing hull. They never move or
# replace the hull outline itself, because gameplay depends on it:
#   - ModelLibrary.shape_points() feeds collision and auto-aim
#   - debris.gd / shatter.gd explode along the real outline
#   - the LOD path drops interior detail but keeps the silhouette
# So: silhouette stays, interior vocabulary changes.

def add_chamfer_plate(name, center, size, angle, chamfer, z0, depth,
                      material=None):
    """A sharp-cornered armour plate with 45-degree cut corners.

    Cyberpunk plating always has its corners clipped — an orthogonal box reads
    as 'industrial', a chamfered one reads as 'designed'. chamfer is absolute
    (model units), clamped so it never exceeds half the short side.
    """
    if _virus_purge_active():
        return None
    cx, cy = center
    w, h = size
    c = min(chamfer, min(w, h) * 0.42)
    pts = [
        (-w / 2 + c, -h / 2), (w / 2 - c, -h / 2), (w / 2, -h / 2 + c),
        (w / 2, h / 2 - c), (w / 2 - c, h / 2), (-w / 2 + c, h / 2),
        (-w / 2, h / 2 - c), (-w / 2, -h / 2 + c),
    ]
    return add_extruded(name, _rot_points(pts, angle, center), z0, depth,
                        material or MAT_PLATE, sharp_edges=True)


def add_conduit(name, start, end, width, z0, depth, material=None, jitter=0.0):
    if _virus_purge_active():
        return None
    """An exposed cable / coolant run between two points, optionally bowed.

    A perfectly straight rod reads as a strut; a bowed one reads as a cable
    that has to route around something. jitter offsets the midpoint normal to
    the run, which is what sells "this is not structural".
    """
    sx, sy = start
    ex, ey = end
    dx, dy = ex - sx, ey - sy
    ln = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / ln, dx / ln
    mx = (sx + ex) * 0.5 + nx * jitter
    my = (sy + ey) * 0.5 + ny * jitter
    hw = width * 0.5
    pts = [
        (sx + nx * hw, sy + ny * hw),
        (mx + nx * hw * 0.78, my + ny * hw * 0.78),
        (ex + nx * hw * 0.6, ey + ny * hw * 0.6),
        (ex - nx * hw * 0.6, ey - ny * hw * 0.6),
        (mx - nx * hw * 0.78, my - ny * hw * 0.78),
        (sx - nx * hw, sy - ny * hw),
    ]
    if _polygon_is_simple(pts):
        return add_extruded(name, pts, z0, depth, material or MAT_DETAIL,
                            sharp_edges=False)
    return add_rod(name, start, end, width, z0, depth,
                   material=material or MAT_DETAIL)


def add_heat_fins(name, center, angle, count, span, fin_len, gap,
                  z0, depth, material=None, hull=None):
    """A comb of parallel heat-sink fins.

    One fin is a detail; six fins in a row read as a subsystem.

    `hull` is optional but strongly recommended: each individual fin is built
    around its OWN centre (offset laterally along the comb), so clamping the
    comb's centre is not enough. Measured on player_ship, fins placed at
    y = +-0.40 still reached y = +-1.00 because fin_len extends outward from
    each fin's centre — passing the hull lets every fin be clamped to the real
    silhouette instead of the hull's bounding box.
    """
    if _virus_purge_active():
        return None
    made = []
    step = gap
    total = (count - 1) * step
    for i in range(count):
        off = -total * 0.5 + i * step
        d = (math.cos(angle), math.sin(angle))
        n = (-math.sin(angle), math.cos(angle))
        cx = center[0] + n[0] * off
        cy = center[1] + n[1] * off
        half = fin_len * 0.5
        w = span * 0.5
        pts = [
            (cx + d[0] * half + n[0] * w, cy + d[1] * half + n[1] * w),
            (cx + d[0] * half - n[0] * w, cy + d[1] * half - n[1] * w),
            (cx - d[0] * half - n[0] * w, cy - d[1] * half - n[1] * w),
            (cx - d[0] * half + n[0] * w, cy - d[1] * half + n[1] * w),
        ]
        if hull:
            pts = clamp_into_hull(pts, hull)
        obj = add_extruded(f"{name}_{i}", pts, z0, depth,
                           material or MAT_PLATE, sharp_edges=True)
        made.append(obj)
    return made


def add_seam(name, points_a, z0, depth, width=0.05, material=None,
             points_b=None):
    """A thin emissive seam: the light gap between two armour plates.

    Two call styles:
      add_seam(name, centreline, z0, depth, width=...)      # one polyline,
                                                            # band built around it
      add_seam(name, line_a, z0, depth, points_b=line_b)    # two parallel runs

    The one-polyline form offsets each vertex along the local normal, which is
    what lets an authored centreline become a band without hand-computing the
    second edge. Keeping the band narrow (< 0.06 model units) matters: the
    runtime draws it as its own loop, and a fat seam reads as a panel rather
    than as a light gap.
    """
    if _virus_purge_active():
        return None
    if points_b is not None:
        poly = list(points_a) + list(reversed(points_b))
        if not _polygon_is_simple(poly):
            return None
        return add_extruded(name, poly, z0, depth, material or MAT_DETAIL,
                            sharp_edges=False)
    # Single centreline -> band
    pts = list(points_a)
    if len(pts) < 2:
        return None
    left = []
    right = []
    hw = width * 0.5
    n = len(pts)
    for i in range(n):
        if i == 0:
            dx = pts[1][0] - pts[0][0]
            dy = pts[1][1] - pts[0][1]
        elif i == n - 1:
            dx = pts[-1][0] - pts[-2][0]
            dy = pts[-1][1] - pts[-2][1]
        else:
            dx = pts[i + 1][0] - pts[i - 1][0]
            dy = pts[i + 1][1] - pts[i - 1][1]
        ln = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / ln, dx / ln
        left.append((pts[i][0] + nx * hw, pts[i][1] + ny * hw))
        right.append((pts[i][0] - nx * hw, pts[i][1] - ny * hw))
    poly = left + list(reversed(right))
    if not _polygon_is_simple(poly):
        return None
    return add_extruded(name, poly, z0, depth, material or MAT_DETAIL,
                        sharp_edges=False)


def add_notched_collar(name, center, r_outer, r_inner, a0, a1, segments,
                       notches, z0, depth, material=None):
    """An arc plate whose outer edge is cut by N sharp notches.

    Materially identical to add_arc_plate, but the notches make it read as a
    machined vent ring instead of a smooth fairing.
    """
    if _virus_purge_active():
        return None
    outer = []
    inner = []
    for i in range(segments + 1):
        t = i / float(segments)
        a = a0 + (a1 - a0) * t
        # periodic sharp notch: a V-shaped inward bite, not a sine wave
        frac = (t * notches) % 1.0
        bite = 1.0 - abs(frac - 0.5) * 2.0
        bite = bite ** 3
        ro = r_outer - bite * (r_outer - r_inner) * 0.55
        ri = r_inner
        outer.append((center[0] + math.cos(a) * ro,
                      center[1] + math.sin(a) * ro))
        inner.append((center[0] + math.cos(a) * ri,
                      center[1] + math.sin(a) * ri))
    poly = outer + list(reversed(inner))
    if not _polygon_is_simple(poly):
        return None
    return add_extruded(name, poly, z0, depth, material or MAT_PLATE,
                        sharp_edges=True)


# ---------------------------------------------------------------------------
# Model construction
# ---------------------------------------------------------------------------

def build_player_ship():
    authored_hull = [
        (1.95, 0.02), (1.42, 0.13), (0.92, 0.26), (0.40, 0.44),
        (-0.05, 1.18), (-0.62, 0.83), (-0.53, 0.38), (-0.88, 0.24),
        (-0.78, 0.00), (-0.88, -0.24), (-0.53, -0.38), (-0.62, -0.72),
        (-0.30, -1.02), (0.15, -0.58), (0.80, -0.30), (1.42, -0.13),
    ]
    # CYBERPUNK ART V1: the hull outline comes from the gpt-image silhouette
    # (traced by tools/trace_silhouette.py). Falls back to the authored hull
    # when the trace file is absent, so the library always builds.
    hull = choose_hull("player_ship", authored_hull)
    add_extruded("player_hull", hull, 0.0, 0.16, MAT_HULL,
                 sharp_edges=True)
    # The authored fins reach y = 1.39 / -1.19 — well outside the traced hull,
    # which only spans y = -0.84 .. 0.69. Left unadapted they were the two
    # spikes visible in playtest ("protruding corner below the ship").
    _pfit_early = hull_fit(authored_hull, hull)

    add_extruded(
        "player_fin_left",
        clamp_into_hull(
            fit_points([(-0.02, 1.02), (-0.18, 1.39), (-0.55, 1.05),
                        (-0.36, 0.86)], _pfit_early), hull),
        0.16, 0.085, MAT_PLATE,
    )
    add_extruded(
        "player_fin_right",
        clamp_into_hull(
            fit_points([(-0.22, -0.88), (-0.40, -1.19), (-0.64, -0.84),
                        (-0.46, -0.68)], _pfit_early), hull),
        0.16, 0.105, MAT_PLATE,
    )

    add_extruded(
        "player_cockpit_ridge",
        [(1.30, 0.00), (1.06, 0.14), (0.58, 0.19), (0.22, 0.10),
         (0.10, 0.00), (0.22, -0.10), (0.58, -0.19), (1.06, -0.14)],
        0.16, 0.12, MAT_DETAIL, sharp_edges=True,
    )
    add_extruded(
        "player_canopy",
        [(1.08, 0.00), (0.91, 0.085), (0.59, 0.10), (0.38, 0.04),
         (0.38, -0.04), (0.59, -0.10), (0.91, -0.085)],
        0.28, 0.045, MAT_CORE, sharp_edges=True,
    )
    add_box("player_dorsal_spine", (-0.24, 0.0), (0.62, 0.08),
            z0=0.16, depth=0.055, material=MAT_PLATE)

    # Weapon hardpoints + cannons sit ON the traced swept wings, re-anchored
    # via hull_span_at. The authored pair at (0.28, 0.64)/(0.30, 0.66) hung in
    # empty space: the traced wing at y = 0.60 only exists at x = -0.56..-0.33,
    # so the whole left mount floated outside the hull (playtest "stray chunk
    # next to the right wing"). New placement runs along each wing's mid chord:
    # hardpoint from 25% to 60% span, cannon from 20% to 95% span.
    def _wing_rod(side, y):
        span = hull_span_at(hull, y * side)
        if span is None or span[1] - span[0] < 0.30:
            span = (-0.60, -0.10)  # conservative fallback on the wing root
        lo, hi = span
        hp0 = (lo + (hi - lo) * 0.25, y * side)
        hp1 = (lo + (hi - lo) * 0.60, y * side + 0.02 * side)
        cn0 = (lo + (hi - lo) * 0.20, y * side + 0.01 * side)
        cn1 = (lo + (hi - lo) * 0.95, y * side - 0.015 * side)
        return hp0, hp1, cn0, cn1

    _hpl0, _hpl1, _cnl0, _cnl1 = _wing_rod(1, 0.38)
    add_rod("player_hardpoint_left", _hpl0, _hpl1, 0.10, 0.16, 0.055,
            material=MAT_DETAIL)
    add_rod("player_cannon_left", _cnl0, _cnl1, 0.035, 0.215, 0.035,
            material=MAT_DETAIL)
    _hpr0, _hpr1, _cnr0, _cnr1 = _wing_rod(-1, 0.36)
    add_rod("player_hardpoint_right", _hpr0, _hpr1, 0.09, 0.16, 0.055,
            material=MAT_DETAIL)
    add_rod("player_cannon_right", _cnr0, _cnr1, 0.032, 0.215, 0.032,
            material=MAT_DETAIL)

    add_stack(
        "player_engine_left", (-0.78, 0.28),
        [(0.20, 0.13), (0.16, 0.10), (0.11, 0.09)],
        0.16, sides=10, rotations=[0.0, 0.20, 0.48], material=MAT_PLATE,
    )
    add_stack(
        "player_engine_right", (-0.82, -0.30),
        [(0.22, 0.13), (0.17, 0.10), (0.12, 0.09)],
        0.16, sides=10, rotations=[0.0, -0.18, 0.12], material=MAT_PLATE,
    )
    add_ring(
        "player_nozzle_ring_left",
        _ngon_points_explicit((-0.78, 0.28), [0.145] * 10, 0.0),
        _ngon_points_explicit((-0.78, 0.28), [0.085] * 10, 0.0),
        0.48, 0.025, material=MAT_DETAIL,
    )
    add_ring(
        "player_nozzle_ring_right",
        _ngon_points_explicit((-0.82, -0.30), [0.155] * 10, 0.0),
        _ngon_points_explicit((-0.82, -0.30), [0.09] * 10, 0.0),
        0.48, 0.025, material=MAT_DETAIL,
    )

    # ---- CYBERPUNK ART V1 detail pass -------------------------------------
    # Silhouette untouched (collision, auto-aim and debris all read the hull
    # loops). Everything below sits on top of the existing surfaces.
    #
    # The detail coordinates below were authored against the ORIGINAL hull.
    # They must be mapped through hull_fit + clamp_into_hull, otherwise
    # hardware authored for the old outline pokes through the traced one —
    # measured: the heat-fin tips reached y = +-1.00 while the traced hull only
    # spans +-0.68, producing the two spikes reported in playtest.
    _pfit = hull_fit(authored_hull, hull)

    def _p_pt(pt):
        return clamp_into_hull(fit_points([pt], _pfit), hull)[0]
    #
    # 1. Staggered chamfered armour: three overlapping plates, each rotated
    #    a few degrees off the hull axis so the deck reads as field-repaired
    #    rather than factory-smooth.
    add_chamfer_plate("player_armor_bow", _p_pt((0.72, 0.30)),
                      (0.62, 0.24), 0.18, 0.075, 0.335, 0.030,
                      material=MAT_PLATE)
    add_chamfer_plate("player_armor_mid", _p_pt((0.10, 0.36)),
                      (0.70, 0.22), -0.10, 0.060, 0.345, 0.028,
                      material=MAT_PLATE)
    add_chamfer_plate("player_armor_stern", _p_pt((-0.42, -0.34)),
                      (0.56, 0.20), 0.06, 0.055, 0.340, 0.026,
                      material=MAT_PLATE)

    # 2. Exposed conduit runs: two bowed cables from the dorsal spine to the
    #    engine stacks. The bow is what makes them read as routed wiring.
    _ca, _cb = clamp_into_hull(
        fit_points([(0.16, 0.28), (-0.62, 0.30)], _pfit), hull)
    add_conduit("player_conduit_l", _ca, _cb,
                0.052, 0.352, 0.020, material=MAT_DETAIL, jitter=0.085)
    _ca, _cb = clamp_into_hull(
        fit_points([(0.12, -0.24), (-0.66, -0.32)], _pfit), hull)
    add_conduit("player_conduit_r", _ca, _cb,
                0.048, 0.350, 0.018, material=MAT_DETAIL, jitter=-0.075)

    # 3. Heat fins beside each engine stack — a comb reads as a subsystem.
    # Fins are the specific offenders: centre y=+-0.52 plus fin_len 0.20 put
    # the tips past the traced hull. Clamp the centre and shorten the comb so
    # it stays a detail rather than a spike.
    add_heat_fins("player_fin_l", _p_pt((-0.56, 0.40)), 0.10, 5, 0.055,
                  0.15, 0.052, 0.330, 0.022, material=MAT_PLATE, hull=hull)
    add_heat_fins("player_fin_r", _p_pt((-0.60, -0.42)), -0.10, 5, 0.055,
                  0.15, 0.052, 0.328, 0.020, material=MAT_PLATE, hull=hull)

    # 4. Emissive seams: the light gaps between plates. Six short runs, kept
    #    well inside the hull so they never break the outline.
    add_seam("player_seam_bow",
             clamp_into_hull(fit_points([(0.44, 0.11), (0.86, 0.20)],
                                        _pfit), hull),
             0.362, 0.014, width=0.035, material=MAT_DETAIL)
    add_seam("player_seam_mid",
             clamp_into_hull(fit_points([(-0.16, 0.22), (0.22, 0.32)],
                                        _pfit), hull),
             0.360, 0.013, width=0.032, material=MAT_DETAIL)
    add_seam("player_seam_stern",
             clamp_into_hull(fit_points([(-0.54, -0.20), (-0.20, -0.12)],
                                        _pfit), hull),
             0.356, 0.012, width=0.030, material=MAT_DETAIL)

    # 5. A notched vent collar around the left engine: machined, not smooth.
    _cc = _p_pt((-0.78, 0.28))
    add_notched_collar(
        "player_vent_collar", _cc, 0.16, 0.108,
        0.0, math.tau, 28, 7, 0.30, 0.024, material=MAT_PLATE,
    )


def build_enemy_square():
    authored_hull = [
        (1.28, 0.24), (1.05, 0.68), (0.55, 0.94), (0.02, 1.02),
        (-0.62, 0.92), (-1.08, 0.50), (-1.22, 0.02), (-1.05, -0.55),
        (-0.45, -0.93), (0.15, -1.00), (0.85, -0.78), (1.28, -0.35),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Falls back to the authored hull when the trace is missing.
    hull = choose_hull("enemy_square", authored_hull)
    add_extruded("square_hull", hull, 0.0, 0.15, MAT_HULL)
    # Attachments re-fit to the traced outline: the authored antennas reached
    # (1.68, 1.04), well outside a silhouette that is only ~1 unit half-width,
    # so without this the outline got squashed when the bounds were normalised.
    fit = hull_fit(authored_hull, hull)

    def fp(pts):
        return clamp_into_hull(fit_points(pts, fit), hull)

    def f1(pt):
        return clamp_into_hull(fit_points([pt], fit), hull)[0]

    add_stack(
        "square_hatch", f1((0.02, 0.06)),
        [(0.34, 0.10), (0.24, 0.08), (0.14, 0.06)],
        0.15, sides=8, rotations=[0.20, 0.55, 0.95], material=MAT_PLATE,
    )
    add_box("square_panel_a", f1((-0.35, 0.45)), (0.62, 0.10), angle=0.20,
            z0=0.15, depth=0.055, material=MAT_DETAIL)
    add_box("square_panel_b", f1((0.35, -0.45)), (0.58, 0.09), angle=-0.16,
            z0=0.15, depth=0.055, material=MAT_DETAIL)
    add_box("square_front_panel", f1((0.82, 0.0)), (0.22, 0.34),
            z0=0.15, depth=0.065, material=MAT_PLATE)
    add_box("square_rear_vent", f1((-0.86, 0.02)), (0.18, 0.48),
            z0=0.15, depth=0.08, material=MAT_DETAIL)

    a, b = fp([(0.95, 0.62), (1.68, 1.04)])
    add_rod("square_antenna_r", a, b, 0.045, 0.15, 0.06, material=MAT_DETAIL)
    add_cylinder("square_antenna_tip_r", f1((1.68, 1.04)), 0.075,
                 0.15, 0.10, sides=6, material=MAT_CORE)
    a, b = fp([(-0.72, 0.64), (-1.34, 1.26)])
    add_rod("square_antenna_l", a, b, 0.040, 0.15, 0.055, material=MAT_DETAIL)
    add_cylinder("square_antenna_tip_l", f1((-1.34, 1.26)), 0.060,
                 0.15, 0.095, sides=6, material=MAT_CORE)
    add_box("square_eye_slit", f1((1.20, -0.02)), (0.10, 0.28), angle=-0.1,
            z0=0.22, depth=0.03, material=MAT_CORE)


def build_enemy_tri():
    authored_hull = [
        (1.82, 0.02), (0.62, 0.32), (0.15, 0.66), (-0.82, 1.08),
        (-0.52, 0.43), (-0.20, 0.14), (-0.96, 0.02), (-0.20, -0.15),
        (-0.52, -0.38), (-0.68, -0.92), (0.10, -0.64), (0.70, -0.32),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Falls back to the authored hull when the trace is missing.
    hull = choose_hull("enemy_tri", authored_hull)
    add_extruded("tri_hull", hull, 0.0, 0.13, MAT_HULL)
    # All attachments below go through fit_points: the traced dart is much
    # narrower than the authored one (0.61 vs 0.95 half-width), so authored
    # canard/fin positions would stick out past the new silhouette.
    fit = hull_fit(authored_hull, hull)

    def f1(pt):
        return clamp_into_hull(fit_points([pt], fit), hull)[0]

    def fp(pts):
        return clamp_into_hull(fit_points(pts, fit), hull)

    # 病毒批次：旧鳍片/座舱全部是飞船语义，purge 后直接跳过（保留代码以便回滚）
    if not _virus_purge_active():
        add_extruded(
            "tri_fin_left",
            fp([(-0.05, 0.58), (-0.60, 1.16), (-0.92, 0.82), (-0.44, 0.42)]),
            0.13, 0.075, MAT_PLATE,
        )
        add_extruded(
            "tri_fin_right",
            fp([(-0.08, -0.52), (-0.56, -0.94), (-0.74, -0.64), (-0.36, -0.40)]),
            0.13, 0.095, MAT_PLATE,
        )
        add_extruded(
            "tri_cockpit",
            fp([(0.98, 0.00), (0.74, 0.10), (0.28, 0.135), (-0.02, 0.075),
                (-0.12, 0.00), (-0.02, -0.075), (0.28, -0.135), (0.74, -0.10)]),
            0.13, 0.075, MAT_DETAIL,
    )
    ex, ey = f1((-0.55, 0.0))
    add_stack(
        "tri_engine", (ex, ey),
        [(0.22, 0.12), (0.16, 0.08), (0.10, 0.07)],
        0.13, sides=10, rotations=[0.0, 0.22, 0.5], material=MAT_PLATE,
    )
    a, b = fp([(0.50, 0.30), (0.88, 0.64)])
    add_rod("tri_canard_left", a, b, 0.08, 0.13, 0.05, material=MAT_DETAIL)
    a, b = fp([(0.42, -0.30), (0.80, -0.58)])
    add_rod("tri_canard_right", a, b, 0.075, 0.13, 0.05, material=MAT_DETAIL)
    bx, by = f1((-0.74, 0.0))
    add_box("tri_spine_tip", (bx, by), (0.30, 0.05),
            z0=0.13, depth=0.045, material=MAT_DETAIL)


def build_enemy_penta():
    authored_hull = [
        (1.35, 0.35), (1.00, 0.78), (0.25, 0.95), (-0.60, 0.85),
        (-1.10, 0.45), (-1.25, 0.00), (-0.95, -0.55), (-0.25, -0.90),
        (0.55, -0.92), (1.15, -0.55), (1.38, -0.15),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Falls back to the authored hull when the trace is missing.
    hull = choose_hull("enemy_penta", authored_hull)
    add_extruded("penta_hull", hull, 0.0, 0.16, MAT_HULL,
                 sharp_edges=True)
    # Attachments re-fit: the authored barrel reached x=1.78 and the skirts
    # y=±0.82, both outside the traced outline, which squashed the hull once
    # the bounds were normalised.
    fit = hull_fit(authored_hull, hull)

    def f1(pt):
        # fit + clamp: the authored barrel/skirts sat outside the traced
        # outline, so the linear fit alone still let them decide the bounds.
        return clamp_into_hull(fit_points([pt], fit), hull)[0]

    add_stack(
        "penta_turret", f1((0.12, 0.02)),
        [(0.44, 0.14), (0.34, 0.12), (0.22, 0.10)],
        0.16, sides=12, rotations=[0.10, 0.34, 0.62], material=MAT_PLATE,
    )
    # Barrel boxes extend from their centre, so a fitted centre alone can still
    # push the muzzle past the outline. Clamp the box corners, not the centre.
    def box_in_hull(cx, cy, w, h):
        corners = [(cx - w * 0.5, cy - h * 0.5), (cx + w * 0.5, cy - h * 0.5),
                   (cx + w * 0.5, cy + h * 0.5), (cx - w * 0.5, cy + h * 0.5)]
        corners = clamp_into_hull(corners, hull)
        xs = [p[0] for p in corners]
        ys = [p[1] for p in corners]
        return ((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5,
                max(xs) - min(xs), max(ys) - min(ys))

    bx, by, bw, bh = box_in_hull(*f1((1.05, 0.02)), 1.20, 0.13)
    add_box("penta_barrel", (bx, by), (bw, bh),
            z0=0.25, depth=0.10, material=MAT_DETAIL)
    add_box("penta_barrel_collar", f1((0.65, 0.02)), (0.18, 0.24),
            z0=0.25, depth=0.14, material=MAT_PLATE)
    mx, my, mw, mh = box_in_hull(*f1((1.55, 0.02)), 0.14, 0.32)
    add_box("penta_muzzle_brake", (mx, my), (mw, mh),
            z0=0.25, depth=0.12, material=MAT_DETAIL)
    lx, ly, lw, lh = box_in_hull(*f1((-0.12, 0.72)), 0.78, 0.13)
    add_box("penta_skirt_left", (lx, ly), (lw, lh), angle=-0.035,
            z0=0.16, depth=0.08, material=MAT_PLATE)
    rx, ry, rw, rh = box_in_hull(*f1((-0.12, -0.72)), 0.78, 0.13)
    add_box("penta_skirt_right", (rx, ry), (rw, rh), angle=0.035,
            z0=0.16, depth=0.08, material=MAT_PLATE)
    add_cylinder("penta_exhaust_left", f1((-0.90, 0.25)), 0.15, 0.16, 0.13,
                 sides=8, material=MAT_DETAIL)
    add_cylinder("penta_exhaust_right", f1((-0.90, -0.25)), 0.15, 0.16, 0.13,
                 sides=8, material=MAT_DETAIL)
    add_box("penta_plate_front", f1((0.90, 0.42)), (0.55, 0.16), angle=-0.40,
            z0=0.16, depth=0.07, material=MAT_DETAIL)
    add_box("penta_plate_rear", (-0.88, 0.55), (0.30, 0.18), angle=0.50,
            z0=0.16, depth=0.065, material=MAT_DETAIL)
    add_cylinder("penta_hatch", (0.05, 0.02), 0.12, 0.40, 0.05,
                 sides=8, material=MAT_CORE)


def build_enemy_gunner():
    authored_hull = [
        (0.78, 0.28), (0.42, 0.70), (-0.08, 0.80), (-0.55, 0.62),
        (-0.82, 0.25), (-0.70, -0.20), (-0.88, -0.52), (-0.35, -0.74),
        (0.22, -0.78), (0.62, -0.48), (0.86, -0.10),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Falls back to the authored hull when the trace is missing.
    hull = choose_hull("enemy_gunner", authored_hull)
    add_extruded("gunner_hull", hull, 0.0, 0.13, MAT_HULL)
    leg_specs = [
        (2.25, 0.45, 1.24, 0.16, 0.045),
        (3.75, 0.45, 1.10, 0.15, 0.040),
        (5.35, 0.45, 1.30, 0.16, 0.040),
    ]
    # Legs reach r1 = 1.24–1.30 and the barrel reaches x = 1.82, all outside
    # the traced outline, so radii are scaled by the fit factor.
    k_gun = float(DETAIL_INSET)
    # Legs are radial: scale the leg polygon about the origin, then clamp it
    # into the silhouette. Scaling alone was not enough — the three legs point
    # in different directions, so their union still exceeded the traced gunner
    # (which is a narrow, tall shape at w/h 2.0 while the authored drone was
    # nearly round).
    for i, (ang, r0, r1, w0, w1) in enumerate(leg_specs):
        if _virus_purge_active():
            break
        leg_pts = _leg_points(ang, r0 * k_gun, r1 * k_gun,
                              w0 * k_gun, w1 * k_gun)
        leg_pts = clamp_into_hull(leg_pts, hull)
        add_extruded(f"gunner_leg_{i}", leg_pts, 0.0, 0.115, MAT_PLATE)
        tip = (math.cos(ang) * r1 * k_gun, math.sin(ang) * r1 * k_gun)
        tip = clamp_into_hull([tip], hull)[0]
        add_cylinder(f"gunner_foot_{i}", tip, 0.105 * k_gun, 0.13, 0.055,
                     sides=6, material=MAT_DETAIL)

    add_stack(
        "gunner_turret", (0.0, 0.02),
        [(0.34, 0.10), (0.26, 0.10), (0.17, 0.08)],
        0.13, sides=12, rotations=[0.05, 0.31, 0.58], material=MAT_PLATE,
    )
    add_box("gunner_barrel", (1.06 * k_gun, 0.02), (1.66 * k_gun, 0.10),
            z0=0.22, depth=0.09, material=MAT_DETAIL)
    add_box("gunner_muzzle_brake", (1.82 * k_gun, 0.02),
            (0.12 * k_gun, 0.28),
            z0=0.22, depth=0.11, material=MAT_PLATE)
    add_box("gunner_brace", (0.45, 0.02), (0.26, 0.22),
            z0=0.22, depth=0.08, material=MAT_PLATE)
    add_box("gunner_counterweight", (-0.56, 0.02), (0.40, 0.18),
            z0=0.17, depth=0.10, material=MAT_DETAIL)

    add_ring(
        "gunner_sensor_ring",
        _ngon_points_explicit((0.0, 0.02),
                              [0.55, 0.52, 0.56, 0.51, 0.54, 0.53,
                               0.56, 0.50, 0.54, 0.52, 0.55, 0.51], 0.0),
        _ngon_points_explicit((0.0, 0.02), [0.42] * 12, 0.0),
        0.30, 0.055, material=MAT_DETAIL,
    )
    for i, ang in enumerate((0.35, 2.45, 4.65)):
        pos = (math.cos(ang) * 0.49, 0.02 + math.sin(ang) * 0.49)
        add_box(f"gunner_sensor_{i}", pos, (0.17, 0.065),
                angle=ang + math.pi * 0.5, z0=0.355, depth=0.06,
                material=MAT_CORE)
    add_rod("gunner_antenna", (-0.35, 0.32), (-1.02, 0.72), 0.035,
            0.13, 0.045, material=MAT_DETAIL)
    add_cylinder("gunner_antenna_tip", (-1.02, 0.72), 0.055, 0.13, 0.08,
                 sides=6, material=MAT_CORE)


def build_enemy_orbiter():
    add_arc_plate("orbiter_arc_a", (0.0, 0.0), 1.48, 1.32,
                  math.radians(10), math.radians(100), 10,
                  0.0, 0.07, material=MAT_PLATE,
                  radius_wave=0.045, phase=0.2)
    add_arc_plate("orbiter_arc_b", (0.0, 0.0), 1.62, 1.44,
                  math.radians(120), math.radians(205), 9,
                  0.015, 0.08, material=MAT_PLATE,
                  radius_wave=0.055, phase=1.3)
    add_arc_plate("orbiter_arc_c", (0.0, 0.0), 1.42, 1.26,
                  math.radians(225), math.radians(330), 10,
                  0.005, 0.06, material=MAT_PLATE,
                  radius_wave=0.035, phase=2.4)

    pod_specs = [
        (math.radians(55), 1.24, 0.23, 0.0),
        (math.radians(165), 1.30, 0.21, 0.30),
        (math.radians(285), 1.15, 0.19, 0.65),
    ]
    for i, (ang, rad, pr, roll) in enumerate(pod_specs):
        pos = (math.cos(ang) * rad, math.sin(ang) * rad)
        add_stack(
            f"orbiter_pod_{i}", pos,
            [(pr, 0.12), (pr * 0.63, 0.10)],
            0.10, sides=6, rotations=[roll, roll + 0.35],
            material=MAT_PLATE,
        )
        add_rod(
            f"orbiter_pod_fin_{i}",
            (math.cos(ang) * (rad + 0.02), math.sin(ang) * (rad + 0.02)),
            (math.cos(ang) * (rad + 0.48), math.sin(ang) * (rad + 0.48)),
            0.115, 0.07, 0.075, material=MAT_DETAIL,
        )
        add_rod(
            f"orbiter_strut_{i}",
            (math.cos(ang) * 0.42, math.sin(ang) * 0.42),
            (math.cos(ang) * (rad - 0.12), math.sin(ang) * (rad - 0.12)),
            0.055, 0.035, 0.055, material=MAT_DETAIL,
        )
    for i, ang in enumerate((math.radians(55), math.radians(285))):
        rad = 1.24 if i == 0 else 1.15
        add_rod(
            f"orbiter_antenna_{i}",
            (math.cos(ang) * (rad + 0.08), math.sin(ang) * (rad + 0.08)),
            (math.cos(ang) * (rad + 0.40), math.sin(ang) * (rad + 0.40)),
            0.025, 0.18, 0.028, material=MAT_DETAIL,
        )

    star = _star_points(
        (0.0, 0.0),
        [0.91, 0.53, 0.82, 0.45, 0.72, 0.50, 0.87, 0.47, 0.78, 0.56],
        0.28,
    )
    if not _virus_purge_active():
        add_extruded("orbiter_star_plate", star, 0.0, 0.08, MAT_HULL)
    add_stack(
        "orbiter_hub", (0.0, 0.0),
        [(0.62, 0.12), (0.49, 0.10), (0.31, 0.08)],
        0.02, sides=10, rotations=[0.0, 0.20, 0.45], material=MAT_PLATE,
    )
    add_ring(
        "orbiter_core_ring",
        _ngon_points_explicit((0.0, 0.0), [0.33] * 10, 0.0),
        _ngon_points_explicit((0.0, 0.0), [0.20] * 10, 0.0),
        0.32, 0.04, material=MAT_DETAIL,
    )
    add_cylinder("orbiter_core", (0.0, 0.0), 0.13, 0.36, 0.08,
                 sides=8, material=MAT_CORE)


def build_enemy_splitter():
    hub = [
        (0.55, 0.08), (0.30, 0.46), (-0.08, 0.58), (-0.50, 0.34),
        (-0.58, -0.15), (-0.24, -0.52), (0.28, -0.46), (0.55, -0.16),
    ]
    authored_hull = hub
    hull = choose_hull("enemy_splitter", authored_hull)
    add_extruded("splitter_hub", hull, 0.0, 0.14, MAT_HULL)
    # Shard reaches (1.30–1.65) far exceed the traced body, so their reach and
    # width are scaled by the fit factor; the angles are left alone because
    # they define the three-lobed arrangement.
    sx, sy, (ox, oy) = hull_fit(authored_hull, hull)
    k_shard = min(sx, sy) * DETAIL_INSET
    # The traced splitter is not centred on the origin (its hull spans
    # x -0.68..0.23), so shards must be placed around the HULL centre.
    # Spinning them about (0, 0) pushed two shards past the silhouette and
    # blew the bounds back out to w/h 1.20.
    hxs = [p[0] for p in hull]
    hys = [p[1] for p in hull]
    hcx = (min(hxs) + max(hxs)) * 0.5
    hcy = (min(hys) + max(hys)) * 0.5

    shard_specs = [
        (0.10, 1.65, 0.15, 0.23),
        (2.32, 1.45, 0.05, 0.28),
        (4.35, 1.30, -0.10, 0.20),
    ]
    for i, (ang, reach, bend, width) in enumerate(shard_specs):
        if _virus_purge_active():
            break
        local = [
            (0.15, -0.18), (0.55, -0.28), (reach, bend),
            (0.70, width + 0.06), (0.12, 0.22),
        ]
        local = [(x * k_shard, y * k_shard) for x, y in local]
        pts = _rot_points(local, ang, (hcx, hcy))
        # Final clamp: each shard is placed independently, so after rotation an
        # individual point can still land past the silhouette (the shards do
        # not share one bounding box). Clamping about the hull centre pulls
        # every shard inside without changing its angle.
        pts = clamp_into_hull(pts, hull)
        add_extruded(f"splitter_shard_{i}", pts, 0.06, 0.16, MAT_PLATE)
        rib_center = (
            math.cos(ang) * 0.87 * k_shard - math.sin(ang) * 0.02 * k_shard
            + hcx,
            math.sin(ang) * 0.87 * k_shard + math.cos(ang) * 0.02 * k_shard
            + hcy,
        )
        add_box(f"splitter_rib_{i}", rib_center, (0.55 * k_shard, 0.07),
                angle=ang, z0=0.22, depth=0.055, material=MAT_DETAIL)

    add_stack(
        "splitter_core", (0.0, 0.0),
        [(0.36, 0.12), (0.28, 0.10), (0.18, 0.08), (0.10, 0.08)],
        0.14, sides=6, rotations=[0.1, 0.45, 0.8, 1.15],
        material=MAT_PLATE,
    )
    add_ring(
        "splitter_core_ring",
        _ngon_points_explicit((0.0, 0.0), [0.22] * 6, 0.1),
        _ngon_points_explicit((0.0, 0.0), [0.13] * 6, 0.1),
        0.38, 0.035, material=MAT_CORE,
    )


def build_enemy_layer():
    outer_radii = [1.38, 1.10, 1.30, 0.98, 1.25, 1.05, 1.32, 0.94]
    authored_hull = _ngon_points_explicit(
        (0.0, 0.0), outer_radii, math.radians(10))
    traced = choose_hull("enemy_layer", authored_hull)
    # This drone is built from concentric polar rings, so the authored
    # coordinates cannot simply be clamped point by point: each ring's radii
    # would collapse unevenly and the saucer would lose its symmetry.
    # Instead we scale every radius by the same factor, which keeps all three
    # shells concentric and circular.
    # The authored layer hull is a near-perfect circle (w = h), while the
    # traced saucer is distinctly wide (w/h 1.41). A single uniform scale
    # cannot turn a circle into an oval, so the two axes are scaled separately.
    axs = [p[0] for p in authored_hull]
    ays = [p[1] for p in authored_hull]
    aw, ah = max(axs) - min(axs), max(ays) - min(ays)
    txs = [p[0] for p in traced]
    tys = [p[1] for p in traced]
    tw, th = max(txs) - min(txs), max(tys) - min(tys)
    kx = (tw / aw) * DETAIL_INSET
    ky = (th / ah) * DETAIL_INSET
    hull = [(p[0] * kx, p[1] * ky) for p in traced]
    add_extruded("layer_outer_hull", hull, 0.0, 0.14, MAT_HULL)

    # Fins scaled on both axes so they keep the saucer's proportions.
    # 病毒批次：旧碟形鳍/壳层/夹块全部跳过（purge 后由 main() 补核环）
    if _virus_purge_active():
        return
    add_extruded(
        "layer_fin_left",
        clamp_into_hull(
            [(-0.88 * kx, 0.62 * ky), (-1.34 * kx, 1.06 * ky),
             (-1.47 * kx, 0.50 * ky), (-1.04 * kx, 0.24 * ky)], hull),
        0.05, 0.075, MAT_PLATE,
    )
    add_extruded(
        "layer_fin_right",
        clamp_into_hull(
            [(0.58 * kx, -0.88 * ky), (1.13 * kx, -1.28 * ky),
             (1.31 * kx, -0.76 * ky), (0.82 * kx, -0.60 * ky)], hull),
        0.05, 0.085, MAT_PLATE,
    )

    def _oval(radii, ang0, kx_, ky_):
        pts = _ngon_points_explicit((0.0, 0.0), radii, ang0)
        return [(p[0] * kx_, p[1] * ky_) for p in pts]

    ring2_radii = [0.94, 0.82, 1.02, 0.74, 0.97, 0.80, 0.90, 0.72]
    ring2_outer = _oval(ring2_radii, math.radians(12), kx, ky)
    ring2_inner = _oval([r * 0.74 for r in ring2_radii],
                        math.radians(12), kx, ky)
    add_ring("layer_shell_2", ring2_outer, ring2_inner, 0.14, 0.10,
             material=MAT_PLATE)

    ring3_radii = [0.66, 0.52, 0.72, 0.50, 0.68, 0.48, 0.63, 0.55]
    ring3_outer = _oval(ring3_radii, math.radians(35), kx, ky)
    ring3_inner = _oval([r * 0.68 for r in ring3_radii],
                        math.radians(35), kx, ky)
    add_ring("layer_shell_3", ring3_outer, ring3_inner, 0.24, 0.10,
             material=MAT_PLATE)

    add_stack(
        "layer_core", (0.0, 0.0),
        [(0.42, 0.10), (0.28, 0.10), (0.16, 0.08)],
        0.34, sides=8, rotations=[0.15, 0.45, 0.8], material=MAT_CORE,
    )
    # The clamp blocks (r 0.82) and bolts (r 1.08) are placed in polar
    # coordinates outside the ring scaling above, so they have to be mapped
    # through the same anisotropic factors. Left unadapted, the bolts reached
    # y = ±1.00 while the hull only spans ±0.34 — the saucer came out square.
    for i, ang in enumerate((math.radians(20), math.radians(110),
                             math.radians(205), math.radians(300))):
        cx_ = math.cos(ang) * 0.82 * kx
        cy_ = math.sin(ang) * 0.82 * ky
        center = clamp_into_hull([(cx_, cy_)], hull)[0]
        add_box(f"layer_clamp_{i}", center, (0.62 * kx, 0.12 * ky),
                angle=ang, z0=0.18, depth=0.07, material=MAT_DETAIL)
    for i, ang in enumerate((math.radians(60), math.radians(150),
                             math.radians(255), math.radians(335))):
        px_ = math.cos(ang) * 1.08 * kx
        py_ = math.sin(ang) * 1.08 * ky
        pos = clamp_into_hull([(px_, py_)], hull)[0]
        add_cylinder(f"layer_bolt_{i}", pos, 0.06, 0.14, 0.04,
                     sides=6, material=MAT_DETAIL)


def build_enemy_weaver():
    hull = [
        (1.75, 0.00), (1.25, 0.28), (0.82, 0.08), (0.38, 0.46),
        (-0.05, 0.18), (-0.48, 0.55), (-0.92, 0.26), (-1.45, 0.38),
        (-1.62, 0.00), (-1.32, -0.30), (-0.80, -0.60), (-0.35, -0.24),
        (0.12, -0.55), (0.58, -0.18), (1.05, -0.38), (1.45, -0.12),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Detail layout still uses authored coordinates for now —
    # re-fitting them is tracked separately so this change stays
    # reviewable (outline swap only).
    authored_hull = hull
    hull = choose_hull("enemy_weaver", authored_hull)
    add_extruded("weaver_hull", hull, 0.0, 0.13, MAT_HULL)
    # Re-fit every attachment. The traced weaver is a very wide, very shallow
    # spindle (traced h/w = 0.34) — 4x flatter than the authored hull. Left
    # unadapted, the authored fins (which reach y = ±1.04) pushed the final
    # bounds to h/w = 1.34, turning a dart into a blob.
    fit = hull_fit(authored_hull, hull)

    def fp(pts):
        # fit_points then clamp: the linear fit alone still leaves the authored
        # fins outside the flatter traced outline (see clamp_into_hull docstring).
        return clamp_into_hull(fit_points(pts, fit), hull)

    def f1(pt):
        return clamp_into_hull(fit_points([pt], fit), hull)[0]

    if _virus_purge_active():
        return
    add_extruded(
        "weaver_fin_left",
        fp([(-0.86, 0.34), (-1.18, 0.88), (-1.55, 0.42),
            (-1.28, 0.10), (-0.96, 0.18)]),
        0.13, 0.075, MAT_PLATE,
    )
    add_extruded(
        "weaver_fin_right",
        fp([(-0.54, -0.40), (-1.12, -1.04), (-1.44, -0.62),
            (-1.04, -0.20), (-0.70, -0.26)]),
        0.13, 0.09, MAT_PLATE,
    )
    add_extruded(
        "weaver_canopy",
        fp([(1.18, 0.02), (0.94, 0.10), (0.56, 0.09),
            (0.36, 0.0), (0.56, -0.09), (0.94, -0.10)]),
        0.13, 0.06, MAT_DETAIL,
    )
    for i, (cx, cy, ang) in enumerate([
        (0.35, 0.06, 0.48), (-0.08, 0.10, -0.36), (-0.60, 0.12, 0.28),
    ]):
        px_, py_ = f1((cx, cy))
        add_box(f"weaver_spine_{i}", (px_, py_), (0.28, 0.06),
                angle=ang, z0=0.13, depth=0.05, material=MAT_DETAIL)
    ex, ey = f1((-1.05, 0.0))
    add_stack(
        "weaver_engine", (ex, ey),
        [(0.20, 0.10), (0.14, 0.08)],
        0.13, sides=8, rotations=[0.0, 0.3], material=MAT_PLATE,
    )
    sx, sy = f1((0.98, 0.0))
    add_cylinder("weaver_sensor", (sx, sy), 0.08, 0.19, 0.04,
                 sides=6, material=MAT_CORE)


def build_enemy_shielder():
    hull = [
        (1.48, 0.52), (1.55, 0.10), (1.42, -0.48), (0.92, -0.82),
        (0.15, -0.98), (-0.58, -0.78), (-1.02, -0.35), (-1.15, 0.10),
        (-0.88, 0.58), (-0.22, 0.92), (0.65, 0.92), (1.22, 0.75),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Detail layout still uses authored coordinates for now —
    # re-fitting them is tracked separately so this change stays
    # reviewable (outline swap only).
    authored_hull = hull
    hull = choose_hull("enemy_shielder", authored_hull)
    add_extruded("shielder_hull", hull, 0.0, 0.16, MAT_HULL,
                 sharp_edges=True)
    # The authored shield lip has radius 1.35 and the cheeks sit at y = ±0.76,
    # well outside the traced outline, so everything is fit + clamped into it.
    fit = hull_fit(authored_hull, hull)

    def f1(pt):
        return clamp_into_hull(fit_points([pt], fit), hull)[0]

    def fp(pts):
        return clamp_into_hull(fit_points(pts, fit), hull)

    # Arc plate: scale the radii by the fit factor instead of repositioning
    # (moving an arc's centre would break the shield's forward sweep).
    sx, sy, (ox, oy) = fit
    lip_c = f1((0.30, 0.05))
    lip_r = 1.35 * min(sx, sy) * DETAIL_INSET
    add_arc_plate(
        "shielder_armored_lip", lip_c, lip_r, lip_r * 0.845,
        math.radians(-40), math.radians(40), 10,
        0.16, 0.10, material=MAT_PLATE,
        radius_wave=0.012, phase=0.1,
    )
    add_stack(
        "shielder_boss", f1((0.78, 0.05)),
        [(0.28, 0.10), (0.20, 0.08)],
        0.16, sides=8, rotations=[0.1, 0.5], material=MAT_PLATE,
    )
    add_box("shielder_cheek_left", f1((0.30, 0.76)), (0.66, 0.12),
            angle=0.26, z0=0.16, depth=0.07, material=MAT_DETAIL)
    add_box("shielder_cheek_right", f1((0.30, -0.76)), (0.66, 0.12),
            angle=-0.26, z0=0.16, depth=0.07, material=MAT_DETAIL)
    add_box("shielder_slit_left", f1((1.14, 0.28)), (0.32, 0.055),
            angle=-0.26, z0=0.26, depth=0.03, material=MAT_CORE)
    add_box("shielder_slit_right", f1((1.14, -0.28)), (0.32, 0.055),
            angle=0.26, z0=0.26, depth=0.03, material=MAT_CORE)
    add_box("shielder_brace", f1((0.28, 0.05)), (0.16, 0.92),
            z0=0.16, depth=0.05, material=MAT_DETAIL)
    add_cylinder("shielder_thruster_left", f1((-0.82, 0.34)), 0.15,
                 0.16, 0.12, sides=8, material=MAT_DETAIL)
    add_cylinder("shielder_thruster_right", f1((-0.82, -0.30)), 0.15,
                 0.16, 0.12, sides=8, material=MAT_DETAIL)


def build_enemy_bomber():
    hull = [
        (0.78, 0.22), (0.62, 0.62), (0.12, 0.86), (-0.48, 0.70),
        (-0.82, 0.20), (-0.76, -0.34), (-0.28, -0.78),
        (0.32, -0.82), (0.74, -0.48),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Detail layout still uses authored coordinates for now —
    # re-fitting them is tracked separately so this change stays
    # reviewable (outline swap only).
    hull = choose_hull("enemy_bomber", hull)
    add_extruded("bomber_hull", hull, 0.0, 0.16, MAT_HULL)

    spike_angles = [
        math.radians(0), math.radians(41), math.radians(93),
        math.radians(137), math.radians(183), math.radians(228),
        math.radians(272), math.radians(317),
    ]
    spike_lengths = [1.82, 1.68, 1.92, 1.62, 1.78, 1.88, 1.58, 1.72]
    for i, (ang, reach) in enumerate(zip(spike_angles, spike_lengths)):
        if _virus_purge_active():
            break
        d = (math.cos(ang), math.sin(ang))
        n = (-math.sin(ang), math.cos(ang))
        pts = [
            (d[0] * 0.45 + n[0] * 0.14, d[1] * 0.45 + n[1] * 0.14),
            (d[0] * 0.90 + n[0] * 0.16, d[1] * 0.90 + n[1] * 0.16),
            (d[0] * reach, d[1] * reach),
            (d[0] * 0.90 - n[0] * 0.16, d[1] * 0.90 - n[1] * 0.16),
            (d[0] * 0.45 - n[0] * 0.14, d[1] * 0.45 - n[1] * 0.14),
        ]
        add_extruded(f"bomber_spike_{i}", pts, 0.025, 0.15, MAT_PLATE,
                     sharp_edges=True)
    add_ring(
        "bomber_sensor_ring",
        _ngon_points_explicit((0.0, 0.0), [0.58] * 10, 0.1),
        _ngon_points_explicit((0.0, 0.0), [0.42] * 10, 0.1),
        0.16, 0.05, material=MAT_DETAIL,
    )
    add_stack(
        "bomber_fuse_core", (0.0, 0.0),
        [(0.36, 0.10), (0.24, 0.10), (0.14, 0.10), (0.08, 0.08)],
        0.16, sides=8, rotations=[0.1, 0.35, 0.6, 0.9], material=MAT_PLATE,
    )
    add_ring(
        "bomber_fuse_ring",
        _ngon_points_explicit((0.0, 0.0), [0.29] * 8, 0.1),
        _ngon_points_explicit((0.0, 0.0), [0.19] * 8, 0.1),
        0.54, 0.035, material=MAT_CORE,
    )
    add_rod("bomber_prong_a", (-0.02, 0.02), (-0.34, 0.24), 0.045,
            0.54, 0.045, material=MAT_DETAIL)
    add_rod("bomber_prong_b", (0.02, -0.02), (0.30, -0.20), 0.04,
            0.54, 0.045, material=MAT_DETAIL)
    for i, ang in enumerate((math.radians(30), math.radians(150),
                             math.radians(255))):
        pos = (math.cos(ang) * 0.70, math.sin(ang) * 0.70)
        add_box(f"bomber_plate_{i}", pos, (0.24, 0.10),
                angle=ang + math.pi * 0.5, z0=0.16, depth=0.06,
                material=MAT_DETAIL)


def build_boss():
    hull = [
        (1.96, 0.34), (1.72, 1.04), (1.18, 1.30), (0.92, 1.66),
        (0.12, 1.88), (-0.52, 1.56), (-1.12, 1.64), (-1.58, 1.18),
        (-1.84, 0.44), (-1.62, -0.32), (-1.76, -1.00), (-0.98, -1.42),
        (-0.28, -1.68), (0.42, -1.84), (0.94, -1.46), (1.54, -1.16),
        (1.68, -0.62),
    ]
    # CYBERPUNK ART V1: outline from the gpt-image silhouette.
    # Detail layout still uses authored coordinates for now —
    # re-fitting them is tracked separately so this change stays
    # reviewable (outline swap only).
    hull = choose_hull("boss", hull)
    add_extruded("boss_hull", hull, 0.0, 0.20, MAT_HULL)

    r1_outer = _ngon_points_explicit(
        (0.0, 0.0),
        [1.35, 1.18, 1.30, 1.12, 1.33, 1.15, 1.27, 1.09,
         1.31, 1.16, 1.24, 1.13],
        math.radians(7),
    )
    r1_inner = _ngon_points_explicit(
        (0.0, 0.0),
        [r * 0.78 for r in [1.35, 1.18, 1.30, 1.12, 1.33, 1.15,
                            1.27, 1.09, 1.31, 1.16, 1.24, 1.13]],
        math.radians(7),
    )
    add_ring("boss_ring_1", r1_outer, r1_inner, 0.20, 0.10,
             material=MAT_PLATE)

    r2_radii = [0.94, 0.86, 1.00, 0.80, 0.97, 0.83, 0.91, 0.78,
                0.95, 0.82]
    r2_outer = _ngon_points_explicit((0.0, 0.0), r2_radii,
                                    math.radians(18))
    r2_inner = _ngon_points_explicit(
        (0.0, 0.0), [r * 0.72 for r in r2_radii], math.radians(18))
    add_ring("boss_ring_2", r2_outer, r2_inner, 0.30, 0.10,
             material=MAT_PLATE)

    r3_radii = [0.60, 0.52, 0.64, 0.50, 0.61, 0.49, 0.58, 0.53]
    r3_outer = _ngon_points_explicit((0.0, 0.0), r3_radii,
                                    math.radians(28))
    r3_inner = _ngon_points_explicit(
        (0.0, 0.0), [r * 0.65 for r in r3_radii], math.radians(28))
    add_ring("boss_ring_3", r3_outer, r3_inner, 0.40, 0.10,
             material=MAT_PLATE)

    spire_specs = [
        (math.radians(22), 1.38, 0.24, 0.14, 0.15),
        (math.radians(103), 1.52, 0.22, 0.13, 0.32),
        (math.radians(172), 1.34, 0.25, 0.15, 0.50),
        (math.radians(247), 1.50, 0.23, 0.14, 0.70),
        (math.radians(321), 1.38, 0.24, 0.14, 0.90),
    ]
    for i, (ang, rad, r_low, r_high, roll) in enumerate(spire_specs):
        center = (math.cos(ang) * rad, math.sin(ang) * rad)
        add_stack(
            f"boss_spire_{i}", center,
            [(r_low, 0.22), (r_high, 0.28)],
            0.20, sides=6, rotations=[roll, roll + 0.35],
            material=MAT_PLATE,
        )
    bastions = [
        ((1.04, 0.95), 0.40, 0.30, 0.45),
        ((-0.58, 1.10), 0.32, 0.36, 0.10),
        ((-1.14, -0.54), 0.38, 0.28, -0.30),
        ((0.84, -1.14), 0.35, 0.34, 0.65),
    ]
    for i, (pos, sx, sy, ang) in enumerate(bastions):
        add_box(f"boss_bastion_{i}", pos, (sx, sy), angle=ang,
                z0=0.20, depth=0.14, material=MAT_PLATE)
    for i, ang in enumerate((math.radians(75), math.radians(190),
                             math.radians(310))):
        center = (math.cos(ang) * 0.82, math.sin(ang) * 0.82)
        add_box(f"boss_strut_{i}", center, (0.90, 0.09), angle=ang,
                z0=0.32, depth=0.06, material=MAT_DETAIL)

    add_ring(
        "boss_core_socket",
        _ngon_points_explicit((0.0, 0.0), [0.38] * 10, 0.05),
        _ngon_points_explicit((0.0, 0.0), [0.24] * 10, 0.05),
        0.50, 0.06, material=MAT_CORE,
    )
    add_stack(
        "boss_core", (0.0, 0.0),
        [(0.22, 0.10), (0.14, 0.10)],
        0.52, sides=8, rotations=[0.12, 0.48], material=MAT_CORE,
    )
    for i, ang in enumerate((math.radians(15), math.radians(100),
                             math.radians(200), math.radians(290))):
        center = (math.cos(ang) * 0.47, math.sin(ang) * 0.47)
        add_box(f"boss_core_prong_{i}", center, (0.27, 0.055),
                angle=ang, z0=0.48, depth=0.06, material=MAT_DETAIL)


MODEL_BUILDERS = {
    "player_ship": build_player_ship,
    "enemy_square": build_enemy_square,
    "enemy_tri": build_enemy_tri,
    "enemy_penta": build_enemy_penta,
    "enemy_gunner": build_enemy_gunner,
    "enemy_orbiter": build_enemy_orbiter,
    "enemy_splitter": build_enemy_splitter,
    "enemy_layer": build_enemy_layer,
    "enemy_weaver": build_enemy_weaver,
    "enemy_shielder": build_enemy_shielder,
    "enemy_bomber": build_enemy_bomber,
    "boss": build_boss,
}


# ---------------------------------------------------------------------------
# Feature-edge extraction / polyline tracing
# ---------------------------------------------------------------------------

def _collect_feature_data(objects):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    raw_segments = []
    all_vertices = []
    triangle_total = 0
    vertex_total = 0
    for obj in objects:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        if mesh is None:
            continue
        try:
            matrix = eval_obj.matrix_world
            bm = bmesh.new()
            bm.from_mesh(mesh)
            bm.verts.ensure_lookup_table()
            bm.edges.ensure_lookup_table()
            triangle_total += sum(max(0, len(f.verts) - 2) for f in bm.faces)
            vertex_total += len(bm.verts)
            for vert in bm.verts:
                co = matrix @ vert.co
                all_vertices.append((co.x, co.y))
            for edge in bm.edges:
                feature = False
                link_count = len(edge.link_faces)
                if link_count != 2:
                    feature = True
                if not edge.smooth:
                    feature = True
                if link_count == 2:
                    n1 = edge.link_faces[0].normal
                    n2 = edge.link_faces[1].normal
                    try:
                        if n1.angle(n2) > FEATURE_ANGLE + 1e-6:
                            feature = True
                    except ValueError:
                        feature = True
                if not feature:
                    continue
                p1 = matrix @ edge.verts[0].co
                p2 = matrix @ edge.verts[1].co
                if math.hypot(p2.x - p1.x, p2.y - p1.y) < 1e-6:
                    continue
                raw_segments.append(((p1.x, p1.y), (p2.x, p2.y)))
            bm.free()
        finally:
            eval_obj.to_mesh_clear()
    return raw_segments, all_vertices, triangle_total, vertex_total


def _simplify_path(points, closed):
    pts = []
    for p in points:
        p = (float(p[0]), float(p[1]))
        if not pts or math.hypot(p[0] - pts[-1][0], p[1] - pts[-1][1]) > 1e-9:
            pts.append(p)
    if closed and len(pts) > 1:
        if math.hypot(pts[0][0] - pts[-1][0], pts[0][1] - pts[-1][1]) < 1e-8:
            pts.pop()
    if len(pts) < (3 if closed else 2):
        return pts

    changed = True
    while changed:
        changed = False
        if closed:
            if len(pts) <= 3:
                break
            remove_idx = None
            for i in range(len(pts)):
                prev = pts[(i - 1) % len(pts)]
                cur = pts[i]
                nxt = pts[(i + 1) % len(pts)]
                if _dist_point_to_segment(cur, prev, nxt) <= SIMPLIFY_DISTANCE:
                    remove_idx = i
                    break
            if remove_idx is not None:
                pts.pop(remove_idx)
                changed = True
        else:
            if len(pts) <= 2:
                break
            remove_idx = None
            for i in range(1, len(pts) - 1):
                if _dist_point_to_segment(pts[i], pts[i - 1], pts[i + 1]) \
                        <= SIMPLIFY_DISTANCE:
                    remove_idx = i
                    break
            if remove_idx is not None:
                pts.pop(remove_idx)
                changed = True
    return pts


def _path_signature(points, closed):
    rounded = [(round(x, 5), round(y, 5)) for x, y in points]
    if closed and rounded:
        best = None
        n = len(rounded)
        variants = [rounded]
        variants.append(list(reversed(rounded)))
        for base in variants:
            for shift in range(n):
                seq = tuple(base[shift:] + base[:shift])
                if best is None or seq < best:
                    best = seq
        return ("C", best)
    seq = tuple(rounded)
    rev = tuple(reversed(rounded))
    return ("O", min(seq, rev))


def _trace_paths(segments):
    coord = {}
    adjacency = {}
    edge_set = set()

    def snap(p):
        return (round(p[0], 5), round(p[1], 5))

    def ekey(a, b):
        return (a, b) if a <= b else (b, a)

    for a, b in segments:
        ka, kb = snap(a), snap(b)
        if ka == kb:
            continue
        length = math.hypot(ka[0] - kb[0], ka[1] - kb[1])
        if length < MIN_SEGMENT_2D:
            continue
        coord[ka] = (float(ka[0]), float(ka[1]))
        coord[kb] = (float(kb[0]), float(kb[1]))
        adjacency.setdefault(ka, set()).add(kb)
        adjacency.setdefault(kb, set()).add(ka)
        edge_set.add(ekey(ka, kb))

    used = set()
    raw_paths = []

    # Open chains first, rooted at endpoints / branches.
    for start in sorted(adjacency):
        if len(adjacency[start]) == 2:
            continue
        for nbr in sorted(adjacency[start]):
            edge = ekey(start, nbr)
            if edge in used:
                continue
            used.add(edge)
            path = [start, nbr]
            prev, cur = start, nbr
            while cur != start and len(adjacency.get(cur, ())) == 2:
                options = [n for n in sorted(adjacency[cur]) if n != prev]
                if not options:
                    break
                nxt = options[0]
                edge = ekey(cur, nxt)
                if edge in used:
                    break
                used.add(edge)
                prev, cur = cur, nxt
                path.append(cur)
            closed = len(path) > 2 and path[0] == path[-1]
            if closed:
                path = path[:-1]
            raw_paths.append(([coord[k] for k in path], closed))

    # Remaining edges are simple degree-2 cycles.
    for start in sorted(adjacency):
        for nbr in sorted(adjacency[start]):
            edge = ekey(start, nbr)
            if edge in used:
                continue
            used.add(edge)
            path = [start, nbr]
            prev, cur = start, nbr
            while cur != start:
                options = [n for n in sorted(adjacency.get(cur, ()))
                           if n != prev]
                if not options:
                    break
                nxt = options[0]
                edge = ekey(cur, nxt)
                if edge in used:
                    break
                used.add(edge)
                prev, cur = cur, nxt
                path.append(cur)
            closed = len(path) > 2 and path[0] == path[-1]
            if closed:
                path = path[:-1]
            raw_paths.append(([coord[k] for k in path], closed))

    return raw_paths


def _build_model_data(objects):
    raw_segments, projected_verts, triangle_total, vertex_total = \
        _collect_feature_data(objects)
    if not projected_verts:
        raise RuntimeError("no evaluated vertices")

    minx = min(p[0] for p in projected_verts)
    maxx = max(p[0] for p in projected_verts)
    miny = min(p[1] for p in projected_verts)
    maxy = max(p[1] for p in projected_verts)
    cx = (minx + maxx) * 0.5
    cy = (miny + maxy) * 0.5
    extent = max(maxx - minx, maxy - miny)
    if extent <= 1e-9:
        raise RuntimeError("degenerate XY projection")
    scale = NORMALIZED_EXTENT / extent

    def norm(p):
        return ((p[0] - cx) * scale, (p[1] - cy) * scale)

    segments = [(norm(a), norm(b)) for a, b in raw_segments]
    vertices = [norm(p) for p in projected_verts]

    raw_paths = _trace_paths(segments)
    candidates = []
    seen = set()
    dropped_short = 0
    for pts, closed in raw_paths:
        pts = _simplify_path(pts, closed)
        if len(pts) < (3 if closed else 2):
            dropped_short += 1
            continue
        length = _path_length(pts, closed)
        if length < MIN_PATH_LENGTH:
            dropped_short += 1
            continue
        sig = _path_signature(pts, closed)
        if sig in seen:
            continue
        seen.add(sig)
        candidates.append((pts, closed, length))

    candidates.sort(key=lambda item: (-item[2], _path_signature(item[0], item[1])))
    loops = []
    loop_points = 0
    for pts, closed, length in candidates:
        stored_count = len(pts) + (1 if closed else 0)
        if len(loops) >= MAX_LOOPS:
            break
        if loops and loop_points + stored_count > MAX_POINTS:
            continue
        if not loops and loop_points + stored_count > MAX_POINTS:
            pts = pts[:MAX_POINTS - (1 if closed else 0)]
            stored_count = len(pts) + (1 if closed else 0)
            if len(pts) < (3 if closed else 2):
                continue
        loops.append((pts, closed))
        loop_points += stored_count

    hull = _convex_hull(vertices)
    if len(hull) < 3:
        raise RuntimeError("convex hull has fewer than 3 points")
    if not loops:
        print(f"WARNING: {CURRENT_MODEL_ID}: no feature loops; using hull fallback")
        loops = [(hull, True)]
        loop_points = len(hull) + 1

    encoded_loops = []
    for pts, closed in loops:
        out = [[round(x, 5), round(y, 5)] for x, y in pts]
        if closed:
            out.append(list(out[0]))
        encoded_loops.append(out)
    fill = [[round(x, 5), round(y, 5)] for x, y in hull]

    # Bounds are the normalized bounds of the evaluated model, which also
    # bounds the hull and every loop.
    bounds = [
        round(min(p[0] for p in vertices), 5),
        round(min(p[1] for p in vertices), 5),
        round(max(p[0] for p in vertices), 5),
        round(max(p[1] for p in vertices), 5),
    ]
    open_count = sum(1 for _, closed in loops if not closed)
    return {
        "loops": encoded_loops,
        "fill": fill,
        "bounds": bounds,
    }, {
        "loops": len(encoded_loops),
        "points": sum(len(loop) for loop in encoded_loops),
        "open": open_count,
        "closed": len(encoded_loops) - open_count,
        "dropped_short": dropped_short,
        "candidates": len(candidates),
        "triangles": triangle_total,
        "vertices": vertex_total,
    }


# ---------------------------------------------------------------------------
# Preview rendering
# ---------------------------------------------------------------------------

def _make_emission_material(name, color, strength=1.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    out.location = (260, 0)
    emission = tree.nodes.new("ShaderNodeEmission")
    emission.location = (0, 0)
    emission.inputs["Color"].default_value = (*color, 1.0)
    emission.inputs["Strength"].default_value = strength
    tree.links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def _clear_objects():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)


def _setup_render_scene(width, height, samples, transparent=False):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 60
    scene.render.film_transparent = transparent
    scene.render.use_file_extension = True
    scene.eevee.taa_render_samples = samples
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0

    world = bpy.data.worlds.get("GW_QA_World")
    if world is None:
        world = bpy.data.worlds.new("GW_QA_World")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is None:
        bg = world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.0012, 0.0022, 0.0045, 1.0)
    bg.inputs["Strength"].default_value = 1.0
    out = world.node_tree.nodes.get("World Output")
    if out is None:
        out = world.node_tree.nodes.new("ShaderNodeOutputWorld")
    world.node_tree.links.new(bg.outputs["Background"], out.inputs["Surface"])
    scene.world = world
    return scene


def _make_preview_camera():
    cam_data = bpy.data.cameras.new("QA_OrthoCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.30
    cam_data.clip_start = 0.01
    cam_data.clip_end = 20.0
    cam = bpy.data.objects.new("QA_OrthoCamera", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = (0.0, 0.0, 5.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.scene.camera = cam
    return cam


def _make_fill_object(name, fill, material):
    pts = fill
    if _signed_area(pts) < 0:
        pts = list(reversed(pts))
    verts = [(x, y, 0.0) for x, y in pts]
    faces = [list(range(len(pts)))]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _make_curve_object(name, loops, closed_flags, material):
    curve = bpy.data.curves.new(name, type="CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = 0.0048
    curve.bevel_resolution = 2
    for loop, is_closed in zip(loops, closed_flags):
        pts = list(loop)
        if is_closed and len(pts) >= 2:
            if math.hypot(pts[0][0] - pts[-1][0],
                          pts[0][1] - pts[-1][1]) < 1e-7:
                pts = pts[:-1]
        if len(pts) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(pts) - 1)
        for i, (x, y) in enumerate(pts):
            spline.points[i].co = (x, y, 0.018, 1.0)
        spline.use_cyclic_u = is_closed
    obj = bpy.data.objects.new(name, curve)
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def render_previews(model_data):
    _clear_objects()
    scene = _setup_render_scene(PREVIEW_SIZE, PREVIEW_SIZE, 16)
    _make_preview_camera()

    line_mat = _make_emission_material(
        "GW_QA_Line", (0.93, 0.985, 1.0), strength=1.0)
    fill_mats = {
        "player": _make_emission_material(
            "GW_QA_Fill_Player", (0.006, 0.017, 0.024), strength=1.0),
        "enemy": _make_emission_material(
            "GW_QA_Fill_Enemy", (0.016, 0.012, 0.024), strength=1.0),
        "boss": _make_emission_material(
            "GW_QA_Fill_Boss", (0.024, 0.006, 0.010), strength=1.0),
    }
    rendered = []
    for mid in MODEL_IDS:
        data = model_data[mid]["json"]
        category = "player" if mid == "player_ship" else (
            "boss" if mid == "boss" else "enemy")
        fill_obj = _make_fill_object(
            f"QA_Fill_{mid}", data["fill"], fill_mats[category])
        curve_obj = _make_curve_object(
            f"QA_Lines_{mid}", data["loops"],
            [loop[0] == loop[-1] and len(loop) >= 4 for loop in data["loops"]],
            line_mat,
        )
        bpy.context.view_layer.update()
        out_path = METRICS_DIR / f"blender_{mid}.png"
        scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        rendered.append(out_path)
        print(f"PREVIEW {mid}: {out_path.name}")
        bpy.data.objects.remove(curve_obj, do_unlink=True)
        bpy.data.objects.remove(fill_obj, do_unlink=True)
    return rendered


# ---------------------------------------------------------------------------
# Procedural nebula textures
# ---------------------------------------------------------------------------

def _node(nodes, node_type, name, location):
    node = nodes.new(node_type)
    node.name = name
    node.label = name
    node.location = location
    return node


def _ramp(nodes, name, location, stops, interp="LINEAR"):
    node = _node(nodes, "ShaderNodeValToRGB", name, location)
    elements = node.color_ramp.elements
    while len(elements) > len(stops):
        elements.remove(elements[-1])
    while len(elements) < len(stops):
        elements.new(0.5)
    for element, (pos, color) in zip(elements, stops):
        element.position = float(pos)
        element.color = (*color, 1.0)
    node.color_ramp.interpolation = interp
    return node


def _noise(nodes, name, location, scale, detail=8.0, roughness=0.6,
           distortion=0.0):
    node = _node(nodes, "ShaderNodeTexNoise", name, location)
    node.noise_dimensions = "3D"
    node.inputs["Scale"].default_value = float(scale)
    node.inputs["Detail"].default_value = float(detail)
    node.inputs["Roughness"].default_value = float(roughness)
    node.inputs["Lacunarity"].default_value = 2.0
    node.inputs["Distortion"].default_value = float(distortion)
    return node


def _voronoi(nodes, name, location, scale, feature="F1", randomness=1.0):
    node = _node(nodes, "ShaderNodeTexVoronoi", name, location)
    node.voronoi_dimensions = "3D"
    node.feature = feature
    node.distance = "EUCLIDEAN"
    node.inputs["Scale"].default_value = float(scale)
    node.inputs["Randomness"].default_value = float(randomness)
    return node


def _mapping(nodes, name, location, scale=(1.0, 1.0, 1.0),
             location_xyz=(0.0, 0.0, 0.0), rotation=(0.0, 0.0, 0.0)):
    node = _node(nodes, "ShaderNodeMapping", name, location)
    node.vector_type = "POINT"
    node.inputs["Location"].default_value = location_xyz
    node.inputs["Rotation"].default_value = rotation
    node.inputs["Scale"].default_value = scale
    return node


def _mix(nodes, name, location, blend_type, color1=None, color2=None):
    node = _node(nodes, "ShaderNodeMixRGB", name, location)
    node.blend_type = blend_type
    node.inputs[0].default_value = 1.0
    if color1 is not None:
        node.inputs[1].default_value = (*color1, 1.0)
    if color2 is not None:
        node.inputs[2].default_value = (*color2, 1.0)
    return node


def _texture_material(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = _node(tree.nodes, "ShaderNodeOutputMaterial", "Output", (1600, 0))
    emission = _node(tree.nodes, "ShaderNodeEmission", "Emission", (1360, 0))
    tree.links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat, tree.nodes, tree.links, emission


def _build_far_material():
    mat, nodes, links, emission = _texture_material("GW_Nebula_Far")
    tc = _node(nodes, "ShaderNodeTexCoord", "Coordinates", (-1400, 200))
    mapping = _mapping(nodes, "CloudMapping", (-1200, 200), (1.0, 1.0, 1.0),
                       (0.23, 0.41, 0.0), (0.0, 0.0, 0.11))
    links.new(tc.outputs["Generated"], mapping.inputs["Vector"])

    cloud = _noise(nodes, "FarCloudNoise", (-1000, 300), 6.4, 13.0, 0.66, 0.62)
    links.new(mapping.outputs["Vector"], cloud.inputs["Vector"])
    cloud_ramp = _ramp(
        nodes, "FarCloudRamp", (-760, 300),
        [
            (0.32, (0.0, 0.0, 0.0)),
            (0.42, (0.0007, 0.0030, 0.0080)),
            (0.49, (0.0012, 0.0100, 0.0180)),
            (0.56, (0.0015, 0.0220, 0.0280)),
            (0.64, (0.0100, 0.0140, 0.0420)),
            (0.74, (0.0250, 0.0280, 0.0700)),
            (0.86, (0.0420, 0.0550, 0.1050)),
            (1.0, (0.0650, 0.0850, 0.1500)),
        ],
        "EASE",
    )
    links.new(cloud.outputs["Fac"], cloud_ramp.inputs["Fac"])

    void_noise = _noise(nodes, "FarVoidNoise", (-1000, 20), 3.1, 6.0, 0.58, 0.28)
    links.new(mapping.outputs["Vector"], void_noise.inputs["Vector"])
    void_ramp = _ramp(
        nodes, "FarVoidRamp", (-760, 20),
        [
            (0.20, (0.0, 0.0, 0.0)),
            (0.32, (0.08, 0.08, 0.08)),
            (0.45, (0.38, 0.38, 0.38)),
            (0.56, (0.90, 0.90, 0.90)),
            (0.66, (1.0, 1.0, 1.0)),
            (1.0, (1.0, 1.0, 1.0)),
        ],
        "EASE",
    )
    links.new(void_noise.outputs["Fac"], void_ramp.inputs["Fac"])
    cloud_mask = _mix(nodes, "FarCloudMask", (-500, 220), "MULTIPLY")
    links.new(cloud_ramp.outputs["Color"], cloud_mask.inputs[1])
    links.new(void_ramp.outputs["Color"], cloud_mask.inputs[2])

    # Keep the far layer soft and cloudy; no cell-edge Voronoi here.
    fade = _mix(nodes, "FarFade", (-220, 60), "MULTIPLY",
                color2=(0.82, 0.88, 0.98))
    links.new(cloud_mask.outputs["Color"], fade.inputs[1])
    links.new(fade.outputs["Color"], emission.inputs["Color"])
    emission.inputs["Strength"].default_value = 1.0
    return mat


def _build_near_material():
    mat, nodes, links, emission = _texture_material("GW_Nebula_Near")
    tc = _node(nodes, "ShaderNodeTexCoord", "Coordinates", (-1600, 200))
    mapping = _mapping(nodes, "CloudMapping", (-1400, 200), (1.0, 1.0, 1.0),
                       (0.37, 0.19, 0.0), (-0.05, 0.02, 0.17))
    links.new(tc.outputs["Generated"], mapping.inputs["Vector"])

    cloud = _noise(nodes, "NearCloudNoise", (-1180, 360), 4.8, 14.0, 0.72, 0.95)
    links.new(mapping.outputs["Vector"], cloud.inputs["Vector"])
    cloud_ramp = _ramp(
        nodes, "NearCloudRamp", (-940, 360),
        [
            (0.39, (0.0, 0.0, 0.0)),
            (0.46, (0.0010, 0.0040, 0.0110)),
            (0.52, (0.0015, 0.0190, 0.0280)),
            (0.58, (0.0030, 0.0430, 0.0540)),
            (0.64, (0.0260, 0.0170, 0.0710)),
            (0.71, (0.0160, 0.0690, 0.1120)),
            (0.80, (0.0470, 0.0910, 0.1650)),
            (0.90, (0.0800, 0.1120, 0.2050)),
            (1.0, (0.1250, 0.1600, 0.2600)),
        ],
        "EASE",
    )
    links.new(cloud.outputs["Fac"], cloud_ramp.inputs["Fac"])

    void_noise = _noise(nodes, "NearVoidNoise", (-1180, 20), 3.1, 6.0, 0.55, 0.35)
    links.new(mapping.outputs["Vector"], void_noise.inputs["Vector"])
    void_ramp = _ramp(
        nodes, "NearVoidRamp", (-940, 20),
        [
            (0.28, (0.0, 0.0, 0.0)),
            (0.39, (0.02, 0.02, 0.02)),
            (0.49, (0.25, 0.25, 0.25)),
            (0.58, (0.80, 0.80, 0.80)),
            (0.66, (1.0, 1.0, 1.0)),
            (1.0, (1.0, 1.0, 1.0)),
        ],
        "EASE",
    )
    links.new(void_noise.outputs["Fac"], void_ramp.inputs["Fac"])
    cloud_mask = _mix(nodes, "NearCloudMask", (-680, 260), "MULTIPLY")
    links.new(cloud_ramp.outputs["Color"], cloud_mask.inputs[1])
    links.new(void_ramp.outputs["Color"], cloud_mask.inputs[2])

    wisp = _noise(nodes, "NearWispNoise", (-1180, -260), 11.5, 9.0, 0.66, 0.55)
    links.new(mapping.outputs["Vector"], wisp.inputs["Vector"])
    wisp_ramp = _ramp(
        nodes, "NearWispRamp", (-940, -260),
        [
            (0.43, (0.0, 0.0, 0.0)),
            (0.50, (0.0015, 0.0090, 0.0140)),
            (0.57, (0.0040, 0.0370, 0.0480)),
            (0.65, (0.0180, 0.0800, 0.1100)),
            (0.76, (0.0500, 0.0900, 0.1650)),
            (0.88, (0.0900, 0.1200, 0.2200)),
            (1.0, (0.1400, 0.1700, 0.2800)),
        ],
        "EASE",
    )
    links.new(wisp.outputs["Fac"], wisp_ramp.inputs["Fac"])
    wisp_mask = _mix(nodes, "NearWispMask", (-680, -180), "MULTIPLY")
    links.new(wisp_ramp.outputs["Color"], wisp_mask.inputs[1])
    links.new(void_ramp.outputs["Color"], wisp_mask.inputs[2])

    # Star specks: two Voronoi F1 cell scales + noise density masks.
    star_a = _voronoi(nodes, "StarSmallVoronoi", (-1180, -900), 125.0,
                      "F1", 1.0)
    links.new(tc.outputs["Generated"], star_a.inputs["Vector"])
    star_a_mask = _ramp(
        nodes, "StarSmallMask", (-940, -900),
        [(0.0, (1.0, 1.0, 1.0)), (0.038, (0.0, 0.0, 0.0))],
        "CONSTANT",
    )
    links.new(star_a.outputs["Distance"], star_a_mask.inputs["Fac"])
    star_density = _noise(nodes, "StarDensityNoise", (-1180, -1140),
                          4.0, 4.0, 0.6, 0.0)
    links.new(tc.outputs["Generated"], star_density.inputs["Vector"])
    star_density_ramp = _ramp(
        nodes, "StarDensityRamp", (-940, -1140),
        [
            (0.28, (0.0, 0.0, 0.0)),
            (0.40, (0.22, 0.22, 0.22)),
            (0.53, (0.70, 0.70, 0.70)),
            (0.66, (1.0, 1.0, 1.0)),
            (1.0, (1.0, 1.0, 1.0)),
        ],
        "EASE",
    )
    links.new(star_density.outputs["Fac"], star_density_ramp.inputs["Fac"])
    small_stars = _mix(nodes, "SmallStarsDensity", (-680, -900), "MULTIPLY")
    links.new(star_a_mask.outputs["Color"], small_stars.inputs[1])
    links.new(star_density_ramp.outputs["Color"], small_stars.inputs[2])

    star_b = _voronoi(nodes, "StarLargeVoronoi", (-1180, -1420), 34.0,
                      "F1", 1.0)
    links.new(tc.outputs["Generated"], star_b.inputs["Vector"])
    star_b_mask = _ramp(
        nodes, "StarLargeMask", (-940, -1420),
        [(0.0, (1.0, 1.0, 1.0)), (0.018, (0.0, 0.0, 0.0))],
        "CONSTANT",
    )
    links.new(star_b.outputs["Distance"], star_b_mask.inputs["Fac"])
    large_stars = _mix(nodes, "LargeStarsDensity", (-680, -1420), "MULTIPLY")
    links.new(star_b_mask.outputs["Color"], large_stars.inputs[1])
    links.new(star_density_ramp.outputs["Color"], large_stars.inputs[2])

    star_sum = _mix(nodes, "StarSum", (-440, -1120), "ADD")
    links.new(small_stars.outputs["Color"], star_sum.inputs[1])
    links.new(large_stars.outputs["Color"], star_sum.inputs[2])
    star_tint = _mix(nodes, "StarTint", (-220, -1120), "MULTIPLY",
                     color2=(0.80, 0.94, 1.0))
    links.new(star_sum.outputs["Color"], star_tint.inputs[1])

    nebula = _mix(nodes, "NearNebulaCombine", (-440, 40), "ADD")
    links.new(cloud_mask.outputs["Color"], nebula.inputs[1])
    links.new(wisp_mask.outputs["Color"], nebula.inputs[2])

    final_mix = _mix(nodes, "FinalStarsAdd", (120, -100), "ADD")
    links.new(nebula.outputs["Color"], final_mix.inputs[1])
    links.new(star_tint.outputs["Color"], final_mix.inputs[2])
    links.new(final_mix.outputs["Color"], emission.inputs["Color"])
    emission.inputs["Strength"].default_value = 1.0
    return mat


def _build_starfield_material():
    mat, nodes, links, emission = _texture_material("GW_Starfield")
    tc = _node(nodes, "ShaderNodeTexCoord", "Coordinates", (-1400, 200))

    # A whisper of navy dust keeps the layer from feeling like a debug grid.
    dust = _noise(nodes, "DustNoise", (-1100, 380), 6.5, 7.0, 0.58, 0.25)
    links.new(tc.outputs["Generated"], dust.inputs["Vector"])
    dust_ramp = _ramp(
        nodes, "DustRamp", (-860, 380),
        [
            (0.30, (0.0, 0.0, 0.0)),
            (0.46, (0.0010, 0.0030, 0.0080)),
            (0.60, (0.0020, 0.0090, 0.0150)),
            (0.74, (0.0080, 0.0060, 0.0220)),
            (1.0, (0.0200, 0.0250, 0.0500)),
        ],
        "EASE",
    )
    links.new(dust.outputs["Fac"], dust_ramp.inputs["Fac"])
    dust_mask = _noise(nodes, "DustVoidNoise", (-1100, 100), 3.1, 4.0,
                       0.55, 0.20)
    links.new(tc.outputs["Generated"], dust_mask.inputs["Vector"])
    dust_mask_ramp = _ramp(
        nodes, "DustVoidRamp", (-860, 100),
        [
            (0.30, (0.0, 0.0, 0.0)),
            (0.43, (0.10, 0.10, 0.10)),
            (0.58, (0.60, 0.60, 0.60)),
            (0.70, (1.0, 1.0, 1.0)),
            (1.0, (1.0, 1.0, 1.0)),
        ],
        "EASE",
    )
    links.new(dust_mask.outputs["Fac"], dust_mask_ramp.inputs["Fac"])
    dust_mix = _mix(nodes, "DustMasked", (-600, 300), "MULTIPLY")
    links.new(dust_ramp.outputs["Color"], dust_mix.inputs[1])
    links.new(dust_mask_ramp.outputs["Color"], dust_mix.inputs[2])

    small = _voronoi(nodes, "StarsSmallVoronoi", (-1100, -240), 160.0,
                     "F1", 1.0)
    links.new(tc.outputs["Generated"], small.inputs["Vector"])
    small_ramp = _ramp(
        nodes, "StarsSmallRamp", (-860, -240),
        [(0.0, (1.0, 1.0, 1.0)), (0.028, (0.0, 0.0, 0.0))],
        "CONSTANT",
    )
    links.new(small.outputs["Distance"], small_ramp.inputs["Fac"])

    large = _voronoi(nodes, "StarsLargeVoronoi", (-1100, -560), 34.0,
                     "F1", 1.0)
    links.new(tc.outputs["Generated"], large.inputs["Vector"])
    large_ramp = _ramp(
        nodes, "StarsLargeRamp", (-860, -560),
        [(0.0, (1.0, 1.0, 1.0)), (0.011, (0.0, 0.0, 0.0))],
        "CONSTANT",
    )
    links.new(large.outputs["Distance"], large_ramp.inputs["Fac"])

    density = _noise(nodes, "StarDensity", (-1100, -860), 3.2, 3.0, 0.55, 0.0)
    links.new(tc.outputs["Generated"], density.inputs["Vector"])
    density_ramp = _ramp(
        nodes, "StarDensityRamp", (-860, -860),
        [
            (0.25, (0.0, 0.0, 0.0)),
            (0.40, (0.15, 0.15, 0.15)),
            (0.55, (0.65, 0.65, 0.65)),
            (0.68, (1.0, 1.0, 1.0)),
            (1.0, (1.0, 1.0, 1.0)),
        ],
        "EASE",
    )
    links.new(density.outputs["Fac"], density_ramp.inputs["Fac"])

    small_mask = _mix(nodes, "StarsSmallDensity", (-600, -240), "MULTIPLY")
    links.new(small_ramp.outputs["Color"], small_mask.inputs[1])
    links.new(density_ramp.outputs["Color"], small_mask.inputs[2])
    large_mask = _mix(nodes, "StarsLargeDensity", (-600, -560), "MULTIPLY")
    links.new(large_ramp.outputs["Color"], large_mask.inputs[1])
    links.new(density_ramp.outputs["Color"], large_mask.inputs[2])
    star_sum = _mix(nodes, "StarsSum", (-360, -400), "ADD")
    links.new(small_mask.outputs["Color"], star_sum.inputs[1])
    links.new(large_mask.outputs["Color"], star_sum.inputs[2])
    star_tint = _mix(nodes, "StarsTint", (-140, -400), "MULTIPLY",
                     color2=(0.86, 0.96, 1.0))
    links.new(star_sum.outputs["Color"], star_tint.inputs[1])

    combine = _mix(nodes, "StarfieldCombine", (120, 100), "ADD")
    links.new(dust_mix.outputs["Color"], combine.inputs[1])
    links.new(star_tint.outputs["Color"], combine.inputs[2])
    links.new(combine.outputs["Color"], emission.inputs["Color"])
    emission.inputs["Strength"].default_value = 1.0
    return mat


def _new_plane_material_scene(material, width, height, samples):
    _clear_objects()
    scene = _setup_render_scene(width, height, samples)

    mesh = bpy.data.meshes.new("GW_TexturePlaneMesh")
    plane_w, plane_h = 40.0, 22.5
    verts = [
        (-plane_w * 0.5, -plane_h * 0.5, 0.0),
        (plane_w * 0.5, -plane_h * 0.5, 0.0),
        (plane_w * 0.5, plane_h * 0.5, 0.0),
        (-plane_w * 0.5, plane_h * 0.5, 0.0),
    ]
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    mesh.update()
    obj = bpy.data.objects.new("GW_TexturePlane", mesh)
    obj.data.materials.append(material)
    scene.collection.objects.link(obj)

    cam_data = bpy.data.cameras.new("GW_TextureCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 20.0
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.clip_start = 0.01
    cam_data.clip_end = 50.0
    cam = bpy.data.objects.new("GW_TextureCamera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0.0, 0.0, 10.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    scene.camera = cam
    return scene


def render_textures():
    outputs = []
    texture_jobs = [
        ("nebula_far", _build_far_material()),
        ("nebula_near", _build_near_material()),
        ("starfield", _build_starfield_material()),
    ]
    for stem, material in texture_jobs:
        scene = _new_plane_material_scene(material, TEXTURE_W, TEXTURE_H, 32)
        out_path = GEN_DIR / f"{stem}.png"
        scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        outputs.append(out_path)
        print(f"TEXTURE {stem}: {out_path.name}")
    return outputs


# ---------------------------------------------------------------------------
# Verification / main
# ---------------------------------------------------------------------------

def _png_size(path):
    with open(path, "rb") as handle:
        header = handle.read(24)
    if header[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a PNG")
    return struct.unpack(">II", header[16:24])


def _validate_outputs(model_data):
    if not JSON_PATH.exists():
        raise RuntimeError("model_edges.json was not written")
    with open(JSON_PATH, "r", encoding="utf-8") as handle:
        payload = json.load(handle)
    if payload.get("version") != 1:
        raise RuntimeError("bad JSON version")
    models = payload.get("models", {})
    missing = [mid for mid in MODEL_IDS if mid not in models]
    if missing:
        raise RuntimeError(f"missing model ids: {missing}")
    for mid in MODEL_IDS:
        entry = models[mid]
        if not entry.get("loops"):
            raise RuntimeError(f"{mid}: empty loops")
        if not entry.get("fill") or len(entry["fill"]) < 3:
            raise RuntimeError(f"{mid}: empty/short fill")
        for loop in entry["loops"]:
            if len(loop) < 2:
                raise RuntimeError(f"{mid}: degenerate loop")
            for point in loop:
                if len(point) != 2 or not all(
                        math.isfinite(float(v)) for v in point):
                    raise RuntimeError(f"{mid}: invalid point {point}")
        if len(entry["loops"]) > MAX_LOOPS:
            raise RuntimeError(f"{mid}: loop cap exceeded")
        total_points = sum(len(loop) for loop in entry["loops"])
        if total_points > MAX_POINTS:
            raise RuntimeError(f"{mid}: point cap exceeded")
    for stem in ("nebula_far", "nebula_near", "starfield"):
        path = GEN_DIR / f"{stem}.png"
        if not path.exists():
            raise RuntimeError(f"missing texture {path.name}")
        if _png_size(path) != (TEXTURE_W, TEXTURE_H):
            raise RuntimeError(f"{path.name}: wrong dimensions {_png_size(path)}")
    for mid in MODEL_IDS:
        path = METRICS_DIR / f"blender_{mid}.png"
        if not path.exists():
            raise RuntimeError(f"missing preview {path.name}")
        if _png_size(path) != (PREVIEW_SIZE, PREVIEW_SIZE):
            raise RuntimeError(f"{path.name}: wrong dimensions {_png_size(path)}")


def main():
    global MODEL_ROOT, CURRENT_COLLECTION, CURRENT_OBJECTS, CURRENT_MODEL_ID

    GEN_DIR.mkdir(parents=True, exist_ok=True)
    METRICS_DIR.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    _init_materials()

    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    MODEL_ROOT = bpy.data.collections.new("GW_MODELS")
    scene.collection.children.link(MODEL_ROOT)

    model_data = {}
    model_collections = {}
    for mid in MODEL_IDS:
        collection = bpy.data.collections.new(f"MODEL_{mid}")
        MODEL_ROOT.children.link(collection)
        CURRENT_COLLECTION = collection
        CURRENT_OBJECTS = []
        CURRENT_MODEL_ID = mid
        model_collections[mid] = collection
        MODEL_BUILDERS[mid]()
        # 病毒批次：purge 掉旧内构后，统一补一个发光"细胞核"双环。
        # 核半径按 traced hull 的短边比例取值，保证任何外形里都居中可读。
        if _virus_purge_active() and traced_hull(mid) is not None:
            fill = traced_hull(mid)
            xs = [p[0] for p in fill]
            ys = [p[1] for p in fill]
            half = min(max(xs) - min(xs), max(ys) - min(ys)) * 0.5
            # 核环按轮廓质心放置，不按原点。异形剪影（tri 箭头镖、
            # weaver S 形、orbiter 环刃）的质心明显偏离原点，核环放原点
            # 会挂在翅膀上而不是身体里。
            cx = sum(xs) / len(xs)
            cy = sum(ys) / len(ys)
            r_core = max(half * 0.46, 0.14)
            _ngon = _ngon_points_explicit
            add_ring(f"virus_core_{mid}",
                     _ngon((cx, cy), [r_core] * 12, 0.15),
                     _ngon((cx, cy), [r_core * 0.62] * 12, 0.15),
                     0.16, 0.035, material=MAT_CORE, force=True)
            add_ring(f"virus_inner_{mid}",
                     _ngon((cx, cy), [r_core * 0.40] * 10, 0.3),
                     _ngon((cx, cy), [r_core * 0.16] * 10, 0.3),
                     0.16, 0.05, material=MAT_CORE, force=True)
        data, stats = _build_model_data(CURRENT_OBJECTS)
        model_data[mid] = {"json": data, "stats": stats}
        print(
            f"MODEL {mid:16s} loops={stats['loops']:2d} "
            f"points={stats['points']:4d} open={stats['open']} "
            f"tris={stats['triangles']:4d} src_verts={stats['vertices']:4d} "
            f"bounds={data['bounds']}"
        )
        if not CURRENT_OBJECTS:
            raise RuntimeError(f"{mid}: builder created no objects")

    payload = {
        "version": 1,
        "generated": date.today().isoformat(),
        "models": {mid: model_data[mid]["json"] for mid in MODEL_IDS},
    }
    with open(JSON_PATH, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, indent=2)
        handle.write("\n")

    # Save the authored mesh library before the QA scene is rebuilt.
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    print(f"SAVED {BLEND_PATH}")

    render_previews(model_data)
    render_textures()
    _validate_outputs(model_data)

    totals_loops = sum(model_data[mid]["stats"]["loops"] for mid in MODEL_IDS)
    totals_points = sum(model_data[mid]["stats"]["points"] for mid in MODEL_IDS)
    totals_open = sum(model_data[mid]["stats"]["open"] for mid in MODEL_IDS)
    print("")
    print("=" * 72)
    print("GEOMETRY WAR BLENDER LIBRARY - COMPLETE")
    print(f"models:      {len(MODEL_IDS)}")
    print(f"loops:       {totals_loops} (open paths: {totals_open})")
    print(f"points:      {totals_points}")
    print(f"json:        {JSON_PATH} ({JSON_PATH.stat().st_size} bytes)")
    print(f"blend:       {BLEND_PATH} ({BLEND_PATH.stat().st_size} bytes)")
    for stem in ("nebula_far", "nebula_near", "starfield"):
        path = GEN_DIR / f"{stem}.png"
        print(f"texture:     {path} ({_png_size(path)[0]}x{_png_size(path)[1]}, "
              f"{path.stat().st_size} bytes)")
    for mid in MODEL_IDS:
        path = METRICS_DIR / f"blender_{mid}.png"
        print(f"preview:     {path} ({path.stat().st_size} bytes)")
    print("=" * 72)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        traceback.print_exc()
        sys.stdout.flush()
        sys.stderr.flush()
        # Blender can return 0 after an unhandled -P exception. Force failure
        # so automation never mistakes a partial asset run for success.
        os._exit(1)
