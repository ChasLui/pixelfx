extends RefCounted

static func has_method_named(obj, name: String) -> bool:
	var s = obj if obj is Script else obj.get_script()
	if s == null:
		return false
	for m in s.get_script_method_list():
		if m.name == name:
			return true
	return false
