extends RefCounted

const FONTS_PATH := "res://addons/pixelfx/core/fonts.json"

static var FONTS := {}

static func _static_init() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(FONTS_PATH))
	if data == null:
		push_error("pixelfx: cannot parse %s" % FONTS_PATH)
		return
	for kind in data:
		var glyphs := {}
		for ch in data[kind].glyphs:
			glyphs[ch] = { w = data[kind].glyphs[ch].w, rows = data[kind].glyphs[ch].rows }
		FONTS[kind] = { h = data[kind].h, space = data[kind].space, gap = data[kind].gap, glyphs = glyphs }

static func glyph_of(ch: String, font: String):
	var F: Dictionary = FONTS[font]
	return F.glyphs.get(ch, F.glyphs.get(ch.to_upper()))

static func text_width(s: String, font := "mini") -> int:
	var F: Dictionary = FONTS[font]
	var w := 0
	for i in s.length():
		var g = glyph_of(s[i], font)
		w += ((g.w if g else F.space) + F.gap)
	return maxi(0, w - F.gap)

static func raster_text(s: String, font: String, plot: Callable) -> void:
	var F: Dictionary = FONTS[font]
	var x := 0
	for i in s.length():
		var g = glyph_of(s[i], font)
		if g == null:
			x += F.space + F.gap
			continue
		for r in F.h:
			for c in g.w:
				if g.rows[r][c]:
					plot.call(x + c, r)
		x += g.w + F.gap
