extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/frozen",
	"category": "status",
	"theme": "Frostbite Crystalline Rime",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 13,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.95, 1.0, 1.95],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.42, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 3.6, "style": S.DECAL_FROST, "ease": S.EASE_IN_OUT,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 31,
				"pos0": [0.0, 0.32, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.18, 0.50, 0.18], "scale1": [0.24, 0.68, 0.24],
				"rot0": [0.18, 0.0, 0.15], "rot1": [0.18, 0.8, 0.15],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.32,
				"hdr": 3.1, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.58,
				"speed": 0.25, "gravity": 0.0, "drag": 1.2,
				"life_min": 0.72, "life_max": 1.0,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.0, 0.0],
				"scale0": [0.58, 0.92, 0.58], "scale1": [0.76, 1.06, 0.76],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.1, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.42,
				"hdr": 3.3, "turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 71,
				"pos0": [0.0, 0.58, 0.0], "pos1": [0.0, 1.68, 0.0],
				"scale0": [0.3, 0.3, 0.3], "scale1": [0.68, 0.68, 0.68],
				"c0": 2, "c1": 1, "alpha_in": 0.2, "alpha_out": 0.55,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.64,
				"speed": 0.72, "gravity": -1.45, "drag": 1.1,
				"swirl": 0.75, "turbulence": 0.35,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 97,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.21, 0.21, 0.21], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.5, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_HELIX, "spread": 0.76,
				"speed": 0.92, "gravity": -0.6, "drag": 0.8,
				"swirl": 1.35, "turbulence": 0.3,
				"life_min": 0.42, "life_max": 0.88,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.0, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.2, "light_range": 5.8,
				"turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
		],
	}
