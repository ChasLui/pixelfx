extends RefCounted

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")
const FX_DIR := "res://addons/pixelfx3d/fx"

static var _scanned := false
static var _ids: Array[String] = []
static var _index_by_id: Dictionary = {}
static var _scripts: Dictionary = {}
static var _meta: Dictionary = {}
static var _spec: Dictionary = {}
static var _bytecode: Dictionary = {}
static var _categories: Array[String] = []
static var _by_cat: Dictionary = {}

static func reload() -> void:
	_scanned = false
	_ids.clear()
	_index_by_id.clear()
	_scripts.clear()
	_meta.clear()
	_spec.clear()
	_bytecode.clear()
	_categories.clear()
	_by_cat.clear()
	_scan()

static func ids() -> Array[String]:
	_scan()
	return _ids

static func categories() -> Array[String]:
	_scan()
	return _categories

static func ids_in_category(cat: String) -> Array[String]:
	_scan()
	var list: Array[String] = []
	if _by_cat.has(cat):
		for item in _by_cat[cat]:
			list.append(str(item))
	return list

static func has(id: String) -> bool:
	_scan()
	return _index_by_id.has(id)

static func recipe_index_of(id: String) -> int:
	_scan()
	return int(_index_by_id.get(id, -1))

static func id_of_index(idx: int) -> String:
	_scan()
	if idx < 0 or idx >= _ids.size():
		return ""
	return _ids[idx]

static func script_of(id: String) -> GDScript:
	_scan()
	if _scripts.has(id):
		return _scripts[id]
	var path := FX_DIR + "/" + id + ".gd"
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res == null or not (res is GDScript):
		push_warning("pixelfx3d: %s is not a valid GDScript" % path)
		return null
	var s: GDScript = res
	if not s.can_instantiate():
		push_warning("pixelfx3d: %s does not compile" % path)
		return null
	_scripts[id] = s
	return s

static func meta_of(id: String) -> Dictionary:
	_scan()
	if _meta.has(id):
		return _meta[id]
	var s := script_of(id)
	var m: Dictionary = {}
	if s != null:
		var cmap := s.get_script_constant_map()
		if cmap.has("META") and cmap["META"] is Dictionary:
			m = cmap["META"]
	_meta[id] = m
	return m

static func spec_of(id: String) -> Dictionary:
	_scan()
	if _spec.has(id):
		return _spec[id]
	var s := script_of(id)
	var sp: Dictionary = {}
	if s != null:
		var has_spec := false
		for minfo in s.get_script_method_list():
			if str(minfo.get("name", "")) == "spec":
				has_spec = true
				break
		if has_spec:
			var out = s.call("spec")
			if out is Dictionary:
				sp = out
	_spec[id] = sp
	return sp

static func bytecode_of(id: String) -> PackedFloat32Array:
	_scan()
	if _bytecode.has(id):
		return _bytecode[id]
	var m := meta_of(id)
	var sp := spec_of(id)
	var bc := SCHEMA.compile(m, sp)
	_bytecode[id] = bc
	return bc

static func _scan() -> void:
	if _scanned:
		return
	_scanned = true
	var root := DirAccess.open(FX_DIR)
	if root == null:
		return
	var cats: Array[String] = []
	for cat in root.get_directories():
		if cat.begins_with(".") or cat.begins_with("_"):
			continue
		cats.append(cat)
	cats.sort()
	for cat in cats:
		var sub := DirAccess.open(FX_DIR + "/" + cat)
		if sub == null:
			continue
		var cat_ids: Array[String] = []
		var seen: Dictionary = {}
		for f in sub.get_files():
			var fname := f.trim_suffix(".remap") if f.ends_with(".remap") else f
			if fname.ends_with(".gd") and not fname.begins_with("_"):
				var effect_id := cat + "/" + fname.get_basename()
				if not seen.has(effect_id):
					seen[effect_id] = true
					cat_ids.append(effect_id)
		cat_ids.sort()
		if not cat_ids.is_empty():
			_categories.append(cat)
			_by_cat[cat] = cat_ids
			for eid in cat_ids:
				_ids.append(eid)
	_ids.sort()
	for i in _ids.size():
		_index_by_id[_ids[i]] = i
