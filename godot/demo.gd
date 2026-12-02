extends Node2D

const PLAYER = preload("res://addons/pixelfx/player.gd")
const ACT_PLAYER = preload("res://addons/pixelfx/act_player.gd")
const LIB = preload("res://addons/pixelfx/core/library.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")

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
var _viewer_wait := 0.0
var _viewer_replay := 0.0
var _viewer_once := false
var _viewer_actor := true
var _viewer_playing := true
var _viewer_speed := 1.0
var _viewer_flip := false
var _viewer_seed := 0
var _viewer_palette := PackedStringArray()
var _cmd_seq := 0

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
	_viewer_replay = 0.0
	var id: String = _viewer_ids[_viewer_at]
	var m: Dictionary = LIB.meta_of(id)
	var vp := get_viewport().get_visible_rect().size
	var fill := 0.85 if _viewer_once else 0.7
	var acted: bool = m.has("act") and _viewer_actor
	var player = (ACT_PLAYER if acted else PLAYER).new()
	player.effect_id = id
	player.speed_scale = _viewer_speed
	player.playing = _viewer_playing
	if _viewer_flip:
		player.flip = true
	if _viewer_seed != 0:
		player.fx_seed = _viewer_seed
	if _viewer_palette.size() > 0:
		player.palette = _viewer_palette
	add_child(player)
	var box: Vector2 = player.frame_size() if acted else Vector2(m.size[0], m.size[1])
	var offset: Vector2 = player.frame_offset() if acted else Vector2(m.origin[0], m.origin[1])
	var fit := clampf(minf(vp.x * fill / box.x, vp.y * (fill - 0.05) / box.y), 1.0, 12.0)
	player.pixel_scale = fit
	player.position = vp * 0.5 - box * fit * 0.5 + offset
	_viewer_player = player
	if _viewer_once:
		player.finished.connect(_replay_viewer)
	else:
		player.finished.connect(_next_viewer)
		_viewer_wait = maxf(float(m.get("duration", 1.0)), 0.6) + 0.5
	_viewer_label.text = "%d / %d   %s   %dx%d" % [_viewer_at + 1, _viewer_ids.size(), id, box.x, box.y]
	_viewer_label.visible = not _viewer_once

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
	if not _viewer_ids.is_empty():
		if _viewer_once:
			if _viewer_replay > 0.0:
				_viewer_replay -= delta
				if _viewer_replay <= 0.0:
					_show_viewer()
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
