const CH = preload("res://addons/pixelfx/core/chain.gd")
const CIRCLE = preload("res://addons/pixelfx/fx/arcane/magic-circle-cast.gd")
const METEOR = preload("res://addons/pixelfx/fx/fire/meteor.gd")

const META := {
	name = "Meteor call",
	desc = "A long chant: a circle draws itself round him, it flares, he points, and a burning rock comes down on the target and flattens the scene.",
	tags = ["move", "fire", "spell", "meteor", "ultimate", "one-shot"],
	size = Vector2i(380, 240),
	origin = Vector2i(92, 212),
	duration = HIT - 0.62 + 5,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const BOLT := 1.52
const HIT := 2.05
const TX := 170.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.34, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.0, { turn = 1.1, crouch = 1, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 1, ffx = -3, fbx = 4 }],
		[0.75, { turn = 1.1, crouch = 2, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 1, ffx = -3, fbx = 4 }],
		[1.4, { turn = 1.15, crouch = -1, fx = -7, fy = -44, bx = 8, by = -44, ffx = -3, fbx = 4 }],
		[BOLT - 0.02, { turn = 1.15, crouch = -1, fx = -7, fy = -44, bx = 8, by = -44, ffx = -3, fbx = 4, y = -1 }],
		[BOLT, { crouch = 3, lean = 5, fx = 17, fy = -37, bx = -6, by = -24, ffx = 12, fbx = -9, toeB = true }, "snap"],
		[HIT - 0.02, { crouch = 3, lean = 5, fx = 17, fy = -37, bx = -6, by = -24, ffx = 12, fbx = -9, toeB = true }],
		[HIT, { turn = 0.9, x = -3, crouch = 6, lean = -4, fx = -4, fy = -36, bx = 5, by = -33, ffx = 4, fbx = -4 }, "snap"],
		[HIT + 0.9, { turn = 0.9, x = -3, crouch = 3, lean = -2, fx = -4, fy = -36, bx = 5, by = -33, ffx = 4, fbx = -4 }],
		[HIT + 1.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = 0 }],
		[HIT + 4.3, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = BOLT, stop = 0.06, shake = 0.16, amp = 2, target = false },
		{ t = HIT, stop = 0.22, shake = 0.55, amp = 4, push = 3.8, straw = 44, skin = "char" },
		{ t = HIT + 3.9, push = 0, straw = 0, flash = 0, skin = null },
	],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([
		{ fx = CIRCLE, t = 0 },
		{ fx = METEOR, t = HIT - 0.62, x = TX },
	], o)
