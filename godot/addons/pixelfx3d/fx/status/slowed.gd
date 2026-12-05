extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/slowed",
	"category": "status",
	"theme": "Gravity Shackles & Heavy Time",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#120B24", "#4D3385", "#9B86D9", "#E8E2FF"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [1.58, 1.0, 1.58],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 2.9, "style": S.DECAL_RUNE, "ease": S.EASE_IN_OUT,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [2.0, 1.0, 2.0],
				"c0": 1, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 2.5, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 47,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [0.96, 0.65, 0.96], "scale1": [0.78, 0.65, 0.78],
				"rot0": [0.08, 0.0, 0.08], "rot1": [0.08, 1.57, 0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.38,
				"hdr": 3.2, "stretch": 0.55, "dark_core": 0.8, "ease": S.EASE_IN_OUT,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 67,
				"pos0": [0.0, 0.44, 0.0], "pos1": [0.0, 0.28, 0.0],
				"scale0": [0.86, 0.55, 0.86], "scale1": [0.7, 0.55, 0.7],
				"rot0": [-0.06, 1.57, -0.06], "rot1": [-0.06, 3.14, -0.06],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.38,
				"hdr": 3.0, "stretch": 0.55, "dark_core": 0.8, "ease": S.EASE_IN_OUT,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 89,
				"pos0": [0.0, 0.88, 0.0], "pos1": [0.0, 0.64, 0.0],
				"scale0": [0.14, 0.22, 0.14], "scale1": [0.14, 0.22, 0.14],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.4, 1.6, 0.4],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 2.7, "style": S.SOLID_SHARD, "dark_core": 0.75,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.88,
				"speed": 0.6, "gravity": -0.25, "drag": 1.2,
				"swirl": 0.9, "life_min": 0.7, "life_max": 1.0,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 113,
				"pos0": [0.0, 1.78, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 3.1, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.74,
				"speed": 0.45, "gravity": -1.15, "drag": 1.5,
				"swirl": 0.45, "turbulence": 0.15,
				"life_min": 0.5, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 0.9, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.6, "light_range": 5.2,
				"turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
