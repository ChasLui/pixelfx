extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/combo-counter",
	"category": "ui",
	"theme": "Ash of War Combo Surge",
	"duration": 1.45,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.18,
	"shake": 0.3,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.34, "count": 28, "seed_off": 11,
				"pos0": [-2.2, 1.45, 0.0], "pos1": [0.2, 1.45, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.55,
				"speed": 7.5, "drag": 1.4, "stretch": 4.0,
				"life_min": 0.3, "life_max": 0.75,
			}),
			S.shell({
				"t0": 0.1, "t1": 0.36, "seed_off": 29,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.35, 1.35, 1.35],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 6.0, "turbulence": 0.2, "ease": S.EASE_POP,
			}),
			S.ribbon({
				"t0": 0.12, "t1": 0.88, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.95, 0.5, 0.95], "scale1": [1.28, 0.5, 1.28],
				"rot0": [0.2, 0.0, 0.1], "rot1": [0.2, 4.4, 0.1],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.38,
				"hdr": 4.5, "stretch": 0.65, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.18, "t1": 0.96, "seed_off": 67,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [1.18, 0.4, 1.18], "scale1": [0.32, 0.4, 0.32],
				"rot0": [-0.18, 3.14, -0.08], "rot1": [-0.18, -1.5, -0.08],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 3.9, "stretch": 0.55, "ease": S.EASE_LINEAR,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.12, "t1": 0.68, "count": 32, "seed_off": 89,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.35,
				"speed": 5.6, "drag": 1.8, "stretch": 3.2,
				"life_min": 0.32, "life_max": 0.8,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.78, "t1": 1.0, "count": 20, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [2.2, 1.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 4.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CONE, "spread": 0.4,
				"speed": 6.2, "drag": 1.2, "life_min": 0.35, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.08, "t1": 0.92, "seed_off": 149,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "light_range": 7.0,
				"turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
		],
	}
