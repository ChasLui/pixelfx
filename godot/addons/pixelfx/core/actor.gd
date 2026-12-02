extends RefCounted

const COLOR = preload("res://addons/pixelfx/core/color.gd")

const HERO := [
	"....kkkkk...",
	"..kkhhhhhk..",
	".khhhhhhhhk.",
	".khhhhhhhhhk",
	".khhssssshhk",
	".khsessesshk",
	".khsessesshk",
	"..ksssssssk.",
	"...kkSSSkk..",
	"..kttttttk..",
	".kttTttTttk.",
	".ksttTTttsk.",
	".kstttttttk.",
	"..kbbbbbbk..",
	"..kppkkppk..",
	"..kppk.kppk.",
	"..kppk.kppk.",
	"..koook.kook",
	"..kkkkk.kkkk",
]

const HERO_PAL := {
	k = "#17121f", h = "#7a4128", s = "#f3c49d", S = "#c98b6c", e = "#17121f",
	t = "#5f6f94", T = "#46536f", b = "#8a5a32", p = "#38334a", o = "#6a4030",
	H = "#a35d34", w = "#ffffff", m = "#a3564a", g = "#e8c060", L = "#7f90b6", O = "#8f5a3f", P = "#4b4560",
	c = "#f53cd1", C = "#ff8fe6", D = "#a31f8a",
}

const DUMMY_PAL := {
	k = "#0e0c14", A = "#e4e6ec", B = "#b6b9c3", C = "#868995", D = "#5c5e6a", E = "#6e707c", F = "#4b4d58", G = "#34353f", J = "#2a2b33", m = "#f53cd1",
}

const HERO2 := [
	"...........kkk..........",
	"..........kAABk.........",
	".........kAAABJk........",
	".........kABBJJk........",
	".........kBBBJCDk.......",
	".........kBCJDDDk.......",
	".........kkJJJDk........",
	".......kkkkABBJCkk......",
	"......kAABCJBCCCkDk.....",
	"......kABBCJCCCmDkDk....",
	"......kBBCDDJCDDDkDk....",
	"......kABCDJDDDDDkk.....",
	".....kAABDkDDDDJkk......",
	".....kABCDkDDJJGkk......",
	".....kABCkJJJGGGkk......",
	"....kJJCDkFFFGGGk.......",
	"....kAJJDkJJJGGGk.......",
	"....kJCJJkABBJGGk.......",
	".....kJCCkBBCDJJJk......",
	".....kCCCJBBCDJJDk......",
	".....kCCCDJCCDkJDDk.....",
	"......kCDDJBCDkDDDk.....",
	".......kDJJJCDkDDDkk....",
	".......kJBCJCDkDDDkk....",
	".......kBDJBCDkCDDkk....",
	"........kJJBCDkCDDk.....",
	"........kBBBCDkCCDDk....",
	"........kBBBCDkCCDDk....",
	".........kBBCDkJDDDk....",
	"........kBJJJJkCJJJk....",
	"........kBBCCDkCCDDk....",
	"........kBBCDDkCDDk.....",
	"........kBBCDkCCDDk.....",
	"........kBCCDkCCDDk.....",
	"........kBCDDkCDDDk.....",
	".......kJBCJkkkDJkkkk...",
	".......kAJJAAAAkCCCCCk..",
	"........kkkkkkkkkkkkk...",
]

static var MASKS := {}
static var SPRITES := { 1: HERO, 2: HERO2 }
static var PIXELS := {}

static func _static_init() -> void:
	MASKS[1] = _mask_of(HERO)
	MASKS[2] = _mask_of(HERO2)
	PIXELS[1] = _pixels_of(HERO, HERO_PAL)
	PIXELS[2] = _pixels_of(HERO2, DUMMY_PAL)

static func _mask_of(rows: Array) -> Dictionary:
	var h := rows.size()
	var w: int = rows[0].length()
	var data := PackedByteArray()
	data.resize(w * h)
	for y in h:
		var r: String = rows[y]
		for x in r.length():
			if r[x] != ".":
				data[y * w + x] = 1
	return { w = w, h = h, data = data }

static func _pixels_of(rows: Array, pal: Dictionary) -> PackedInt32Array:
	var w: int = rows[0].length()
	var data := PackedInt32Array()
	data.resize(w * rows.size())
	for y in rows.size():
		var r: String = rows[y]
		for x in r.length():
			data[y * w + x] = 0 if r[x] == "." else COLOR.hex(pal[r[x]])
	return data

static func stock_actor(k := 1) -> Dictionary:
	var k2 := 2 if k == 2 else 1
	var m: Dictionary = MASKS[k2]
	var x := -int(floor(m.w / 2.0))
	var y: int = -m.h
	var a := { mask = m, pixels = PIXELS[k2], x = x, y = y, w = m.w, h = m.h, k = k2, head = [0, y], chest = [0, -26 if k2 == 2 else y + 11] }
	if k2 == 2:
		a.eyes = [[13, 3], [15, 3]]
	return a

static func draw_actor(p, actor: Dictionary = {}, a := 1.0) -> void:
	if actor.is_empty():
		actor = stock_actor()
	var k2: int = actor.k
	if a > 0:
		p.sprite(SPRITES[k2], DUMMY_PAL if k2 == 2 else HERO_PAL, actor.x, actor.y, { a = a })

static func actor_alpha_of(mod, t: float, o: Dictionary) -> float:
	if mod != null and REFS.has_method_named(mod, "actor_alpha"):
		return mod.actor_alpha(t, o)
	return 1.0

const REFS = preload("res://addons/pixelfx/core/refs.gd")
