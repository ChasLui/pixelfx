extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/burn-away",
	"category": "transitions",
	"theme": "Frenzied Ash-Veil Burn",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.5,
	"shake": 0.32,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.54, "seed_off": 13,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.5, 2.6, 3.5], "scale1": [0.65, 0.65, 0.65],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.18,
				"hdr": 3.8, "turbulence": 0.62, "dark_core": 1.0, "ease": S.EASE_IN_QUAD,
			}),
			S.ribbon({
				"t0": 0.04, "t1": 0.56, "count": 3, "seed_off": 31,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.2, 1.2, 3.2], "scale1": [0.55, 0.9, 0.55],
				"rot0": [0.2, 0.0, 0.15], "rot1": [-0.2, 4.2, -0.15],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 5.2, "stretch": 0.72, "turbulence": 0.55,
				"dark_core": 0.75, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.12, "t1": 0.66, "count": 4, "seed_off": 53,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 2.95, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [1.65, 1.0, 1.65],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.42,
				"hdr": 4.4, "style": S.BEAM_FLAME, "spread": 1.4,
				"speed": 4.8, "swirl": 2.4, "turbulence": 0.5,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.06, "t1": 0.9, "count": 44, "seed_off": 71,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.05, 1.05, 1.05],
				"c0": 1, "c1": 0, "alpha_in": 0.15, "alpha_out": 0.55,
				"hdr": 0.55, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.85,
				"speed": 1.8, "gravity": 1.65, "drag": 1.1,
				"swirl": 1.2, "turbulence": 0.65,
				"life_min": 0.4, "life_max": 0.88,
			}),
			S.shell({
				"t0": 0.5, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [3.8, 2.8, 3.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.2, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 5.4, "turbulence": 0.58, "dark_core": 0.85, "ease": S.EASE_OUT_CUBIC,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.08, "t1": 0.98, "count": 56, "seed_off": 113,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.9,
				"speed": 3.4, "gravity": 1.8, "drag": 0.9,
				"swirl": 1.6, "turbulence": 0.55, "stretch": 2.4,
				"life_min": 0.35, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.0, "light_range": 9.5,
				"turbulence": 0.5, "ease": S.EASE_PULSE,
			}),
		],
	}
