const CH = preload("res://addons/pixelfx/core/chain.gd")
const SMITE = preload("res://addons/pixelfx/fx/holy/smite.gd")

const META := {
	name = "Holy smite",
	desc = "Both hands go up and a glint marks the target; he brings them down and a bolt of light drops like a hammer, leaving the target blanched.",
	tags = ["move", "holy", "spell", "strike", "one-shot"],
	size = Vector2i(252, 182),
	origin = Vector2i(42, 151),
	duration = 2.8,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const BOLT := 0.47
const TX := 118.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.42, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.04, { turn = 1.15, crouch = -1, fx = -7, fy = -44, bx = 8, by = -44, ffx = -3, fbx = 4 }],
		[BOLT - 0.01, { turn = 1.15, crouch = -1, fx = -7, fy = -44, bx = 8, by = -44, ffx = -3, fbx = 4, y = -1 }],
		[BOLT, { crouch = 5, lean = 5, fx = 17, fy = -29, bx = 13, by = -25, ffx = 12, fbx = -10, toeB = true }, "snap"],
		[1.1, { crouch = 3, lean = 3, fx = 17, fy = -29, bx = 13, by = -25, ffx = 12, fbx = -10, toeB = true }],
		[1.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[2.8, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = BOLT, stop = 0.14, shake = 0.32, amp = 3, push = 2.8, straw = 24, skin = "holy", y = -30 },
		{ t = 2.3, push = 0, straw = 0, flash = 0, skin = null },
	],
	dust = [{ t = BOLT, x = 14, n = 6, dir = 1 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([{ fx = SMITE, t = 0, x = TX }], o)
