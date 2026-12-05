extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/slash-wipe",
	"category": "transitions",
	"theme": "Moonveil Blade Curtain Split",
	"duration": 1.7,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.88,
	"shake": 0.55,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.ribbon({
				"t0": 0.04, "t1": 0.52, "seed_off": 11,
				"pos0": [-2.2, 2.2, 0.0], "pos1": [2.2, 0.7, 0.0],
				"scale0": [2.8, 1.3, 2.8], "scale1": [3.5, 1.35, 3.5],
				"rot0": [0.3, -1.2, -0.45], "rot1": [0.3, 1.4, -0.45],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 5.8, "stretch": 0.68, "turbulence": 0.25,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.08, "t1": 0.6, "count": 42, "seed_off": 29,
				"pos0": [-1.8, 2.0, 0.0], "pos1": [1.8, 0.85, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"color": "#FFE26B", "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.55,
				"speed": 6.4, "gravity": -5.5, "drag": 1.2,
				"stretch": 3.4, "life_min": 0.32, "life_max": 0.85,
			}),
			S.ribbon({
				"t0": 0.46, "t1": 0.84, "seed_off": 47,
				"pos0": [2.2, 2.15, 0.0], "pos1": [-2.2, 0.75, 0.0],
				"scale0": [3.0, 1.1, 3.0], "scale1": [3.8, 1.2, 3.8],
				"rot0": [-0.25, 1.4, 0.48], "rot1": [-0.25, -1.5, 0.48],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.38,
				"hdr": 6.5, "stretch": 0.72, "dark_core": 0.8,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.54, "t1": 1.0, "count": 2, "seed_off": 71,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.6, 1.6, 2.6], "scale1": [4.0, 1.8, 4.0],
				"rot0": [0.0, -0.4, 0.45], "rot1": [0.0, 0.9, -0.45],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 4.2, "spread": 0.65, "dark_core": 1.0,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.48, "t1": 0.92, "count": 24, "seed_off": 97,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.5,
				"hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.2,
				"speed": 4.6, "drag": 1.8, "life_min": 0.35, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.04, "t1": 0.92, "seed_off": 127,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "light_range": 10.0,
				"turbulence": 0.3, "ease": S.EASE_PULSE,
			}),
		],
	}
