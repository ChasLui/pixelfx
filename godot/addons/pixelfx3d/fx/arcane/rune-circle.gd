extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/rune-circle",
	"category": "arcane",
	"theme": "Terra Magica Carian Seal",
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
		"palette": S.PAL["carian"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [3.3, 1.0, 3.3], "scale1": [3.3, 1.0, 3.3],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.05, 1.0, 2.05], "scale1": [2.05, 1.0, 2.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -6.28, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "style": S.DECAL_HEX, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.036, 0.0], "pos1": [0.0, 0.036, 0.0],
				"scale0": [2.95, 1.0, 2.95], "scale1": [3.35, 1.0, 3.35],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "style": S.DECAL_RING, "ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [2.4, 1.25, 2.4], "scale1": [2.6, 1.4, 2.6],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": 1, "turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 61,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 0.62, 0.0],
				"scale0": [0.16, 0.46, 0.16], "scale1": [0.16, 0.46, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.48, "speed": 0.3, "swirl": 1.57, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 79,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.45, "speed": 1.1, "gravity": 0.9, "swirl": 1.6,
				"stretch": 0.0, "life_min": 0.5, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 101,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 1.9, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "alpha_in": 0.16, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.5, "speed": 0.8, "gravity": 0.65, "drag": 0.5,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.65, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "light_range": 8.5, "turbulence": 0.12, "ease": S.EASE_PULSE,
			}),
		],
	}
