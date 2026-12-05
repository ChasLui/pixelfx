extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/petrified",
	"category": "status",
	"theme": "Basilisk Basalt Petrification",
	"duration": 3.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.66,
	"shake": 0.48,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#18171C", "#4E4B57", "#9C97A8", "#EAE6F0"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.68, "seed_off": 11,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 1.0, 0.0],
				"scale0": [0.46, 0.25, 0.46], "scale1": [0.68, 1.08, 0.68],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.35, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.12,
				"hdr": 1.85, "turbulence": 0.22, "ease": S.EASE_OUT_QUAD,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.04, "t1": 0.56, "count": 26, "seed_off": 29,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.52, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 0.7, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.58,
				"speed": 1.35, "gravity": -4.2, "drag": 0.8,
				"life_min": 0.28, "life_max": 0.65,
			}),
			S.decal({
				"t0": 0.42, "t1": 0.96, "seed_off": 47,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [2.25, 1.0, 2.25],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 3.1, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.62, "t1": 0.74, "seed_off": 67,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.04, 0.0],
				"scale0": [0.64, 1.0, 0.64], "scale1": [1.5, 1.48, 1.5],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 5.2, "turbulence": 0.35, "ease": S.EASE_POP,
			}),
			S.solid({
				"t0": 0.66, "t1": 1.0, "count": 28, "seed_off": 89,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 0.15, 0.0],
				"scale0": [0.24, 0.28, 0.24], "scale1": [0.16, 0.2, 0.16],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.2, 5.4, 3.6],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 1.65, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.58,
				"speed": 4.8, "gravity": -11.8, "drag": 0.65,
				"life_min": 0.55, "life_max": 1.0,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.66, "t1": 1.0, "count": 44, "seed_off": 113,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.98, 0.98, 0.98],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.6,
				"hdr": 0.55, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.78,
				"speed": 3.3, "gravity": -1.8, "drag": 2.2,
				"turbulence": 0.45, "life_min": 0.55, "life_max": 1.0,
			}),
			S.light({
				"t0": 0.62, "t1": 0.92, "seed_off": 149,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "light_range": 6.5,
				"turbulence": 0.2, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
