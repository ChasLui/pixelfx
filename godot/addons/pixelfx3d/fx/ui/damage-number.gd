extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/damage-number",
	"category": "ui",
	"theme": "Crimson Hit-Pop Spark",
	"duration": 1.05,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.08,
	"shake": 0.2,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.26, "seed_off": 13,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.12, 1.48, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.82, 0.82, 0.82],
				"c0": 3, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.55,
				"hdr": 5.5, "turbulence": 0.18, "ease": S.EASE_POP,
			}),
			S.beam({
				"t0": 0.0, "t1": 0.3, "seed_off": 29,
				"pos0": [-0.95, 1.35, 0.0], "pos1": [0.95, 1.35, 0.0],
				"scale0": [0.1, 1.0, 0.1], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.BEAM_LASER, "speed": 3.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.02, "t1": 0.88, "count": 12, "seed_off": 47,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.45, 1.92, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CONE, "spread": 0.55,
				"speed": 2.8, "gravity": -5.2, "drag": 1.1,
				"life_min": 0.45, "life_max": 0.95,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.58, "count": 22, "seed_off": 71,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.3,
				"speed": 4.4, "gravity": -4.2, "drag": 1.6,
				"stretch": 2.8, "life_min": 0.3, "life_max": 0.8,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.04, "t1": 0.78, "count": 16, "seed_off": 97,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.25, 1.55, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 1.0, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.38,
				"speed": 3.0, "gravity": -7.8, "drag": 0.9,
				"life_min": 0.38, "life_max": 0.88,
			}),
			S.light({
				"t0": 0.0, "t1": 0.68, "seed_off": 127,
				"pos0": [0.1, 1.45, 0.0], "pos1": [0.25, 1.6, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.5, "light_range": 4.8,
				"turbulence": 0.2, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
