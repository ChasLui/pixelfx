extends RefCounted

static var _cache := {}

static func has_method_named(obj, name: String) -> bool:
	var s = obj if obj is Script else obj.get_script()
	if s == null:
		return false
	var per = _cache.get(s)
	if per == null:
		per = {}
		_cache[s] = per
	if per.has(name):
		return per[name]
	var found := false
	for m in s.get_script_method_list():
		if m.name == name:
			found = true
			break
	per[name] = found
	return found
