extends RefCounted

var w := 0
var h := 0
var ox := 0
var oy := 0
var color := PackedInt64Array()
var light := PackedInt64Array()
var painter = null

func _init(width: int, height: int, x := 0, y := 0) -> void:
	w = width
	h = height
	ox = x
	oy = y
	color.resize(w * h)
	light.resize(w * h)
