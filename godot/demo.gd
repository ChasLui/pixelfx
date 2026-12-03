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
var _cmd_seq := 0
var _sheet_id := ""
var _sheet_suffix := ""
var _sheet_meta: Dictionary = {}
var _sheet_clip = null
var _sheet_chunks: Array = []
var _sheet_ci := 0
var _sheet_shakes: Array = []
var _sheet_player = null
var _sheet_serial := 0
var _sheet_tag := ""
var _sheet_cb := Callable()

func _ready() -> void:
	var query := _query()
	var ids: Array = LIB.ids()
	var only := _fx_param(query)
	if not only.is_empty():
		ids = ids.filter(func(id: String) -> bool: return only.has(id))
	if OS.has_feature("web"):
		_viewer_once = query.has("once")
		_viewer_actor = query.get("actor", "1") != "0"
		_viewer_playing = query.get("playing", "1") != "0"
		_viewer_speed = float(query.get("speed", "1"))
		_viewer_flip = query.get("flip", "0") == "1"
		_viewer_seed = int(query.get("seed", "0"))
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
	if _viewer_bg != null:
		_viewer_bg.queue_free()
		_viewer_bg = null
	_viewer_replay = 0.0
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
	if OS.has_feature("web"):
		_load_sheet(id, acted, player)
	if _viewer_once:
		player.finished.connect(_replay_viewer)
	else:
		player.finished.connect(_next_viewer)
		_viewer_wait = maxf(float(m.get("duration", 1.0)), 0.6) + 0.5
	_viewer_label.text = "%d / %d   %s   %dx%d" % [_viewer_at + 1, _viewer_ids.size(), id, stage_w, stage_h]
	_viewer_label.visible = not _viewer_once

static func is_screen(m: Dictionary) -> bool:
	var size: Vector2i = m.size
	return size[0] >= 320 and abs(float(size[0]) / float(size[1]) - 16.0 / 9.0) < 0.05

func _backdrop_texture(kind: String, w: int, h: int, ground: float) -> ImageTexture:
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
	return ImageTexture.create_from_image(img)

func _build_backdrop() -> void:
	if _viewer_bg != null:
		_viewer_bg.queue_free()
		_viewer_bg = null
	var kind: String = _viewer_backdrop if not _viewer_backdrop.is_empty() else str(LIB.meta_of(_viewer_ids[_viewer_at]).get("bg", "dark"))
	if kind == "none":
		return
	_viewer_bg = Sprite2D.new()
	_viewer_bg.centered = false
	_viewer_bg.z_index = -1
	_viewer_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_viewer_bg.texture = _backdrop_texture(kind, _stage_w, _stage_h, _stage_y)
	_viewer_bg.scale = Vector2(_stage_fit, _stage_fit)
	add_child(_viewer_bg)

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
		_sheet_player.apply_clip(_sheet_clip, _sheet_shakes)
	_sheet_ci += 1
	_sheet_next_chunk()

func _sheet_fetch(url: String, cb: Callable) -> void:
	if _sheet_tag != "":
		JavaScriptBridge.eval("delete window.%s" % _sheet_tag)
	_sheet_tag = "pfxfetch%d" % _sheet_serial
	_sheet_cb = cb
	var src := """
(() => {
	const tag = %s, url = %s;
	window[tag] = {done: false, b64: "", err: ""};
	fetch(url).then(r => { if (!r.ok) throw new Error("HTTP " + r.status); return r.arrayBuffer(); }).then(buf => {
		const u = new Uint8Array(buf); let s = "";
		for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768));
		window[tag].b64 = btoa(s);
		window[tag].done = true;
	}).catch(e => { window[tag].err = String(e); window[tag].done = true; });
})()
""" % [JSON.stringify(_sheet_tag), JSON.stringify(url)]
	JavaScriptBridge.eval(src)

func _sheet_poll() -> void:
	if _sheet_tag == "":
		return
	if not bool(JavaScriptBridge.eval("!!(window.%s && window.%s.done)" % [_sheet_tag, _sheet_tag])):
		return
	var tag := _sheet_tag
	_sheet_tag = ""
	var err = JavaScriptBridge.eval("window.%s.err" % tag)
	var b64 = JavaScriptBridge.eval("window.%s.b64" % tag)
	JavaScriptBridge.eval("delete window.%s" % tag)
	var cb := _sheet_cb
	_sheet_cb = Callable()
	if err != "" or b64 == null:
		_sheet_fail()
		return
	cb.call(Marshalls.base64_to_raw(str(b64)))

func _sheet_fail() -> void:
	var player = _sheet_player
	_sheet_player = null
	if player != null and is_instance_valid(player):
		player.cache_clip = true

func _replay_viewer() -> void:
	_viewer_replay = 0.4

func _next_viewer(step: int = 1) -> void:
	if _viewer_ids.is_empty() or _viewer_once:
		return
	_viewer_at = wrapi(_viewer_at + step, 0, _viewer_ids.size())
	_show_viewer()

func _query() -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var raw: String = str(JavaScriptBridge.eval("location.search", true))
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
	if not OS.has_feature("web") or _viewer_player == null:
		return
	var seq = JavaScriptBridge.eval("window.pixelfxCmdSeq || 0", true)
	if seq == null or int(seq) == _cmd_seq:
		return
	_cmd_seq = int(seq)
	var raw = JavaScriptBridge.eval("JSON.stringify(window.pixelfxCmd || null)", true)
	var cmd = JSON.parse_string(str(raw)) if raw != null else null
	if typeof(cmd) == TYPE_DICTIONARY:
		_apply_cmd(cmd)

func _apply_cmd(cmd: Dictionary) -> void:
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
		if _viewer_player != null and _viewer_player.has_method("drop_sheet"):
			_viewer_player.drop_sheet()
	if cmd.has("actor") and bool(cmd["actor"]) != _viewer_actor:
		_viewer_actor = bool(cmd["actor"])
		_show_viewer()
		return
	_apply_viewer()
	if bool(cmd.get("restart", false)):
		_viewer_player.restart()

func _apply_viewer() -> void:
	var player = _viewer_player
	if player == null:
		return
	player.playing = _viewer_playing
	player.speed_scale = _viewer_speed
	if player.flip != _viewer_flip:
		player.flip = _viewer_flip
	if player.fx_seed != _viewer_seed:
		player.fx_seed = _viewer_seed
	var palette := PackedStringArray(_viewer_palette)
	if palette != player.palette:
		player.palette = palette

func _process(delta: float) -> void:
	_poll_cmd()
	_sheet_poll()
	if not _viewer_ids.is_empty():
		if _viewer_once:
			if _viewer_replay > 0.0:
				_viewer_replay -= delta
				if _viewer_replay <= 0.0 and _viewer_player != null:
					_viewer_player.restart()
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
		_camera.position += pan * 600.0 * delta / _camera.zoom.x

func _unhandled_input(event: InputEvent) -> void:
	var viewer := not _viewer_ids.is_empty()
	if viewer and _viewer_once:
		return
	if event is InputEventKey and event.pressed and not event.echo and viewer:
		if event.keycode == KEY_RIGHT or event.keycode == KEY_SPACE:
			_next_viewer()
		elif event.keycode == KEY_LEFT:
			_next_viewer(-1)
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
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera.zoom = (_camera.zoom * 1.15).clamp(Vector2.ONE * 0.4, Vector2.ONE * 6.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera.zoom = (_camera.zoom / 1.15).clamp(Vector2.ONE * 0.4, Vector2.ONE * 6.0)
	elif event is InputEventMouseMotion and _drag and not viewer:
		_camera.position -= event.relative / _camera.zoom
