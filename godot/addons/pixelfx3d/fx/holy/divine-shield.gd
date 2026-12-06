extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/divine-shield",
	"category": "holy",
	"theme": "Golden Order Sanctuary Barrier",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 13,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [1.22, 1.28, 1.22], "scale1": [1.26, 1.32, 1.26],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "style": 1, "turbulence": 0.14, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [1.28, 0.36, 1.28], "scale1": [1.28, 0.36, 1.28],
				"rot0": [0.22, 0.0, 0.12], "rot1": [0.22, 6.28, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "stretch": 0.45, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 47,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [1.28, 0.32, 1.28], "scale1": [1.28, 0.32, 1.28],
				"rot0": [1.05, 0.0, 0.45], "rot1": [1.05, -6.28, 0.45],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "stretch": 0.4, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 67,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.4,
				"hdr": 4.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.24, "speed": 0.5, "swirl": 1.8, "stretch": 0.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 73,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.32, "speed": 0.4, "swirl": -1.6, "stretch": 0.0,
				"life_min": 0.5, "life_max": 0.95,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 83,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.45, 1.0, 2.45], "scale1": [2.45, 1.0, 2.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.9, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.036, 0.0], "pos1": [0.0, 0.036, 0.0],
				"scale0": [1.75, 1.0, 1.75], "scale1": [1.75, 1.0, 1.75],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 2, "c1": 0, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.45, 1.0, 2.45], "scale1": [2.62, 1.0, 2.62],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "style": S.DECAL_RING, "ease": S.EASE_PULSE,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.0, "light_range": 8.5, "turbulence": 0.1, "ease": S.EASE_PULSE,
			}),
		],
	}
