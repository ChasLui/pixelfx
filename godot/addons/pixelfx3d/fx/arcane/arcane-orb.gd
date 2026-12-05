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
				"scale0": [0.36, 0.46, 0.36], "scale1": [0.36, 0.46, 0.36],
				"rot0": [0.3, 0.0, 0.2], "rot1": [0.3, 6.28, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.68, 0.68, 0.68], "scale1": [0.74, 0.74, 0.74],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "style": 1, "turbulence": 0.38, "ease": S.EASE_PULSE,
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
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.4,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.98, "speed": 0.6, "gravity": 0.0, "swirl": 2.6,
				"stretch": 0.0, "life_min": 0.5, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 107,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.72, "speed": 0.4, "gravity": 0.0, "swirl": -2.0,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [1.45, 1.0, 1.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.0, "light_range": 8.0, "turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
