extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/stunned",
	"category": "status",
	"theme": "Stance-Broken Golden Stars",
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
		"palette": S.PAL["gold_lightning"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 13,
				"pos0": [0.0, 1.78, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.68, 0.35, 0.68], "scale1": [0.74, 0.35, 0.74],
				"rot0": [0.26, 0.0, 0.16], "rot1": [0.26, 6.28, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 3.9, "stretch": 0.65, "turbulence": 0.18, "ease": S.EASE_LINEAR,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 5, "seed_off": 31,
				"pos0": [0.0, 1.8, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.14, 0.14, 0.14],
				"rot0": [0.2, 0.0, 0.2], "rot1": [3.2, 6.28, 3.2],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.25,
				"hdr": 4.7, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.66,
				"speed": 2.8, "gravity": 0.0, "drag": 0.3,
				"swirl": 4.2, "life_min": 0.75, "life_max": 1.0,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 53,
				"pos0": [0.0, 1.78, 0.0], "pos1": [0.0, 1.86, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.3, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.68,
				"speed": 3.0, "gravity": 0.0, "drag": 0.3,
				"swirl": 4.5, "turbulence": 0.22,
				"life_min": 0.38, "life_max": 0.82,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 79,
				"pos0": [0.0, 1.72, 0.0], "pos1": [0.0, 1.82, 0.0],
				"scale0": [0.1, 0.1, 0.1], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 3.7, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.72,
				"speed": 1.4, "gravity": -0.85, "drag": 0.7,
				"swirl": 3.0, "turbulence": 0.28,
				"life_min": 0.35, "life_max": 0.8,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 1.75, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.54, 0.54, 0.54],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 3.1, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 1.82, 0.0], "pos1": [0.0, 1.82, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.4, "light_range": 5.2,
				"turbulence": 0.3, "ease": S.EASE_PULSE,
			}),
		],
	}
