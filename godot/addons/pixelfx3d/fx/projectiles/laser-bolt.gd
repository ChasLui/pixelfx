extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/laser-bolt",
	"category": "projectiles",
	"theme": "destined_crimson_bolt",
	"duration": 0.5,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["ancient_lightning"],
		"layers": [
			# White-hot rounded leading nose capsule
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.95, 0.0, 0.0], "pos1": [0.95, 0.0, 0.0],
				"scale0": [0.34, 0.13, 0.13], "scale1": [0.38, 0.15, 0.15],
				"c0": 3, "c1": 2, "hdr": 6.6, "turbulence": 0.15,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Inner searing white-crimson laser beam core
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [-1.35, 0.0, 0.0], "pos1": [0.98, 0.0, 0.0],
				"scale0": [0.11, 1.0, 0.11], "scale1": [0.09, 1.0, 0.09],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.BEAM_LASER,
				"speed": 12.0, "swirl": 1.5, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Outer crimson halo envelope tapering back
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [-1.85, 0.0, 0.0], "pos1": [0.85, 0.0, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.18, 1.0, 0.18],
				"c0": 2, "c1": 1, "hdr": 3.2, "style": S.BEAM_LASER,
				"speed": 9.0, "swirl": -2.0, "turbulence": 0.2,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Crackling red-lightning energy pulse racing down the bolt
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 71,
				"pos0": [0.88, 0.0, 0.0], "pos1": [-1.45, 0.0, 0.0],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.22, "speed": 22.0,
				"turbulence": 0.55, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Shimmering dashed energy tail dissolving behind the bolt
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 97,
				"pos0": [-0.55, 0.0, 0.0], "pos1": [-2.45, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.14, "speed": 3.5,
				"gravity": 0.0, "drag": 0.8, "turbulence": 0.25,
				"stretch": 4.2, "life_min": 0.25, "life_max": 0.65,
			}),
			# Crimson dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.45, 0.0, 0.0], "pos1": [0.45, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "light_range": 6.2,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
