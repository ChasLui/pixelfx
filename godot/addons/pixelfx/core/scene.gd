extends RefCounted

const COLOR = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const BACKDROPS := ["dark", "ground", "sky", "light", "black"]

static var _bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static func backdrop(kind: String, w: int, h: int, ground_y := -1) -> PackedInt64Array:
	var out := PackedInt64Array()
	out.resize(w * h)
	if kind == "light":
		out.fill(COLOR.hex("#ebe8f0"))
		return out
	if kind == "black":
		out.fill(COLOR.hex("#000000"))
		return out
	var sky: int = COLOR.hex("#15131d")
	var sky_top: int = COLOR.hex("#0d0b14")
	var sky_low: int = COLOR.hex("#221d33")
	var floor_edge: int = COLOR.hex("#4a4263")
	var floor: int = COLOR.hex("#2b2639")
	var floor_dark: int = COLOR.hex("#211d2d")
	var mortar: int = COLOR.hex("#1a1724")
	var gy0 := h if ground_y < 0 else ground_y
	for y in h:
		for x in w:
			var c := sky
			if kind == "sky":
				var t := y / maxf(1.0, h - 1.0)
				var step := int((t * 5.0 + _bayer[((y & 3) << 2) | (x & 3)] / 16.0))
				c = COLOR.mix(sky_top, sky_low, minf(1.0, step / 4.0))
				var r := RNG.rand(x, y, 77)
				if r > 0.994:
					c = COLOR.mix(c, COLOR.hex("#cfc8ff"), 0.35 + (r - 0.994) * 90.0)
			if kind == "ground" and y >= gy0:
				var gy := y - gy0
				if gy == 0:
					c = floor_edge
				else:
					var row := int(floor((gy - 1) / 5.0))
					var off := 6 if row % 2 else 0
					var m := ((gy - 1) % 5 == 4) or ((x + off) % 12 == 0)
					c = mortar if m else (floor if gy < 3 else floor_dark)
			out[y * w + x] = c
	return out
