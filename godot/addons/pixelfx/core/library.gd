extends RefCounted

const FX_DIR := "res://addons/pixelfx/fx"

static var _ids: Array = []
static var _meta := {}
static var _scripts := {}

static func ids() -> Array:
	_scan()
	return _ids

static func has(id: String) -> bool:
	_scan()
	return _meta.has(id) or _scripts.has(id) or _find(id)

static func script_of(id: String):
	_scan()
	if _scripts.has(id):
		return _scripts[id]
	var path := FX_DIR + "/" + id + ".gd"
	if not ResourceLoader.exists(path):
		return null
	var s = load(path)
	if s == null or not (s is GDScript) or not s.can_instantiate():
		push_warning("pixelfx: %s does not compile" % path)
		return null
	_scripts[id] = s
	return s

static func _find(id: String) -> bool:
	var s = script_of(id)
	return s != null

static func meta_of(id: String) -> Dictionary:
	_scan()
	if _meta.has(id):
		return _meta[id]
	var s = script_of(id)
	var m: Dictionary = s.META if s != null else {}
	_meta[id] = m
	return m

static func _scan() -> void:
	if not _ids.is_empty():
		return
	var root := DirAccess.open(FX_DIR)
	if root == null:
		push_warning("pixelfx: missing %s" % FX_DIR)
		return
	for cat in root.get_directories():
		var sub := DirAccess.open(FX_DIR + "/" + cat)
		if sub == null:
			continue
		for f in sub.get_files():
			var name := f.trim_suffix(".remap") if f.ends_with(".remap") else f
			if name.ends_with(".gd") and not name.begins_with("_"):
				_ids.append(cat + "/" + name.get_basename())
	_ids.sort()
