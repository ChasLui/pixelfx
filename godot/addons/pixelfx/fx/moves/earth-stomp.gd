const CH = preload("res://addons/pixelfx/core/chain.gd")
const SPIKE = preload("res://addons/pixelfx/fx/nature/earth-spike.gd")

const META := {
	name = "Earth stomp",
	desc = "A knee comes up, the boot slams down, the floor heaves under the target and a stone spike rams up through it.",
	tags = ["move", "earth", "spell", "stomp", "one-shot"],
	size = Vector2i(290, 142),
	origin = Vector2i(50, 128),
	duration = 3.46,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const STOMP := 0.06
const RAM := STOMP + 0.43
const TX := 112.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.5, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.14, { crouch = 1, fx = 3, fy = -34, bx = 11, by = -30, ffx = 9, ffy = -15, fbx = -5, lean = -3 }],
		[0.055, { crouch = 1, fx = 3, fy = -34, bx = 11, by = -30, ffx = 9, ffy = -17, fbx = -5, lean = -3 }],
		[STOMP, { crouch = 7, fx = 14, fy = -14, bx = -5, by = -18, ffx = 11, fbx = -9, lean = 3 }, "snap"],
		[RAM + 0.5, { crouch = 5, fx = 14, fy = -14, bx = -5, by = -18, ffx = 11, fbx = -9, lean = 3 }],
		[RAM + 1.1, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[3.46, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = STOMP, stop = 0.1, shake = 0.2, amp = 3, target = false },
		{ t = RAM, stop = 0.14, shake = 0.28, amp = 3, push = -3.2, straw = 30, y = -10 },
	],
	dust = [{ t = STOMP, x = 11, n = 9 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([{ fx = SPIKE, t = STOMP, x = TX }], o)
