extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/haste",
	"category": "status",
	"theme": "Golden Windstep Haste",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0D2430", "#2A9EB8", "#A6F2FF", "#FFF6C4"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 17,
				"pos0": [0.0, 0.86, 0.0], "pos1": [0.34, 0.94, 0.0],
				"scale0": [0.85, 0.5, 0.85], "scale1": [1.26, 0.56, 1.26],
				"rot0": [0.16, 0.0, 0.0], "rot1": [0.16, 6.28, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 4.1, "stretch": 0.78, "turbulence": 0.22, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 1.26, 0.0], "pos1": [0.38, 1.32, 0.0],
				"scale0": [0.7, 0.42, 0.7], "scale1": [1.12, 0.48, 1.12],
				"rot0": [-0.18, 3.14, 0.0], "rot1": [-0.18, 9.42, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 3.9, "stretch": 0.72, "turbulence": 0.2, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 42, "seed_off": 59,
				"pos0": [0.62, 0.35, 0.0], "pos1": [-1.65, 1.65, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 4.9, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.65,
				"speed": 6.6, "gravity": 0.0, "drag": 0.35,
				"swirl": 0.3, "turbulence": 0.18, "stretch": 3.8,
				"life_min": 0.25, "life_max": 0.62,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [-0.95, 0.96, 0.0], "pos1": [0.78, 1.02, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.68, 1.0, 0.68],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.38,
				"hdr": 3.0, "style": S.BEAM_TORNADO,
				"speed": 6.2, "swirl": 3.6, "turbulence": 0.25,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 101,
				"pos0": [-0.25, 0.12, 0.0], "pos1": [-1.4, 0.38, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.54, 0.54, 0.54],
				"c0": 2, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.55,
				"hdr": 0.62, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CONE, "spread": 0.38,
				"speed": 2.5, "gravity": 0.4, "drag": 1.4,
				"life_min": 0.35, "life_max": 0.78,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.15, 0.02, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [1.55, 1.0, 1.55],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 2.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.2, 1.0, 0.0], "pos1": [0.25, 1.02, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.4, "light_range": 5.6,
				"turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
		],
	}
