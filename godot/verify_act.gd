extends SceneTree

const ACT = preload("res://addons/pixelfx/core/act.gd")
const LIB = preload("res://addons/pixelfx/core/library.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 8:
		printerr("usage: godot -s res://verify_act.gd -- <id> <w> <h> <X> <Y> <fps> <max> <dir>")
		quit(2)
		return
	var id: String = args[0]
	var w := int(args[1])
	var h := int(args[2])
	var ox := float(args[3])
	var oy := float(args[4])
	var fps := float(args[5])
	var max_frames := int(args[6])
	var dir: String = args[7]
	var mod = LIB.script_of(id)
	if mod == null:
		printerr("MISSING %s" % id)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	ACT.act_bounds(mod)
	var act = ACT.create_act(mod, { x = ox, y = oy })
	var frame = PX.create_frame(w, h)
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	var shakes: Array = []
	var n := 0
	while true:
		PX.clear_frame(frame)
		act.draw(frame, { body = true, target = true })
		var sh: Array = act.shake()
		shakes.append([int(sh[0]), int(sh[1])])
		PX.composite(frame, bytes, null)
		var fa := FileAccess.open(dir + "/%04d.rgba" % n, FileAccess.WRITE)
		fa.store_buffer(bytes)
		fa.close()
		n += 1
		if n > max_frames or act.done():
			break
		act.update(1.0 / fps)
	var fm := FileAccess.open(dir + "/meta.json", FileAccess.WRITE)
	fm.store_string(JSON.stringify({ w = w, h = h, n = n, shakes = shakes }))
	fm.close()
	print("OK %s %d frames" % [id, n])
	quit(0)
