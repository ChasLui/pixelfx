const CH = preload("res://addons/pixelfx/core/chain.gd")
const MUZZLE = preload("res://addons/pixelfx/fx/projectiles/muzzle-pistol.gd")
const TRACER = preload("res://addons/pixelfx/fx/projectiles/bullet-tracer.gd")
const SPARK = preload("res://addons/pixelfx/fx/impacts/hit-spark.gd")

const META := {
	name = "Pistol shots",
	desc = "Three aimed shots: the gun kicks up each time and settles, tracers cross the floor, and the target staggers under each hit.",
	tags = ["move", "gun", "pistol", "projectile", "ranged", "one-shot"],
	size = Vector2i(378, 76),
	origin = Vector2i(111, 72),
	duration = 2.6,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const SHOTS := [0.14, 0.42, 0.7]
const FLY := 0.12
const TX := 180.0
const BY := -32.0
const MX := 28.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.36, { crouch = 3, fx = 10, fy = -17, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "pistol", sa = 0.9 }],
		[-0.06, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[0.14, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[0.141, { crouch = 3, lean = 0, fx = 16, fy = -33, bx = 12, by = -28, ffx = 11, fbx = -9, weapon = "pistol", sa = -0.45 }, "snap"],
		[0.28, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[0.42, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[0.421, { crouch = 3, lean = 0, fx = 16, fy = -33, bx = 12, by = -28, ffx = 11, fbx = -9, weapon = "pistol", sa = -0.45 }, "snap"],
		[0.56, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[0.7, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[0.701, { crouch = 3, lean = 0, fx = 16, fy = -33, bx = 12, by = -28, ffx = 11, fbx = -9, weapon = "pistol", sa = -0.45 }, "snap"],
		[0.84, { crouch = 3, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[1.2, { crouch = 1, lean = 2, fx = 18, fy = -28, bx = 12, by = -25, ffx = 11, fbx = -9, weapon = "pistol", sa = 0.0 }],
		[1.7, { crouch = 3, fx = 10, fy = -17, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "pistol", sa = 0.9 }],
		[2.6, { crouch = 3, fx = 10, fy = -17, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "pistol", sa = 0.9 }],
	],
	hits = [
		{ t = 0.26, stop = 0.04, shake = 0.1, amp = 1, push = 2, straw = 10, y = -30, kick = 1 },
		{ t = 0.54, stop = 0.04, shake = 0.1, amp = 1, push = -1.8, straw = 10, y = -30, kick = 1 },
		{ t = 0.82, stop = 0.08, shake = 0.1, amp = 2, push = 2, straw = 10, y = -30, kick = 1 },
	],
}

static func create(o: Dictionary) -> RefCounted:
	var cues: Array = []
	for shot in SHOTS:
		var t: float = shot
		cues.append({ fx = MUZZLE, t = t, x = MX, height = -BY })
		cues.append({ fx = TRACER, t = t, until = t + FLY, x = func(u: float) -> float: return MX + 4.0 + (u - t) * ((TX - MX - 14.0) / FLY), y = BY })
		cues.append({ fx = SPARK, t = t + FLY, x = TX - 10.0, height = 28.0 })
	return CH.chain(cues, o)
