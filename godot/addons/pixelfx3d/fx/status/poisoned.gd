extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/poisoned",
	"category": "status",
	"theme": "Swamp of Aeonia Poison Miasma",
	"duration": 1.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": 0.08,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["poison"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 13,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.05, 1.0, 1.05], "scale1": [1.68, 1.0, 1.68],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.95, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 2.5, "style": S.DECAL_ABYSS, "ease": S.EASE_IN_OUT,
			}),
			S.decal({
				"t0": 0.0, "t1": 0.54, "seed_off": 29,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 3.3, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.5, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 3.1, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 61,
				"pos0": [0.0, 0.48, 0.0], "pos1": [0.0, 1.56, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.38,
				"hdr": 0.95, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.54,
				"speed": 0.95, "gravity": -6.8, "drag": 0.9,
				"stretch": 1.4, "life_min": 0.32, "life_max": 0.72,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 83,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.88, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 3.7, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.68,
				"speed": 1.35, "gravity": 1.45, "drag": 0.8,
				"swirl": 1.15, "turbulence": 0.5,
				"life_min": 0.36, "life_max": 0.82,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 107,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.68, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.76, 0.76, 0.76],
				"c0": 1, "c1": 0, "alpha_in": 0.2, "alpha_out": 0.55,
				"hdr": 0.65, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.64,
				"speed": 0.85, "gravity": 0.92, "drag": 1.0,
				"swirl": 1.65, "turbulence": 0.45,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.9, "light_range": 5.5,
				"turbulence": 0.28, "ease": S.EASE_PULSE,
			}),
		],
	}
