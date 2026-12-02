const CH = preload("res://addons/pixelfx/core/chain.gd")
const MUZZLE = preload("res://addons/pixelfx/fx/projectiles/muzzle-shotgun.gd")
const ROCKET = preload("res://addons/pixelfx/fx/projectiles/rocket.gd")
const BLAST = preload("res://addons/pixelfx/fx/explosions/small-explosion.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

const META := {
	name = "Rocket launcher",
	desc = "He drops to one knee, shoulders the tube and fires: the kick shoves him back along the floor, the rocket crawls out on its jet and the target goes up.",
	tags = ["move", "gun", "rocket", "projectile", "explosion", "one-shot"],
	size = Vector2i(480, 244),
	origin = Vector2i(178, 198),
	duration = HIT + 5.4,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { seed = 1 },
}

const FIRE := 0.6
const FLY := 0.56
const HIT := FIRE + FLY
const TX := 200.0
const MY := -21.0
const MX := 34.0

const ACT := {
	target = { x = TX },
	poses = [
		[-0.52, { crouch = 3, fx = 9, fy = -19, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "launcher", two = true, sa = -1 }],
		[-0.18, { crouch = 6, lean = 2, fx = 9, fy = -17, bx = 9, by = -21, ffx = 12, fbx = -9, weapon = "launcher", two = true, sa = 0 }],
		[0.599, { crouch = 7, lean = 2, fx = 9, fy = -17, bx = 9, by = -21, ffx = 12, fbx = -9, weapon = "launcher", two = true, sa = 0 }],
		[FIRE, { crouch = 5, lean = -4, fx = 4, fy = -19, bx = 9, by = -21, ffx = 12, fbx = -9, weapon = "launcher", two = true, sa = -0.12, x = -6 }, "snap"],
		[0.96, { crouch = 6, lean = 2, fx = 9, fy = -17, bx = 9, by = -21, ffx = 12, fbx = -9, weapon = "launcher", two = true, sa = 0, x = -6 }],
		[HIT + 0.9, { crouch = 5, lean = 1, fx = 9, fy = -17, bx = 9, by = -21, ffx = 12, fbx = -9, weapon = "launcher", two = true, sa = 0, x = -6 }],
		[HIT + 1.5, { crouch = 3, fx = 9, fy = -19, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "launcher", two = true, sa = -1, x = -3 }],
		[HIT + 2.2, { crouch = 3, fx = 9, fy = -19, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "launcher", two = true, sa = -1, x = 0 }],
		[HIT + 5.4, { crouch = 3, fx = 9, fy = -19, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "launcher", two = true, sa = -1 }],
	],
	hits = [
		{ t = FIRE, stop = 0.06, shake = 0.22, amp = 2, target = false },
		{ t = HIT, stop = 0.2, shake = 0.45, amp = 4, push = 3.8, straw = 44, skin = "char" },
		{ t = HIT + 4.8, push = 0, straw = 0, flash = 0, skin = null },
	],
	dust = [{ t = FIRE, x = -16, n = 10, dir = -1 }],
}

static func create(o: Dictionary) -> RefCounted:
	return CH.chain([
		{ fx = MUZZLE, t = FIRE, x = MX, height = -MY },
		{ fx = ROCKET, t = FIRE, until = HIT, x = func(tt: float) -> float: return MX + 10.0 + M.pow(tt - FIRE, 1.5) * ((TX - MX - 16.0) / M.pow(FLY, 1.5)), y = MY },
		{ fx = BLAST, t = HIT, x = TX },
	], o)
