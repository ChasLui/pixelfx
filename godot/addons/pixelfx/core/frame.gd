extends RefCounted

var w := 0
var h := 0
var ox := 0
var oy := 0
var color := PackedInt32Array()
var light := PackedInt32Array()
var light_x0 := PackedInt32Array()
var light_x1 := PackedInt32Array()
var light_y0 := 0
var light_y1 := -1
var has_light := false
var painter = null

func _init(width: int, height: int, x := 0, y := 0) -> void:
	w = width
	h = height
	ox = x
	oy = y
	color.resize(w * h)
	light.resize(w * h)
	light_x0.resize(h)
	light_x0.fill(w)
	light_x1.resize(h)
	light_x1.fill(-1)
	light_y0 = h
	light_y1 = -1
