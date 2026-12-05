extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/heal-aoe",
	"category": "holy",
	"theme": "Erdtree Warming Sanctuary",
	"duration": 2.9,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.22,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["nature_gold"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.25, "seed_off": 11,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.12, 0.12, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.25,
				"hdr": 4.8, "turbulence": 0.18, "ease": S.EASE_IN_QUAD,
			}),
			S.decal({
				"t0": 0.20, "t1": 0.88, "seed_off": 23,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [5.8, 1.0, 5.8],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.22, "t1": 0.94, "seed_off": 41,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [4.6, 1.0, 4.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.24, "t1": 0.92, "seed_off": 47,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.4, 0.0],
				"c0": 3, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 3.2, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.20, "t1": 0.84, "seed_off": 53,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 4.6, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.5,
				"hdr": 2.6, "style": S.BEAM_PILLAR, "swirl": 1.2, "ease": S.EASE_OUT_QUAD,
			}),
			S.ribbon({
				"t0": 0.22, "t1": 0.74, "count": 2, "seed_off": 59,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 0.28, 0.0],
				"scale0": [0.5, 0.34, 0.5], "scale1": [4.4, 0.44, 4.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.8, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 3.8, "stretch": 0.5, "ease": S.EASE_OUT_CUBIC,
			}),
			S.stream({
				"t0": 0.25, "t1": 0.96, "count": 22, "seed_off": 79,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_RING,
				"spread": 2.6, "speed": 1.2, "gravity": 1.4, "drag": 0.7,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.28, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 2.1, "speed": 1.0, "gravity": 1.15, "swirl": 1.4,
				"stretch": 0.0, "life_min": 0.5, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.24, "t1": 0.84, "count": 12, "seed_off": 113,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.85, 0.85, 0.85],
				"c0": 2, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.55,
				"hdr": 0.75, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 2.2, "speed": 1.1, "gravity": 0.55, "drag": 1.5,
				"stretch": 1.0,
			}),
			S.light({
				"t0": 0.18, "t1": 0.94, "seed_off": 139,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.1, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.6, "light_range": 10.5, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
