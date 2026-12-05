extends SceneTree

const PX = preload("res://addons/pixelfx/core/fx.gd")
const ACTOR = preload("res://addons/pixelfx/core/actor.gd")
const LIB = preload("res://addons/pixelfx/core/library.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")

const OUT_DIR := "/tmp/pfx-gd"

static func is_screen(meta: Dictionary) -> bool:
	var w: int = meta.size[0]
	var h: int = meta.size[1]
	return w >= 320 and abs(float(w) / h - 16.0 / 9.0) < 0.05

static func edge_fade(f, E := 8) -> void:
	if not f.has_light:
		return
	var w: int = f.w
	var h: int = f.h
	var L: PackedInt32Array = f.light
	var lx0: PackedInt32Array = f.light_x0
	var lx1: PackedInt32Array = f.light_x1
	var ly0: int = maxi(0, f.light_y0)
	var ly1: int = mini(h - 1, f.light_y1)
	for y in range(ly0, ly1 + 1):
		var rx0 := lx0[y]
		var rx1 := lx1[y]
		if rx0 > rx1:
			continue
		var ey: int = mini(y, h - 1 - y)
		var x: int = maxi(0, rx0)
		var x_end: int = mini(w - 1, rx1)
		while x <= x_end:
			var e: int = mini(mini(ey, x), w - 1 - x)
			if e >= E:
				x = w - E
				continue
			var i := y * w + x
			var l := L[i]
			if (l & 0xffffff) == 0:
				x += 1
				continue
			var u := (e + 0.5) / E
			var k := u * u * (3.0 - 2.0 * u)
			L[i] = (l & 0xff000000) | (int(round((l & 255) * k)) | (int(round(((l >> 8) & 255) * k)) << 8) | (int(round(((l >> 16) & 255) * k)) << 16))
			x += 1

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = []
	var png := false
	var extra := {}
	var ci := 0
	while ci < args.size():
		var a: String = args[ci]
		if a == "--png":
			png = true
		elif a == "--opts":
			ci += 1
			var parsed = JSON.parse_string(args[ci]) if ci < args.size() else null
			if parsed is Dictionary:
				extra = parsed
		else:
			ids.append(a)
		ci += 1
	if ids.is_empty():
		printerr("usage: godot -s res://verify_effect.gd -- <id...> [--png] [--opts JSON]")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var rendered := 0
	var failures := 0
	for id in ids:
		var mod = LIB.script_of(id)
		if mod == null:
			printerr("MISSING %s" % id)
			failures += 1
			continue
		var m: Dictionary = mod.META
		var w: int = m.size[0]
		var h: int = m.size[1]
		var fps: float = m.get("fps", 30.0)
		var n := maxi(1, int(floor(m.duration * fps + 0.5)) + (0 if m.get("loop", false) else 1))
		var dir: String = OUT_DIR + "/" + id
		DirAccess.make_dir_recursive_absolute(dir)
		var opts: Dictionary = { x = m.origin[0], y = m.origin[1] }
		opts.merge(extra, true)
		var fx = PX.create_fx(mod, opts)
		var frame = PX.create_frame(w, h)
		var staged = PX.create_frame(w, h)
		var shown: bool = int(m.get("actor", 0)) > 0
		var fade: bool = not is_screen(m)
		var bytes := PackedByteArray()
		bytes.resize(w * h * 4)
		var sbytes := PackedByteArray()
		sbytes.resize(w * h * 4)
		var meta := { id = id, w = w, h = h, fps = fps, n = n, actor = shown }
		var fm := FileAccess.open(dir + "/meta.json", FileAccess.WRITE)
		fm.store_string(JSON.stringify(meta))
		fm.close()
		for i in n:
			if i > 0:
				fx.update(1.0 / fps)
			PX.clear_frame(frame)
			fx.draw(frame)
			if fade:
				edge_fade(frame)
			PX.composite(frame, bytes, null)
			var fa := FileAccess.open(dir + "/%04d.rgba" % i, FileAccess.WRITE)
			fa.store_buffer(bytes)
			fa.close()
			if shown:
				PX.clear_frame(staged)
				fx.draw(staged, "back")
				var duration: float = float(m.get("duration", 1.0))
				var tt: float = fposmod(fx.t, duration) if m.get("loop", false) else minf(fx.t, duration)
				var actor_o = fx.options.get("actor")
				if actor_o == null:
					actor_o = ACTOR.stock_actor(2 if int(m["actor"]) == 2 else 1)
				ACTOR.draw_actor(PX.painter_for(staged).place(fx.options.get("x", 0.0), fx.options.get("y", 0.0), bool(fx.options.get("flip", false))), actor_o, ACTOR.actor_alpha_of(mod, tt, fx.options))
				fx.draw(staged, "front")
				if fade:
					edge_fade(staged)
				PX.composite(staged, sbytes, null)
				var sa := FileAccess.open(dir + "/%04d.actor.rgba" % i, FileAccess.WRITE)
				sa.store_buffer(sbytes)
				sa.close()
			if png:
				var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
				img.save_png(dir + "/%04d.png" % i)
			rendered += 1
		print("OK %s %d frames" % [id, n])
	print("DONE rendered=%d failures=%d" % [rendered, failures])
	quit(1 if failures > 0 else 0)
