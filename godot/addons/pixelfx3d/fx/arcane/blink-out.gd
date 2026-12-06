extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/blink-out",
	"category": "arcane",
	"theme": "Carian Phase Step Vanish",
	"duration": 1.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.91,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.bolts({
				"t0": 0.0, "t1": 0.48, "count": 8, "seed_off": 17,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.9, 0.0],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 5.0, "spread": 0.65, "speed": 20.0, "turbulence": 0.7,
			}),
			S.decal({
				"t0": 0.0, "t1": 0.62, "seed_off": 23,
				"pos0": [0.0, 0.024, 0.0], "pos1": [0.0, 0.024, 0.0],
				"scale0": [2.6, 1.0, 2.6], "scale1": [0.35, 1.0, 0.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.32,
				"hdr": 3.4, "style": S.DECAL_RUNE, "ease": S.EASE_IN_QUAD,
			}),
			S.decal({
				"t0": 0.06, "t1": 0.58, "seed_off": 29,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.4, 1.0, 2.4], "scale1": [0.22, 1.0, 0.22],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.8, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.25,
				"hdr": 4.0, "style": S.DECAL_RING, "ease": S.EASE_IN_QUAD,
			}),
			S.burst({
				"t0": 0.04, "t1": 0.52, "count": 18, "seed_off": 43,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.25,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_IMPLODE,
				"spread": 1.9, "speed": 3.8, "swirl": 3.5, "stretch": 1.0,
				"life_min": 0.5, "life_max": 0.9,
			}),
			S.shell({
				"t0": 0.20, "t1": 0.58, "seed_off": 59,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.92, 1.28, 0.92], "scale1": [0.08, 1.65, 0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.2,
				"hdr": 5.0, "style": 1, "turbulence": 0.2, "ease": S.EASE_IN_QUAD,
			}),
			S.beam({
				"t0": 0.40, "t1": 0.68, "seed_off": 73,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.36, 1.0, 0.36], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 6.2, "style": S.BEAM_LASER, "swirl": 2.4, "ease": S.EASE_OUT_QUAD,
			}),
			S.burst({
				"t0": 0.50, "t1": 0.78, "count": 3, "seed_off": 83,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [1.18, 1.18, 1.18], "scale1": [0.08, 0.08, 0.08],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.5,
				"hdr": 6.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.4, "gravity": 0.0, "drag": 2.4,
				"stretch": 0.0, "ease": S.EASE_POP,
			}),
			S.burst({
				"t0": 0.52, "t1": 0.98, "count": 22, "seed_off": 97,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.25, "speed": 5.2, "gravity": -1.8, "drag": 2.4,
				"stretch": 2.8, "life_min": 0.4, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.52, "t1": 0.96, "count": 8, "seed_off": 107,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_RING,
				"spread": 0.9, "speed": 1.4, "gravity": 0.6, "drag": 1.8,
				"swirl": -2.4, "stretch": 0.0, "life_min": 0.45, "life_max": 0.94,
			}),
			S.burst({
				"t0": 0.54, "t1": 1.0, "count": 14, "seed_off": 113,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 0, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 0.95, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.5, "speed": 1.2, "gravity": 0.9, "drag": 1.4,
				"stretch": 1.0,
			}),
			S.light({
				"t0": 0.36, "t1": 0.78, "seed_off": 139,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 5.8, "light_range": 9.5, "ease": S.EASE_PULSE,
			}),
		],
	}
