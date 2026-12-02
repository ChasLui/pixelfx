class_name PixelfxActPlayer
extends Node2D

const LIB = preload("res://addons/pixelfx/core/library.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")
const ACT = preload("res://addons/pixelfx/core/act.gd")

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

var _act = null
var _frame = null
var _sprite: Sprite2D
var _texture: ImageTexture
var _image: Image
var _bytes := PackedByteArray()
var _base := Vector2.ZERO
var _done_emitted := false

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

func restart() -> void:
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
	if not playing:
		_render()

func _process(delta: float) -> void:
	if _act == null or _frame == null:
		return
	if playing and not _done_emitted:
		_act.update(delta * speed_scale)
	_render()
	if _act.done() and not _done_emitted:
		_done_emitted = true
		finished.emit()
		if hide_on_finish:
			_sprite.visible = false

func _render() -> void:
	PX.clear_frame(_frame)
	_act.draw(_frame, { body = show_body, target = show_target })
	var shake: Array = _act.shake()
	_sprite.position = -_base + Vector2(shake[0], shake[1])
	_bytes = PX.composite(_frame, _bytes, null)
	_image.set_data(_frame.w, _frame.h, false, Image.FORMAT_RGBA8, _bytes)
	_texture.update(_image)
