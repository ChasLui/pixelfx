extends Node2D

const PLAYER = preload("res://addons/pixelfx/player.gd")
const ACT_PLAYER = preload("res://addons/pixelfx/act_player.gd")
const LIB = preload("res://addons/pixelfx/core/library.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const SCENE = preload("res://addons/pixelfx/core/scene.gd")
const ACT = preload("res://addons/pixelfx/core/act.gd")
const CLIP = preload("res://addons/pixelfx/core/clip_cache.gd")

const PIXEL_SCALE := 2.0
const GAP := 18.0
const ROW_WIDTH := 1500.0
const LABEL_H := 18.0

var _camera: Camera2D
var _drag := false
var _cam_pos_goal := Vector2(ROW_WIDTH / 2.0, 300.0)
var _cam_zoom_goal := 1.0
var _cam_vel := Vector2.ZERO
var _tiles: Array = []
var _viewer_ids: Array = []
var _viewer_at := 0
var _viewer_player = null
var _viewer_label: Label
var _viewer_bg: Sprite2D
var _stage_w := 0
var _stage_h := 0
var _stage_y := 0.0
var _stage_fit := 1.0
var _viewer_wait := 0.0
var _viewer_replay := 0.0
var _viewer_once := false
var _viewer_actor := true
var _viewer_playing := true
var _viewer_speed := 1.0
var _viewer_flip := false
var _viewer_seed := 0
var _viewer_palette := PackedStringArray()
var _viewer_backdrop := ""
var _is_web := false
var _js_win = null
var _js_fetch = null
var _cmd_seq := 0
var _viewer_acted := false
var _viewer_fps := 30.0
var _viewer_step_acc := 0.0
var _viewer_need_render := false
var _rec_clip = null
var _rec_shakes: Array = []
var _rec_key := ""
var _rec_want := 0
var _rec_bytes := 0
var _live_clip_cache: Dictionary = {}
var _live_clip_order: Array[String] = []
var _sheets_ok := false
var _sheets_disabled := false
var _bg_solid_cache: Dictionary = {}
var _bg_tex_cache: Dictionary = {}
var _bg_tex_order: Array[String] = []
var _sheet_id := ""
var _sheet_suffix := ""
var _sheet_meta: Dictionary = {}
var _sheet_clip = null
var _sheet_chunks: Array = []
var _sheet_ci := 0
var _sheet_shakes: Array = []
var _sheet_player = null
var _sheet_serial := 0
var _sheet_active := false
var _sheet_cb := Callable()

func _ready() -> void:
	_is_web = OS.has_feature("web")
	if _is_web:
		_js_win = JavaScriptBridge.get_interface("window")
	var query := _query()
	var ids: Array = LIB.ids()
	var only := _fx_param(query)
	if not only.is_empty():
		ids = ids.filter(func(id: String) -> bool: return only.has(id))
	if _is_web:
		_viewer_once = query.has("once")
		_viewer_actor = query.get("actor", "1") != "0"
		_viewer_playing = query.get("playing", "1") != "0"
		_viewer_speed = float(query.get("speed", "1"))
		_viewer_flip = query.get("flip", "0") == "1"
		_viewer_seed = int(query.get("seed", "0"))
		if query.get("sheets", "") == "0":
			_sheets_disabled = true
		var name: String = query.get("palette", "")
		if COLOR.PAL.has(name):
			_viewer_palette = PackedStringArray(COLOR.PAL[name])
		_build_viewer(ids)
	else:
		_build_grid(ids)

func _build_grid(ids: Array) -> void:
	var x := 0.0
	var y := 0.0
	var row_h := 0.0
	var missing := []
	var layout: Array = []
	for id in ids:
		var m: Dictionary = LIB.meta_of(id)
		if m.is_empty():
			missing.append(id)
			continue
		var w: float = m.size[0] * PIXEL_SCALE
		var h: float = m.size[1] * PIXEL_SCALE
		if x > 0.0 and x + w > ROW_WIDTH:
			x = 0.0
			y += row_h + LABEL_H + GAP
			row_h = 0.0
		layout.append({ id = id, x = x, y = y, w = w, h = h, ox = m.origin[0], oy = m.origin[1] })
		row_h = maxf(row_h, h)
		x += w + GAP
	for t in layout:
		var label := Label.new()
		label.text = t.id
		label.position = Vector2(t.x, t.y + t.h + 2)
		add_child(label)
		var gate := VisibleOnScreenNotifier2D.new()
		gate.rect = Rect2(Vector2(t.x - 200.0, t.y - 200.0), Vector2(t.w + 400.0, t.h + 400.0))
		add_child(gate)
		_tiles.append({ id = t.id, x = t.x, y = t.y, ox = t.ox, oy = t.oy, player = null })
		var index := _tiles.size() - 1
		gate.screen_entered.connect(_spawn.bind(index))
		gate.screen_exited.connect(_despawn.bind(index))
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	_camera.position = Vector2(ROW_WIDTH / 2.0, 300)
	_cam_pos_goal = _camera.position
	_cam_zoom_goal = 1.0
	print("pixelfx demo: %d built of %d, %d missing" % [layout.size(), ids.size(), missing.size()])
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if layout.size() == ids.size() else 1)

