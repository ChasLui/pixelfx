extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/health-bar-hit",
	"category": "ui",
	"theme": "Crimson Flask Drain Jolt",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.54,
	"shake": 0.35,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			S.beam({
				"t0": 0.0, "t1": 0.94, "seed_off": 13,
				"pos0": [-1.2, 1.55, 0.0], "pos1": [1.2, 1.55, 0.0],
				"scale0": [0.14, 1.0, 0.14], "scale1": [0.09, 1.0, 0.09],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.32,
				"hdr": 4.6, "style": S.BEAM_LASER, "dark_core": 0.5,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.0, "t1": 0.4, "seed_off": 29,
				"pos0": [0.22, 1.55, 0.0], "pos1": [1.2, 1.55, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 6.2, "style": S.BEAM_LASER, "ease": S.EASE_POP,
			}),
			S.solid({
				"t0": 0.06, "t1": 0.72, "count": 16, "seed_off": 47,
				"pos0": [0.28, 1.55, 0.0], "pos1": [1.18, 1.55, 0.0],
				"scale0": [0.12, 0.14, 0.08], "scale1": [0.06, 0.08, 0.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.2, 3.6, 5.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 3.9, "style": S.SOLID_SHARD, "dark_core": 0.6,
				"emit_mode": S.EMIT_LINE, "spread": 0.25,
				"speed": 2.4, "gravity": -7.2, "drag": 0.8,
				"life_min": 0.4, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.32, "t1": 0.96, "count": 34, "seed_off": 71,
				"pos0": [1.12, 1.55, 0.0], "pos1": [0.22, 1.55, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.22,
				"speed": 3.0, "gravity": -3.6, "drag": 1.2,
				"stretch": 2.6, "life_min": 0.25, "life_max": 0.65,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.1, "t1": 0.9, "count": 20, "seed_off": 97,
				"pos0": [0.65, 1.52, 0.0], "pos1": [0.45, 1.72, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.58, 0.58, 0.58],
				"c0": 1, "c1": 0, "alpha_in": 0.14, "alpha_out": 0.55,
				"hdr": 0.6, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_LINE, "spread": 0.42,
				"speed": 0.85, "gravity": 0.65, "drag": 1.2,
				"life_min": 0.4, "life_max": 0.88,
			}),
			S.light({
				"t0": 0.0, "t1": 0.88, "seed_off": 131,
				"pos0": [0.55, 1.55, 0.0], "pos1": [0.25, 1.55, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.4, "light_range": 6.5,
				"turbulence": 0.35, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
