extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/sleep",
	"category": "status",
	"theme": "St. Trina Soporific Velvet",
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
		"palette": S.PAL["void_gravity"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 13,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.3, 1.0, 1.3], "scale1": [1.85, 1.0, 1.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.2, "alpha_out": 0.4,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_IN_OUT,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.06, 0.0],
				"scale0": [0.62, 0.88, 0.62], "scale1": [0.86, 1.08, 0.86],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.9, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.2, "alpha_out": 0.45,
				"hdr": 2.3, "turbulence": 0.22, "ease": S.EASE_IN_OUT,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 53,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 1.82, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.84, 0.84, 0.84],
				"c0": 2, "c1": 1, "alpha_in": 0.22, "alpha_out": 0.55,
				"hdr": 0.78, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.78,
				"speed": 0.55, "gravity": 0.48, "drag": 1.1,
				"swirl": 0.75, "turbulence": 0.35,
				"life_min": 0.48, "life_max": 0.95,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 79,
				"pos0": [0.1, 1.66, 0.0], "pos1": [0.46, 2.68, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.30, 0.30, 0.30],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.32,
				"speed": 0.75, "gravity": 0.52, "drag": 0.7,
				"swirl": 0.85, "turbulence": 0.3,
				"life_min": 0.5, "life_max": 0.95,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 101,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [0.18, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.48,
				"hdr": 3.9, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.86,
				"speed": 0.45, "gravity": 0.35, "drag": 0.9,
				"swirl": 0.6, "turbulence": 0.45,
				"life_min": 0.48, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.24, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.4, "light_range": 5.4,
				"turbulence": 0.12, "ease": S.EASE_IN_OUT,
			}),
		],
	}
