extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/crystal-shard",
	"category": "pickups",
	"theme": "Amber Starlight Relic Shard",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": ["#241005", "#A84E14", "#FFAE3E", "#FFF5D6"],
		"layers": [
			# Primary tilted fractured Amber Starlight crystal turning serenely
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 17,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 1.10, 0.0],
				"scale0": [0.36, 0.88, 0.30], "scale1": [0.36, 0.88, 0.30],
				"rot0": [0.18, 0.0, 0.22], "rot1": [0.18, 6.283, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Five orbiting fractured crystal splinters levitating in harmonic orbit
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 5, "seed_off": 29,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.06, 0.0],
				"scale0": [0.11, 0.28, 0.09], "scale1": [0.11, 0.28, 0.09],
				"rot0": [0.30, 0.0, 0.40], "rot1": [0.30, 6.283, 0.40],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.0, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.72, "speed": 1.5, "swirl": 1.9, "ease": S.EASE_LINEAR,
			}),
			# Translucent internal amber fracture glow shell & orbital light ribbon
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.40, 0.72, 0.40], "scale1": [0.48, 0.84, 0.48],
				"rot0": [0.15, 0.0, 0.20], "rot1": [0.15, -3.14, 0.20],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "turbulence": 0.30, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 1.00, 0.0], "pos1": [0.0, 1.00, 0.0],
				"scale0": [0.80, 0.20, 0.80], "scale1": [0.84, 0.20, 0.84],
				"rot0": [0.46, 0.0, -0.32], "rot1": [0.46, 6.283, -0.32],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.6, "stretch": 0.50, "turbulence": 0.16, "ease": S.EASE_LINEAR,
			}),
			# Helical rising starlight micro-runes shedding off the shard
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 67,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.6, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.66, "speed": 1.0, "gravity": 0.90, "drag": 0.45,
				"swirl": 2.1, "turbulence": 0.35, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Crisp facet star glints flashing along the crystal ridge
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 83,
				"pos0": [0.0, 1.04, 0.0], "pos1": [0.0, 1.14, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 6.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.48, "speed": 0.40, "gravity": 0.15, "drag": 1.6,
				"stretch": 1.0, "life_min": 0.30, "life_max": 0.72,
			}),
			# Warm amber stardust ascending softly from the fractured facets
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 97,
				"pos0": [0.0, 0.70, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.46,
				"hdr": 3.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.56, "speed": 0.75, "gravity": 0.80, "drag": 0.60,
				"swirl": 1.2, "stretch": 1.0, "life_min": 0.42, "life_max": 0.90,
			}),
			# Ground geometric hex crystal projection
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [1.70, 1.0, 1.70],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "style": S.DECAL_HEX, "ease": S.EASE_PULSE,
			}),
			# Warm amber crystal light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 1.00, 0.0], "pos1": [0.0, 1.00, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "light_range": 6.8, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
