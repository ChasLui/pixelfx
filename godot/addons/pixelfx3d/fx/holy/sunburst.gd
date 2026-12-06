extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/sunburst",
	"category": "holy",
	"theme": "Goldmask Radiant Order Sun",
	"duration": 4.0,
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
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.48, 0.48, 0.48],
				"c0": 3, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 6.2, "turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.78, 0.78, 0.78], "scale1": [0.98, 0.98, 0.98],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "turbulence": 0.34, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 43,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [1.80, 0.46, 1.80], "scale1": [1.80, 0.46, 1.80],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 0.0, 3.14],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "stretch": 0.5, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 61,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [1.36, 0.40, 1.36], "scale1": [1.36, 0.40, 1.36],
				"rot0": [1.57, 0.55, 1.0], "rot1": [1.57, 0.55, -2.14],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "stretch": 0.45, "ease": S.EASE_LINEAR,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 79,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.10, 0.96, 0.10], "scale1": [0.10, 0.96, 0.10],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.4, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.65, "speed": 0.25, "swirl": 0.8,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 4.6, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [0.62, 1.0, 0.62],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.2, "style": S.BEAM_PILLAR, "swirl": 1.0, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 103,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.45, "speed": 2.2, "gravity": 0.0, "drag": 1.2,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 113,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 3.0, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.25, "speed": 1.1, "gravity": 0.8, "swirl": 1.8,
				"stretch": 0.0, "life_min": 0.5, "life_max": 0.95,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [3.2, 1.0, 3.2], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.15, 1.0, 2.15], "scale1": [2.15, 1.0, 2.15],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 2, "c1": 0, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.2, "light_range": 11.5, "turbulence": 0.12, "ease": S.EASE_PULSE,
			}),
		],
	}