func _spawn(index: int) -> void:
	var tile: Dictionary = _tiles[index]
	if tile.player != null:
		return
	var player = PLAYER.new()
	player.effect_id = tile.id
	player.pixel_scale = PIXEL_SCALE
	player.position = Vector2(tile.x + tile.ox, tile.y + tile.oy)
	add_child(player)
	tile.player = player

func _despawn(index: int) -> void:
	var tile: Dictionary = _tiles[index]
	if tile.player == null:
		return
	tile.player.queue_free()
	tile.player = null

func _build_viewer(ids: Array) -> void:
	_viewer_ids = ids
	_viewer_label = Label.new()
	_viewer_label.position = Vector2(16, 12)
	add_child(_viewer_label)
	print("pixelfx demo: viewer, %d effects" % ids.size())
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if not ids.is_empty() else 1)
		return
	_show_viewer()

func _show_viewer() -> void:
	if _viewer_player != null:
		_viewer_player.queue_free()
		_viewer_player = null
	_viewer_replay = 0.0
	_viewer_step_acc = 0.0
	_viewer_need_render = false
	var id: String = _viewer_ids[_viewer_at]
	var m: Dictionary = LIB.meta_of(id)
	var mod = LIB.script_of(id)
	var vp := get_viewport().get_visible_rect().size
	var acted: bool = not ACT.act_of(mod).is_empty() and _viewer_actor
	var aspect: float = vp.x / maxf(1.0, vp.y)
	var pad: float = 1.0 if is_screen(m) else 1.6
	var w: float = m.size[0]
	var h: float = m.size[1]
	var ox: float = m.origin[0]
	var oy: float = m.origin[1]
	var bottom: float = 0.0
	if acted:
		var b: Dictionary = ACT.act_bounds(mod)
		b.y1 = minf(b.y1, 22.0)
		w = b.x1 - b.x0
		h = b.y1 - b.y0
		ox = -b.x0
		oy = -b.y0
		bottom = b.y1
		pad = 1.1
	var stage_w := int(ceil(maxf(w * pad, h * pad * aspect)))
	var stage_h := int(ceil(stage_w / aspect))
	var left: float = floor((stage_w - w) / 2.0)
	var origin_y: float = maxf(oy + 2.0, stage_h - bottom - 2.0) if acted else float(int(floor((stage_h - h) / 2.0)) + oy)
	var top: float = origin_y - oy
	var fit: float = minf(vp.x / stage_w, vp.y / stage_h)
	_stage_w = stage_w
	_stage_h = stage_h
	_stage_y = origin_y
	_stage_fit = fit
	_build_backdrop()
	var player = (ACT_PLAYER if acted else PLAYER).new()
	player.effect_id = id
	if not acted:
		player.show_actor = _viewer_actor
	player.speed_scale = _viewer_speed
	player.playing = _viewer_playing
	if _viewer_flip:
		player.flip = true
	if _viewer_seed != 0:
		player.fx_seed = _viewer_seed
	if _viewer_palette.size() > 0:
		player.palette = _viewer_palette
	add_child(player)
	player.pixel_scale = fit
	var frame_pad := 6.0 if acted else 0.0
	player.position = Vector2(left - frame_pad, top - frame_pad) * fit + player.frame_offset()
	_viewer_player = player
	_viewer_acted = acted
	_viewer_fps = maxf(1.0, float(m.get("fps", 30.0)))
	_rec_clip = null
	_rec_shakes = []
	_rec_key = ""
	_rec_want = 0
	_rec_bytes = 0
	var ckey := _live_cache_key(id, acted)
	if _live_clip_cache.has(ckey):
		var cached: Dictionary = _live_clip_cache[ckey]
		player.apply_clip(cached.clip, cached.shakes)
		player.set_process(true)
	else:
		# Drive live software rasterization at native effect FPS (30 Hz) and passively capture
		# each rendered frame into a GPU clip so replays/loops run with zero CPU rasterization.
		player.set_process(false)
		_viewer_need_render = true
		_begin_passive_capture(ckey, m, acted, player)
		if _is_web and not _sheets_disabled:
			_load_sheet(id, acted, player)
	if _viewer_once:
		player.finished.connect(_replay_viewer)
	else:
		player.finished.connect(_next_viewer)
		_viewer_wait = maxf(float(m.get("duration", 1.0)), 0.6) + 0.5
	_viewer_label.text = "%d / %d   %s   %dx%d" % [_viewer_at + 1, _viewer_ids.size(), id, stage_w, stage_h]
	_viewer_label.visible = not _viewer_once

