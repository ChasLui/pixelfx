extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/star-iris",
	"category": "transitions",
	"theme": "Erdtree Starlight Portal",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.1,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 0.5, "count": 5, "seed_off": 13,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.2, 0.85, 3.2], "scale1": [0.22, 0.42, 0.22],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 0.0, 3.14],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.22,
				"hdr": 4.4, "spread": 0.25, "stretch": 0.55,
				"dark_core": 0.85, "ease": S.EASE_IN_QUAD,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.54, "count": 36, "seed_off": 31,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_IMPLODE, "spread": 2.4,
				"speed": 2.8, "swirl": 3.4, "turbulence": 0.22,
				"life_min": 0.35, "life_max": 0.82,
			}),
			S.shell({
				"t0": 0.45, "t1": 0.58, "seed_off": 53,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [1.25, 1.25, 1.25],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.58,
				"hdr": 6.6, "turbulence": 0.15, "ease": S.EASE_POP,
			}),
			S.ribbon({
				"t0": 0.52, "t1": 1.0, "count": 5, "seed_off": 79,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.22, 0.45, 0.22], "scale1": [3.5, 0.9, 3.5],
				"rot0": [1.57, 0.0, 3.14], "rot1": [1.57, 0.0, 6.28],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 5.1, "spread": 0.25, "stretch": 0.6,
				"dark_core": 0.8, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.52, "t1": 0.98, "count": 44, "seed_off": 103,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.48,
				"hdr": 5.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 0.5,
				"speed": 6.2, "swirl": 2.4, "drag": 1.4,
				"life_min": 0.38, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "light_range": 9.5,
				"turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
		],
	}
