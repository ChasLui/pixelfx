class_name PixelfxPlayer
extends Node2D

const LIB = preload("res://addons/pixelfx/core/library.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")
const ACTOR = preload("res://addons/pixelfx/core/actor.gd")
const CLIP = preload("res://addons/pixelfx/core/clip_cache.gd")

signal finished

@export var effect_id: String = "":
	set(value):
		effect_id = value
		if is_node_ready():
			_rebuild()
@export var palette: PackedStringArray = []:
	set(value):
		palette = value
		if is_node_ready():
			_rebuild()
@export var fx_seed := 0:
	set(value):
		fx_seed = value
		if is_node_ready():
			_rebuild()
@export var flip := false:
	set(value):
		flip = value
		if is_node_ready():
			_rebuild()
@export var angle := 0.0:
	set(value):
		angle = value
		if is_node_ready():
			_rebuild()
@export var light := 1.0:
	set(value):
		light = value
		if is_node_ready():
			_rebuild()
@export var playing := true
@export var speed_scale := 1.0
@export var pixel_scale := 1.0:
	set(value):
		pixel_scale = value
		if _sprite != null:
			_sprite.scale = Vector2(value, value)
@export var show_actor := true
@export var hide_on_finish := false
@export var cache_clip := false:
	set(value):
		cache_clip = value
		if is_node_ready():
			_rebuild()

var _fx = null
var _mod = null
var _frame = null
var _sprite: Sprite2D
var _texture: ImageTexture
var _image: Image
var _bytes := PackedByteArray()
var _done_emitted := false
var _dirty := true
var _clip = null
var _clock := 0.0
var _shown := -1

const CACHE_BUDGET_US := 30000
const CACHE_PIXEL_FRAMES := 3000000
const CACHE_MAX_FRAMES := 240

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_sprite.scale = Vector2(pixel_scale, pixel_scale)
	_rebuild()

func meta() -> Dictionary:
	if effect_id.is_empty():
		return {}
	return LIB.meta_of(effect_id)

func options() -> Dictionary:
	return _fx.options if _fx != null else {}

func apply_clip(clip, _shakes := []) -> void:
	_clip = clip
	_clock = 0.0
	if _fx != null:
		_clock = fmod(_fx.t, _clip.duration) if _clip.loop else minf(_fx.t, _clip.duration)
	_shown = -1
	_done_emitted = false
	_sprite.visible = not hide_on_finish
	if _clip.frames.size() > 0:
		_sprite.texture = _clip.frames[0]

func drop_sheet() -> void:
	if _clip == null:
		return
	_clip = null
	if not cache_clip:
		cache_clip = true
	else:
		_rebuild()

func restart() -> void:
	if _clip != null:
		_clock = 0.0
		_shown = -1
		_done_emitted = false
		_sprite.visible = not hide_on_finish
		return
	_rebuild()

func frame_size() -> Vector2:
	return Vector2(_frame.w, _frame.h) if _frame != null else Vector2.ZERO

func frame_offset() -> Vector2:
	return Vector2(_fx.meta.origin[0], _fx.meta.origin[1]) if _fx != null else Vector2.ZERO

