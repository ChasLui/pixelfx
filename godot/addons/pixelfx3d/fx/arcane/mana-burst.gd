extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/mana-burst",
	"category": "arcane",
	"theme": "Glintstone Nova Release",
	"duration": 1.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.58,
	"shake": 0.36,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.burst({
				"t0": 0.0, "t1": 0.28, "count": 20, "seed_off": 13,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.2,
				"hdr": 4.6, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_IMPLODE,
				"spread": 2.4, "speed": 5.2, "swirl": 4.0, "stretch": 2.8,
				"life_min": 0.6, "life_max": 0.95,
			}),
			S.shell({
				"t0": 0.24, "t1": 0.62, "seed_off": 29,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [2.85, 2.85, 2.85],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 5.8, "style": 1, "turbulence": 0.32, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.25, "t1": 0.68, "count": 2, "seed_off": 43,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.45, 0.55, 0.45], "scale1": [3.5, 0.85, 3.5],
				"rot0": [0.18, 0.0, 0.0], "rot1": [0.18, 4.2, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 4.8, "stretch": 0.5, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.25, "t1": 0.74, "seed_off": 59,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [4.8, 1.0, 4.8],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.52,
				"hdr": 5.0, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.27, "t1": 0.90, "seed_off": 73,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.9, 1.0, 0.9], "scale1": [3.4, 1.0, 3.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.6, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.DECAL_RUNE,
			}),
			S.solid({
				"t0": 0.26, "t1": 0.82, "count": 12, "seed_off": 89,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.2, 0.52, 0.2], "scale1": [0.08, 0.22, 0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.3, "speed": 5.8, "gravity": -6.5, "drag": 1.6,
			}),
			S.burst({
				"t0": 0.25, "t1": 0.56, "count": 4, "seed_off": 97,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [1.38, 1.38, 1.38], "scale1": [0.1, 0.1, 0.1],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.5,
				"hdr": 6.6, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.2, "speed": 0.5, "gravity": 0.0, "drag": 2.4,
				"stretch": 0.0, "ease": S.EASE_POP,
			}),
			S.burst({
				"t0": 0.26, "t1": 0.88, "count": 26, "seed_off": 107,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.25, "speed": 6.8, "gravity": -3.2, "drag": 2.0,
				"stretch": 3.0, "life_min": 0.4, "life_max": 0.9,
			}),
			S.burst({
				"t0": 0.30, "t1": 1.0, "count": 18, "seed_off": 127,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_RING,
				"spread": 1.8, "speed": 2.2, "gravity": 0.6, "drag": 1.5,
				"swirl": 2.4, "stretch": 0.0, "life_min": 0.5, "life_max": 1.0,
			}),
			S.light({
				"t0": 0.22, "t1": 0.78, "seed_off": 149,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 6.2, "light_range": 11.0, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
