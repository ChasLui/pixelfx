extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/smite",
	"category": "holy",
	"theme": "Golden Order Hammer of Judgment",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.62,
	"shake": 0.58,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.30, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.8, 1.0, 1.8], "scale1": [0.85, 1.0, 0.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.2,
				"hdr": 4.2, "style": S.DECAL_RUNE, "ease": S.EASE_IN_QUAD,
			}),
			S.decal({
				"t0": 0.18, "t1": 0.88, "seed_off": 19,
				"pos0": [0.0, 0.022, 0.0], "pos1": [0.0, 0.022, 0.0],
				"scale0": [0.9, 1.0, 0.9], "scale1": [3.9, 1.0, 3.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.4, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.44,
				"hdr": 3.6, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.18, "t1": 0.52, "seed_off": 29,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 9.6, 0.0],
				"scale0": [0.95, 1.0, 0.95], "scale1": [0.16, 1.0, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 6.6, "style": S.BEAM_PILLAR, "swirl": 2.4, "ease": S.EASE_OUT_CUBIC,
			}),
			S.bolts({
				"t0": 0.18, "t1": 0.46, "count": 14, "seed_off": 43,
				"pos0": [0.0, 9.6, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.14, 1.0, 0.14], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.4,
				"hdr": 6.8, "spread": 0.62, "speed": 20.0, "turbulence": 0.8,
			}),
			S.shell({
				"t0": 0.19, "t1": 0.54, "seed_off": 61,
				"pos0": [0.0, 0.48, 0.0], "pos1": [0.0, 0.48, 0.0],
				"scale0": [0.3, 0.3, 0.3], "scale1": [3.2, 2.1, 3.2],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 6.2, "turbulence": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.20, "t1": 0.68, "seed_off": 79,
				"pos0": [0.0, 0.036, 0.0], "pos1": [0.0, 0.036, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [5.6, 1.0, 5.6],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 5.0, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.20, "t1": 0.96, "seed_off": 97,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [1.3, 1.0, 1.3], "scale1": [3.7, 1.0, 3.7],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_QUAD,
			}),
			S.solid({
				"t0": 0.20, "t1": 0.84, "count": 12, "seed_off": 113,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.22, 0.28, 0.22], "scale1": [0.12, 0.16, 0.12],
				"c0": 0, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 1.8, "style": S.SOLID_ROCK, "emit_mode": S.EMIT_CONE,
				"spread": 0.95, "speed": 6.8, "gravity": -14.5, "drag": 0.6,
			}),
			S.burst({
				"t0": 0.18, "t1": 0.48, "count": 4, "seed_off": 121,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [1.55, 1.55, 1.55], "scale1": [0.12, 0.12, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.5,
				"hdr": 6.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.22, "speed": 0.55, "gravity": 0.0, "drag": 2.4,
				"stretch": 0.0, "ease": S.EASE_POP,
			}),
			S.burst({
				"t0": 0.20, "t1": 0.92, "count": 12, "seed_off": 127,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 3.2, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.6, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.6, "speed": 2.0, "gravity": 1.6, "swirl": 2.6,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.20, "t1": 0.88, "count": 28, "seed_off": 131,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CONE,
				"spread": 1.3, "speed": 7.6, "gravity": -9.0, "drag": 1.6,
				"stretch": 3.2, "life_min": 0.38, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.17, "t1": 0.76, "seed_off": 157,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 1.4, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 7.0, "light_range": 13.5, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