func _rebuild() -> void:
	if effect_id.is_empty():
		_fx = null
		_mod = null
		return
	var mod = LIB.script_of(effect_id)
	if mod == null:
		push_warning("pixelfx: no effect \"%s\"" % effect_id)
		_fx = null
		_mod = null
		return
	_mod = mod
	var m: Dictionary = mod.META
	var o := { x = m.origin[0], y = m.origin[1], flip = flip, angle = angle, light = light }
	if fx_seed != 0:
		o.seed = fx_seed
	if palette.size() > 0:
		o.palette = Array(palette)
	_fx = PX.create_fx(mod, o)
	var w: int = m.size[0]
	var h: int = m.size[1]
	_frame = PX.create_frame(w, h)
	_bytes = PackedByteArray()
	_bytes.resize(w * h * 4)
	_image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	_sprite.texture = _texture
	_sprite.position = -Vector2(m.origin[0], m.origin[1])
	_sprite.visible = not hide_on_finish
	_done_emitted = false
	_dirty = playing
	_clip = null
	_shared_key = ""
	_clock = 0.0
	_shown = -1
	if cache_clip:
		var ckey := "%s|%s|%d|%d|%.4f|%.4f|%d" % [effect_id, ",".join(palette), fx_seed, 1 if flip else 0, angle, light, 1 if show_actor else 0]
		var existing = CLIP.get_shared(ckey)
		if existing != null and existing.done:
			_clip = existing
			if _clip.frames.size() > 0:
				_sprite.texture = _clip.frames[0]
		else:
			var fps: float = float(m.get("fps", 30.0))
			var duration: float = float(m.get("duration", 1.0))
			var loop: bool = bool(m.get("loop", false))
			var want := maxi(1, int(floor(duration * fps + 0.5)) + (0 if loop else 1))
			if want <= CACHE_MAX_FRAMES and w * h * want <= CACHE_PIXEL_FRAMES and CLIP.fits(w, h, want):
				var clip = CLIP.new()
				clip.begin(w, h, fps, duration, loop, want)
				_clip = clip
				_shared_key = ckey
	if _clip == null and not playing:
		_render()

var _step_acc := 0.0
var _shared_key := ""

func _process(delta: float) -> void:
	if _fx == null or _frame == null:
		return
	if _clip != null:
		if not _clip.done:
			_cache_step()
		else:
			_play_cached(delta)
		return
	if not playing:
		if _dirty:
			_render()
		return
	var step := 1.0 / maxf(1.0, float(_fx.meta.get("fps", 30)))
	_step_acc += delta * speed_scale
	if _step_acc < step:
		return
	var steps := mini(int(_step_acc / step), 4)
	_step_acc = fmod(_step_acc, step)
	if not _done_emitted:
		for i in steps:
			_fx.update(step)
	_render()
	if _fx.done() and not _done_emitted:
		_done_emitted = true
		finished.emit()
		if hide_on_finish:
			_sprite.visible = false

func _draw_frame() -> void:
	PX.clear_frame(_frame)
	var m: Dictionary = _fx.meta
	if show_actor and int(m.get("actor", 0)) > 0:
		_fx.draw(_frame, "back")
		var duration: float = float(m.get("duration", 1.0))
		var tt: float = fposmod(_fx.t, duration) if m.get("loop", false) else minf(_fx.t, duration)
		var actor_o = _fx.options.get("actor")
		if actor_o == null:
			actor_o = ACTOR.stock_actor(2 if int(m["actor"]) == 2 else 1)
		ACTOR.draw_actor(PX.painter_for(_frame).place(_fx.options.get("x", 0.0), _fx.options.get("y", 0.0), bool(_fx.options.get("flip", false))), actor_o, ACTOR.actor_alpha_of(_mod, tt, _fx.options))
		_fx.draw(_frame, "front")
	else:
		_fx.draw(_frame)

func _render() -> void:
	_draw_frame()
	_bytes = PX.composite(_frame, _bytes, null)
	_image.set_data(_frame.w, _frame.h, false, Image.FORMAT_RGBA8, _bytes)
	_texture.update(_image)
	_dirty = false

func _cache_step() -> void:
	var budget := Time.get_ticks_usec() + CACHE_BUDGET_US
	while not _clip.done and Time.get_ticks_usec() < budget:
		if _clip.frames.size() > 0:
			_fx.update(1.0 / _clip.fps)
		_draw_frame()
		_clip.push(_frame)
		_sprite.texture = _clip.frames[_clip.frames.size() - 1]
	if _clip.done and not _shared_key.is_empty():
		CLIP.put_shared(_shared_key, _clip)
		_shared_key = ""

func _play_cached(delta: float) -> void:
	if playing and not _done_emitted:
		_clock += delta * speed_scale
	var index: int = _clip.index_at(_clock)
	if index != _shown:
		_shown = index
		_sprite.texture = _clip.frames[index]
	if not _clip.loop and not _done_emitted and _clock >= _clip.duration:
		_done_emitted = true
		finished.emit()
		if hide_on_finish:
			_sprite.visible = false
