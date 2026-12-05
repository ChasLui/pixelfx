extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/arcane-beam",
	"category": "arcane",
	"theme": "Carian Glintstone Sorcery",
	"duration": 1.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.45, 1.25, 0.0], "pos1": [7.2, 1.25, 0.0],
				"scale0": [0.15, 1.0, 0.15], "scale1": [0.18, 1.0, 0.18],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.8, "style": S.BEAM_LASER, "swirl": 2.4, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.45, 1.25, 0.0], "pos1": [7.2, 1.25, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.50, 1.0, 0.50],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "style": S.BEAM_PILLAR, "swirl": 4.2, "turbulence": 0.35,
				"ease": S.EASE_PULSE,
			}),
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 37,
				"pos0": [0.5, 1.25, 0.0], "pos1": [7.1, 1.25, 0.0],
				"scale0": [0.09, 1.0, 0.09], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.8, "spread": 0.48, "speed": 14.0, "turbulence": 0.65,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 47,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.22, 0.34, 0.22], "scale1": [0.26, 0.38, 0.26],
				"rot0": [0.3, 0.0, 0.2], "rot1": [0.3, 6.28, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.45, 1.25, 0.0], "pos1": [0.45, 1.25, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.54, 0.54, 0.54],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.0, "style": 1, "turbulence": 0.3, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 67,
				"pos0": [0.55, 1.25, 0.0], "pos1": [0.55, 1.25, 0.0],
				"scale0": [0.85, 0.34, 0.85], "scale1": [0.85, 0.34, 0.85],
				"rot0": [0.0, 0.0, 1.57], "rot1": [6.28, 0.0, 1.57],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "stretch": 0.5, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [7.2, 1.25, 0.0], "pos1": [7.2, 1.25, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [0.72, 0.72, 0.72],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 5.4, "turbulence": 0.4, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.45, 0.025, 0.0], "pos1": [0.45, 0.025, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 97,
				"pos0": [0.5, 1.25, 0.0], "pos1": [7.2, 1.25, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_LINE,
				"spread": 0.32, "speed": 7.5, "gravity": 0.0, "drag": 0.3,
				"swirl": 2.8, "stretch": 3.2, "life_min": 0.35, "life_max": 0.75,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 107,
				"pos0": [0.55, 1.25, 0.0], "pos1": [0.55, 1.25, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.05, "speed": 0.6, "gravity": 0.0, "swirl": 2.8,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 113,
				"pos0": [7.2, 1.25, 0.0], "pos1": [5.4, 1.85, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.4,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_CONE,
				"spread": 0.85, "speed": 4.6, "gravity": -4.0, "drag": 1.6,
				"stretch": 0.0, "life_min": 0.28, "life_max": 0.65,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [2.2, 1.3, 0.0], "pos1": [2.6, 1.3, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.2, "light_range": 10.0, "turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
		],
	}
