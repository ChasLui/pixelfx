extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/laser-bolt",
	"category": "projectiles",
	"theme": "Destined Death Crimson Bolt",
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
			# White-crimson rounded leading nose capsule & sharp anamorphic glint
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.98, 0.0, 0.0], "pos1": [0.98, 0.0, 0.0],
				"scale0": [0.36, 0.14, 0.14], "scale1": [0.42, 0.16, 0.16],
				"c0": 3, "c1": 2, "hdr": 7.0, "turbulence": 0.16,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 19,
				"pos0": [1.08, 0.0, 0.0], "pos1": [1.12, 0.0, 0.0],
				"scale0": [0.92, 0.42, 1.0], "scale1": [0.16, 0.09, 0.16],
				"c0": 3, "c1": 2, "hdr": 7.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.05, "speed": 0.4,
				"stretch": 1.0, "life_min": 0.35, "life_max": 0.72,
			}),
			# Inner searing white-crimson laser beam core & outer sheath
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [-1.45, 0.0, 0.0], "pos1": [1.02, 0.0, 0.0],
				"scale0": [0.115, 1.0, 0.115], "scale1": [0.095, 1.0, 0.095],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.BEAM_LASER,
				"speed": 12.5, "swirl": 1.6, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [-1.95, 0.0, 0.0], "pos1": [0.88, 0.0, 0.0],
				"scale0": [0.26, 1.0, 0.26], "scale1": [0.19, 1.0, 0.19],
				"c0": 2, "c1": 1, "hdr": 3.6, "style": S.BEAM_LASER,
				"speed": 9.5, "swirl": -2.2, "turbulence": 0.20,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Dark-cored Destined Death calligraphic spiral ribbon around the lance
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 59,
				"pos0": [0.15, 0.0, 0.0], "pos1": [-0.35, 0.0, 0.0],
				"scale0": [0.42, 0.24, 0.42], "scale1": [0.54, 0.20, 0.54],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [6.283, 0.0, 1.5708],
				"c0": 2, "c1": 3, "dark_core": 1.0, "hdr": 4.6, "stretch": 0.54,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Crackling Ancient Dragon red-lightning energy pulse racing down the bolt
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 71,
				"pos0": [0.92, 0.0, 0.0], "pos1": [-1.55, 0.0, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.032, 1.0, 0.032],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.24, "speed": 24.0,
				"turbulence": 0.58, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Shimmering dashed energy tail & crimson ash motes dissolving behind
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 97,
				"pos0": [-0.55, 0.0, 0.0], "pos1": [-2.55, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.035, 0.035, 0.035],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.16, "speed": 3.8,
				"gravity": 0.0, "drag": 0.8, "turbulence": 0.25,
				"stretch": 4.0, "life_min": 0.25, "life_max": 0.65,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 113,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.25, 0.0, 0.0], "pos1": [-2.35, 0.15, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 0, "hdr": 2.4, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_LINE, "spread": 0.18, "speed": 2.2,
				"gravity": 0.4, "drag": 1.1, "stretch": 1.0,
				"life_min": 0.30, "life_max": 0.72,
			}),
			# Crimson dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.50, 0.0, 0.0], "pos1": [0.50, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.0, "light_range": 7.0,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
