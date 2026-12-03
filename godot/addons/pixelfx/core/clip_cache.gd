extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")

const MAX_BYTES := 64 << 20

var frames: Array = []
var fps := 30.0
var duration := 1.0
var loop := false
var want := 0
var done := false

var _image: Image
var _bytes := PackedByteArray()

static func fits(w: int, h: int, n: int) -> bool:
	return w * h * n * 4 <= MAX_BYTES

func begin(w: int, h: int, fps_: float, duration_: float, loop_: bool, want_: int) -> void:
	fps = maxf(1.0, fps_)
	duration = maxf(0.0, duration_)
	loop = loop_
	want = maxi(1, want_)
	_image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_bytes.resize(w * h * 4)
	frames.clear()
	done = false

func push(frame) -> void:
	_bytes = PX.composite(frame, _bytes, null)
	_image.set_data(frame.w, frame.h, false, Image.FORMAT_RGBA8, _bytes)
	frames.append(ImageTexture.create_from_image(_image))
	done = frames.size() >= want

static func sheet(image: Image, w: int, h: int, n: int, cols: int, fps_: float, duration_: float, loop_: bool):
	var c = new()
	c.fps = maxf(1.0, fps_)
	c.duration = maxf(0.0, duration_)
	c.loop = loop_
	c.want = n
	c.done = true
	var texture := ImageTexture.create_from_image(image)
	var step := maxi(1, cols)
	for i in n:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2((i % step) * w, (i / step) * h, w, h)
		c.frames.append(atlas)
	return c

func index_at(clock: float) -> int:
	var n := frames.size()
	if n == 0:
		return 0
	if loop:
		return int(fmod(clock, duration) * fps) % n
	return clampi(int(clock * fps), 0, n - 1)
