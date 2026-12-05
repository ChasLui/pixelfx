extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/confused",
	"category": "status",
	"theme": "Bewildered Arcane Spiral",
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
		"palette": ["#1B0E33", "#7B3FD1", "#E6A8FF", "#FFF6C8"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 19,
				"pos0": [0.0, 1.88, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.32, 0.48, 0.32], "scale1": [0.76, 0.48, 0.76],
				"rot0": [0.32, 0.0, 0.18], "rot1": [0.32, 6.28, 0.18],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 4.1, "stretch": 0.62, "turbulence": 0.3, "ease": S.EASE_IN_OUT,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 1.98, 0.0], "pos1": [0.0, 1.84, 0.0],
				"scale0": [0.58, 0.4, 0.58], "scale1": [0.28, 0.4, 0.28],
				"rot0": [-0.28, 3.14, -0.15], "rot1": [-0.28, -3.14, -0.15],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 3.5, "stretch": 0.55, "turbulence": 0.25, "ease": S.EASE_IN_OUT,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 59,
				"pos0": [0.0, 1.76, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.09, 0.09, 0.09],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 4.5, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.58,
				"speed": 1.9, "gravity": 0.25, "drag": 0.5,
				"swirl": 3.2, "turbulence": 0.55,
				"life_min": 0.42, "life_max": 0.86,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 83,
				"pos0": [0.0, 1.82, 0.0], "pos1": [0.0, 1.94, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.68,
				"speed": 2.4, "gravity": 0.0, "drag": 0.4,
				"swirl": -3.8, "turbulence": 0.35,
				"life_min": 0.35, "life_max": 0.8,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 103,
				"pos0": [0.0, 1.72, 0.0], "pos1": [0.0, 1.96, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.46, 0.46, 0.46],
				"c0": 1, "c1": 0, "alpha_in": 0.22, "alpha_out": 0.55,
				"hdr": 0.65, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.54,
				"speed": 0.65, "gravity": 0.35, "drag": 1.0,
				"swirl": 1.8, "turbulence": 0.4,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 1.88, 0.0], "pos1": [0.0, 1.88, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.9, "light_range": 4.8,
				"turbulence": 0.4, "ease": S.EASE_PULSE,
			}),
		],
	}
