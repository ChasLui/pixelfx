extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/holy-pillar",
	"category": "holy",
	"theme": "Golden Order Pillar of Grace",
	"duration": 3.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.35,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.95, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [3.8, 1.0, 3.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.6, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 3.8, "style": S.DECAL_RUNE,
			}),
			S.decal({
				"t0": 0.08, "t1": 0.88, "seed_off": 29,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.75, 1.0, 2.75],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.2, 0.0],
				"c0": 3, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 3.6, "style": S.DECAL_RUNE,
			}),
			S.decal({
				"t0": 0.20, "t1": 0.62, "seed_off": 37,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [4.8, 1.0, 4.8],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.52,
				"hdr": 4.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.04, "t1": 0.82, "seed_off": 43,
				"pos0": [0.0, 8.2, 0.0], "pos1": [0.0, 8.2, 0.0],
				"scale0": [0.4, 0.2, 0.4], "scale1": [1.8, 0.6, 1.8],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.35,
				"hdr": 5.2, "turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.20, "t1": 0.86, "seed_off": 61,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 8.4, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [1.38, 1.0, 1.38],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.38,
				"hdr": 4.8, "style": S.BEAM_PILLAR, "swirl": 1.8, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.22, "t1": 0.78, "seed_off": 79,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 8.5, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [0.24, 1.0, 0.24],
				"c0": 3, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 6.2, "style": S.BEAM_LASER, "swirl": -1.4, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.24, "t1": 0.80, "count": 5, "seed_off": 97,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 8.2, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.34, 1.0, 0.34],
				"c0": 1, "c1": 0, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 2.8, "style": S.BEAM_PILLAR, "spread": 0.95, "swirl": 1.2,
			}),
			S.stream({
				"t0": 0.22, "t1": 0.96, "count": 24, "seed_off": 113,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 6.2, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 4.6, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.45, "speed": 2.2, "gravity": 2.4, "swirl": 2.2,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.burst({
				"t0": 0.24, "t1": 0.88, "count": 18, "seed_off": 131,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_RING,
				"spread": 1.25, "speed": 3.8, "gravity": -1.4, "drag": 1.8,
				"stretch": 0.0, "life_min": 0.4, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.16, "t1": 0.92, "seed_off": 157,
				"pos0": [0.0, 2.4, 0.0], "pos1": [0.0, 2.8, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 6.2, "light_range": 12.5, "ease": S.EASE_PULSE,
			}),
		],
	}
