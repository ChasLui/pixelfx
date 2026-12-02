const CH = preload("res://addons/pixelfx/core/chain.gd")
const ARROW = preload("res://addons/pixelfx/fx/projectiles/arrow.gd")
const SPARK = preload("res://addons/pixelfx/fx/impacts/hit-spark.gd")

const META := {
	name = "Arrow shot",
	desc = "He raises the bow, draws to his cheek, holds his breath and looses: the string snaps forward, the arrow crosses the floor and thuds home.",
	tags = ["move", "bow", "arrow", "projectile", "ranged", "one-shot"],
	size = Vector2i(300, 74),
	origin = Vector2i(38, 66),
	duration = 1.9,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const LOOSE := 0.56
const FLY := 0.24
const HIT := LOOSE + FLY
const TX := 180.0
const SPEED := (TX - 30.0) / FLY

const ACT := {
	target = { x = TX },
	poses = [
		[-0.44, { crouch = 3, fx = 12, fy = -20, bx = 6, by = -17, ffx = 7, fbx = -7, weapon = "bow", sa = -0.4 }],
		[-0.14, { crouch = 3, fx = 18, fy = -28, bx = 10, by = -27, ffx = 11, fbx = -9, weapon = "bow", sa = 0.0, lean = 1, nocked = true }],
		[0.16, { crouch = 4, fx = 18, fy = -28, bx = -3, by = -29, ffx = 11, fbx = -9, weapon = "bow", sa = 0.0, lean = -2, nocked = true, pull = true }],
		[0.56, { crouch = 4, fx = 18, fy = -28, bx = -3, by = -29, ffx = 11, fbx = -9, weapon = "bow", sa = 0.0, lean = -2, nocked = true, pull = true }],
		[0.562, { crouch = 3, fx = 19, fy = -28, bx = -9, by = -32, ffx = 11, fbx = -9, weapon = "bow", sa = 0.0, lean = 2, nocked = false, pull = false }, "snap"],
		[1.1, { crouch = 3, fx = 19, fy = -28, bx = -6, by = -25, ffx = 11, fbx = -9, weapon = "bow", sa = 0.0, lean = 2, nocked = false, pull = false }],
		[1.6, { crouch = 3, fx = 12, fy = -20, bx = 6, by = -17, ffx = 7, fbx = -7, weapon = "bow", sa = -0.4 }],
		[1.9, { crouch = 3, fx = 12, fy = -20, bx = 6, by = -17, ffx = 7, fbx = -7, weapon = "bow", sa = -0.4 }],
	],
	hits = [{ t = HIT, stop = 0.07, shake = 0.12, amp = 2, push = 2.2, straw = 14, y = -28 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([
		{ fx = ARROW, t = LOOSE, until = HIT, x = func(tt: float) -> float: return 30.0 + (tt - LOOSE) * SPEED, y = -28.0 },
		{ fx = SPARK, t = HIT, x = TX - 10.0, height = 30.0 },
	], o)