func _live_cache_key(id: String, acted: bool) -> String:
	return "%s|%d|%d|%d|%d|%s" % [id, 1 if acted else 0, 1 if _viewer_actor else 0, 1 if _viewer_flip else 0, _viewer_seed, ",".join(_viewer_palette)]

func _begin_passive_capture(ckey: String, m: Dictionary, acted: bool, player) -> void:
	if player == null or player._frame == null:
		return
	var loop: bool = bool(m.get("loop", false)) and not acted
	if not _viewer_once and not loop:
		return
	var fps: float = maxf(1.0, float(m.get("fps", 30.0)))
	var duration: float = float(m.get("duration", 1.0))
	var want := maxi(1, int(floor(duration * fps + 0.5))) if loop else 240
	var frame_bytes: int = player._frame.w * player._frame.h * 4
	if frame_bytes <= 0 or (loop and frame_bytes * want > (32 << 20)):
		return
	var clip = CLIP.sheet_start(want, fps, duration, loop)
	clip.done = false
	_rec_clip = clip
	_rec_shakes = []
	_rec_key = ckey
	_rec_want = want
	_rec_bytes = 0

func _finish_passive_capture(player, already_done: bool) -> void:
	if _rec_clip == null or _rec_clip.frames.is_empty():
		_rec_clip = null
		return
	var clip = _rec_clip
	var shakes := _rec_shakes
	var key := _rec_key
	_rec_clip = null
	_rec_shakes = []
	_rec_key = ""
	clip.total = clip.frames.size()
	clip.want = clip.total
	clip.done = true
	if _live_clip_cache.has(key):
		var old_idx := _live_clip_order.find(key)
		if old_idx >= 0:
			_live_clip_order.remove_at(old_idx)
	_live_clip_cache[key] = { clip = clip, shakes = shakes }
	_live_clip_order.append(key)
	while _live_clip_order.size() > 8:
		var evict: String = _live_clip_order.pop_front()
		_live_clip_cache.erase(evict)
	if player != null and is_instance_valid(player):
		player.apply_clip(clip, shakes)
		if already_done:
			player._clock = clip.duration
			player._shown = clip.frames.size() - 1
			player._done_emitted = true
			if clip.frames.size() > 0:
				player._sprite.texture = clip.frames[player._shown]
		player.set_process(true)

static func is_screen(m: Dictionary) -> bool:
	var size: Vector2i = m.size
	return size[0] >= 320 and abs(float(size[0]) / float(size[1]) - 16.0 / 9.0) < 0.05

func _solid_backdrop_texture(kind: String) -> ImageTexture:
	if _bg_solid_cache.has(kind):
		return _bg_solid_cache[kind]
	var col := Color8(0x15, 0x13, 0x1d, 255)
	if kind == "light":
		col = Color8(0xeb, 0xe8, 0xf0, 255)
	elif kind == "black":
		col = Color8(0x00, 0x00, 0x00, 255)
	var img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, col)
	var tex := ImageTexture.create_from_image(img)
	_bg_solid_cache[kind] = tex
	return tex

