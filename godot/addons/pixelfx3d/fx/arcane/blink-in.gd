extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/blink-in",
	"category": "arcane",
	"theme": "Carian Phase Step Arrival",
	"duration": 1.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.54,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.burst({
				"t0": 0.0, "t1": 0.42, "count": 22, "seed_off": 11,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.3,
				"hdr": 4.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_IMPLODE,
				"spread": 2.2, "speed": 4.5, "gravity": 0.0, "swirl": 4.2,
				"stretch": 2.8, "life_min": 0.55, "life_max": 0.95,
			}),
			S.decal({
				"t0": 0.10, "t1": 0.88, "seed_off": 23,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.DECAL_RUNE,
			}),
			S.beam({
				"t0": 0.24, "t1": 0.62, "seed_off": 37,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.05, 1.0, 0.05], "scale1": [0.46, 1.0, 0.46],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.52,
				"hdr": 5.8, "style": S.BEAM_LASER, "swirl": 2.0, "ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.32, "t1": 0.74, "seed_off": 53,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.14, 1.25, 0.14], "scale1": [0.95, 1.38, 0.95],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 5.2, "style": 1, "turbulence": 0.22, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.32, "t1": 0.84, "count": 6, "seed_off": 61,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.16, 0.48, 0.16], "scale1": [0.08, 0.24, 0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.2, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_RING,
				"spread": 1.15, "speed": 1.8, "gravity": 0.8, "swirl": 2.4,
				"life_min": 0.5, "life_max": 0.92,
			}),
			S.decal({
				"t0": 0.34, "t1": 0.86, "seed_off": 71,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.3, 1.0, 0.3], "scale1": [3.1, 1.0, 3.1],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 4.6, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.36, "t1": 0.96, "count": 16, "seed_off": 89,
				"pos0": [0.0, 1.1, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.3, "speed": 3.8, "gravity": -1.4, "drag": 2.2,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.35, "t1": 0.94, "count": 10, "seed_off": 97,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_RING,
				"spread": 1.1, "speed": 1.6, "gravity": 0.6, "drag": 1.8,
				"swirl": 2.6, "stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.40, "t1": 1.0, "count": 12, "seed_off": 107,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.68, 0.68, 0.68],
				"c0": 1, "c1": 0, "alpha_in": 0.14, "alpha_out": 0.55,
				"hdr": 0.6, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.55, "speed": 1.1, "gravity": 0.8, "drag": 1.6,
				"stretch": 1.0,
			}),
			S.light({
				"t0": 0.26, "t1": 0.82, "seed_off": 131,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 5.6, "light_range": 9.5, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
