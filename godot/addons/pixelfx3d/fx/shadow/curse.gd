extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/curse",
	"category": "shadow",
	"theme": "Destined Death Hex Stamp",
	"duration": 3.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.85,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			S.burst({
				"t0": 0.0, "t1": 0.30, "count": 24, "seed_off": 11,
				"pos0": [0.0, 2.25, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.25,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_IMPLODE,
				"spread": 1.45, "speed": 3.2, "swirl": 3.6, "life_min": 0.5, "life_max": 0.9,
			}),
			S.solid({
				"t0": 0.22, "t1": 0.78, "seed_off": 29,
				"pos0": [0.0, 2.55, 0.0], "pos1": [0.0, 2.02, 0.0],
				"scale0": [0.64, 0.72, 0.56], "scale1": [0.48, 0.54, 0.44],
				"rot0": [0.0, -0.25, 0.0], "rot1": [0.0, 0.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.22,
				"hdr": 4.8, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.26, "t1": 0.48, "seed_off": 43,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [1.55, 1.55, 1.55],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 5.4, "turbulence": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			S.bolts({
				"t0": 0.28, "t1": 0.72, "count": 8, "seed_off": 61,
				"pos0": [0.0, 2.05, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [0.09, 1.0, 0.09], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.38,
				"hdr": 4.8, "spread": 0.6, "speed": 14.0, "turbulence": 0.75,
				"dark_core": 1.0,
			}),
			S.shell({
				"t0": 0.30, "t1": 0.84, "seed_off": 79,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.02, 0.0],
				"scale0": [0.78, 1.15, 0.78], "scale1": [0.92, 1.28, 0.92],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 2.8, "turbulence": 0.52, "dark_core": 1.0, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.28, "t1": 0.94, "seed_off": 97,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [2.5, 1.0, 2.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.DECAL_HEX,
			}),
			S.stream({
				"t0": 0.32, "t1": 0.96, "count": 26, "seed_off": 113,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.78, 0.78, 0.78],
				"c0": 1, "c1": 0, "alpha_in": 0.14, "alpha_out": 0.5,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.85, "speed": 1.1, "gravity": 0.9, "swirl": 1.4,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.burst({
				"t0": 0.70, "t1": 1.0, "count": 26, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 2.0, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 0, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 1.5, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.45, "speed": 2.4, "gravity": -2.8, "drag": 1.3,
			}),
			S.light({
				"t0": 0.22, "t1": 0.90, "seed_off": 157,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.3, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.8, "light_range": 9.5, "ease": S.EASE_PULSE,
			}),
		],
	}
