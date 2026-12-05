extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/dark-explosion",
	"category": "shadow",
	"theme": "Maliketh Destined Death Detonation",
	"duration": 3.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.44,
	"shake": 0.65,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			S.burst({
				"t0": 0.0, "t1": 0.31, "count": 40, "seed_off": 11,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.2,
				"hdr": 4.8, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_IMPLODE,
				"spread": 3.4, "speed": 5.5, "swirl": 4.8, "stretch": 3.0,
				"life_min": 0.55, "life_max": 0.95,
			}),
			S.shell({
				"t0": 0.29, "t1": 0.48, "seed_off": 29,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [3.85, 3.85, 3.85],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 6.6, "turbulence": 0.4, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.30, "t1": 0.78, "seed_off": 43,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [2.25, 2.25, 2.25],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.6, 2.4, 0.3],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.35,
				"hdr": 5.2, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.30, "t1": 0.66, "count": 2, "seed_off": 61,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.85, 0.72, 0.85], "scale1": [3.9, 1.15, 3.9],
				"rot0": [0.52, -1.2, 0.42], "rot1": [0.52, 2.6, 0.42],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.48,
				"hdr": 5.6, "stretch": 0.55, "dark_core": 1.0, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.31, "t1": 0.92, "seed_off": 79,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [5.8, 1.0, 5.8],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.DECAL_ABYSS, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.32, "t1": 0.88, "count": 18, "seed_off": 97,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.16, 0.48, 0.14], "scale1": [0.06, 0.18, 0.06],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.35, "speed": 7.4, "gravity": -9.5, "drag": 1.4,
				"dark_core": 1.0,
			}),
			S.burst({
				"t0": 0.32, "t1": 0.88, "count": 48, "seed_off": 113,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.3, "speed": 8.4, "gravity": -4.0, "drag": 1.6,
				"stretch": 3.2, "life_min": 0.38, "life_max": 0.9,
			}),
			S.burst({
				"t0": 0.35, "t1": 1.0, "count": 34, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.1, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.45, 1.45, 1.45],
				"c0": 1, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.35, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.65, "speed": 3.6, "gravity": 1.5, "drag": 1.5,
			}),
			S.light({
				"t0": 0.28, "t1": 0.86, "seed_off": 157,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 7.2, "light_range": 14.0, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
