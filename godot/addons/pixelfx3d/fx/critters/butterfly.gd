extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/butterfly",
	"category": "critters",
	"theme": "Nascent Grace Butterflies",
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
		"palette": ["#241105", "#C87018", "#FFE272", "#FFFDF0"],
		"layers": [
			# Fluttering faceted Nascent golden butterfly wings dancing in orbit
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 5, "seed_off": 11,
				"pos0": [0.0, 1.36, 0.0], "pos1": [0.0, 1.54, 0.0],
				"scale0": [0.28, 0.18, 0.07], "scale1": [0.24, 0.15, 0.07],
				"rot0": [0.28, 0.0, 0.36], "rot1": [-0.28, 6.283, -0.36],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 4.0, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.05, "speed": 2.2, "swirl": 2.4, "turbulence": 1.25,
				"ease": S.EASE_LINEAR,
			}),
			# Luminous gossamer wing-wake ribbons weaving golden figure-eights
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.46, 0.0],
				"scale0": [1.06, 0.36, 1.06], "scale1": [1.18, 0.42, 1.18],
				"rot0": [0.42, 0.0, 0.32], "rot1": [0.42, 6.283, -0.32],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "stretch": 0.56, "turbulence": 0.54, "ease": S.EASE_LINEAR,
			}),
			# Trailing golden Grace pollen motes drifting softly downward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 43,
				"pos0": [0.0, 1.40, 0.0], "pos1": [0.0, 0.78, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.18, "speed": 1.4, "gravity": -0.22, "drag": 0.85,
				"swirl": 2.1, "turbulence": 1.10, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.92,
			}),
			# Twinkling 4-point starlight wing-glints flashing as the flock banks
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 61,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.56, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.46,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 1.16, "speed": 0.75, "gravity": 0.15, "drag": 1.05,
				"turbulence": 1.05, "stretch": 1.0, "life_min": 0.35, "life_max": 0.82,
			}),
			# Delicate rising sacred micro-runes echoing Site of Grace embers
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 73,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.92, "speed": 1.0, "gravity": 0.45, "drag": 0.75,
				"swirl": 1.8, "turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Warm translucent golden twilight mist hanging below the flutter
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.96, 0.96, 0.96],
				"color": "#3A2510", "alpha_in": 0.18, "alpha_out": 0.56,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.05, "speed": 0.65, "gravity": 0.35, "drag": 0.90,
				"swirl": 1.1, "turbulence": 0.55, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.95,
			}),
			# Sacred golden floor rune crest dappled beneath the butterflies
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.80, 1.0, 1.80], "scale1": [2.15, 1.0, 2.15],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.2, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Warm Erdtree gold light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.42, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.6, "light_range": 7.6, "turbulence": 0.18,
				"ease": S.EASE_PULSE,
			}),
		],
	}
