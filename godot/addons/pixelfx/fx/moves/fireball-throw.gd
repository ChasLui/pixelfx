const CH = preload("res://addons/pixelfx/core/chain.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const CHARGE = preload("res://addons/pixelfx/fx/arcane/spell-charge.gd")
const FIREBALL = preload("res://addons/pixelfx/fx/fire/fireball.gd")
const BLAST = preload("res://addons/pixelfx/fx/explosions/small-explosion.gd")

const META := {
	name = "Fireball throw",
	desc = "He gathers fire in his hand, leans back and hurls it: the ball flies, the target takes it in a blast and comes out charred.",
	tags = ["move", "fire", "spell", "projectile", "explosion", "one-shot"],
	size = Vector2i(356, 244),
	origin = Vector2i(64, 198),
	duration = HIT + 5.4,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const THROW := 0.95
const FLY := 0.46
const HIT := THROW + FLY
const SPEED := 340.0
const TX := 190.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.42, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
		[0.08, { crouch = 4, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
		[0.5, { crouch = 4, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
		[0.92, { crouch = 5, fx = 17, fy = -22, bx = 5, by = -20, ffx = 10, fbx = -8, x = -3, lean = -2 }],
		[THROW, { crouch = 4, fx = 19, fy = -22, bx = -6, by = -24, ffx = 13, fbx = -10, x = 9, lean = 6, toeB = true }, "snap"],
		[1.39, { crouch = 3, fx = 19, fy = -22, bx = -6, by = -24, ffx = 13, fbx = -10, x = 9, lean = 4, toeB = true }],
		[HIT, { turn = 0.9, x = 7, crouch = 5, lean = -3, fx = -4, fy = -36, bx = 5, by = -33, ffx = 4, fbx = -4 }, "snap"],
		[2.11, { turn = 0.9, x = 7, crouch = 3, lean = -2, fx = -4, fy = -36, bx = 5, by = -33, ffx = 4, fbx = -4 }],
		[2.81, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = 4 }],
		[3.51, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
		[6.81, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
	],
	hits = [
		{ t = HIT, stop = 0.18, shake = 0.38, amp = 3, push = 3.4, straw = 34, skin = "char" },
		{ t = HIT + 4.8, push = 0, straw = 0, flash = 0, skin = null },
	],
	dust = [{ t = THROW, x = 13, n = 7, dir = 1 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([
		{ fx = CHARGE, t = 0.08, until = THROW, palette = C.PAL.fire },
		{ fx = FIREBALL, t = THROW, until = HIT, x = func(tt: float) -> float: return 28.0 + (tt - THROW) * SPEED, y = -22.0 },
		{ fx = BLAST, t = HIT, x = TX },
	], o)
