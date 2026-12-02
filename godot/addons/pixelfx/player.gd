class_name PixelfxPlayer
extends Node2D

const LIB = preload("res://addons/pixelfx/core/library.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")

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
@export var hide_on_finish := false

var _fx = null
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

func _rebuild() -> void:
	if effect_id.is_empty():
		_fx = null
		return
	var mod = LIB.script_of(effect_id)
	if mod == null:
		push_warning("pixelfx: no effect \"%s\"" % effect_id)
		_fx = null
		return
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
	_fx.draw(_frame)
	_bytes = PX.composite(_frame, _bytes, null)
	_image.set_data(_frame.w, _frame.h, false, Image.FORMAT_RGBA8, _bytes)
	_texture.update(_image)
	_dirty = false
