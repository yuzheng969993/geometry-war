class_name AssetGeometry
extends RefCounted

# ---------------------------------------------------------------------------
# Blender-authored 2D line-art geometry.
#
# `assets/generated/model_edges.json` is produced by tools/blender/gen_library_assets.py:
#   { "models": { id: { "loops": [[[x,y],...]], "fill": [[x,y],...], "bounds": [...] } } }
# Coordinates are normalized to roughly [-1, 1] (max extent 2.0). The game scales
# them by the entity radius at runtime, so the final rendering is still live code
# (Line2D/ModelArt), not a baked sprite.
# ---------------------------------------------------------------------------

const PATH := "res://assets/generated/model_edges.json"

static var _loaded := false
static var _models: Dictionary = {}
static var _loops: Dictionary = {}
static var _fills: Dictionary = {}


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	var m = parsed.get("models", {})
	if m is Dictionary:
		_models = m


static func has(id: String) -> bool:
	_ensure()
	return _models.has(id)


static func ids() -> Array:
	_ensure()
	return _models.keys()


static func bounds(id: String) -> Rect2:
	_ensure()
	if not _models.has(id):
		return Rect2(-1, -1, 2, 2)
	var b = _models[id].get("bounds", [-1, -1, 1, 1])
	if b is Array and b.size() >= 4:
		return Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]),
				float(b[3]) - float(b[1]))
	return Rect2(-1, -1, 2, 2)


static func loops(id: String) -> Array:
	_ensure()
	if _loops.has(id):
		return _loops[id]
	var out: Array = []
	if not _models.has(id):
		return out
	var raw = _models[id].get("loops", [])
	if raw is Array:
		for loop in raw:
			if loop is Array and loop.size() >= 2:
				var pts := PackedVector2Array()
				for p in loop:
					if p is Array and p.size() >= 2:
						pts.append(Vector2(float(p[0]), float(p[1])))
				if pts.size() >= 2:
					out.append(pts)
	_loops[id] = out
	return out


static func fill(id: String) -> PackedVector2Array:
	_ensure()
	if _fills.has(id):
		return _fills[id]
	var pts := PackedVector2Array()
	if not _models.has(id):
		return pts
	var raw = _models[id].get("fill", [])
	if raw is Array:
		for p in raw:
			if p is Array and p.size() >= 2:
				pts.append(Vector2(float(p[0]), float(p[1])))
	_fills[id] = pts
	return pts
