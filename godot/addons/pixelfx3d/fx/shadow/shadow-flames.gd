extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/shadow-flames",
	"category": "shadow",
	"theme": "Godskin Blackflame Hearth",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["blackflame"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.25, 1.0, 2.25], "scale1": [2.25, 1.0, 2.25],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 0.54, 0.0], "pos1": [0.0, 0.58, 0.0],
				"scale0": [0.46, 0.90, 0.46], "scale1": [0.54, 1.06, 0.54],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.8, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.68, 1.0, 0.68], "scale1": [0.74, 1.0, 0.74],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "style": S.BEAM_FLAME, "swirl": 3.2, "turbulence": 0.4,
				"dark_core": 1.0, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 61,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [0.40, 1.0, 0.40],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "style": S.BEAM_FLAME, "spread": 0.34, "swirl": -2.6,
				"ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 71,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [1.05, 0.55, 1.05], "scale1": [1.15, 0.55, 1.15],
				"rot0": [0.24, 0.0, 0.16], "rot1": [0.24, 6.28, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.8, "stretch": 0.58, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 79,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.4, 0.0], "pos1": [0.0, 2.8, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.92, 0.92, 0.92],
				"c0": 0, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.5,
				"hdr": 0.28, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.58, "speed": 1.2, "gravity": 1.8, "swirl": 1.2,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 3.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 1.9, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_HELIX,
				"spread": 0.74, "speed": 1.6, "gravity": 2.4, "swirl": 2.2,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.05, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.0, "light_range": 8.5, "turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
		],
	}
