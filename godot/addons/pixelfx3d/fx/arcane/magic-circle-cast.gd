extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/magic-circle-cast",
	"category": "arcane",
	"theme": "Carian Grand Ritual Pillar",
	"duration": 3.9,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.65,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.92, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.8, 1.0, 3.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.35,
				"hdr": 3.6, "style": S.DECAL_RUNE,
			}),
			S.decal({
				"t0": 0.08, "t1": 0.88, "seed_off": 29,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.3, 1.0, 0.3], "scale1": [2.4, 1.0, 2.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -4.8, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.38,
				"hdr": 4.0, "style": S.DECAL_HEX,
			}),
			S.solid({
				"t0": 0.10, "t1": 0.62, "count": 8, "seed_off": 47,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 1.9, 0.0],
				"scale0": [0.22, 0.62, 0.22], "scale1": [0.12, 0.42, 0.12],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.3,
				"hdr": 4.2, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_RING,
				"spread": 1.65, "speed": 1.1, "gravity": 1.4, "swirl": 2.2,
			}),
			S.stream({
				"t0": 0.06, "t1": 0.72, "count": 24, "seed_off": 61,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 4.2, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.5, "speed": 2.4, "gravity": 1.8, "swirl": 2.8,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.decal({
				"t0": 0.38, "t1": 0.74, "seed_off": 79,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [5.4, 1.0, 5.4],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.5,
				"hdr": 5.0, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.beam({
				"t0": 0.39, "t1": 0.78, "seed_off": 97,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 8.6, 0.0],
				"scale0": [0.32, 1.0, 0.32], "scale1": [1.35, 1.0, 1.35],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.BEAM_PILLAR, "swirl": 2.8, "turbulence": 0.3,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.beam({
				"t0": 0.39, "t1": 0.66, "seed_off": 113,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 8.8, 0.0],
				"scale0": [0.46, 1.0, 0.46], "scale1": [0.16, 1.0, 0.16],
				"c0": 3, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 6.4, "style": S.BEAM_LASER, "swirl": 1.6, "ease": S.EASE_OUT_QUAD,
			}),
			S.shell({
				"t0": 0.38, "t1": 0.76, "seed_off": 123,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 0.8, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [2.95, 2.4, 2.95],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.54,
				"hdr": 4.2, "style": 1, "turbulence": 0.28, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.42, "t1": 1.0, "count": 24, "seed_off": 131,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 5.2, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.4, "speed": 2.4, "gravity": -0.8, "drag": 1.5,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.05, "t1": 0.90, "seed_off": 157,
				"pos0": [0.0, 1.8, 0.0], "pos1": [0.0, 2.8, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.18, "alpha_out": 0.4,
				"hdr": 6.0, "light_range": 12.0, "ease": S.EASE_PULSE,
			}),
		],
	}
