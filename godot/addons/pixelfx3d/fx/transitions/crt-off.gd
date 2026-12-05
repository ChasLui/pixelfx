extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/crt-off",
	"category": "transitions",
	"theme": "Arcane Void Collapse",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.68,
	"shake": 0.25,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.3, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.2, 2.2, 1.6], "scale1": [3.0, 0.08, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 4.2, "turbulence": 0.15, "dark_core": 0.85, "ease": S.EASE_IN_QUAD,
			}),
			S.beam({
				"t0": 0.18, "t1": 0.46, "seed_off": 29,
				"pos0": [-3.4, 1.45, 0.0], "pos1": [3.4, 1.45, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.32,
				"hdr": 6.4, "style": S.BEAM_LASER, "speed": 4.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.36, "t1": 0.68, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.65,
				"hdr": 6.8, "turbulence": 0.08, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.22, "t1": 0.6, "count": 28, "seed_off": 67,
				"pos0": [-2.2, 1.45, 0.0], "pos1": [2.2, 1.45, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 5.5, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 0.25,
				"speed": 2.2, "drag": 2.4, "stretch": 2.0,
				"life_min": 0.3, "life_max": 0.8,
			}),
			S.beam({
				"t0": 0.62, "t1": 0.88, "seed_off": 89,
				"pos0": [-3.4, 1.45, 0.0], "pos1": [3.4, 1.45, 0.0],
				"scale0": [0.02, 1.0, 0.02], "scale1": [0.22, 1.0, 0.22],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 5.8, "style": S.BEAM_LASER, "speed": 4.0,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.shell({
				"t0": 0.72, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.8, 0.1, 0.2], "scale1": [3.6, 2.5, 1.8],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.6,
				"hdr": 4.4, "turbulence": 0.12, "ease": S.EASE_OUT_CUBIC,
			}),
			S.light({
				"t0": 0.12, "t1": 0.96, "seed_off": 137,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "light_range": 9.0,
				"turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
		],
	}
