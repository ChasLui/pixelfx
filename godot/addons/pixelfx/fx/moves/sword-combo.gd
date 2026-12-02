const CH = preload("res://addons/pixelfx/core/chain.gd")
const SLASH = preload("res://addons/pixelfx/fx/melee/sword-slash.gd")
const DOUBLE = preload("res://addons/pixelfx/fx/melee/double-slash.gd")
const CLEAVE = preload("res://addons/pixelfx/fx/melee/heavy-cleave.gd")

const META := {
	name = "Sword combo",
	desc = "Three strokes walking forward: a slash, a crossing double cut, and a two-handed cleave into the floor that throws the target about.",
	tags = ["move", "melee", "sword", "combo", "one-shot"],
	size = Vector2i(264, 150),
	origin = Vector2i(72, 130),
	duration = FINISH + 1.6,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const A := 0.0
const B := 0.5
const C := 1.04
const STEP := 10.0
const FINISH := C + 0.335

const ACT := {
	target = { x = 118 },
	poses = [
		[-0.55, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = -8 }],
		[-0.3, { crouch = 4, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = -8, lean = -4, armsFront = true }],
		[-0.08, { crouch = 5, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = -8, lean = -5, armsFront = true }],
		[0.0, { crouch = 2, fx = 16, fy = -37, bx = -7, by = -24, ffx = 11, fbx = -10, weapon = "sword", sa = -1.45, x = 0, lean = 3, ghost = 1 }, "snap"],
		[0.06, { crouch = 5, fx = 20, fy = -21, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = 2, lean = 5, toeB = true }, "snap"],
		[0.3, { crouch = 6, fx = 20, fy = -21, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = 3, lean = 5, toeB = true }],
		[0.46, { crouch = 5, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = 3, lean = -4, armsFront = true }],
		[0.5, { crouch = 2, fx = 16, fy = -37, bx = -7, by = -24, ffx = 11, fbx = -9, weapon = "sword", sa = -1.45, x = 10, lean = 3, ghost = 1 }, "snap"],
		[0.56, { crouch = 6, fx = 22, fy = -20, bx = -8, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = 13, lean = 6, toeB = true }, "snap"],
		[0.64, { crouch = 6, fx = 20, fy = -17, bx = -8, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.85, x = 14, lean = 5, toeB = true, ghost = 1 }],
		[0.67, { crouch = 3, fx = 22, fy = -28, bx = -8, by = -18, ffx = 13, fbx = -10, weapon = "sword", sa = 0.1, x = 15, lean = 5, toeB = true, ghost = 1 }, "snap"],
		[0.71, { crouch = 1, fx = 19, fy = -37, bx = -8, by = -18, ffx = 13, fbx = -10, fby = -6, weapon = "sword", sa = -0.95, x = 16, lean = 6, toeB = true }, "snap"],
		[0.74, { crouch = 4, fx = 13, fy = -29, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", two = true, sa = -1.3, x = 17 }],
		[0.92, { crouch = 4, fx = 1, fy = -42, bx = 9, by = -21, ffx = 8, fbx = -7, weapon = "sword", two = true, sa = -2.45, x = 16, lean = -2 }],
		[1.24, { crouch = 3, fx = 1, fy = -42, bx = 9, by = -21, ffx = 8, fbx = -7, weapon = "sword", two = true, sa = -2.45, x = 16, lean = -2 }],
		[1.31, { crouch = 0, fx = 11, fy = -42, bx = 9, by = -21, ffx = 10, fbx = -7, weapon = "sword", two = true, sa = -1.45, x = 19, y = -2, lean = 2, ghost = 1 }, "snap"],
		[1.35, { crouch = 3, fx = 18, fy = -33, bx = 9, by = -21, ffx = 12, fbx = -7, weapon = "sword", two = true, sa = -0.45, x = 20, y = -1, lean = 4, ghost = 1 }, "snap"],
		[1.375, { crouch = 7, fx = 17, fy = -21, bx = 9, by = -21, ffx = 11, fbx = -10, weapon = "sword", two = true, sa = 0.72, x = 20, lean = 6, toeB = true }, "snap"],
		[1.89, { crouch = 6, fx = 17, fy = -21, bx = 9, by = -21, ffx = 11, fbx = -10, weapon = "sword", two = true, sa = 0.72, x = 20, lean = 5, toeB = true }],
		[2.34, { crouch = 4, fx = 15, fy = -23, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", two = true, sa = 0.1, x = 18, lean = 2 }],
		[2.74, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", two = true, sa = -1, x = 16 }],
		[FINISH + 1.6, { crouch = 3, fx = 11, fy = -15, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = 0.38, x = STEP * 2.0 - 4.0 }],
	],
	hits = [
		{ t = 0.06, stop = 0.14, shake = 0.18, amp = 2, push = 2.8, straw = 18 },
		{ t = 0.56, stop = 0.05, shake = 0.08, amp = 1, push = 1.4, straw = 8 },
		{ t = 0.66, stop = 0.14, shake = 0.2, amp = 2, push = 2.8, straw = 18, y = -28 },
		{ t = 1.375, stop = 0.2, shake = 0.34, amp = 3, push = 3.2, straw = 28, y = -8 },
	],
	dust = [
		{ t = 0.06, x = 16, n = 7, dir = 1 },
		{ t = 0.06, x = -11, n = 4, dir = -1 },
		{ t = 1.375, x = 38, n = 8, dir = 1 },
		{ t = 1.375, x = 8, n = 5, dir = -1 },
	],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([
		{ fx = SLASH, t = A },
		{ fx = DOUBLE, t = B, x = STEP },
		{ fx = CLEAVE, t = C, x = STEP * 2.0 },
	], o)