func _backdrop_texture(kind: String, w: int, h: int, ground: float) -> ImageTexture:
	var gy_int := h if ground < 0.0 else int(ceil(ground))
	var key := "%s|%d|%d|%d" % [kind, w, h, gy_int]
	if _bg_tex_cache.has(key):
		return _bg_tex_cache[key]
	var tex: ImageTexture
	if kind == "ground":
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color8(0x15, 0x13, 0x1d, 255))
		var gy0 := clampi(gy_int, 0, h)
		if gy0 < h:
			var strip_h := h - gy0
			var bytes := PackedByteArray()
			bytes.resize(w * strip_h * 4)
			for dy in strip_h:
				var y := gy0 + dy
				var gy := float(y) - ground
				var row_off := dy * w * 4
				if gy == 0.0:
					for x in w:
						var j := row_off + x * 4
						bytes[j] = 0x4a
						bytes[j + 1] = 0x42
						bytes[j + 2] = 0x63
						bytes[j + 3] = 255
				else:
					var row := int(floor((gy - 1.0) / 5.0))
					var off := 6 if row % 2 else 0
					var horiz_mortar := int(gy - 1.0) % 5 == 4
					var fr := 0x2b if gy < 3.0 else 0x21
					var fg := 0x26 if gy < 3.0 else 0x1d
					var fb := 0x39 if gy < 3.0 else 0x2d
					for x in w:
						var j := row_off + x * 4
						if horiz_mortar or ((x + off) % 12 == 0):
							bytes[j] = 0x1a
							bytes[j + 1] = 0x17
							bytes[j + 2] = 0x24
						else:
							bytes[j] = fr
							bytes[j + 1] = fg
							bytes[j + 2] = fb
						bytes[j + 3] = 255
			var strip := Image.create_from_data(w, strip_h, false, Image.FORMAT_RGBA8, bytes)
			img.blit_rect(strip, Rect2i(0, 0, w, strip_h), Vector2i(0, gy0))
		tex = ImageTexture.create_from_image(img)
	else:
		var buf: PackedInt64Array = SCENE.backdrop(kind, w, h, ground)
		var bytes := PackedByteArray()
		bytes.resize(w * h * 4)
		for i in buf.size():
			var c: int = buf[i]
			var j := i * 4
			bytes[j] = c & 255
			bytes[j + 1] = (c >> 8) & 255
			bytes[j + 2] = (c >> 16) & 255
			bytes[j + 3] = 255
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		tex = ImageTexture.create_from_image(img)
	_bg_tex_cache[key] = tex
	_bg_tex_order.append(key)
	while _bg_tex_order.size() > 16:
		var old_key: String = _bg_tex_order.pop_front()
		_bg_tex_cache.erase(old_key)
	return tex

func _build_backdrop() -> void:
	var kind: String = _viewer_backdrop if not _viewer_backdrop.is_empty() else str(LIB.meta_of(_viewer_ids[_viewer_at]).get("bg", "dark"))
	if kind == "none":
		if _viewer_bg != null:
			_viewer_bg.visible = false
		return
	if _viewer_bg == null:
		_viewer_bg = Sprite2D.new()
		_viewer_bg.centered = false
		_viewer_bg.z_index = -1
		_viewer_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_viewer_bg)
	_viewer_bg.visible = true
	if kind == "dark" or kind == "light" or kind == "black":
		_viewer_bg.texture = _solid_backdrop_texture(kind)
		_viewer_bg.scale = Vector2(_stage_w * _stage_fit, _stage_h * _stage_fit)
	else:
		_viewer_bg.texture = _backdrop_texture(kind, _stage_w, _stage_h, _stage_y)
		_viewer_bg.scale = Vector2(_stage_fit, _stage_fit)

func _load_sheet(id: String, acted: bool, player) -> void:
	_sheet_id = id
	_sheet_suffix = ".act" if acted else ""
	_sheet_meta = {}
	_sheet_clip = null
	_sheet_chunks = []
	_sheet_ci = 0
	_sheet_shakes = []
	_sheet_player = player
	_sheet_serial += 1
	_sheet_fetch(_sheet_url(".json"), _sheet_json)

func _sheet_url(ext: String) -> String:
	return "fx/%s%s%s" % [_sheet_id, _sheet_suffix, ext]

