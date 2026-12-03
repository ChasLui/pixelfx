class_name PixelfxPlayer
extends Node2D

const LIB = preload("res://addons/pixelfx/core/library.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")
const ACTOR = preload("res://addons/pixelfx/core/actor.gd")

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

var _fx = null
var _mod = null
var _frame = null
var _sprite: Sprite2D
var _texture: ImageTexture
var _image: Image
var _bytes := PackedByteArray()
var _done_emitted := false
var _dirty := true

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

func restart() -> void:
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
	if not playing:
		_render()

func _process(delta: float) -> void:
	if _fx == null or _frame == null:
		return
	if not playing and not _dirty:
		return
	if playing and not _done_emitted:
		_fx.update(delta * speed_scale)
	_render()
	if _fx.done() and not _done_emitted:
		_done_emitted = true
		finished.emit()
		if hide_on_finish:
			_sprite.visible = false

func _render() -> void:
	PX.clear_frame(_frame)
	_fx.draw(_frame, "back")
	var m: Dictionary = _fx.meta
	if show_actor and int(m.get("actor", 0)) > 0:
		var duration: float = float(m.get("duration", 1.0))
		var tt: float = fposmod(_fx.t, duration) if m.get("loop", false) else minf(_fx.t, duration)
		var actor_o = _fx.options.get("actor")
		if actor_o == null:
			actor_o = ACTOR.stock_actor(2 if int(m["actor"]) == 2 else 1)
		ACTOR.draw_actor(PX.painter_for(_frame).place(_fx.options.get("x", 0.0), _fx.options.get("y", 0.0), bool(_fx.options.get("flip", false))), actor_o, ACTOR.actor_alpha_of(_mod, tt, _fx.options))
	_fx.draw(_frame, "front")
	_bytes = PX.composite(_frame, _bytes, null)
	_image.set_data(_frame.w, _frame.h, false, Image.FORMAT_RGBA8, _bytes)
	_texture.update(_image)
	_dirty = false
