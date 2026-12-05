extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/heart-lost",
	"category": "ui",
	"theme": "Shattering Crimson Vessel",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.42,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 0.28, "seed_off": 11,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.58, 0.0],
				"scale0": [0.42, 0.48, 0.36], "scale1": [0.5, 0.54, 0.42],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.12,
				"hdr": 4.5, "style": S.SOLID_CRYSTAL, "ease": S.EASE_POP,
			}),
			S.bolts({
				"t0": 0.12, "t1": 0.34, "count": 6, "seed_off": 29,
				"pos0": [0.0, 1.92, 0.0], "pos1": [0.0, 1.18, 0.0],
				"scale0": [0.08, 1.0, 0.08], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 6.0, "spread": 0.28, "speed": 22.0, "turbulence": 0.85,
			}),
			S.shell({
				"t0": 0.15, "t1": 0.38, "seed_off": 47,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.35, 1.35, 1.35],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.58,
				"hdr": 6.2, "turbulence": 0.25, "ease": S.EASE_POP,
			}),
			S.solid({
				"t0": 0.22, "t1": 0.96, "count": 16, "seed_off": 67,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 0.5, 0.0],
				"scale0": [0.22, 0.26, 0.16], "scale1": [0.12, 0.15, 0.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.8, 5.2, 4.4],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.38,
				"hdr": 3.9, "style": S.SOLID_SHARD, "dark_core": 0.65,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.42,
				"speed": 3.6, "gravity": -8.8, "drag": 0.75,
				"life_min": 0.5, "life_max": 0.95,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.22, "t1": 1.0, "count": 34, "seed_off": 89,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.55, 0.55, 0.55],
				"c0": 1, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.58,
				"hdr": 0.7, "style": S.PARTICLE_ASH, "dark_core": 0.8,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55,
				"speed": 2.4, "gravity": -1.3, "drag": 1.6,
				"turbulence": 0.45, "life_min": 0.45, "life_max": 0.95,
			}),
			S.ribbon({
				"t0": 0.26, "t1": 0.98, "seed_off": 113,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.55, 0.35, 0.55], "scale1": [0.68, 0.35, 0.68],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 0.0, 1.2],
				"c0": 1, "c1": 0, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 2.2, "dark_core": 1.0, "ease": S.EASE_OUT_QUAD,
			}),
			S.light({
				"t0": 0.0, "t1": 0.78, "seed_off": 149,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.8, "light_range": 6.8,
				"turbulence": 0.3, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
