extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/shatter-wipe",
	"category": "transitions",
	"theme": "Shattering Dark-Glass Veil",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.70,
	"shake": 0.65,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.58, "seed_off": 11,
				"pos0": [0.0, 3.85, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.0, 2.2, 0.5], "scale1": [3.1, 2.2, 0.5],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.0, "turbulence": 0.14, "dark_core": 1.0, "ease": S.EASE_OUT_QUAD,
			}),
			S.bolts({
				"t0": 0.45, "t1": 0.62, "count": 14, "seed_off": 29,
				"pos0": [0.0, 1.45, 0.0], "pos1": [2.6, 2.4, 0.0],
				"scale0": [0.09, 1.0, 0.09], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.3,
				"hdr": 5.8, "spread": 1.5, "speed": 20.0, "turbulence": 0.85,
			}),
			S.shell({
				"t0": 0.55, "t1": 0.66, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.4, 0.4, 0.4], "scale1": [3.2, 2.4, 2.4],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.6,
				"hdr": 6.4, "turbulence": 0.2, "ease": S.EASE_POP,
			}),
			S.solid({
				"t0": 0.57, "t1": 1.0, "count": 46, "seed_off": 67,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, -0.4, 0.0],
				"scale0": [0.34, 0.48, 0.16], "scale1": [0.22, 0.34, 0.12],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.2, 4.8, 6.0],
				"c0": 2, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.35,
				"hdr": 3.8, "style": S.SOLID_SHARD, "dark_core": 0.72,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.65,
				"speed": 5.8, "gravity": -10.8, "drag": 0.55,
				"life_min": 0.55, "life_max": 1.0,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.57, "t1": 0.98, "count": 48, "seed_off": 89,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.5,
				"speed": 6.2, "gravity": -6.5, "drag": 1.2,
				"life_min": 0.4, "life_max": 0.95,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.58, "t1": 0.96, "count": 26, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [1.05, 1.05, 1.05],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.6,
				"hdr": 0.65, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.6,
				"speed": 2.8, "gravity": -1.4, "drag": 2.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.light({
				"t0": 0.46, "t1": 0.94, "seed_off": 149,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "light_range": 10.0,
				"turbulence": 0.25, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
