extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/star-fall",
	"category": "arcane",
	"theme": "Founding Rain of Stars",
	"duration": 2.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.05,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.92, "seed_off": 7,
				"pos0": [0.0, 0.024, 0.0], "pos1": [0.0, 0.024, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [3.85, 1.0, 3.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 3.6, "style": S.DECAL_RUNE,
			}),
			S.shell({
				"t0": 0.0, "t1": 0.56, "seed_off": 13,
				"pos0": [1.8, 6.6, -1.0], "pos1": [1.8, 6.6, -1.0],
				"scale0": [0.4, 0.2, 0.4], "scale1": [2.2, 0.65, 2.2],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.6, "turbulence": 0.4, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.14, "t1": 0.50, "seed_off": 29,
				"pos0": [2.4, 7.2, -1.4], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.8, "style": S.BEAM_LASER, "swirl": 2.6, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.24, "t1": 0.72, "count": 3, "seed_off": 43,
				"pos0": [3.2, 6.8, -0.6], "pos1": [0.8, 0.05, 0.6],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.BEAM_LASER, "spread": 1.35, "swirl": 2.0,
			}),
			S.solid({
				"t0": 0.12, "t1": 0.78, "count": 12, "seed_off": 61,
				"pos0": [1.2, 6.4, -0.5], "pos1": [0.0, 0.1, 0.0],
				"scale0": [0.22, 0.58, 0.22], "scale1": [0.14, 0.38, 0.14],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 4.6, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 2.8, "speed": 4.2, "gravity": -16.0, "drag": 0.15,
				"life_min": 0.4, "life_max": 0.85,
			}),
			S.stream({
				"t0": 0.08, "t1": 0.82, "count": 32, "seed_off": 79,
				"pos0": [1.1, 6.6, -0.4], "pos1": [-0.3, 0.05, 0.2],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.8, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 3.1, "speed": 6.5, "gravity": -18.0, "drag": 0.1,
				"stretch": 3.6, "life_min": 0.32, "life_max": 0.72,
			}),
			S.shell({
				"t0": 0.34, "t1": 0.68, "seed_off": 97,
				"pos0": [0.0, 0.42, 0.0], "pos1": [0.0, 0.42, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [2.4, 1.5, 2.4],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 5.4, "style": 1, "turbulence": 0.3, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.34, "t1": 0.92, "seed_off": 113,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [4.6, 1.0, 4.6],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.36, "t1": 0.96, "count": 20, "seed_off": 131,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_CONE,
				"spread": 1.6, "speed": 4.6, "gravity": -6.0, "drag": 1.6,
				"stretch": 0.0, "life_min": 0.4, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.36, "t1": 0.98, "count": 10, "seed_off": 143,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_RING,
				"spread": 2.2, "speed": 1.8, "gravity": 0.8, "drag": 1.5,
				"swirl": 2.2, "stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.16, "t1": 0.88, "seed_off": 157,
				"pos0": [1.4, 4.8, -0.7], "pos1": [0.0, 0.9, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 6.0, "light_range": 12.0, "ease": S.EASE_PULSE,
			}),
		],
	}
