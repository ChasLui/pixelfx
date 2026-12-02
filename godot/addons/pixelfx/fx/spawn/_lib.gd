const M = preload("res://addons/pixelfx/core/math.gd")

static func body_of(actor: Dictionary, pal: Array) -> Body:
	return Body.new(actor, pal)

static func rim_of(body) -> Array:
	var out := []
	for my in range(-1, body.h + 1):
		for mx in range(-1, body.w + 1):
			if not body.on(mx, my) and (body.on(mx - 1, my) or body.on(mx + 1, my) or body.on(mx, my - 1) or body.on(mx, my + 1)):
				out.append({ x = body.x + mx, y = body.y + my, mx = mx, my = my })
	return out

class Body extends RefCounted:
	const M = preload("res://addons/pixelfx/core/math.gd")

	var list: Array = []
	var w := 0
	var h := 0
	var x := 0
	var y := 0
	var mask: Dictionary
	var cells := []

	func _init(actor: Dictionary, pal: Array) -> void:
		mask = actor.mask
		var px = actor.pixels
		w = mask.w
		h = mask.h
		x = actor.x
		y = actor.y
		cells.resize(w * h)
		cells.fill(null)
		for my in h:
			for mx in w:
				if not on(mx, my):
					continue
				var own := 0
				if px != null:
					own = px[my * w + mx]
				var col: int
				if own != 0:
					col = own
				else:
					var idx: int = maxi(1, mini(pal.size() - 2, int(M.jround((pal.size() - 2) * (0.85 - (float(my) / h) * 0.5)))))
					col = pal[idx]
				var b := { x = actor.x + mx, y = actor.y + my, mx = mx, my = my, c = col, edge = not on(mx - 1, my) or not on(mx + 1, my) or not on(mx, my - 1) or not on(mx, my + 1) }
				list.append(b)
				cells[my * w + mx] = b

	func on(mx: int, my: int) -> bool:
		return mx >= 0 and my >= 0 and mx < w and my < h and mask.data[my * w + mx] != 0

	func cell(mx: int, my: int):
		return cells[my * w + mx] if on(mx, my) else null
