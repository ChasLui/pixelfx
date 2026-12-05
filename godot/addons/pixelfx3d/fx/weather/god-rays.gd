extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/god-rays",
	"category": "weather",
	"theme": "erdtree-light-shafts",
	"duration": 10.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Primary slanted golden Erdtree cathedral light shaft
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [3.5, 9.4, -2.2], "pos1": [-0.6, 0.0, 0.6],
				"rot0": [0.35, 0.0, 0.25], "rot1": [0.35, 0.4, 0.25],
				"scale0": [0.55, 1.0, 0.55], "scale1": [0.74, 1.0, 0.74],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 1.15, "style": S.BEAM_PILLAR, "swirl": 0.45,
				"turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			# Warm golden inner strand inside the main shaft
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [3.5, 9.4, -2.2], "pos1": [-0.6, 0.0, 0.6],
				"rot0": [0.35, 0.0, 0.25], "rot1": [0.35, 0.4, 0.25],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.35, 1.0, 0.35],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 1.2, "style": S.BEAM_PILLAR, "swirl": 0.6,
				"turbulence": 0.16, "ease": S.EASE_PULSE,
			}),
			# Parallel flanking shaft to the left
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [1.1, 8.9, -3.5], "pos1": [-3.0, 0.0, -0.7],
				"rot0": [0.35, 0.0, 0.25], "rot1": [0.35, -0.35, 0.25],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.58, 1.0, 0.58],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 0.85, "style": S.BEAM_PILLAR, "swirl": 0.3,
				"turbulence": 0.25, "ease": S.EASE_IN_OUT,
			}),
			# Parallel flanking shaft to the right
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [5.7, 8.6, -0.5], "pos1": [1.7, 0.0, 2.2],
				"rot0": [0.35, 0.0, 0.25], "rot1": [0.35, 0.3, 0.25],
				"scale0": [0.38, 1.0, 0.38], "scale1": [0.54, 1.0, 0.54],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 0.9, "style": S.BEAM_PILLAR, "swirl": -0.35,
				"turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
			# Sunbeam-illuminated golden dust motes lazily tumbling in the shafts
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 48, "seed_off": 71,
				"pos0": [0.6, 5.4, 0.0], "pos1": [-0.4, 0.5, 0.4],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 7.5, "speed": 0.5, "gravity": -0.16, "drag": 1.1,
				"swirl": 0.45, "turbulence": 0.8, "life_min": 0.45, "life_max": 0.95,
			}),
			# Bright sunlit oval pool where the main god-ray strikes the arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [-0.6, 0.025, 0.6], "pos1": [-0.6, 0.025, 0.6],
				"scale0": [4.8, 1.0, 4.8], "scale1": [5.6, 1.0, 5.6],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Warm golden cathedral light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.5, 4.2, 0.0], "pos1": [0.5, 4.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.5, "light_range": 20.0, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
