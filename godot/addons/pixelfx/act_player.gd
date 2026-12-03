class_name PixelfxActPlayer
extends Node2D

const LIB = preload("res://addons/pixelfx/core/library.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")
const ACT = preload("res://addons/pixelfx/core/act.gd")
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
@export var show_body := true
@export var show_target := true
@export var playing := true
@export var speed_scale := 1.0
@export var pixel_scale := 1.0:
	set(value):
		pixel_scale = value
		if _sprite != null:
			_sprite.scale = Vector2(value, value)
@export var hide_on_finish := false
@export var cache_clip := false:
	set(value):
		cache_clip = value
		if is_node_ready():
			_rebuild()

var _act = null
var _frame = null
var _sprite: Sprite2D
var _texture: ImageTexture
var _image: Image
var _bytes := PackedByteArray()
var _base := Vector2.ZERO
var _done_emitted := false
var _clip = null
var _shakes: Array = []
var _clock := 0.0
var _shown := -1
var _elapsed := 0.0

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

func act_timing() -> Dictionary:
	var timing = ACT.act_timing(LIB.script_of(effect_id))
	return timing if timing != null else {}

func apply_clip(clip, shakes: Array = []) -> void:
	_clip = clip
	_shakes = shakes
	_clock = minf(_elapsed, _clip.duration)
	_shown = -1
	_done_emitted = false
	_sprite.visible = not hide_on_finish
	if _clip.frames.size() > 0:
		_sprite.texture = _clip.frames[0]
		_sprite.position = -_base + (Vector2(shakes[0][0], shakes[0][1]) if shakes.size() > 0 else Vector2.ZERO)

func drop_sheet() -> void:
	if _clip == null:
		return
	_clip = null
	_shakes = []
	if not cache_clip:
		cache_clip = true
	else:
		_rebuild()

func restart() -> void:
	if _clip != null and _clip.frames.size() > 0:
		_clock = 0.0
		_elapsed = 0.0
		_shown = -1
		_done_emitted = false
		_sprite.visible = not hide_on_finish
		return
	_rebuild()

func frame_size() -> Vector2:
	return Vector2(_frame.w, _frame.h) if _frame != null else Vector2.ZERO

func frame_offset() -> Vector2:
	return _base

func _rebuild() -> void:
	if effect_id.is_empty():
		_act = null
		return
	var mod = LIB.script_of(effect_id)
	if mod == null:
		push_warning("pixelfx: no effect \"%s\"" % effect_id)
		_act = null
		return
	var meta: Dictionary = mod.META
	var b: Dictionary = ACT.act_bounds(mod)
	var pad := 6
	var o := { x = pad - b.x0, y = pad - b.y0, flip = flip }
	if fx_seed != 0:
		o.seed = fx_seed
	if palette.size() > 0:
		o.palette = Array(palette)
	_act = ACT.create_act(mod, o)
	var w: int = int(ceil(b.x1 - b.x0)) + pad * 2
	var h: int = int(ceil(b.y1 - b.y0)) + pad * 2
	_frame = PX.create_frame(w, h)
	_base = Vector2(pad - b.x0, pad - b.y0)
	_bytes = PackedByteArray()
	_bytes.resize(w * h * 4)
	_image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	_sprite.texture = _texture
	_sprite.position = -_base
	_sprite.visible = not hide_on_finish
	_done_emitted = false
	_clip = null
	_shakes = []
	_clock = 0.0
	_shown = -1
	_elapsed = 0.0
	if cache_clip and not bool(meta.get("loop", false)):
		var fps: float = float(meta.get("fps", 30.0))
		var timing: Dictionary = ACT.act_timing(mod)
		var span: Dictionary = ACT.act_span(mod)
		var freezes := 0.0
		for hit in timing.get("hits", []):
			freezes += float(hit.get("freeze", 0.0))
		var want := int(ceil((float(span.get("to", 0.0)) + freezes) * fps)) + 2
		if want <= CACHE_MAX_FRAMES and w * h * want <= CACHE_PIXEL_FRAMES and CLIP.fits(w, h, want):
			var clip = CLIP.new()
			clip.begin(w, h, fps, float(meta.get("duration", 1.0)), false, want)
			_clip = clip
	if _clip == null and not playing:
		_render()

func _process(delta: float) -> void:
	if _act == null or _frame == null:
		return
	if _clip != null:
		if not _clip.done:
			_cache_step()
		else:
			_play_cached(delta)
		return
	if playing and not _done_emitted:
		_act.update(delta * speed_scale)
		_elapsed += delta * speed_scale
	_render()
	if _act.done() and not _done_emitted:
		_done_emitted = true
		finished.emit()
		if hide_on_finish:
			_sprite.visible = false

func _draw_frame() -> void:
	PX.clear_frame(_frame)
	_act.draw(_frame, { body = show_body, target = show_target })

func _render() -> void:
	_draw_frame()
	var shake: Array = _act.shake()
	_sprite.position = -_base + Vector2(shake[0], shake[1])
	_bytes = PX.composite(_frame, _bytes, null)
	_image.set_data(_frame.w, _frame.h, false, Image.FORMAT_RGBA8, _bytes)
	_texture.update(_image)

func _cache_step() -> void:
	var budget := Time.get_ticks_usec() + CACHE_BUDGET_US
	while not _clip.done and Time.get_ticks_usec() < budget:
		if _clip.frames.size() > 0:
			_act.update(1.0 / _clip.fps)
		_draw_frame()
		var shake: Array = _act.shake()
		_clip.push(_frame)
		_shakes.append(Vector2(shake[0], shake[1]))
		_sprite.texture = _clip.frames[_clip.frames.size() - 1]
		_sprite.position = -_base + _shakes[_shakes.size() - 1]
		if _act.done():
			_clip.done = true

func _play_cached(delta: float) -> void:
	if _clip.frames.is_empty():
		return
	var fps: float = _clip.fps
	if playing and not _done_emitted:
		_clock += delta * speed_scale
	var index: int = mini(int(_clock * fps), _clip.frames.size() - 1)
	if index != _shown:
		_shown = index
		_sprite.texture = _clip.frames[index]
		_sprite.position = -_base + _shakes[index]
	if not _done_emitted and _clock * fps >= maxi(1, _clip.total):
		_done_emitted = true
		finished.emit()
		if hide_on_finish:
			_sprite.visible = false
