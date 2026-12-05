extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/heart-pickup",
	"category": "pickups",
	"theme": "crimson-vitality-heart",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Pulsing crimson-gold vitality heart crystal
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 1.02, 0.0],
				"scale0": [0.42, 0.48, 0.34], "scale1": [0.54, 0.60, 0.42],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_PULSE,
			}),
			# First heartbeat (lub) expanding vitality pulse shell
			S.shell({
				"t0": 0.0, "t1": 0.56, "seed_off": 29,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 0.96, 0.0],
				"scale0": [0.34, 0.38, 0.34], "scale1": [0.92, 0.96, 0.92],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 3.8, "turbulence": 0.22, "ease": S.EASE_OUT_CUBIC,
			}),
			# Second heartbeat (dub) echoing pulse shell
			S.shell({
				"t0": 0.28, "t1": 0.88, "seed_off": 43,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 0.96, 0.0],
				"scale0": [0.30, 0.34, 0.30], "scale1": [0.76, 0.80, 0.76],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 3.0, "turbulence": 0.25, "ease": S.EASE_OUT_QUAD,
			}),
			# Rising warm vitality orbs floating upward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 59,
				"pos0": [0.0, 0.78, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.48, "speed": 1.0, "gravity": 1.35, "drag": 0.6,
				"swirl": 1.1, "turbulence": 0.45, "life_min": 0.45, "life_max": 0.92,
			}),
			# Crisp white-gold heartbeat glints
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 73,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.55, "speed": 0.65, "gravity": 0.4, "drag": 1.4,
				"life_min": 0.35, "life_max": 0.78,
			}),
			# Floor crimson pulse ring syncing to the heartbeat
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [1.55, 1.0, 1.55],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 2.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			# Pulsing crimson-gold life light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 0.96, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "light_range": 6.2, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
