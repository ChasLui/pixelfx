extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/loot-beam",
	"category": "pickups",
	"theme": "legendary-drop-beam",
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
		"palette": ["#2E1645", "#9B5CE6", "#FFE08A", "#FFFDF0"],
		"layers": [
			# Tall razor-slender white-gold legendary loot column core
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 5.8, 0.0],
				"scale0": [0.15, 1.0, 0.15], "scale1": [0.19, 1.0, 0.19],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.2, "style": S.BEAM_PILLAR, "swirl": 1.8,
				"turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			# Outer rare-item royal-violet halo sheath
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 4.6, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.52, 1.0, 0.52],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.0, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.4, "style": S.BEAM_PILLAR, "swirl": -1.1,
				"turbulence": 0.26, "ease": S.EASE_PULSE,
			}),
			# Glowing item anchor orb hovering just off the stone floor
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 0.32, 0.0], "pos1": [0.0, 0.36, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.34, 0.34, 0.34],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.8, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			# Engraved Great Rune seal beneath the legendary Site-of-Grace drop
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.65, 1.0, 1.65], "scale1": [1.80, 1.0, 1.80],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			# Expanding rare-drop floor pulse ring
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 67,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [1.35, 1.0, 1.35],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 3.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			# Rising golden Grace motes drifting steadily up the shaft
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 83,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 4.8, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.36, "speed": 1.4, "gravity": 2.1, "drag": 0.4,
				"swirl": 1.4, "turbulence": 0.35, "life_min": 0.45, "life_max": 0.95,
			}),
			# Rotating golden-violet rune motes ascending around the pillar
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 91,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 4.4, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.62, "speed": 1.2, "gravity": 1.5, "drag": 0.45,
				"swirl": -2.2, "turbulence": 0.25, "life_min": 0.45, "life_max": 0.92,
			}),
			# Helical rare-item anamorphic 4-point glints spiralling around the pillar
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 97,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 4.2, 0.0],
				"scale0": [0.32, 0.16, 0.20], "scale1": [0.04, 0.03, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.52, "speed": 1.1, "gravity": 1.65, "drag": 0.45,
				"swirl": 2.4, "turbulence": 0.3, "life_min": 0.4, "life_max": 0.88,
			}),
			# Legendary drop beacon light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 0.72, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "light_range": 7.8, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
