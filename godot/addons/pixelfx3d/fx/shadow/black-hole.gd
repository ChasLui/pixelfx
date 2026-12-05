extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/black-hole",
	"category": "shadow",
	"theme": "Astel Gravity Singularity",
	"duration": 4.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.66, 0.66, 0.66], "scale1": [0.70, 0.70, 0.70],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.4, 3.14, 0.2],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.2, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.88, 0.56, 1.88], "scale1": [1.88, 0.56, 1.88],
				"rot0": [0.32, 0.0, 0.18], "rot1": [0.32, 6.28, 0.18],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.2, "stretch": 0.6, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.26, 0.34, 1.26], "scale1": [1.26, 0.34, 1.26],
				"rot0": [1.57, 0.25, 0.0], "rot1": [1.57, 0.25, 6.28],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "stretch": 0.5, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.86, 0.86, 0.86], "scale1": [0.92, 0.92, 0.92],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "turbulence": 0.45, "dark_core": 1.0, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 79,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.32,
				"hdr": 4.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_IMPLODE,
				"spread": 2.9, "speed": 3.6, "swirl": 5.4, "stretch": 3.0,
				"life_min": 0.4, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 89,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [0.16, 0.16, 0.16],
				"c0": 0, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 0.38, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_IMPLODE,
				"spread": 2.4, "speed": 2.0, "swirl": 3.8, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 93,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [0.08, 0.08, 0.08],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.88, "speed": 0.4, "swirl": 3.2, "stretch": 0.0,
				"life_min": 0.4, "life_max": 0.88,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 97,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.14, 0.18, 0.14], "scale1": [0.06, 0.08, 0.06],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 2.6, "style": S.SOLID_ROCK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.75, "speed": 0.8, "swirl": 3.4, "dark_core": 1.0,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [3.3, 1.0, 3.3], "scale1": [3.3, 1.0, 3.3],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.25, 1.0, 2.25], "scale1": [2.25, 1.0, 2.25],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "light_range": 9.5, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
		],
	}