func _sheet_json(bytes: PackedByteArray) -> void:
	var parsed = JSON.parse_string(bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_sheet_fail()
		return
	_sheets_ok = true
	_sheet_meta = parsed
	var m: Dictionary = _sheet_meta
	var shakes: Array = []
	for pair in m.get("shakes", []):
		shakes.append(Vector2(float(pair[0]), float(pair[1])))
	_sheet_shakes = shakes
	if not m.has("chunks"):
		_sheet_clip = CLIP.sheet_start(int(m.get("n", 0)), float(m.get("fps", 30.0)), float(m.get("duration", 1.0)), bool(m.get("loop", false)))
		_sheet_chunks = [{ "f": 0, "n": int(m.get("n", 0)), "file": _sheet_id + _sheet_suffix + ".png" }]
		_sheet_ci = 0
		_sheet_next_chunk()
		return
	_sheet_clip = CLIP.sheet_start(int(m.get("n", 0)), float(m.get("fps", 30.0)), float(m.get("duration", 1.0)), bool(m.get("loop", false)))
	_sheet_chunks = []
	for i in m.get("chunks", []).size():
		var c: Dictionary = (m.get("chunks") as Array)[i]
		_sheet_chunks.append({ "f": int(c.get("f", 0)), "n": int(c.get("n", 0)), "file": str((m.get("files") as Array)[i]) })
	_sheet_ci = 0
	_sheet_next_chunk()

func _sheet_next_chunk() -> void:
	if _sheet_ci >= _sheet_chunks.size() or _sheet_player == null or not is_instance_valid(_sheet_player):
		_sheet_chunks = []
		_sheet_clip = null
		_sheet_player = null
		return
	var chunk: Dictionary = _sheet_chunks[_sheet_ci]
	_sheet_fetch("fx/" + str(chunk["file"]), _sheet_chunk)

func _sheet_chunk(bytes: PackedByteArray) -> void:
	if _sheet_player == null or not is_instance_valid(_sheet_player) or _sheet_clip == null:
		_sheet_chunks = []
		_sheet_clip = null
		_sheet_player = null
		return
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK:
		_sheet_chunks = []
		_sheet_fail()
		return
	var m: Dictionary = _sheet_meta
	_sheet_clip.add_sheet(image, int(m.get("w", 0)), int(m.get("h", 0)), int(m.get("cols", 1)), int((_sheet_chunks[_sheet_ci] as Dictionary)["n"]))
	if _sheet_ci == 0:
		_rec_clip = null
		_sheet_player.apply_clip(_sheet_clip, _sheet_shakes)
		_sheet_player.set_process(true)
	_sheet_ci += 1
	_sheet_next_chunk()

func _sheet_fetch(url: String, cb: Callable) -> void:
	_sheet_active = true
	_sheet_cb = cb
	var serial := _sheet_serial
	var src := """
(() => {
	const serial = %d, url = %s;
	const st = window.__pfxSheetFetch = {serial, done: false, b64: "", err: "", status: 0};
	fetch(url).then(r => {
		st.status = r.status;
		if (!r.ok) throw new Error("HTTP " + r.status);
		return r.arrayBuffer();
	}).then(buf => {
		if (window.__pfxSheetFetch !== st) return;
		const u = new Uint8Array(buf); let s = "";
		for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768));
		st.b64 = btoa(s);
		st.done = true;
	}).catch(e => {
		if (window.__pfxSheetFetch !== st) return;
		st.err = String(e);
		st.done = true;
	});
})()
""" % [serial, JSON.stringify(url)]
	JavaScriptBridge.eval(src)
	if _js_win != null:
		_js_fetch = _js_win.__pfxSheetFetch

func _sheet_poll() -> void:
	if not _sheet_active:
		return
	var is_done := false
	if _js_fetch != null:
		is_done = bool(_js_fetch.done)
	else:
		is_done = bool(JavaScriptBridge.eval("!!(window.__pfxSheetFetch && window.__pfxSheetFetch.done)"))
	if not is_done:
		return
	_sheet_active = false
	var err := ""
	var b64 := ""
	var status := 0
	if _js_fetch != null:
		err = str(_js_fetch.err) if _js_fetch.err != null else ""
		b64 = str(_js_fetch.b64) if _js_fetch.b64 != null else ""
		status = int(_js_fetch.status) if _js_fetch.status != null else 0
		_js_fetch = null
	else:
		var raw_err = JavaScriptBridge.eval("window.__pfxSheetFetch ? window.__pfxSheetFetch.err : ''")
		var raw_b64 = JavaScriptBridge.eval("window.__pfxSheetFetch ? window.__pfxSheetFetch.b64 : ''")
		var raw_st = JavaScriptBridge.eval("window.__pfxSheetFetch ? window.__pfxSheetFetch.status : 0")
		err = str(raw_err) if raw_err != null else ""
		b64 = str(raw_b64) if raw_b64 != null else ""
		status = int(raw_st) if raw_st != null else 0
	var cb := _sheet_cb
	_sheet_cb = Callable()
	if status == 404 and not _sheets_ok:
		_sheets_disabled = true
	if err != "" or b64 == "":
		_sheet_fail()
		return
	cb.call(Marshalls.base64_to_raw(b64))

func _sheet_fail() -> void:
	# Keep live 30 FPS playback instead of enabling synchronous 30 ms/frame clip caching stalls.
	_sheet_player = null
	_sheet_chunks = []
	_sheet_clip = null

func _replay_viewer() -> void:
	_viewer_replay = 0.4

func _next_viewer(step: int = 1) -> void:
	if _viewer_ids.is_empty() or _viewer_once:
		return
	_viewer_at = wrapi(_viewer_at + step, 0, _viewer_ids.size())
	_show_viewer()

func _query() -> Dictionary:
	if not _is_web:
		return {}
	var raw := ""
	if _js_win != null and _js_win.location != null:
		raw = str(_js_win.location.search)
	else:
		raw = str(JavaScriptBridge.eval("location.search", true))
	var query := {}
	for part in raw.trim_prefix("?").split("&", false):
		var pair := part.split("=", true, 1)
		if pair.size() == 2:
			query[pair[0]] = pair[1].uri_decode()
	return query

func _fx_param(query: Dictionary) -> Array:
	var value: String = query.get("fx", "")
	return Array(value.split(",")).filter(func(part: String) -> bool: return not part.is_empty())

func _poll_cmd() -> void:
	if not _is_web or _viewer_player == null:
		return
	var seq_int := 0
	if _js_win != null:
		var raw_seq = _js_win.pixelfxCmdSeq
		if raw_seq != null:
			seq_int = int(raw_seq)
	else:
		var seq = JavaScriptBridge.eval("window.pixelfxCmdSeq || 0", true)
		if seq != null:
			seq_int = int(seq)
	if seq_int == _cmd_seq:
		return
	_cmd_seq = seq_int
	var raw = JavaScriptBridge.eval("JSON.stringify(window.pixelfxCmd || null)", true)
	var cmd = JSON.parse_string(str(raw)) if raw != null else null
	if typeof(cmd) == TYPE_DICTIONARY:
		_apply_cmd(cmd)

func _apply_cmd(cmd: Dictionary) -> void:
	if cmd.has("fx"):
		var want_fx := str(cmd["fx"])
		if not want_fx.is_empty() and LIB.has(want_fx):
			if _viewer_ids.is_empty() or _viewer_ids[_viewer_at] != want_fx:
				var idx := _viewer_ids.find(want_fx)
				if idx < 0:
					_viewer_ids = [want_fx]
					_viewer_at = 0
				else:
					_viewer_at = idx
				if cmd.has("playing"):
					_viewer_playing = bool(cmd["playing"])
				if cmd.has("speed"):
					_viewer_speed = clampf(float(cmd["speed"]), 0.1, 4.0)
				if cmd.has("flip"):
					_viewer_flip = bool(cmd["flip"])
				if cmd.has("seed"):
					_viewer_seed = int(cmd["seed"])
				if cmd.has("palette"):
					_viewer_palette = PackedStringArray(cmd["palette"])
				if cmd.has("bg"):
					_viewer_backdrop = str(cmd["bg"])
				if cmd.has("actor"):
					_viewer_actor = bool(cmd["actor"])
				_show_viewer()
				return
	if cmd.has("playing"):
		_viewer_playing = bool(cmd["playing"])
	if cmd.has("speed"):
		_viewer_speed = clampf(float(cmd["speed"]), 0.1, 4.0)
	if cmd.has("flip"):
		_viewer_flip = bool(cmd["flip"])
	if cmd.has("seed"):
		_viewer_seed = int(cmd["seed"])
	if cmd.has("palette"):
		_viewer_palette = PackedStringArray(cmd["palette"])
	if cmd.has("bg"):
		var current: String = _viewer_backdrop if not _viewer_backdrop.is_empty() else str(LIB.meta_of(_viewer_ids[_viewer_at]).get("bg", "dark"))
		if str(cmd["bg"]) != current:
			_viewer_backdrop = str(cmd["bg"])
			_build_backdrop()
	if cmd.has("palette") or cmd.has("seed") or cmd.has("flip") or cmd.has("actor"):
		_rec_clip = null
		if _viewer_player != null and _viewer_player._clip != null:
			_viewer_player._clip = null
			if _viewer_acted:
				_viewer_player._shakes = []
			_viewer_player.set_process(false)
			_viewer_player._rebuild()
			_viewer_step_acc = 0.0
			_viewer_need_render = true
	if cmd.has("actor") and bool(cmd["actor"]) != _viewer_actor:
		_viewer_actor = bool(cmd["actor"])
		_show_viewer()
		return
	_apply_viewer()
	if bool(cmd.get("restart", false)):
		_viewer_player.restart()
		if _viewer_player._clip == null:
			_rec_clip = null
			_viewer_step_acc = 0.0
			_viewer_need_render = true
	if cmd.has("seek"):
		_scrub_viewer(float(cmd["seek"]))
	elif cmd.has("step_frames"):
		_step_viewer_frames(int(cmd["step_frames"]))

func _scrub_viewer(t_sec: float) -> void:
	var player = _viewer_player
	if player == null:
		return
	_viewer_playing = false
	player.playing = false
	var t := maxf(0.0, t_sec)
	if player._clip != null:
		var clip = player._clip
		var dur := maxf(0.05, float(clip.duration))
		var tc := fposmod(t, dur) if clip.loop else clampf(t, 0.0, dur)
		player._clock = tc
		if clip.frames.size() > 0:
			var fi := clampi(int(floor(tc * maxf(1.0, float(clip.fps)))), 0, clip.frames.size() - 1)
			player._shown = fi
			player._sprite.texture = clip.frames[fi]
		return
	_rec_clip = null
	player.restart()
	player.playing = false
	var step := 1.0 / maxf(1.0, _viewer_fps)
	var n := clampi(int(round(t * _viewer_fps)), 0, 360)
	if _viewer_acted and player._act != null:
		for _i in n:
			if player._act.done():
				break
			player._act.update(step)
			player._elapsed += step
		player._render()
	elif not _viewer_acted and player._fx != null:
		for _i in n:
			if player._fx.done():
				break
			player._fx.update(step)
		player._render()
	_viewer_step_acc = 0.0
	_viewer_need_render = false

func _step_viewer_frames(delta_frames: int) -> void:
	var player = _viewer_player
	if player == null:
		return
	var step := 1.0 / maxf(1.0, _viewer_fps)
	var cur_t := 0.0
	if player._clip != null:
		cur_t = float(player._clock)
	elif _viewer_acted:
		cur_t = float(player._elapsed)
	elif player._fx != null:
		cur_t = float(player._fx.t)
	_scrub_viewer(maxf(0.0, cur_t + float(delta_frames) * step))

func _apply_viewer() -> void:
	var player = _viewer_player
	if player == null:
		return
	player.playing = _viewer_playing
	player.speed_scale = _viewer_speed
	var rebuilt := false
	if player.flip != _viewer_flip:
		player.flip = _viewer_flip
		rebuilt = true
	if player.fx_seed != _viewer_seed:
		player.fx_seed = _viewer_seed
		rebuilt = true
	var palette := PackedStringArray(_viewer_palette)
	if palette != player.palette:
		player.palette = palette
		rebuilt = true
	if rebuilt and player._clip == null:
		_rec_clip = null
		_viewer_step_acc = 0.0
		_viewer_need_render = true

func _record_live_frame(player) -> void:
	if _rec_clip == null or player == null or player._image == null or player._frame == null:
		return
	var frame_bytes: int = player._frame.w * player._frame.h * 4
	if _rec_clip.frames.size() >= 240 or _rec_bytes + frame_bytes > (32 << 20):
		_rec_clip = null
		return
	_rec_clip.frames.append(ImageTexture.create_from_image(player._image))
	_rec_bytes += frame_bytes
	if _viewer_acted:
		var sh: Array = player._act.shake()
		_rec_shakes.append(Vector2(sh[0], sh[1]))

func _step_live_player(delta: float) -> void:
	var player = _viewer_player
	if player == null or player._clip != null or player._frame == null:
		return
	if _viewer_acted and player._act == null:
		return
	if not _viewer_acted and player._fx == null:
		return
	if _viewer_need_render:
		_viewer_need_render = false
		player._render()
		_record_live_frame(player)
		return
	if not _viewer_playing or player._done_emitted:
		return
	var step := 1.0 / _viewer_fps
	_viewer_step_acc += delta * _viewer_speed
	if _viewer_step_acc < step:
		return
	var steps := mini(int(_viewer_step_acc / step), 4)
	_viewer_step_acc = fmod(_viewer_step_acc, step)
	if steps > 1:
		# A frame was skipped under load; abort passive capture so cached clips stay frame-exact.
		_rec_clip = null
	if _viewer_acted:
		for _i in steps:
			player._act.update(step)
			player._elapsed += step
		player._render()
		_record_live_frame(player)
		if player._act.done() and not player._done_emitted:
			player._done_emitted = true
			_finish_passive_capture(player, true)
			player.finished.emit()
			if player.hide_on_finish:
				player._sprite.visible = false
	else:
		for _i in steps:
			player._fx.update(step)
		player._render()
		_record_live_frame(player)
		if _rec_clip != null and _rec_clip.loop and _rec_clip.frames.size() >= _rec_want:
			_finish_passive_capture(player, false)
			return
		if player._fx.done() and not player._done_emitted:
			player._done_emitted = true
			_finish_passive_capture(player, true)
			player.finished.emit()
			if player.hide_on_finish:
				player._sprite.visible = false

func _process(delta: float) -> void:
	_poll_cmd()
	_sheet_poll()
	if not _viewer_ids.is_empty():
		if _viewer_player != null and _viewer_player._clip == null:
			_step_live_player(delta)
		if _viewer_once:
			if _viewer_replay > 0.0:
				_viewer_replay -= delta
				if _viewer_replay <= 0.0 and _viewer_player != null:
					_viewer_player.restart()
					if _viewer_player._clip == null:
						_viewer_step_acc = 0.0
						_viewer_need_render = true
			return
		_viewer_wait -= delta
		if _viewer_wait <= 0.0:
			_next_viewer()
		return
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT):
		pan.x -= 1
	if Input.is_key_pressed(KEY_RIGHT):
		pan.x += 1
	if Input.is_key_pressed(KEY_UP):
		pan.y -= 1
	if Input.is_key_pressed(KEY_DOWN):
		pan.y += 1
	if pan != Vector2.ZERO:
		_cam_pos_goal += pan * 600.0 * delta / maxf(0.25, _cam_zoom_goal)
		_cam_vel = Vector2.ZERO
	elif not _drag and _cam_vel.length_squared() > 1.0:
		_cam_pos_goal += _cam_vel * delta
		_cam_vel *= exp(-delta * 8.0)
	if _camera != null:
		var a := 1.0 - exp(-delta * 16.0)
		_camera.position = _camera.position.lerp(_cam_pos_goal, a)
		var z := lerpf(_camera.zoom.x, _cam_zoom_goal, a)
		_camera.zoom = Vector2(z, z)

