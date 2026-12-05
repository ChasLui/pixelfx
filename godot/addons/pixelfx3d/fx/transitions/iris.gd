extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/iris",
	"category": "transitions",
	"theme": "Golden-Obsidian Spotlight Iris",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.12,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.48, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.4, 3.4, 2.2], "scale1": [0.22, 0.22, 0.22],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.18,
				"hdr": 3.8, "turbulence": 0.15, "dark_core": 1.0, "ease": S.EASE_IN_QUAD,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 0.5, "seed_off": 29,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.2, 0.9, 3.2], "scale1": [0.24, 0.5, 0.24],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.25,
				"hdr": 4.8, "stretch": 0.6, "dark_core": 0.8, "ease": S.EASE_IN_QUAD,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.54, "count": 28, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_IMPLODE, "spread": 2.2,
				"speed": 2.4, "swirl": 1.4, "turbulence": 0.3,
				"life_min": 0.4, "life_max": 0.85,
			}),
			S.shell({
				"t0": 0.45, "t1": 0.58, "seed_off": 67,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.05, 1.05, 1.05],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 6.6, "turbulence": 0.12, "ease": S.EASE_POP,
			}),
			S.ribbon({
				"t0": 0.52, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.22, 0.55, 0.22], "scale1": [3.5, 0.95, 3.5],
				"rot0": [1.57, 3.14, 0.0], "rot1": [1.57, 6.28, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 5.4, "stretch": 0.65, "dark_core": 0.75, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.52, "t1": 0.96, "count": 40, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.5, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.45,
				"speed": 6.4, "drag": 1.6, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.0, "light_range": 9.5,
				"turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
