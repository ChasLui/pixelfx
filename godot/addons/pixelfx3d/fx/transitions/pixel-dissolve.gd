extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/pixel-dissolve",
	"category": "transitions",
	"theme": "Dissolving Ember-Ash Veil",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.1,
	"shake": 0.12,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["blackflame"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 0.56, "count": 48, "seed_off": 13,
				"pos0": [0.0, 2.5, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.06, 0.06, 0.06], "scale1": [0.32, 0.32, 0.32],
				"rot0": [0.0, 0.0, 0.0], "rot1": [1.57, 1.57, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.24,
				"hdr": 3.4, "style": S.SOLID_SHARD, "dark_core": 1.0,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.4,
				"speed": 0.85, "gravity": -0.4, "drag": 1.2,
				"life_min": 0.55, "life_max": 0.95,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.58, "count": 44, "seed_off": 31,
				"pos0": [0.0, 2.5, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.5,
				"speed": 0.65, "gravity": -0.2, "drag": 1.0,
				"life_min": 0.3, "life_max": 0.72,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.2, "t1": 0.82, "count": 40, "seed_off": 53,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.95, 0.95, 0.95],
				"c0": 1, "c1": 0, "alpha_in": 0.16, "alpha_out": 0.52,
				"hdr": 0.5, "style": S.PARTICLE_ASH, "dark_core": 1.0,
				"emit_mode": S.EMIT_SPHERE, "spread": 2.2,
				"speed": 1.1, "gravity": 0.5, "drag": 1.3,
				"turbulence": 0.45, "life_min": 0.45, "life_max": 0.9,
			}),
			S.shell({
				"t0": 0.48, "t1": 0.94, "seed_off": 79,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.8, 2.0, 1.8], "scale1": [0.45, 0.45, 0.45],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 3.8, "turbulence": 0.5, "dark_core": 0.9, "ease": S.EASE_OUT_CUBIC,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.48, "t1": 1.0, "count": 56, "seed_off": 103,
				"pos0": [0.0, 2.4, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.5,
				"speed": 1.4, "gravity": 0.75, "drag": 0.9,
				"turbulence": 0.5, "life_min": 0.3, "life_max": 0.8,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 8.8,
				"turbulence": 0.3, "ease": S.EASE_PULSE,
			}),
		],
	}
