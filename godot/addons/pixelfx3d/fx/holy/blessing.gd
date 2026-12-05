extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/blessing",
	"category": "holy",
	"theme": "Blessing of the Erdtree",
	"duration": 3.0,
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
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 4.9, 0.0],
				"scale0": [0.68, 1.0, 0.68], "scale1": [0.76, 1.0, 0.76],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.3, "style": S.BEAM_PILLAR, "swirl": 0.8, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 4.9, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.30, 1.0, 0.30],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "style": S.BEAM_PILLAR, "swirl": -1.0, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 41,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.0, 1.0, 2.0], "scale1": [2.0, 1.0, 2.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 59,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.82, 0.30, 0.82], "scale1": [0.82, 0.30, 0.82],
				"rot0": [0.12, 0.0, 0.0], "rot1": [0.12, 6.28, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "stretch": 0.45, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 73,
				"pos0": [0.0, 3.6, 0.0], "pos1": [0.0, 0.5, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.4,
				"hdr": 3.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 0.85, "speed": 0.6, "gravity": -1.25, "drag": 1.3,
				"life_min": 0.45, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.68, "speed": 0.9, "gravity": 0.65, "swirl": 1.8,
				"life_min": 0.5, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 2.2, 0.0], "pos1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "light_range": 8.5, "turbulence": 0.12, "ease": S.EASE_PULSE,
			}),
		],
	}