func _zoom_grid_at(factor: float, mouse_vp: Vector2) -> void:
	if _camera == null:
		return
	var vp_sz := get_viewport().get_visible_rect().size
	var offset_vp := mouse_vp - vp_sz * 0.5
	var prev_z := _cam_zoom_goal
	var next_z := clampf(prev_z * factor, 0.35, 8.0)
	# Keep the world point directly under the cursor anchored while zooming
	_cam_pos_goal += offset_vp * (1.0 / prev_z - 1.0 / next_z)
	_cam_zoom_goal = next_z
	_cam_vel = Vector2.ZERO

func _unhandled_input(event: InputEvent) -> void:
	var viewer := not _viewer_ids.is_empty()
	if viewer and _viewer_once:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if viewer:
			if event.keycode == KEY_RIGHT or event.keycode == KEY_SPACE:
				_next_viewer()
			elif event.keycode == KEY_LEFT:
				_next_viewer(-1)
		elif event.keycode == KEY_0 or event.keycode == KEY_HOME:
			_cam_pos_goal = Vector2(ROW_WIDTH / 2.0, 300.0)
			_cam_zoom_goal = 1.0
			_cam_vel = Vector2.ZERO
	elif event is InputEventMagnifyGesture and not viewer:
		_zoom_grid_at(clampf(float(event.factor), 0.72, 1.38), event.position)
	elif event is InputEventPanGesture and not viewer:
		_cam_pos_goal += event.delta * 24.0 / maxf(0.25, _cam_zoom_goal)
	elif event is InputEventMouseButton:
		if viewer:
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_next_viewer()
			elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_next_viewer(-1)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_next_viewer()
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_next_viewer(-1)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			if event.pressed:
				_cam_vel = Vector2.ZERO
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_grid_at(1.16, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_grid_at(1.0 / 1.16, event.position)
	elif event is InputEventMouseMotion and _drag and not viewer:
		var ev_rel: Vector2 = event.relative
		var delta_world: Vector2 = -ev_rel / maxf(0.25, _cam_zoom_goal)
		_cam_pos_goal += delta_world
		_cam_vel = delta_world * 24.0
