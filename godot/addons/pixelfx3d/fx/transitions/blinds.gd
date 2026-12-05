extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/blinds",
	"category": "transitions",
	"theme": "Erdtree Venetian Light Slats",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.96,
	"shake": 0.1,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 0.56, "count": 6, "seed_off": 11,
				"pos0": [0.0, 2.75, 0.0], "pos1": [0.0, 0.25, 0.0],
				"scale0": [2.8, 0.45, 2.8], "scale1": [3.2, 0.72, 3.2],
				"rot0": [0.1, 0.0, 0.0], "rot1": [1.5, 0.0, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.22,
				"hdr": 3.8, "spread": 0.45, "stretch": 0.65,
				"dark_core": 0.9, "ease": S.EASE_OUT_CUBIC,
			}),
			S.beam({
				"t0": 0.14, "t1": 0.62, "count": 5, "seed_off": 29,
				"pos0": [-2.8, 1.45, 0.0], "pos1": [2.8, 1.45, 0.0],
				"scale0": [0.12, 1.0, 0.12], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 5.2, "style": S.BEAM_LASER, "spread": 0.95,
				"speed": 2.8, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.06, "t1": 0.94, "count": 36, "seed_off": 47,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.4,
				"speed": 0.85, "gravity": -0.35, "drag": 1.1,
				"turbulence": 0.35, "life_min": 0.4, "life_max": 0.88,
			}),
			S.shell({
				"t0": 0.42, "t1": 0.62, "seed_off": 67,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [1.8, 1.2, 1.8], "scale1": [2.9, 1.9, 2.9],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.55,
				"hdr": 4.5, "turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.5, "t1": 1.0, "count": 6, "seed_off": 89,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [3.2, 0.7, 3.2], "scale1": [2.6, 0.35, 2.6],
				"rot0": [1.5, 0.0, 0.0], "rot1": [0.0, 0.0, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.5,
				"hdr": 4.2, "spread": 0.45, "stretch": 0.6,
				"dark_core": 0.85, "ease": S.EASE_OUT_QUAD,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 1.5, 0.0], "pos1": [0.0, 1.5, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.0, "light_range": 9.0,
				"turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
