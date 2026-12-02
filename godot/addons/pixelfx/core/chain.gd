extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")

static func chain(cues: Array, o: Dictionary = {}) -> ChainInst:
	return ChainInst.new(cues, o)

static func shift_keys(keys: Array, dt: float, opts: Dictionary = {}) -> Array:
	var dx = opts.get("dx", 0)
	var over := opts.duplicate()
	over.erase("dx")
	var out: Array = []
	for key in keys:
		var pose: Dictionary = key[1]
		var merged: Dictionary = pose.duplicate()
		for k in over:
			merged[k] = over[k]
		var x0 = pose.get("x")
		merged["x"] = (0.0 if x0 == null else x0) + dx
		out.append([key[0] + dt, merged, key[2] if key.size() > 2 else null])
	return out

static func shift_hits(hits: Array, dt: float) -> Array:
	var out: Array = []
	for h in hits:
		var moved: Dictionary = h.duplicate()
		var t0 = h.get("t")
		moved["t"] = (0.0 if t0 == null else t0) + dt
		out.append(moved)
	return out

class ChainInst extends RefCounted:
	const PX = preload("res://addons/pixelfx/core/fx.gd")

	var cues: Array = []
	var t := 0.0

	func _init(list: Array, o: Dictionary = {}) -> void:
		var base = o.get("seed")
		if base == null:
			base = 1
		for i in list.size():
			var cue: Dictionary = list[i]
			var opts := {}
			for k in cue:
				opts[k] = cue[k]
			for k in ["fx", "t", "until", "x", "y", "flip"]:
				opts.erase(k)
			opts["seed"] = float(base) + i
			var until = cue.get("until")
			cues.append({
				fx = cue["fx"],
				t = 0.0 if cue.get("t") == null else cue["t"],
				until = INF if until == null else until,
				x = 0.0 if cue.get("x") == null else cue["x"],
				y = 0.0 if cue.get("y") == null else cue["y"],
				flip = bool(cue.get("flip", false)),
				opts = opts,
				inst = null,
				over = false,
			})

	func at(v, at_t: float):
		return v.call(at_t) if v is Callable else v

	func each(p, layer: String) -> void:
		var frame = p.frame
		var tx = p.tx
		var ty = p.ty
		var sign: float = p.fx
		var cs = p.cs
		var sn = p.sn
		var fade = p.fade
		var light_k = p.lightK
		for c in cues:
			if c["inst"] == null or c["over"]:
				continue
			c["inst"].options["x"] = tx + sign * float(at(c["x"], t))
			c["inst"].options["y"] = ty + float(at(c["y"], t))
			c["inst"].options["flip"] = (sign < 0.0) != c["flip"]
			c["inst"].draw(frame, layer)
		p.tx = tx
		p.ty = ty
		p.fx = sign
		p.cs = cs
		p.sn = sn
		p.fade = fade
		p.lightK = light_k

	func update(dt: float, _o = null) -> void:
		t += dt
		for c in cues:
			if c["over"] or t < float(c["t"]):
				continue
			if c["inst"] == null:
				c["inst"] = PX.create_fx(c["fx"], c["opts"])
			else:
				c["inst"].update(dt)
			var meta: Dictionary = c["fx"].META
			if t >= float(c["until"]) or (c["inst"].done() and not bool(meta.get("loop", false))):
				c["over"] = true

	func draw_back(p, _t = 0.0, _o = null) -> void:
		each(p, "back")

	func draw(p, _t = 0.0, _o = null) -> void:
		each(p, "front")
