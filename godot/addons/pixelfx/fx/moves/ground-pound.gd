const CH = preload("res://addons/pixelfx/core/chain.gd")
const SLAM = preload("res://addons/pixelfx/fx/impacts/ground-slam.gd")

const META := {
	name = "Ground pound",
	desc = "He coils, leaps out of frame height, hangs, and comes down like a rock: the floor cracks, shock waves race out and throw the target about as they pass.",
	tags = ["move", "impact", "jump", "landing", "shockwave", "one-shot"],
	size = Vector2i(304, 204),
	origin = Vector2i(152, 168),
	duration = LAND + 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const LAND := 0.62
const TX := 80.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.5, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.16, { crouch = 8, lean = 4, fx = -6, fy = -14, bx = 3, by = -14, ffx = 8, fbx = -8 }],
		[0.0, { crouch = 7, lean = 4, fx = -6, fy = -14, bx = 3, by = -14, ffx = 8, fbx = -8 }],
		[0.03, { turn = 0.8, crouch = -1, fx = -9, fy = -44, bx = 10, by = -44, ffx = 6, ffy = -8, fbx = -3, fby = -3, toeB = true, y = -10, ghost = 1 }, "snap"],
		[0.26, { turn = 0.8, crouch = -1, fx = -10, fy = -20, bx = 11, by = -20, ffx = 7, ffy = -10, fbx = -4, fby = -10, toeB = true, y = -60 }, "out"],
		[0.42, { turn = 0.8, crouch = -1, fx = -10, fy = -20, bx = 11, by = -20, ffx = 7, ffy = -10, fbx = -4, fby = -10, toeB = true, y = -62 }],
		[LAND - 0.005, { turn = 0.8, y = -4, crouch = 0, fx = -5, fy = -40, bx = 6, by = -40, ffx = 3, ffy = -3, fbx = -3, fby = -3, ghost = 1 }, "in"],
		[LAND, { y = 0, crouch = 8, lean = 5, fx = 13, fy = -8, bx = -6, by = -23, ffx = 11, fbx = -10 }, "snap"],
		[LAND + 0.8, { y = 0, crouch = 6, lean = 5, fx = 13, fy = -8, bx = -6, by = -23, ffx = 11, fbx = -10 }],
		[LAND + 1.3, { y = 0, crouch = 5, lean = 3, fx = 13, fy = -15, bx = -5, by = -20, ffx = 11, fbx = -10 }],
		[LAND + 1.8, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[LAND + 3.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = LAND, stop = 0.2, shake = 0.5, amp = 4, target = false },
		{ t = LAND + 0.14, stop = 0.04, push = 3, straw = 26, y = -8 },
		{ t = LAND + 0.44, push = -1.6, straw = 8, y = -8, flash = 0 },
	],
	dust = [{ t = 0.03, x = 0, n = 8 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([{ fx = SLAM, t = LAND }], o)
