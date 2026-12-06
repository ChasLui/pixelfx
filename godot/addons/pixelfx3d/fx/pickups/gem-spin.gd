extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/gem-spin",
	"category": "pickups",
	"theme": "Crimson Amber Medallion Jewel",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": ["#240510", "#A8143B", "#FF527E", "#FFECF0"],
		"layers": [
			# Faceted spinning royal crimson medallion jewel
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.44, 0.58, 0.44], "scale1": [0.44, 0.58, 0.44],
				"rot0": [0.12, 0.0, 0.0], "rot1": [0.12, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.6, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Inner incandescent ruby heart pulsing softly
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.00, 0.0], "pos1": [0.0, 1.00, 0.0],
				"scale0": [0.30, 0.38, 0.30], "scale1": [0.40, 0.48, 0.40],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.6, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			# Twin counter-tilted prismatic sheen ribbons orbiting the jewel facets
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 37,
				"pos0": [0.0, 1.00, 0.0], "pos1": [0.0, 1.00, 0.0],
				"scale0": [0.74, 0.22, 0.74], "scale1": [0.76, 0.22, 0.76],
				"rot0": [0.42, 0.0, 0.24], "rot1": [0.42, 6.283, -0.24],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "stretch": 0.42, "turbulence": 0.18, "ease": S.EASE_LINEAR,
			}),
			# Orbiting diamond-bright facet cross-flares
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 53,
				"pos0": [0.0, 1.00, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.46,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.76, "speed": 1.0, "gravity": 0.22, "drag": 0.78,
				"swirl": 2.4, "turbulence": 0.35, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Ascending royal micro-runes & crimson stardust
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 67,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 1.80, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.46,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.58, "speed": 0.85, "gravity": 0.75, "drag": 0.55,
				"swirl": 1.8, "stretch": 1.0, "life_min": 0.45, "life_max": 0.90,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 83,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.54, "speed": 0.80, "gravity": 0.88, "drag": 0.50,
				"swirl": 1.2, "stretch": 1.0, "life_min": 0.45, "life_max": 0.90,
			}),
			# Refracted crimson caustic rune pattern turning on the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.55, 1.0, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.0, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			# Glowing ruby pickup light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 1.00, 0.0], "pos1": [0.0, 1.00, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.2, "light_range": 7.0, "turbulence": 0.15,
				"ease": S.EASE_PULSE,
			}),
		],
	}
