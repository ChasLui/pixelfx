const CH = preload("res://addons/pixelfx/core/chain.gd")
const STRIKE = preload("res://addons/pixelfx/fx/lightning/lightning-strike.gd")

const META := {
	name = "Lightning call",
	desc = "An arm goes up, a sigil lights under the target, and on the downswing a thick bolt comes down on it; the target jolts through the aftershocks.",
	tags = ["move", "lightning", "spell", "strike", "one-shot"],
	size = Vector2i(290, 266),
	origin = Vector2i(42, 231),
	duration = 3.0,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const BOLT := 0.76
const TX := 130.0

const ACT := {
	target = { x = TX },
	poses = [
		[0.0, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.26, { crouch = 1, lean = -2, fx = 2, fy = -44, bx = 8, by = -19, ffx = 7, fbx = -5 }],
		[BOLT - 0.04, { crouch = -1, lean = -2, fx = 2, fy = -44, bx = 8, by = -19, ffx = 7, fbx = -5, y = -1 }],
		[BOLT, { crouch = 5, lean = 5, fx = 18, fy = -27, bx = -7, by = -24, ffx = 12, fbx = -10, toeB = true }, "snap"],
		[1.4, { crouch = 3, lean = 4, fx = 18, fy = -27, bx = -7, by = -24, ffx = 12, fbx = -10, toeB = true }],
		[2.0, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[3.0, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = BOLT, stop = 0.14, shake = 0.32, amp = 3, push = 2.8, straw = 24, skin = "shock", shiver = 1.2 },
		{ t = 1.04, stop = 0.03, push = 1.2, straw = 8 },
		{ t = 1.26, stop = 0.03, push = -1, straw = 6 },
		{ t = 2.5, push = 0, straw = 0, flash = 0, skin = null },
	],
	dust = [{ t = BOLT, x = 14, n = 6, dir = 1 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([{ fx = STRIKE, t = 0, x = TX }], o)
