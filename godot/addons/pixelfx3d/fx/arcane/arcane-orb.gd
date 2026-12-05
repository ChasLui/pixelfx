extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/arcane-orb",
	"category": "arcane",
	"theme": "Eternal City Starlight Sphere",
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
		"palette": S.PAL["carian"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 17,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.40, 0.40, 0.40],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.2, "turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.28, 0.34, 0.28], "scale1": [0.28, 0.34, 0.28],
				"rot0": [0.3, 0.0, 0.2], "rot1": [0.3, 6.28, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.64, 0.64, 0.64], "scale1": [0.70, 0.70, 0.70],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "turbulence": 0.38, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [1.05, 0.28, 1.05], "scale1": [1.05, 0.28, 1.05],
				"rot0": [0.52, 0.0, 0.32], "rot1": [0.52, 6.28, 0.32],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.0, "stretch": 0.45, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.92, 0.24, 0.92], "scale1": [0.92, 0.24, 0.92],
				"rot0": [-0.55, 3.14, -0.38], "rot1": [-0.55, -3.14, -0.38],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "stretch": 0.4, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 97,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.4,
				"hdr": 3.6, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.98, "speed": 0.6, "gravity": 0.0, "swirl": 2.6,
				"life_min": 0.5, "life_max": 0.95,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.0, 1.0, 2.0], "scale1": [2.0, 1.0, 2.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.0, "light_range": 8.0, "turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
