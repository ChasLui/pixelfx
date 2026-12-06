extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/heal",
	"category": "holy",
	"theme": "Urgent Grace Restoration",
	"duration": 1.9,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.05,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.88, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.DECAL_RUNE,
			}),
			S.decal({
				"t0": 0.06, "t1": 0.58, "seed_off": 23,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.6, 1.0, 2.6],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.0, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.04, "t1": 0.86, "seed_off": 31,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [1.55, 1.0, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.0, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 3.0, "style": S.DECAL_RUNE,
			}),
			S.ribbon({
				"t0": 0.12, "t1": 0.72, "seed_off": 41,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.98, 0.0],
				"scale0": [0.98, 0.34, 0.98], "scale1": [0.76, 0.28, 0.76],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.8, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.6, "stretch": 0.55, "ease": S.EASE_IN_OUT,
			}),
			S.ribbon({
				"t0": 0.24, "t1": 0.84, "seed_off": 59,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 1.88, 0.0],
				"scale0": [0.88, 0.26, 0.88], "scale1": [0.68, 0.22, 0.68],
				"rot0": [0.0, 3.14, 0.0], "rot1": [0.0, -1.66, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 3.8, "stretch": 0.45, "ease": S.EASE_IN_OUT,
			}),
			S.beam({
				"t0": 0.14, "t1": 0.76, "seed_off": 73,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.66, 1.0, 0.66], "scale1": [0.46, 1.0, 0.46],
				"c0": 2, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 2.4, "style": S.BEAM_PILLAR, "swirl": 2.0,
			}),
			S.stream({
				"t0": 0.10, "t1": 0.94, "count": 18, "seed_off": 89,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_HELIX,
				"spread": 0.72, "speed": 1.4, "gravity": 1.8, "swirl": 3.4,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.12, "t1": 0.96, "count": 12, "seed_off": 97,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.92, "speed": 1.3, "gravity": 1.5, "swirl": -2.6,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.92,
			}),
			S.burst({
				"t0": 0.50, "t1": 1.0, "count": 16, "seed_off": 113,
				"pos0": [0.0, 1.58, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.45, "speed": 2.0, "gravity": 0.6, "drag": 1.6,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.05, "t1": 0.92, "seed_off": 137,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 1.75, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.4, "light_range": 8.5, "ease": S.EASE_PULSE,
			}),
		],
	}
