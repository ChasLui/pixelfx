const CH = preload("res://addons/pixelfx/core/chain.gd")
const SLASH = preload("res://addons/pixelfx/fx/melee/sword-slash.gd")
const CRIT = preload("res://addons/pixelfx/fx/impacts/crit-hit.gd")

const META := {
	name = "Dash strike",
	desc = "A crouch, then he's across the floor in a blur of after-images and already cutting: a critical hit, a beat, and he hops back to where he started.",
	tags = ["move", "melee", "sword", "dash", "crit", "one-shot"],
	size = Vector2i(372, 156),
	origin = Vector2i(66, 136),
	duration = 2.3,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const CUT := 0.16
const HIT := CUT + 0.06
const AT := 116.0
const TX := 176.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.5, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = 0 }],
		[-0.16, { crouch = 6, fx = -3, fy = -17, bx = 9, by = -23, ffx = 11, fbx = -10, weapon = "sword", sa = 3.05, x = -2, lean = 6 }],
		[-0.01, { crouch = 6, fx = -3, fy = -17, bx = 9, by = -23, ffx = 11, fbx = -10, weapon = "sword", sa = 3.05, x = -3, lean = 6 }],
		[0.0, { crouch = 6, fx = -3, fy = -17, bx = 9, by = -23, ffx = 11, fbx = -10, weapon = "sword", sa = 3.05, x = 8, lean = 6, ghost = 1 }, "snap"],
		[0.14, { crouch = 6, fx = -3, fy = -17, bx = 9, by = -23, ffx = 11, fbx = -10, weapon = "sword", sa = 3.05, x = AT - 6.0, lean = 6, ghost = 1 }, "line"],
		[0.145, { crouch = 3, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -7, weapon = "sword", sa = -2.65, x = AT - 4.0, lean = -2, armsFront = true }, "snap"],
		[CUT, { crouch = 2, fx = 16, fy = -37, bx = -7, by = -24, ffx = 11, fbx = -10, weapon = "sword", sa = -1.45, x = AT, lean = 3 }, "snap"],
		[HIT, { crouch = 5, fx = 20, fy = -21, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = AT + 2.0, lean = 5, toeB = true }, "snap"],
		[0.75, { crouch = 4, fx = 20, fy = -21, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = AT + 2.0, lean = 4, toeB = true }],
		[1.25, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = AT + 2.0 }],
		[1.32, { crouch = 5, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = AT + 2.0, lean = -2 }, "snap"],
		[1.4, { crouch = 0, fx = 13, fy = -31, bx = -8, by = -28, ffx = 6, ffy = -8, fbx = -6, fby = -6, weapon = "sword", sa = -0.9, x = AT - 28.0, y = -14, lean = -3, ghost = 1 }, "snap"],
		[1.6, { crouch = 0, fx = 13, fy = -31, bx = -8, by = -28, ffx = 6, ffy = -8, fbx = -6, fby = -6, weapon = "sword", sa = -0.9, x = 22, y = -18, lean = -3, ghost = 1 }, "line"],
		[1.74, { crouch = 5, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = 0, y = 0 }, "line"],
		[2.2, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = 0 }],
	],
	hits = [{ t = HIT, stop = 0.17, shake = 0.26, amp = 3, push = 3.4, straw = 32 }],
	dust = [{ t = 0, x = 0, n = 8, dir = -1 }, { t = 0.14, x = AT - 6.0, n = 7 }, { t = 1.74, x = 0, n = 6 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([
		{ fx = SLASH, t = CUT, x = AT },
		{ fx = CRIT, t = HIT, x = TX - 10.0, height = 28.0 },
	], o)
