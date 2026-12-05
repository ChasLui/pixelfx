extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/charmed",
	"category": "status",
	"theme": "Miquella's Bewitchment",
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
		"palette": ["#361428", "#C85A88", "#F7C4B8", "#FFF7EC"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 17,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.2, 1.0, 1.2], "scale1": [1.6, 1.0, 1.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.6, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.2, "alpha_out": 0.4,
				"hdr": 2.7, "style": S.DECAL_RUNE, "ease": S.EASE_IN_OUT,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 0.56, "seed_off": 31,
				"pos0": [0.0, 1.56, 0.0], "pos1": [0.0, 1.62, 0.0],
				"scale0": [0.44, 0.55, 0.44], "scale1": [1.08, 0.55, 1.08],
				"rot0": [0.24, 0.0, 0.12], "rot1": [0.24, 3.14, 0.12],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.52,
				"hdr": 3.8, "stretch": 0.55, "turbulence": 0.18, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.46, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 1.56, 0.0], "pos1": [0.0, 1.62, 0.0],
				"scale0": [0.44, 0.55, 0.44], "scale1": [1.08, 0.55, 1.08],
				"rot0": [-0.22, 1.57, -0.1], "rot1": [-0.22, 4.71, -0.1],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.52,
				"hdr": 3.6, "stretch": 0.55, "turbulence": 0.18, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.46, 0.48, 0.46], "scale1": [0.8, 0.82, 0.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.0, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 2.9, "turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 79,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.88, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 4.3, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.72,
				"speed": 1.45, "gravity": 0.15, "drag": 0.4,
				"swirl": 2.8, "turbulence": 0.25,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 101,
				"pos0": [0.0, 0.58, 0.0], "pos1": [0.0, 2.28, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.5,
				"hdr": 3.4, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.68,
				"speed": 0.9, "gravity": 1.15, "drag": 0.6,
				"swirl": 1.65, "turbulence": 0.42,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.0, "light_range": 5.8,
				"turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
		],
	}
