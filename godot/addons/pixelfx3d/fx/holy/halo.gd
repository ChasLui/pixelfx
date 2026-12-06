extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/halo",
	"category": "holy",
	"theme": "Miquella's Circlet of Light",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.54, 0.20, 0.54], "scale1": [0.54, 0.20, 0.54],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.28, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "stretch": 0.65, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.56, 0.14, 0.56], "scale1": [0.56, 0.14, 0.56],
				"rot0": [0.0, 3.14, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 3, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.2, "stretch": 0.3, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 47,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [1.0, 1.0, 1.0], "scale1": [1.0, 1.0, 1.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.2, "style": S.DECAL_RING, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 67,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.40, 0.16, 0.40], "scale1": [0.46, 0.19, 0.46],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.0, "turbulence": 0.12, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 73,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.32, 1.0, 0.32], "scale1": [0.38, 1.0, 0.38],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.0, "style": S.BEAM_PILLAR, "swirl": 1.2, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.55, 1.0, 1.55], "scale1": [1.55, 1.0, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 89,
				"pos0": [0.0, 2.05, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_RING,
				"spread": 0.46, "speed": 0.25, "gravity": -0.85, "drag": 1.2,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 97,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.62, "speed": 0.3, "swirl": 2.2, "stretch": 0.0,
				"life_min": 0.48, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 2.15, 0.0], "pos1": [0.0, 2.15, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "light_range": 7.0, "turbulence": 0.1, "ease": S.EASE_PULSE,
			}),
		],
	}
