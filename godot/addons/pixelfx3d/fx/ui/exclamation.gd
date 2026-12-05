extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/exclamation",
	"category": "ui",
	"theme": "Tarnished Alert Spike",
	"duration": 1.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.18,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			S.beam({
				"t0": 0.0, "t1": 0.86, "seed_off": 11,
				"pos0": [0.0, 2.0, 0.0], "pos1": [0.0, 3.02, 0.0],
				"scale0": [0.15, 1.0, 0.15], "scale1": [0.09, 1.0, 0.09],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.28,
				"hdr": 5.5, "style": S.BEAM_PILLAR, "speed": 2.4,
				"ease": S.EASE_POP,
			}),
			S.solid({
				"t0": 0.04, "t1": 0.88, "seed_off": 29,
				"pos0": [0.0, 1.78, 0.0], "pos1": [0.0, 1.82, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.12, 0.12, 0.12],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.25,
				"hdr": 5.0, "style": S.SOLID_CRYSTAL, "ease": S.EASE_POP,
			}),
			S.ribbon({
				"t0": 0.05, "t1": 0.56, "seed_off": 47,
				"pos0": [0.0, 2.28, 0.0], "pos1": [0.0, 2.34, 0.0],
				"scale0": [0.22, 0.38, 0.22], "scale1": [0.98, 0.38, 0.98],
				"rot0": [0.18, 0.0, 0.0], "rot1": [0.18, 3.14, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 4.8, "stretch": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.08, "t1": 0.62, "count": 16, "seed_off": 67,
				"pos0": [0.0, 2.52, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.35,
				"speed": 3.6, "drag": 1.8, "stretch": 3.0,
				"life_min": 0.32, "life_max": 0.82,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.72, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.0, 2.38, 0.0], "pos1": [0.0, 2.5, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.5,
				"hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45,
				"speed": 2.4, "drag": 1.5, "life_min": 0.35, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 0.92, "seed_off": 131,
				"pos0": [0.0, 2.35, 0.0], "pos1": [0.0, 2.42, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "light_range": 6.0,
				"turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
		],
	}
