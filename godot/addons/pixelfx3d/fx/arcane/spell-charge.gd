extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/spell-charge",
	"category": "arcane",
	"theme": "Raya Lucaria Glintstone Focus",
	"duration": 1.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.50, 0.50, 0.50],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.0, "style": 1, "turbulence": 0.35, "ease": S.EASE_PULSE,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.22, 0.32, 0.22], "scale1": [0.22, 0.32, 0.22],
				"rot0": [0.4, 0.0, 0.2], "rot1": [2.4, 6.28, 1.8],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 41,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [1.15, 0.28, 1.15], "scale1": [0.22, 0.18, 0.22],
				"rot0": [0.5, 0.0, 0.3], "rot1": [0.5, 6.28, 0.3],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.25,
				"hdr": 4.0, "stretch": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 59,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.82, 0.28],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.2, "spread": 0.45, "speed": 22.0, "turbulence": 0.8,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 79,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.3,
				"hdr": 4.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_IMPLODE,
				"spread": 1.65, "speed": 3.8, "swirl": 4.4, "stretch": 2.6,
				"life_min": 0.38, "life_max": 0.85,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 89,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.92, "speed": 0.5, "swirl": 3.0, "stretch": 0.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 97,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.08, 0.08, 0.08],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.16, "speed": 0.3, "stretch": 0.0,
				"life_min": 0.4, "life_max": 0.85,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.75, 1.0, 1.75], "scale1": [1.75, 1.0, 1.75],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "light_range": 7.5, "turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
		],
	}
