extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/level-up",
	"category": "ui",
	"theme": "Erdtree Grace Level-Up Pillar",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.92,
	"shake": 0.35,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 3.6, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.08, "t1": 0.96, "seed_off": 29,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 1.2, 0.0], "rot1": [0.0, -3.0, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.12, "t1": 0.9, "seed_off": 47,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 5.4, 0.0],
				"scale0": [0.40, 1.0, 0.40], "scale1": [1.02, 1.0, 1.02],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.2, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 3.2, "style": S.BEAM_PILLAR,
				"speed": 3.0, "swirl": 2.0, "turbulence": 0.22,
			}),
			S.beam({
				"t0": 0.14, "t1": 0.8, "seed_off": 67,
				"pos0": [-3.0, 1.82, 0.0], "pos1": [3.0, 1.82, 0.0],
				"scale0": [0.05, 1.0, 0.05], "scale1": [0.16, 1.0, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.BEAM_LASER, "speed": 3.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.14, "t1": 0.86, "count": 3, "seed_off": 89,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 3.35, 0.0],
				"scale0": [0.78, 0.55, 0.78], "scale1": [1.55, 0.65, 1.55],
				"rot0": [0.08, 0.0, 0.0], "rot1": [0.08, 5.4, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.4, "spread": 0.45, "stretch": 0.65,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.ribbon({
				"t0": 0.14, "t1": 0.56, "count": 2, "seed_off": 109,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.58, 0.0],
				"scale0": [0.55, 0.20, 0.55], "scale1": [2.35, 0.16, 2.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.8, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 3.2, "spread": 0.18, "stretch": 0.72,
				"turbulence": 0.18, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.14, "t1": 0.68, "count": 28, "seed_off": 121,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 1.15,
				"speed": 3.4, "gravity": 1.6, "drag": 1.4,
				"swirl": 1.8, "turbulence": 0.28,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.05, "t1": 1.0, "count": 64, "seed_off": 131,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 4.4, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.25,
				"speed": 2.2, "gravity": 1.85, "drag": 0.7,
				"swirl": 2.4, "turbulence": 0.35,
				"life_min": 0.4, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.05, "t1": 0.98, "seed_off": 163,
				"pos0": [0.0, 1.6, 0.0], "pos1": [0.0, 2.4, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "light_range": 10.5,
				"turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
		],
	}
